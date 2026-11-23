#!/usr/bin/env python3
"""Проверка репозитория учебника «PostgreSQL. Дерево навыков».

Запуск из корня репозитория (нужен только Python 3.9+, без пакетов):

    python3 scripts/validate.py

Что проверяется:

* ссылки и картинки в файлах .md: файл существует (с точностью до регистра
  букв, как на GitHub), якорь `#…` есть среди заголовков файла — по правилу
  GitHub: нижний регистр, без знаков препинания, кроме `-` и пробела, пробел —
  `-`, повтор — `-1`, `-2`;
* навыки (`SKILL.md`): frontmatter с `name` и `description`, `name` равно
  имени папки, `description` не длиннее 1024 знаков; копии тьютора
  в `.claude/skills/` и `.agents/skills/` одинаковы; каждый узел карты
  тьютора (`references/course-map.md`) есть в книге, каждый путь карты —
  в репозитории;
* JSON и YAML читаются; frontmatter файлов .md читается; у шаблонов issue
  (`.github/ISSUE_TEMPLATE/*.md`) во frontmatter есть `name` и `about`;
* диаграммы ```mermaid: известный тип; у flowchart — направление, имена узлов
  латиницей (не `end`), подписи узлов и связей в кавычках, subgraph закрыт end;
* свёрнутые блоки `<details>`: теги на своих строках и парные, сразу за
  `<details>` — строка `<summary>…</summary>`, после неё и перед `</details>` —
  пустая строка (без неё GitHub не разбирает markdown внутри блока);
* скрипты `*.sh` проходят `bash -n`;
* в файлах (и в обеих лицензиях — `LICENSE` и `LICENSE-CC-BY-NC-SA-4.0.md`,
  и в самом этом скрипте) нет путей к личным папкам
  компьютера и адресов почты вне доменов для примеров;
* файл .md больше 500 КБ — предупреждение: GitHub такой показывает с трудом.

Код возврата 1 — есть ошибки; предупреждения код не меняют.
"""
from __future__ import annotations

import html
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parent.parent
SKIP_DIRS = {".git", "node_modules", "__pycache__", ".venv", ".idea", ".vscode"}
TEXT_SUFFIXES = {".md", ".py", ".sh", ".sql", ".csv", ".json", ".yml", ".yaml", ".txt",
                 ".svg", ".gitattributes", ".gitignore", "LICENSE"}
MD_WARN_BYTES = 500 * 1024
DESCRIPTION_MAX = 1024
TUTOR = "pg-skilltree-tutor"
TUTOR_DIRS = (".claude/skills/" + TUTOR, ".agents/skills/" + TUTOR)
# Файл, который есть только у копии для Codex.
TUTOR_EXTRA = {"agents/openai.yaml"}

errors: list[str] = []
warnings: list[str] = []


def rel(p: Path) -> str:
    return p.relative_to(ROOT).as_posix()


def files(*suffixes: str):
    for dirpath, dirnames, filenames in os.walk(ROOT):
        dirnames[:] = sorted(d for d in dirnames if d not in SKIP_DIRS)
        for name in sorted(filenames):
            p = Path(dirpath) / name
            if not suffixes or p.suffix in suffixes or name in suffixes:
                yield p


def read_text(p: Path) -> str | None:
    try:
        return p.read_bytes().decode("utf-8").replace("\r\n", "\n")
    except UnicodeDecodeError:
        errors.append("%s: файл не в UTF-8" % rel(p))
        return None


# --------------------------------------------------------------------------
# Markdown: блоки кода, код в строке, заголовки и якоря
# --------------------------------------------------------------------------

FENCE = re.compile(r"^(?P<indent>[ \t]*)(?P<fence>`{3,}|~{3,})[ ]*(?P<info>[^`\n]*)$")
QUOTE_PREFIX = re.compile(r"^(?:[ \t]*>[ \t]?)*")
HEADING = re.compile(r"^ {0,3}(#{1,6})(?:[ \t]+(.*?))?(?:[ \t]+#+)?[ \t]*$")
PUNCT = set("!\"#$%&'()*+,-./:;<=>?@[\\]^_`{|}~")
LINK = re.compile(r"(?P<bang>!?)\[(?P<text>[^\[\]]*)\]\((?P<href>[^()\s]+)(?:[ \t]+\"[^\"]*\")?\)")
HTML_ATTR = re.compile(r"""<(?:a|img)\b[^>]*?\b(?:href|src)=["']([^"']+)["']""", re.I)
SCHEME = re.compile(r"^[a-z][a-z0-9+.-]*:", re.I)
BOLD = re.compile(r"(?<!\*)\*\*(?=[^\s*])(.+?)(?<=[^\s*])\*\*(?!\*)")
EM = re.compile(r"(?<![*\w])\*(?=[^\s*])(.+?)(?<=[^\s*])\*(?![*\w])")
AUTOLINK = re.compile(r"<(https?://[^\s<>]+)>")
TAG = re.compile(r"<[^>]+>")


