CREATE ROLE mer_storefront LOGIN;
CREATE ROLE mer_courier    LOGIN;
CREATE ROLE mer_support    LOGIN;
CREATE ROLE mer_analyst    LOGIN;
GRANT USAGE ON SCHEMA public
    TO mer_storefront, mer_courier, mer_support, mer_analyst;

GRANT SELECT (client_id, display_name, city, tier) ON clients TO mer_support;
GRANT SELECT (order_id, hub_id, status, client_id) ON orders TO mer_courier;
GRANT SELECT ON orders TO mer_analyst;
GRANT SELECT, INSERT ON orders TO mer_storefront;

ALTER TABLE clients ENABLE ROW LEVEL SECURITY;
CREATE POLICY clients_support ON clients
    FOR SELECT TO mer_support USING (city = 'Москва');
ALTER TABLE orders ENABLE ROW LEVEL SECURITY;
CREATE POLICY orders_open ON orders
    FOR ALL TO mer_analyst, mer_storefront, mer_courier USING (true);

CREATE TABLE pii_columns (
    table_name  text NOT NULL,
    column_name text NOT NULL,
    category    text NOT NULL,
    PRIMARY KEY (table_name, column_name)
);

INSERT INTO pii_columns VALUES
    ('clients',         'phone',    'контакт'),
    ('clients',         'email',    'контакт'),
    ('biometric_scans', 'template', 'биометрия'),
    ('employees',       'salary',   'зарплата');

CREATE TABLE sec_incidents (
    incident_id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    check_name  text NOT NULL,
    object_name text NOT NULL,
    detail      text NOT NULL,
    status      text NOT NULL DEFAULT 'open',
    UNIQUE (check_name, object_name)
);

CREATE VIEW chk_pii_grants AS
SELECT 'pii_grant' AS check_name,
       r.rolname || ' → ' || p.table_name || '.' || p.column_name AS object_name,
       p.category AS detail
FROM pii_columns AS p
CROSS JOIN pg_roles AS r
WHERE r.rolname LIKE 'mer\_%'
  AND has_column_privilege(r.rolname, p.table_name, p.column_name, 'SELECT');

CREATE VIEW chk_owner_views AS
SELECT 'owner_view' AS check_name,
       c.relname AS object_name,
       CASE WHEN c.relkind = 'm' THEN 'материализованное, есть GRANT'
            ELSE 'security_invoker выключен, есть GRANT'
       END AS detail
FROM pg_class AS c
JOIN pg_namespace AS n ON n.oid = c.relnamespace
WHERE c.relkind IN ('v', 'm') AND n.nspname = 'public'
  AND EXISTS (SELECT 1 FROM pg_roles AS r
              WHERE r.rolname LIKE 'mer\_%'
                AND has_any_column_privilege(r.rolname, c.oid, 'SELECT'))
  AND NOT EXISTS (SELECT 1 FROM pg_options_to_table(c.reloptions) AS o
                  WHERE o.option_name = 'security_invoker'
                    AND o.option_value::boolean);

CREATE VIEW chk_definer AS
SELECT 'definer' AS check_name,
       p.proname AS object_name,
       CASE
           WHEN coalesce(array_to_string(p.proconfig, ','), '') NOT LIKE '%search_path=%'
                THEN 'search_path не закреплён'
           ELSE 'EXECUTE у PUBLIC'
       END AS detail
FROM pg_proc AS p
JOIN pg_namespace AS n ON n.oid = p.pronamespace
WHERE n.nspname = 'public' AND p.prosecdef
  AND (coalesce(array_to_string(p.proconfig, ','), '') NOT LIKE '%search_path=%'
       OR has_function_privilege('public', p.oid, 'EXECUTE'));

CREATE VIEW chk_bypass AS
SELECT 'bypass' AS check_name,
       rolname AS object_name,
       CASE WHEN rolsuper THEN 'суперпользователь' ELSE 'BYPASSRLS' END AS detail
FROM pg_roles
WHERE (rolsuper OR rolbypassrls) AND rolname <> 'postgres'
UNION ALL
SELECT 'bypass' AS check_name,
       m.rolname || ' → ' || g.rolname AS object_name,
       CASE WHEN pg_has_role(m.oid, g.oid, 'SET') THEN 'может SET ROLE '
            ELSE 'может выдать себе SET ROLE ' END || g.rolname AS detail
FROM pg_roles AS g
JOIN pg_roles AS m ON m.oid <> g.oid
WHERE (g.rolsuper OR g.rolbypassrls) AND NOT m.rolsuper
  AND EXISTS (SELECT 1 FROM pg_roles AS r
              WHERE (r.oid = m.oid
                     OR (NOT r.rolsuper
                         AND pg_has_role(m.oid, r.oid, 'MEMBER WITH ADMIN OPTION')))
                AND pg_has_role(r.oid, g.oid, 'SET'))
UNION ALL
SELECT DISTINCT 'bypass' AS check_name,
       m.rolname || ' → ' || c.relname AS object_name,
       CASE WHEN pg_has_role(m.oid, c.relowner, 'USAGE')
                 OR pg_has_role(m.oid, c.relowner, 'SET')
            THEN 'права владельца ' ELSE 'может выдать себе права владельца ' END
           || o.rolname
           || CASE WHEN c.relforcerowsecurity THEN ', FORCE снимет сам'
                   ELSE ', FORCE выключен' END AS detail
