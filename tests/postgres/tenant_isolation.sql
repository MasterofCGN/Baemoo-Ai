\set ON_ERROR_STOP on

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'baeboo_app_test') THEN
    CREATE ROLE baeboo_app_test NOLOGIN;
  END IF;
END;
$$;

GRANT USAGE ON SCHEMA baeboo TO baeboo_app_test;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA baeboo TO baeboo_app_test;

INSERT INTO baeboo.tenants(id, name, slug)
VALUES
 ('00000000-0000-0000-0000-000000000001','Tenant One','tenant-one'),
 ('00000000-0000-0000-0000-000000000002','Tenant Two','tenant-two')
ON CONFLICT (id) DO NOTHING;

INSERT INTO baeboo.projects(id, tenant_id, name, slug)
VALUES
 ('10000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000001','Project One','project-one'),
 ('10000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000002','Project Two','project-two')
ON CONFLICT (id) DO NOTHING;

SET ROLE baeboo_app_test;
BEGIN;
SELECT set_config('baeboo.tenant_id', '00000000-0000-0000-0000-000000000001', true);

DO $$
DECLARE
  visible_count integer;
BEGIN
  SELECT count(*) INTO visible_count FROM baeboo.projects;
  IF visible_count <> 1 THEN
    RAISE EXCEPTION 'RLS read isolation failed: expected 1 row, saw %', visible_count;
  END IF;

  BEGIN
    INSERT INTO baeboo.projects(tenant_id, name, slug)
    VALUES ('00000000-0000-0000-0000-000000000002','Cross Tenant Write','cross-tenant-write');
    RAISE EXCEPTION 'RLS write isolation failed: cross-tenant insert was accepted';
  EXCEPTION
    WHEN insufficient_privilege THEN
      NULL;
  END;
END;
$$;

ROLLBACK;
RESET ROLE;