def mask_fences(text: str) -> list[str]:
    """Строки файла, в которых строки блоков кода заменены пустыми."""
    out, fence = [], None
    for line in text.split("\n"):
        body = QUOTE_PREFIX.sub("", line, count=1)
        m = FENCE.match(body)
        if fence:
            if m and m.group("fence")[0] == fence[0] and len(m.group("fence")) >= fence[1] \
                    and not m.group("info").strip():
                fence = None
            out.append("")
            continue
        if m:
            fence = (m.group("fence")[0], len(m.group("fence")))
            out.append("")
            continue
        out.append(line)
    return out


def code_spans(block: str) -> list[tuple[int, int]]:
    """Промежутки кода в строке (`…`) внутри абзаца: как их видит CommonMark."""
    spans, i, n = [], 0, len(block)
    while i < n:
        if block[i] != "`":
            i += 1
            continue
        j = i
        while j < n and block[j] == "`":
            j += 1
        run, k, close = j - i, j, -1
        while k < n:
            if block[k] != "`":
                k += 1
                continue
            m = k
            while m < n and block[m] == "`":
                m += 1
            if m - k == run:
                close = k
                break
            k = m
        if close < 0:
            i = j
            continue
        spans.append((i, close + run))
        i = close + run
    return spans


def prose(text: str) -> str:
    """Текст файла без блоков кода, кода в строке и HTML-комментариев.

    Длина и переводы строк сохраняются: номер строки находки остаётся верным.
    """
    lines = mask_fences(text)
    joined = "\n".join(lines)
    joined = re.sub(r"<!--.*?-->", lambda m: re.sub(r"[^\n]", " ", m.group(0)), joined, flags=re.S)
    out = list(joined)
    # Абзацы — куски между пустыми строками: код в строке не переходит через них.
    pos = 0
    for para in re.split(r"(\n[ \t]*\n)", joined):
        for a, b in code_spans(para):
            for k in range(pos + a, pos + b):
                if out[k] != "\n":
                    out[k] = " "
        pos += len(para)
    return "".join(out)


def inline_text(raw: str) -> str:
    """Текст заголовка, как его показывает GitHub: без разметки строки."""
    store: list[str] = []

    def hole(piece: str) -> str:
        store.append(piece)
        return "\x00%d\x00" % (len(store) - 1)

    out, i, n = [], 0, len(raw)
    while i < n:
        ch = raw[i]
        if ch == "\\" and i + 1 < n and raw[i + 1] in PUNCT:
            out.append(hole(raw[i + 1]))
            i += 2
            continue
        if ch == "`":
            j = i
            while j < n and raw[j] == "`":
                j += 1
            run = j - i
            close = raw.find("`" * run, j)
            while close != -1 and close + run < n and raw[close + run] == "`":
                close = raw.find("`" * run, close + run + 1)
            if close < 0:
                out.append(raw[i:j])
                i = j
                continue
            code = raw[j:close]
            if len(code) > 1 and code[0] == code[-1] == " " and code.strip():
                code = code[1:-1]
            out.append(hole(code))
            i = close + run
            continue
        out.append(ch)
        i += 1
    s = "".join(out)
    s = AUTOLINK.sub(lambda m: hole(m.group(1)), s)
    s = re.sub(r"!\[([^\[\]]*)\]\([^()\s]+(?:[ \t]+\"[^\"]*\")?\)", lambda m: hole(""), s)
    s = re.sub(r"\[([^\[\]]*)\]\([^()\s]+\)", lambda m: m.group(1), s)
    s = TAG.sub("", s)
    for _ in range(3):
        s = BOLD.sub(r"\1", s)
        s = EM.sub(r"\1", s)
    for _ in range(8):
        if "\x00" not in s:
            break
        s = re.sub("\x00(\\d+)\x00", lambda m: store[int(m.group(1))], s)
    return html.unescape(s)


def slug(text: str) -> str:
    """Якорь заголовка по правилу GitHub."""
    plain = text.strip().lower()
    return re.sub(r"[^\w\- ]", "", plain).replace(" ", "-")


def anchors_of(text: str) -> list[str]:
    """Якоря заголовков файла по порядку, с суффиксами повторов."""
    out, seen = [], {}
    for line in mask_fences(text):
        body = QUOTE_PREFIX.sub("", line, count=1)
        m = HEADING.match(body)
        if not m:
            continue
        anchor = slug(inline_text((m.group(2) or "").strip())) or "section"
        k = seen.get(anchor, 0)
        seen[anchor] = k + 1
        out.append("%s-%d" % (anchor, k) if k else anchor)
    return out


