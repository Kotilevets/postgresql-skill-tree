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

CREATE TABLE hub_access (
    role_name text PRIMARY KEY,
    hub_id    integer NOT NULL
);
INSERT INTO hub_access (role_name, hub_id) VALUES ('mer_courier', 2);

CREATE FUNCTION hub_of(p_role text) RETURNS integer
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$ SELECT hub_id FROM hub_access WHERE role_name = p_role $$;

REVOKE EXECUTE ON FUNCTION hub_of(text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION hub_of(text) TO mer_courier;

ALTER TABLE clients ENABLE ROW LEVEL SECURITY;
CREATE POLICY clients_support ON clients
    FOR SELECT TO mer_support USING (city = 'Москва');

ALTER TABLE orders ENABLE ROW LEVEL SECURITY;
CREATE POLICY orders_courier ON orders
    FOR SELECT TO mer_courier USING (hub_id = hub_of(current_user));
CREATE POLICY orders_open ON orders
    FOR ALL TO mer_analyst, mer_storefront USING (true);

CREATE FUNCTION phone_mask(p_client integer) RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
    SELECT coalesce(left(phone, 2) || repeat('*', 6) || right(phone, 4),
                    '— не указан —')
    FROM clients WHERE client_id = p_client
$$;

REVOKE EXECUTE ON FUNCTION phone_mask(integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION phone_mask(integer) TO mer_support;

CREATE OR REPLACE FUNCTION phone_mask(p_client integer) RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER
SET search_path = pg_catalog, public, pg_temp
AS $$
    SELECT coalesce(left(phone, 2) || repeat('*', 6) || right(phone, 4),
                    '— не указан —')
    FROM clients WHERE client_id = p_client AND city = 'Москва'
$$;

CREATE POLICY clients_support_upd ON clients
    FOR UPDATE TO mer_support USING (city = 'Москва');
