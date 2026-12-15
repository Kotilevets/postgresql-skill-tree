# Добавляем порядок только при загрузке. Файлы schema/ совпадают с meridian-db.
# IDENTITY присваивает номера в порядке поступления строк. Для первых вставок
# этот порядок задаём явно, в том числе для двух независимых CROSS JOIN.
BEGIN {
    keys["  ON m.module_id = ((o.order_id * 7 + k.k * 11) % 24) + 1;"] = "o.order_id, k.k"
    keys["WHERE o.total_amount > 0;"] = "o.order_id"
    keys["WHERE o.status IN ('assembling', 'in_transit', 'delivered', 'returned');"] = "o.order_id"
    keys["WHERE step.ord <= 2 + (c.client_id % 5);"] = "c.client_id, step.ord"
    keys["FROM generate_series(1, 220) AS n;"] = "n"
    keys["CROSS JOIN generate_series(1, 25) AS t(t);"] = "t.t, d.drone_id"
}
{
    sub(/\r$/, "")
    if ($0 in keys) {
        seen[$0]++
        line[NR] = substr($0, 1, length($0) - 1) "\nORDER BY " keys[$0] ";"
    } else {
        line[NR] = $0
    }
}
END {
    # При новой версии источника не отправляем частичный SQL на сервер.
    for (key in keys) {
        if (seen[key] != 1) {
            print "Проверьте порядок загрузки 003_streams.sql: " key > "/dev/stderr"
            exit 1
        }
    }
    for (i = 1; i <= NR; i++) print line[i]
}