_listing: dict[Path, set[str]] = {}


def exists_exact(path: Path) -> bool:
    """Есть ли файл или папка, с точностью до регистра букв (GitHub его различает)."""
    try:
        path = Path(os.path.normpath(path))
        parts = path.relative_to(ROOT).parts
    except ValueError:
        return False
    cur = ROOT
    for part in parts:
        if part in ("", "."):
            continue
        if cur not in _listing:
            try:
                _listing[cur] = set(os.listdir(cur))
            except OSError:
                return False
        if part not in _listing[cur]:
            return False
        cur = cur / part
    return True


_anchors: dict[Path, set[str]] = {}


def anchors_cached(p: Path) -> set[str]:
    if p not in _anchors:
        text = read_text(p) if p.suffix == ".md" else None
        _anchors[p] = set(anchors_of(text)) if text is not None else set()
    return _anchors[p]


def check_links(p: Path, text: str) -> int:
    body = prose(text)
    count = 0
    targets = [(m.group("href"), body.count("\n", 0, m.start()) + 1, bool(m.group("bang")))
               for m in LINK.finditer(body)]
    targets += [(m.group(1), body.count("\n", 0, m.start()) + 1, False)
                for m in HTML_ATTR.finditer(body)]
    for href, line, image in targets:
        href = html.unescape(href)
        if href.startswith("<") and href.endswith(">"):
            href = href[1:-1]
        if SCHEME.match(href):
            continue
        count += 1
        path, _, frag = href.partition("#")
        path, frag = unquote(path), unquote(frag)
        target = p if not path else (p.parent / path)
        where = "%s:%d" % (rel(p), line)
        if path and (path.startswith("/") or re.match(r"^[A-Za-z]:", path)):
            errors.append("%s: ссылка с абсолютным путём → %s" % (where, href))
            continue
        if not exists_exact(target):
            errors.append("%s: %s ведёт в никуда → %s"
                          % (where, "картинка" if image else "ссылка", href))
            continue
        if frag:
            if target.is_dir() or target.suffix != ".md":
                errors.append("%s: якорь у ссылки не на файл .md → %s" % (where, href))
            elif frag not in anchors_cached(Path(os.path.normpath(target))):
                errors.append("%s: в %s нет заголовка с якорем #%s"
                              % (where, rel(Path(os.path.normpath(target))), frag))
    return count


# --------------------------------------------------------------------------
# YAML: столько, сколько нужно, чтобы убедиться, что файл читается
# --------------------------------------------------------------------------

class YamlError(ValueError):
    pass


def _strip_comment(line: str) -> str:
    out, quote = [], None
    for k, ch in enumerate(line):
        if quote:
            out.append(ch)
            if ch == quote:
                quote = None
            continue
        if ch in "'\"" and (k == 0 or line[k - 1] in " \t:[{,-"):
            quote = ch
        elif ch == "#" and (k == 0 or line[k - 1] in " \t"):
            break
        out.append(ch)
    if quote:
        raise YamlError("незакрытая кавычка")
    return "".join(out).rstrip()


def _scalar(text: str, no: int):
    t = text.strip()
    if not t:
        return None
    if t[0] in "\"'":
        q = t[0]
        if len(t) < 2 or t[-1] != q:
            raise YamlError("строка %d: незакрытая кавычка" % no)
        return t[1:-1]
    if t[0] in "[{":
        pairs = {"[": "]", "{": "}"}
        depth, stack = 0, []
        for ch in t:
            if ch in pairs:
                stack.append(pairs[ch])
            elif ch in "]}":
                if not stack or stack.pop() != ch:
                    raise YamlError("строка %d: скобки не сходятся" % no)
        if stack:
            raise YamlError("строка %d: скобки не закрыты" % no)
        return t
    if t[0] in "&*!|>%@`":
        if t[0] in "|>":
            raise YamlError("строка %d: блок без содержимого" % no)
        if t[0] in "@`":
            raise YamlError("строка %d: значение не может начинаться с %s" % (no, t[0]))
    return t


KEY = re.compile(r"^(?P<key>\"[^\"]*\"|'[^']*'|[^\s:#][^:#]*?|[^\s:#]?)\s*:(?:\s+(?P<val>.*))?$")