FROM pii_columns AS p
JOIN pg_class AS c ON c.relname = p.table_name
JOIN pg_roles AS o ON o.oid = c.relowner
CROSS JOIN pg_roles AS m
WHERE c.relrowsecurity AND NOT m.rolsuper
  AND EXISTS (SELECT 1 FROM pg_roles AS r
              WHERE (r.oid = m.oid
                     OR (NOT r.rolsuper
                         AND pg_has_role(m.oid, r.oid, 'MEMBER WITH ADMIN OPTION')))
                AND (pg_has_role(r.oid, c.relowner, 'USAGE')
                     OR pg_has_role(r.oid, c.relowner, 'SET')));

CREATE VIEW chk_rls_off AS
SELECT DISTINCT 'rls_off' AS check_name,
       r.rolname || ' → ' || p.table_name AS object_name,
       'RLS выключен' AS detail
FROM pii_columns AS p
JOIN pg_class AS c ON c.relname = p.table_name
CROSS JOIN pg_roles AS r
WHERE r.rolname LIKE 'mer\_%'
  AND NOT c.relrowsecurity
  AND has_any_column_privilege(r.rolname, p.table_name, 'SELECT');

CREATE VIEW chk_default_grants AS
SELECT DISTINCT 'default_grant' AS check_name,
       coalesce(r.rolname, 'PUBLIC') || ' → '
           || coalesce(n.nspname, CASE WHEN d.defaclobjtype IN ('n', 'L')
                                       THEN 'вся база' ELSE 'все схемы' END)
           || ' (' || CASE d.defaclobjtype
                          WHEN 'r' THEN 'таблицы'
                          WHEN 'S' THEN 'последовательности'
                          WHEN 'f' THEN 'функции'
                          WHEN 'T' THEN 'типы'
                          WHEN 'n' THEN 'схемы'
                          WHEN 'L' THEN 'большие объекты'
                      END
           || ' ' || pg_get_userbyid(d.defaclrole) || ')' AS object_name,
       'права на объекты, которых ещё нет' AS detail
FROM pg_default_acl AS d
LEFT JOIN pg_namespace AS n ON n.oid = d.defaclnamespace
CROSS JOIN aclexplode(d.defaclacl) AS a
LEFT JOIN pg_roles AS r ON r.oid = a.grantee
WHERE (a.grantee = 0 OR r.rolname LIKE 'mer\_%')
  AND NOT EXISTS (SELECT 1
                  FROM aclexplode(acldefault(
                           CASE d.defaclobjtype WHEN 'S' THEN 's'
                                ELSE d.defaclobjtype END,
                           d.defaclrole)) AS b
                  WHERE b.grantee = a.grantee
                    AND b.privilege_type = a.privilege_type);

CREATE VIEW sec_checks AS
    SELECT * FROM chk_pii_grants
    UNION ALL SELECT * FROM chk_owner_views
    UNION ALL SELECT * FROM chk_definer
    UNION ALL SELECT * FROM chk_bypass
    UNION ALL SELECT * FROM chk_rls_off
    UNION ALL SELECT * FROM chk_default_grants;

CREATE FUNCTION sec_scan() RETURNS integer
LANGUAGE plpgsql SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
DECLARE
    n_open integer;
BEGIN
    INSERT INTO sec_incidents (check_name, object_name, detail)
    SELECT check_name, object_name, detail
    FROM sec_checks
    ORDER BY check_name, object_name
    ON CONFLICT (check_name, object_name)
    DO UPDATE SET status = 'open', detail = EXCLUDED.detail;

    UPDATE sec_incidents AS i
    SET status = 'closed'
    WHERE i.status = 'open'
      AND NOT EXISTS (SELECT 1 FROM sec_checks AS s
                      WHERE s.check_name = i.check_name
                        AND s.object_name = i.object_name);

    SELECT count(*) INTO n_open FROM sec_incidents WHERE status = 'open';
    RETURN n_open;
END;
$$;

REVOKE EXECUTE ON FUNCTION sec_scan() FROM PUBLIC;

CREATE VIEW client_contacts AS
    SELECT client_id, display_name, phone FROM clients;
GRANT SELECT ON client_contacts TO mer_support;
GRANT SELECT (phone) ON clients TO mer_analyst;
GRANT SELECT ON employees TO mer_analyst;
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT ON TABLES TO mer_analyst;
CREATE ROLE mer_etl LOGIN BYPASSRLS;
CREATE FUNCTION export_clients() RETURNS bigint
LANGUAGE sql SECURITY DEFINER
AS $$ SELECT count(*) FROM clients $$;

SELECT sec_scan();

ALTER VIEW client_contacts SET (security_invoker = on);
REVOKE SELECT (phone) ON clients FROM mer_analyst;
REVOKE SELECT ON employees FROM mer_analyst;
ALTER DEFAULT PRIVILEGES IN SCHEMA public REVOKE SELECT ON TABLES FROM mer_analyst;
ALTER ROLE mer_etl NOBYPASSRLS;
ALTER FUNCTION export_clients() SET search_path = pg_catalog, public, pg_temp;
REVOKE EXECUTE ON FUNCTION export_clients() FROM PUBLIC;

SELECT sec_scan();

CREATE FUNCTION protect_incidents() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'журнал инцидентов не удаляется' USING ERRCODE = 'P0001';
END;
$$;

CREATE TRIGGER sec_incidents_keep
    BEFORE DELETE OR TRUNCATE ON sec_incidents
    FOR EACH STATEMENT EXECUTE FUNCTION protect_incidents();

CREATE ROLE mer_ciso LOGIN;
GRANT USAGE ON SCHEMA public TO mer_ciso;
GRANT SELECT ON sec_incidents, sec_checks TO mer_ciso;
GRANT EXECUTE ON FUNCTION sec_scan() TO mer_ciso;

SELECT sec_scan();