def parse_yaml(text: str):
    """Подмножество YAML файлов репозитория: словари, списки, строки,
    блоки `|` и `>`, однострочные `[…]` и `{…}`. Ошибка — YamlError."""
    raw = text.replace("\r\n", "\n").split("\n")
    if "\t" in "".join(line[:len(line) - len(line.lstrip())] for line in raw):
        raise YamlError("табуляция в отступе")
    lines: list[tuple[int, int, str]] = []         # (номер, отступ, текст)
    k = 0
    while k < len(raw):
        line = raw[k]
        if line.strip() in ("---", "...") and not line.startswith(" "):
            k += 1
            continue
        body = _strip_comment(line)
        if body.strip():
            lines.append((k + 1, len(body) - len(body.lstrip()), body.strip()))
            # Блок `|` / `>`: строки с большим отступом — его содержимое.
            if re.search(r"(?:^|[:\-]\s*)[|>][+-]?\d?$", body.strip()):
                base = len(body) - len(body.lstrip())
                k += 1
                inner = None
                while k < len(raw):
                    nxt = raw[k]
                    if nxt.strip():
                        ind = len(nxt) - len(nxt.lstrip())
                        if ind <= base:
                            break
                        inner = ind if inner is None else inner
                        if ind < inner:
                            raise YamlError("строка %d: отступ блока меньше первой строки"
                                            % (k + 1))
                    k += 1
                if inner is None:
                    raise YamlError("строка %d: пустой блок" % lines[-1][0])
                lines[-1] = (lines[-1][0], lines[-1][1], lines[-1][2] + " \x00block")
                continue
        k += 1
    pos = 0

    def node(indent: int):
        nonlocal pos
        if pos >= len(lines):
            return None
        no, ind, body = lines[pos]
        if ind < indent:
            return None
        if body.startswith("- ") or body == "-":
            return seq(ind)
        return mapping(ind)

    def value_after(rest: str, no: int, ind: int):
        nonlocal pos
        if rest.endswith("\x00block"):
            return "<block>"
        if rest:
            return _scalar(rest, no)
        if pos < len(lines) and (lines[pos][1] > ind or (
                lines[pos][1] == ind and lines[pos][2].startswith("-"))):
            return node(lines[pos][1])
        return None

    def mapping(ind: int):
        nonlocal pos
        out = {}
        while pos < len(lines):
            no, cur, body = lines[pos]
            if cur < ind:
                break
            if cur > ind:
                raise YamlError("строка %d: лишний отступ" % no)
            if body.startswith("- "):
                break
            m = KEY.match(body.replace(" \x00block", "") if body.endswith("\x00block") else body)
            if not m or not m.group("key"):
                raise YamlError("строка %d: ждали «ключ: значение» — «%s»" % (no, body))
            key = m.group("key").strip("\"'")
            rest = body[body.index(":", len(m.group("key"))) + 1:].strip()
            if key in out:
                raise YamlError("строка %d: ключ «%s» повторён" % (no, key))
            pos += 1
            out[key] = value_after(rest, no, cur)
        return out

    def seq(ind: int):
        nonlocal pos
        out = []
        while pos < len(lines):
            no, cur, body = lines[pos]
            if cur < ind or not (body.startswith("- ") or body == "-"):
                if cur > ind:
                    raise YamlError("строка %d: лишний отступ" % no)
                break
            if cur > ind:
                raise YamlError("строка %d: лишний отступ" % no)
            item = body[1:].strip()
            if item and KEY.match(item.replace(" \x00block", "")) and not item[0] in "\"'[{":
                # «- ключ: значение»: словарь с отступом после «- ».
                lines[pos] = (no, cur + 2, item)
                out.append(mapping(cur + 2))
                continue
            pos += 1
            out.append(value_after(item, no, cur))
        return out

    result = node(0)
    if pos < len(lines):
        raise YamlError("строка %d: не разобрана — «%s»" % (lines[pos][0], lines[pos][2]))
    return result


def frontmatter(p: Path, text: str):
    """Словарь frontmatter или None, если его нет. Ошибка разбора — в errors."""
    if not text.startswith("---\n"):
        return None
    end = text.find("\n---\n", 4)
    if end < 0 and text.endswith("\n---"):
        end = len(text) - 4
    if end < 0:
        errors.append("%s: frontmatter не закрыт строкой ---" % rel(p))
        return {}
    try:
        data = parse_yaml(text[4:end + 1])
    except YamlError as e:
        errors.append("%s: frontmatter не читается: %s" % (rel(p), e))
        return {}
    if not isinstance(data, dict):
        errors.append("%s: frontmatter — не словарь" % rel(p))
        return {}
    return data


# --------------------------------------------------------------------------
# Навыки и тьютор
# --------------------------------------------------------------------------

def check_skill(p: Path, text: str) -> None:
    data = frontmatter(p, text)
    if data is None:
        errors.append("%s: нет frontmatter (--- … ---)" % rel(p))
        return
    for key in ("name", "description"):
        if not str(data.get(key) or "").strip():
            errors.append("%s: во frontmatter нет поля «%s»" % (rel(p), key))
    name = str(data.get("name") or "").strip().strip("\"'")
    if name and name != p.parent.name:
        errors.append("%s: name «%s» не равно имени папки «%s»" % (rel(p), name, p.parent.name))
    desc = str(data.get("description") or "")
    if len(desc) > DESCRIPTION_MAX:
        errors.append("%s: description длиннее %d знаков (%d)"
                      % (rel(p), DESCRIPTION_MAX, len(desc)))


def tree_files(base: Path) -> dict[str, bytes]:
    out = {}
    for dirpath, dirnames, filenames in os.walk(base):
        dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
        for name in filenames:
            f = Path(dirpath) / name
            out[f.relative_to(base).as_posix()] = f.read_bytes().replace(b"\r\n", b"\n")
    return out


NODE_CELL = re.compile(r"^\|\s*\**\s*(\d+\.\d+)\s*\**\s*\|")
MAP_PATH = re.compile(r"`((?:book|solutions|short|lab|schema|courses|docs|initdb|dump|scripts)"
                      r"/[^`\s]*|[А-ЯЁ][А-ЯЁ-]*\.md"
                      r"|(?:README|CLAUDE|AGENTS|CONTRIBUTING|CHANGELOG)\.md)`")


def check_tutor() -> None:
    present = [d for d in TUTOR_DIRS if (ROOT / d).is_dir()]
    if not present:
        return
    if len(present) == 1:
        errors.append("тьютор есть только в %s, а должен быть и в %s"
                      % (present[0], [d for d in TUTOR_DIRS if d not in present][0]))
        return
    a, b = (tree_files(ROOT / d) for d in TUTOR_DIRS)
    for name in sorted(set(a) | set(b)):
        if name in TUTOR_EXTRA:
            if name not in b:
                errors.append("%s: нет файла %s" % (TUTOR_DIRS[1], name))
            continue
        if name not in a or name not in b:
            errors.append("копии тьютора различаются: %s есть только в %s"
                          % (name, TUTOR_DIRS[0] if name in a else TUTOR_DIRS[1]))
        elif a[name] != b[name]:
            errors.append("копии тьютора различаются: файл %s" % name)
    cmap = ROOT / TUTOR_DIRS[0] / "references" / "course-map.md"
    if not cmap.is_file():
        errors.append("%s: нет карты курса references/course-map.md" % TUTOR_DIRS[0])
        return
    text = read_text(cmap) or ""
    chapters = {}
    for f in sorted((ROOT / "book").glob("*/*.md")):
        m = re.match(r"^(\d+\.\d+)-", f.name)
        if m:
            chapters.setdefault(m.group(1), []).append(f)
    nodes = 0
    for no, line in enumerate(text.split("\n"), 1):
        m = NODE_CELL.match(line)
        if m:
            nodes += 1
            nid = m.group(1)
            if len(chapters.get(nid, [])) != 1:
                errors.append("%s:%d: узла %s нет в book/" % (rel(cmap), no, nid))
            elif not (ROOT / "solutions" / ("%s.md" % nid)).is_file():
                errors.append("%s:%d: у узла %s нет solutions/%s.md" % (rel(cmap), no, nid, nid))
        for path in MAP_PATH.findall(line):
            if "<" in path or "*" in path:
                continue
            if not exists_exact(ROOT / path.rstrip("/")):
                errors.append("%s:%d: пути %s нет в репозитории" % (rel(cmap), no, path))
    if not nodes:
        errors.append("%s: в карте нет ни одной строки узла («| N.M | …»)" % rel(cmap))
    missing = sorted(set(chapters) - {m.group(1) for m in map(NODE_CELL.match, text.split("\n"))
                                      if m})
    if missing:
        warnings.append("%s: в карте нет узлов %s" % (rel(cmap), ", ".join(missing)))


# --------------------------------------------------------------------------
# Чистота: личные пути и почта
# --------------------------------------------------------------------------

# Буква в квадратных скобках — чтобы этот файл не находил сам себя
# (он проверяет и себя).
PRIVATE = (
    (re.compile(r"[A-Za-z]:[\\/]+Users[\\/]+(?!reader[\\/])[^\\/\s'\"`]+", re.I),
     "путь к личной папке Windows"),
    (re.compile(r"(?<![\w.])/[a-zA-Z]/Users/[^/\s]+"), "путь к личной папке (Git Bash)"),
    (re.compile(r"AppData[\\/]+L[o]cal[\\/]+Temp", re.I), "временная папка Windows"),
)
EMAIL = re.compile(r"[A-Za-z0-9._%+-]+@((?:[A-Za-z0-9-]+\.)+[A-Za-z]{2,})")
EMAIL_OK_DOMAINS = {"example.org", "example.com", "example.net"}
EMAIL_OK_TLDS = {"example", "test", "invalid", "localhost"}


def check_clean(p: Path, text: str) -> None:
    where = rel(p)
    for rx, what in PRIVATE:
        m = rx.search(text)
        if m:
            errors.append("%s:%d: %s — «%s»"
                          % (where, text.count("\n", 0, m.start()) + 1, what, m.group(0)))
    for m in EMAIL.finditer(text):
        domain = m.group(1).lower()
        if domain in EMAIL_OK_DOMAINS or domain.rsplit(".", 1)[-1] in EMAIL_OK_TLDS:
            continue
        errors.append("%s:%d: адрес почты вне доменов для примеров — «%s»"
                      % (where, text.count("\n", 0, m.start()) + 1, m.group(0)))


# --------------------------------------------------------------------------
# Диаграммы mermaid и шаблоны issue
# --------------------------------------------------------------------------

MERMAID_TYPES = {
    "flowchart", "graph", "sequenceDiagram", "classDiagram", "stateDiagram",
    "stateDiagram-v2", "erDiagram", "gantt", "pie", "journey", "gitGraph", "mindmap",
    "timeline", "quadrantChart", "requirementDiagram", "xychart-beta", "sankey-beta",
    "block-beta",
}
MERMAID_DIRS = {"TB", "TD", "BT", "RL", "LR"}
# Фигуры узла flowchart: открывающая скобка → закрывающая (подпись — в кавычках).
MERMAID_SHAPES = (("(((", ")))"), ("((", "))"), ("([", "])"), ("[[", "]]"), ("[(", ")]"),
                  ("{{", "}}"), ("[/", "/]"), ("[\\", "\\]"), ("(", ")"), ("[", "]"),
                  ("{", "}"), (">", "]"))
MERMAID_ID = re.compile(r"[A-Za-z][A-Za-z0-9_]*")
MERMAID_EDGE = re.compile(r"[ \t]*(<?-{2,}>|-\.{1,3}->|={2,}>|-{3,}|-\.{1,3}-|={3,}"
                          r"|--[ox](?![\w])|~~~)")
MERMAID_SUBGRAPH = re.compile(r'^subgraph[ \t]+[A-Za-z][\w-]*(?:\["[^"]*"\])?[ \t]*$')
MERMAID_SIMPLE = re.compile(
    r"^(?:direction[ \t]+(?:TB|TD|BT|RL|LR)"
    r"|classDef[ \t]+[A-Za-z][\w-]*[ \t]+\S.*"
    r"|class[ \t]+[A-Za-z][\w]*(?:[ \t]*,[ \t]*[A-Za-z][\w]*)*[ \t]+[A-Za-z][\w-]*"
    r"|style[ \t]+[A-Za-z][\w]*[ \t]+\S.*"
    r"|linkStyle[ \t]+(?:default|\d+(?:[ \t]*,[ \t]*\d+)*)[ \t]+\S.*"
    r"|click[ \t]+[A-Za-z][\w]*[ \t]+\S.*)$")


def mermaid_blocks(text: str) -> list[tuple[int, list[str]]]:
    """Блоки ```mermaid: (номер первой строки тела, строки тела)."""
    out, fence, body, start = [], None, [], 0
    for no, line in enumerate(text.split("\n"), 1):
        m = FENCE.match(line)
        if fence:
            if m and m.group("fence")[0] == fence[0] and len(m.group("fence")) >= fence[1] \
                    and not m.group("info").strip():
                if fence[2]:
                    out.append((start, body))
                fence = None
                continue
            body.append(line)
            continue
        if m:
            info = m.group("info").strip().split()
            fence = (m.group("fence")[0], len(m.group("fence")), bool(info) and info[0] == "mermaid")
            body, start = [], no + 1
    return out


def _mermaid_node(line: str, pos: int) -> tuple[int, str | None]:
    """Узел с позиции pos: (новая позиция, ошибка или None)."""
    m = MERMAID_ID.match(line, pos)
    if not m:
        return pos, "ждали имя узла (латиница, цифры, _) — «%s»" % line[pos:pos + 20]
    if m.group(0).lower() == "end":
        return pos, "узел с именем end ломает диаграмму"
    pos = m.end()
    for op, cl in MERMAID_SHAPES:
        if line.startswith(op, pos):
            q = pos + len(op)
            if not line.startswith('"', q):
                return pos, "подпись узла %s — без кавычек" % m.group(0)
            close = line.find('"', q + 1)
            if close < 0:
                return pos, "подпись узла %s не закрыта кавычкой" % m.group(0)
            if not line.startswith(cl, close + 1):
                return pos, "фигура узла %s: ждали «%s» после подписи" % (m.group(0), cl)
            pos = close + 1 + len(cl)
            break
    k = re.compile(r":::[A-Za-z][\w-]*").match(line, pos)
    return (k.end() if k else pos), None


def _mermaid_statement(line: str) -> str | None:
    """Строка «узел (& узел)* (связь узел (& узел)*)*». Ошибка или None."""
    pos, n = 0, len(line)
    while True:
        while True:                                 # группа узлов через &
            pos, err = _mermaid_node(line, pos)
            if err:
                return err
            amp = re.compile(r"[ \t]*&[ \t]*").match(line, pos)
            if not amp:
                break
            pos = amp.end()
        rest = line[pos:].strip()
        if not rest or rest == ";":
            return None
        e = MERMAID_EDGE.match(line, pos)
        if not e:
            return "ждали связь (-->, ---, -.->, ==>) — «%s»" % rest[:20]
        pos = e.end()
        if line.startswith("|", pos):
            lab = re.compile(r'\|"[^"]*"\|').match(line, pos)
            if not lab:
                return "подпись связи — без кавычек: |\"…\"|"
            pos = lab.end()
        sp = re.compile(r"[ \t]*").match(line, pos)
        pos = sp.end()
        if pos >= n:
            return "связь без узла в конце строки"


def check_mermaid(p: Path, text: str) -> int:
    count = 0
    for start, body in mermaid_blocks(text):
        count += 1
        where = rel(p)
        lines = [(start + i, l.strip()) for i, l in enumerate(body)]
        lines = [(no, l) for no, l in lines if l and not l.startswith("%%")]
        if not lines:
            errors.append("%s:%d: пустая диаграмма mermaid" % (where, start))
            continue
        head_no, head = lines[0]
        words = head.split()
        if words[0] not in MERMAID_TYPES:
            errors.append("%s:%d: неизвестный тип диаграммы mermaid «%s»"
                          % (where, head_no, words[0]))
            continue
        if words[0] not in ("flowchart", "graph"):
            continue
        if len(words) != 2 or words[1] not in MERMAID_DIRS:
            errors.append("%s:%d: направление %s — одно из %s"
                          % (where, head_no, words[0], ", ".join(sorted(MERMAID_DIRS))))
            continue
        depth = 0
        for no, line in lines[1:]:
            if line.startswith("subgraph"):
                if not MERMAID_SUBGRAPH.match(line):
                    errors.append("%s:%d: subgraph — имя латиницей и подпись в кавычках: "
                                  "subgraph id[\"…\"]" % (where, no))
                depth += 1
                continue
            if line == "end":
                depth -= 1
                if depth < 0:
                    errors.append("%s:%d: end без subgraph" % (where, no))
                    depth = 0
                continue
            first = line.split()[0]
            if first in ("direction", "classDef", "class", "style", "linkStyle", "click"):
                if not MERMAID_SIMPLE.match(line):
                    errors.append("%s:%d: строка %s не разобрана" % (where, no, first))
                continue
            err = _mermaid_statement(line)
            if err:
                errors.append("%s:%d: mermaid: %s" % (where, no, err))
        if depth:
            errors.append("%s:%d: subgraph без end (%d)" % (where, start, depth))
    return count


DETAILS_OPEN = re.compile(r"^[ \t]*<details(?:[ \t][^>]*)?>[ \t]*$", re.I)
DETAILS_CLOSE = re.compile(r"^[ \t]*</details>[ \t]*$", re.I)
SUMMARY_LINE = re.compile(r"^[ \t]*<summary>.+</summary>[ \t]*$", re.I)


def check_details(p: Path, text: str) -> int:
    """Свёрнутые блоки <details>; возвращает их число. Теги в блоках кода
    и в коде в строке не в счёт."""
    raw = text.split("\n")
    lines = mask_fences(text)
    where = rel(p)
    stack: list[int] = []
    count = 0
    for i, line in enumerate(lines):
        bare = re.sub(r"`[^`\n]*`", "", line)
        has_open = re.search(r"<details\b", bare, re.I)
        has_close = re.search(r"</details>", bare, re.I)
        if not has_open and not has_close:
            if re.search(r"<summary\b", bare, re.I) and not (
                    i > 0 and DETAILS_OPEN.match(lines[i - 1])):
                errors.append("%s:%d: <summary> не сразу за <details>" % (where, i + 1))
            continue
        if (has_open and not DETAILS_OPEN.match(line)) or \
                (has_close and not DETAILS_CLOSE.match(line)):
            errors.append("%s:%d: тег <details> не на своей строке" % (where, i + 1))
            continue
        if has_open:
            count += 1
            stack.append(i)
            nxt = lines[i + 1] if i + 1 < len(lines) else ""
            if not SUMMARY_LINE.match(nxt):
                errors.append("%s:%d: за <details> нет строки <summary>…</summary>"
                              % (where, i + 1))
            elif i + 2 < len(raw) and raw[i + 2].strip():
                errors.append("%s:%d: после <summary> нет пустой строки — GitHub не разберёт "
                              "markdown внутри блока" % (where, i + 2))
            continue
        if not stack:
            errors.append("%s:%d: </details> без <details>" % (where, i + 1))
            continue
        stack.pop()
        if i == 0 or raw[i - 1].strip():
            errors.append("%s:%d: перед </details> нет пустой строки" % (where, i + 1))
    for i in stack:
        errors.append("%s:%d: <details> не закрыт" % (where, i + 1))
    return count


def check_issue_template(p: Path, text: str) -> None:
    data = frontmatter(p, text)
    if data is None:
        errors.append("%s: шаблон issue без frontmatter (--- … ---)" % rel(p))
        return
    for key in ("name", "about"):
        if not str(data.get(key) or "").strip():
            errors.append("%s: во frontmatter шаблона нет поля «%s»" % (rel(p), key))


# --------------------------------------------------------------------------
# bash -n
# --------------------------------------------------------------------------

def find_bash() -> str | None:
    """bash для `bash -n`. В Windows — Git Bash: bash.exe из System32 — это WSL."""
    found = shutil.which("bash")
    cands = [found] if found and "system32" not in found.lower() else []
    if os.name == "nt":
        for base in (os.environ.get("ProgramFiles", ""), os.environ.get("ProgramW6432", "")):
            if base:
                cands.append(os.path.join(base, "Git", "bin", "bash.exe"))
    for c in cands:
        if c and os.path.isfile(c):
            try:
                ok = subprocess.run([c, "-c", "exit 0"], capture_output=True, timeout=30)
            except (OSError, subprocess.TimeoutExpired):
                continue
            if ok.returncode == 0:
                return c
    return None


def check_bash(scripts: list[Path]) -> None:
    if not scripts:
        return
    bash = find_bash()
    if not bash:
        warnings.append("bash не найден: синтаксис %d скриптов не проверен" % len(scripts))
        return
    for p in scripts:
        r = subprocess.run([bash, "-n", str(p)], capture_output=True)
        if r.returncode != 0:
            errors.append("%s: ошибка синтаксиса bash: %s"
                          % (rel(p), r.stderr.decode("utf-8", "replace").strip()))


# --------------------------------------------------------------------------

def main() -> int:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    md_files = links = diagrams = folds = 0
    scripts: list[Path] = []
    for p in files():
        name = p.name
        is_text = p.suffix in TEXT_SUFFIXES or name in TEXT_SUFFIXES
        if p.suffix == ".sh":
            scripts.append(p)
        if not is_text:
            continue
        text = read_text(p)
        if text is None:
            continue
        check_clean(p, text)
        if p.suffix == ".json":
            try:
                json.loads(text)
            except json.JSONDecodeError as e:
                errors.append("%s: JSON не читается: %s" % (rel(p), e))
        elif p.suffix in (".yml", ".yaml"):
            try:
                parse_yaml(text)
            except YamlError as e:
                errors.append("%s: YAML не читается: %s" % (rel(p), e))
        elif p.suffix == ".md":
            md_files += 1
            if p.stat().st_size > MD_WARN_BYTES:
                warnings.append("%s: %d КБ — больше %d КБ, GitHub показывает такой файл "
                                "с трудом" % (rel(p), p.stat().st_size // 1024,
                                              MD_WARN_BYTES // 1024))
            if name == "SKILL.md":
                check_skill(p, text)
            elif rel(p).startswith(".github/ISSUE_TEMPLATE/"):
                check_issue_template(p, text)
            else:
                frontmatter(p, text)
            links += check_links(p, text)
            diagrams += check_mermaid(p, text)
            folds += check_details(p, text)
    check_tutor()
    check_bash(scripts)
    for w in warnings:
        print("предупреждение: %s" % w)
    for e in errors:
        print("ошибка: %s" % e)
    print("файлов .md: %d, относительных ссылок и картинок: %d, диаграмм mermaid: %d, "
          "свёрнутых блоков: %d, скриптов bash: %d; ошибок: %d, предупреждений: %d"
          % (md_files, links, diagrams, folds, len(scripts), len(errors), len(warnings)))
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
