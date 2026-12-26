-- Baeboo AI platform core schema
-- PostgreSQL 15+ recommended. Apply only to a dedicated Baeboo database.
BEGIN;

CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE SCHEMA IF NOT EXISTS baeboo;

CREATE OR REPLACE FUNCTION baeboo.current_tenant_id()
RETURNS uuid
LANGUAGE sql
STABLE
PARALLEL SAFE
SET search_path = pg_catalog
AS $$
  SELECT NULLIF(current_setting('baeboo.tenant_id', true), '')::uuid
$$;

CREATE OR REPLACE FUNCTION baeboo.current_actor_id()
RETURNS uuid
LANGUAGE sql
STABLE
PARALLEL SAFE
SET search_path = pg_catalog
AS $$
  SELECT NULLIF(current_setting('baeboo.actor_id', true), '')::uuid
$$;

CREATE OR REPLACE FUNCTION baeboo.touch_updated_at()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
BEGIN
  NEW.updated_at = now();
  RETURN NEW;
END;
$$;

CREATE TABLE IF NOT EXISTS baeboo.tenants (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name text NOT NULL CHECK (length(trim(name)) BETWEEN 1 AND 200),
  slug text NOT NULL UNIQUE CHECK (slug ~ '^[a-z0-9][a-z0-9-]{1,62}$'),
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active','suspended','deleted')),
  plan text NOT NULL DEFAULT 'free',
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS baeboo.users (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  auth_subject text NOT NULL UNIQUE,
  email text,
  display_name text,
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active','disabled','deleted')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX IF NOT EXISTS users_email_lower_uq
  ON baeboo.users (lower(email)) WHERE email IS NOT NULL;

CREATE TABLE IF NOT EXISTS baeboo.tenant_memberships (
  tenant_id uuid NOT NULL REFERENCES baeboo.tenants(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES baeboo.users(id) ON DELETE CASCADE,
  role text NOT NULL CHECK (role IN ('owner','admin','developer','researcher','operator','reviewer','viewer')),
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active','invited','suspended')),
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (tenant_id, user_id)
);

CREATE TABLE IF NOT EXISTS baeboo.projects (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES baeboo.tenants(id) ON DELETE CASCADE,
  name text NOT NULL,
  slug text NOT NULL,
  description text,
  status text NOT NULL DEFAULT 'active' CHECK (status IN ('active','archived','deleted')),
  created_by uuid,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, slug),
  UNIQUE (tenant_id, id),
  FOREIGN KEY (tenant_id, created_by) REFERENCES baeboo.tenant_memberships(tenant_id, user_id) ON DELETE SET NULL (created_by)
);

CREATE TABLE IF NOT EXISTS baeboo.agent_profiles (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES baeboo.tenants(id) ON DELETE CASCADE,
  project_id uuid,
  profile_key text NOT NULL,
  version integer NOT NULL DEFAULT 1 CHECK (version > 0),
  display_name text NOT NULL,
  purpose text NOT NULL,
  spec jsonb NOT NULL DEFAULT '{}'::jsonb,
  status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','validated','active','disabled','retired')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (tenant_id, project_id) REFERENCES baeboo.projects(tenant_id, id) ON DELETE SET NULL (project_id),
  UNIQUE (tenant_id, profile_key, version),
  UNIQUE (tenant_id, id)
);

CREATE TABLE IF NOT EXISTS baeboo.workflow_definitions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES baeboo.tenants(id) ON DELETE CASCADE,
  project_id uuid,
  workflow_key text NOT NULL,
  version integer NOT NULL DEFAULT 1 CHECK (version > 0),
  definition jsonb NOT NULL,
  checksum text NOT NULL CHECK (checksum ~ '^[a-fA-F0-9]{64}$'),
  status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','validated','active','retired')),
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (tenant_id, project_id) REFERENCES baeboo.projects(tenant_id, id) ON DELETE SET NULL (project_id),
  UNIQUE (tenant_id, workflow_key, version),
  UNIQUE (tenant_id, id)
);

CREATE TABLE IF NOT EXISTS baeboo.agent_executions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES baeboo.tenants(id) ON DELETE CASCADE,
  project_id uuid,
  parent_execution_id uuid,
  agent_profile_id uuid,
  workflow_definition_id uuid,
  dispatch_id text NOT NULL,
  idempotency_key text NOT NULL,
  status text NOT NULL DEFAULT 'queued'
    CHECK (status IN ('draft','validated','queued','running','waiting_approval','validating','completed','partial','blocked','failed','cancelled')),
  dispatch_contract jsonb NOT NULL,
  result_contract jsonb,
  executor jsonb NOT NULL,
  usage jsonb NOT NULL DEFAULT '{}'::jsonb,
  checkpoint_ref text,
  error_code text,
  error_summary text,
  started_at timestamptz,
  finished_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (tenant_id, project_id) REFERENCES baeboo.projects(tenant_id, id) ON DELETE SET NULL (project_id),
  FOREIGN KEY (tenant_id, agent_profile_id) REFERENCES baeboo.agent_profiles(tenant_id, id) ON DELETE SET NULL (agent_profile_id),
  FOREIGN KEY (tenant_id, workflow_definition_id) REFERENCES baeboo.workflow_definitions(tenant_id, id) ON DELETE SET NULL (workflow_definition_id),
  FOREIGN KEY (tenant_id, parent_execution_id) REFERENCES baeboo.agent_executions(tenant_id, id) ON DELETE SET NULL (parent_execution_id),
  UNIQUE (tenant_id, dispatch_id),
  UNIQUE (tenant_id, idempotency_key),
  UNIQUE (tenant_id, id)
);

CREATE TABLE IF NOT EXISTS baeboo.tool_grants (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES baeboo.tenants(id) ON DELETE CASCADE,
  agent_profile_id uuid,
  tool_id text NOT NULL,
  operations text[] NOT NULL CHECK (cardinality(operations) > 0),
  resources text[] NOT NULL DEFAULT '{}',
  max_risk smallint NOT NULL DEFAULT 0 CHECK (max_risk BETWEEN 0 AND 3),
  max_calls integer NOT NULL DEFAULT 1 CHECK (max_calls > 0),
  expires_at timestamptz,
  revoked_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (tenant_id, agent_profile_id) REFERENCES baeboo.agent_profiles(tenant_id, id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS baeboo.approval_requests (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES baeboo.tenants(id) ON DELETE CASCADE,
  execution_id uuid,
  requester_id uuid,
  approver_id uuid,
  action_digest text NOT NULL CHECK (action_digest ~ '^[a-fA-F0-9]{64}$'),
  action_summary text NOT NULL,
  target_ref text NOT NULL,
  risk_level smallint NOT NULL CHECK (risk_level BETWEEN 0 AND 3),
  estimated_cost_usd numeric(14,6) NOT NULL DEFAULT 0 CHECK (estimated_cost_usd >= 0),
  approved boolean,
  decision_note text,
  expires_at timestamptz,
  decided_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (tenant_id, execution_id) REFERENCES baeboo.agent_executions(tenant_id, id) ON DELETE SET NULL (execution_id),
  FOREIGN KEY (tenant_id, requester_id) REFERENCES baeboo.tenant_memberships(tenant_id, user_id) ON DELETE SET NULL (requester_id),
  FOREIGN KEY (tenant_id, approver_id) REFERENCES baeboo.tenant_memberships(tenant_id, user_id) ON DELETE SET NULL (approver_id)
);

CREATE TABLE IF NOT EXISTS baeboo.model_registry (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES baeboo.tenants(id) ON DELETE CASCADE,
  project_id uuid,
  model_key text NOT NULL,
  version text NOT NULL,
  source_uri text,
  license_id text,
  base_model_ref text,
  architecture text,
  parameter_count bigint CHECK (parameter_count IS NULL OR parameter_count > 0),
  modalities text[] NOT NULL DEFAULT '{text}',
  artifact_uri text,
  checksum text,
  training_manifest jsonb NOT NULL DEFAULT '{}'::jsonb,
  evaluation_report jsonb NOT NULL DEFAULT '{}'::jsonb,
  status text NOT NULL DEFAULT 'imported' CHECK (status IN ('imported','experimental','validated','staged','production','retired','rejected')),
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (tenant_id, project_id) REFERENCES baeboo.projects(tenant_id, id) ON DELETE SET NULL (project_id),
  UNIQUE (tenant_id, model_key, version)
);

CREATE TABLE IF NOT EXISTS baeboo.dataset_registry (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES baeboo.tenants(id) ON DELETE CASCADE,
  project_id uuid,
  dataset_key text NOT NULL,
  version text NOT NULL,
  source_manifest jsonb NOT NULL DEFAULT '[]'::jsonb,
  license_manifest jsonb NOT NULL DEFAULT '[]'::jsonb,
  schema_manifest jsonb NOT NULL DEFAULT '{}'::jsonb,
  quality_report jsonb NOT NULL DEFAULT '{}'::jsonb,
  checksum text,
  artifact_uri text,
  contains_personal_data boolean NOT NULL DEFAULT false,
  status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','review','approved','restricted','retired')),
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (tenant_id, project_id) REFERENCES baeboo.projects(tenant_id, id) ON DELETE SET NULL (project_id),
  UNIQUE (tenant_id, dataset_key, version)
);

CREATE TABLE IF NOT EXISTS baeboo.artifacts (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES baeboo.tenants(id) ON DELETE CASCADE,
  project_id uuid,
  execution_id uuid,
  artifact_type text NOT NULL,
  name text NOT NULL,
  version text NOT NULL,
  storage_uri text NOT NULL,
  checksum text NOT NULL CHECK (checksum ~ '^[a-fA-F0-9]{64}$'),
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (tenant_id, project_id) REFERENCES baeboo.projects(tenant_id, id) ON DELETE SET NULL (project_id),
  FOREIGN KEY (tenant_id, execution_id) REFERENCES baeboo.agent_executions(tenant_id, id) ON DELETE SET NULL (execution_id),
  UNIQUE (tenant_id, artifact_type, name, version)
);

CREATE TABLE IF NOT EXISTS baeboo.knowledge_sources (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES baeboo.tenants(id) ON DELETE CASCADE,
  project_id uuid,
  source_uri text NOT NULL,
  source_type text NOT NULL,
  title text,
  license_id text,
  checksum text,
  retrieved_at timestamptz NOT NULL DEFAULT now(),
  published_at timestamptz,
  classification text NOT NULL DEFAULT 'internal',
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  FOREIGN KEY (tenant_id, project_id) REFERENCES baeboo.projects(tenant_id, id) ON DELETE SET NULL (project_id),
  UNIQUE (tenant_id, source_uri, checksum)
);

CREATE TABLE IF NOT EXISTS baeboo.memory_records (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES baeboo.tenants(id) ON DELETE CASCADE,
  project_id uuid,
  owner_user_id uuid,
  memory_type text NOT NULL CHECK (memory_type IN ('working','episodic','semantic','procedural')),
  content jsonb NOT NULL,
  source_refs jsonb NOT NULL DEFAULT '[]'::jsonb,
  classification text NOT NULL DEFAULT 'private',
  confidence numeric(5,4) CHECK (confidence IS NULL OR confidence BETWEEN 0 AND 1),
  expires_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (tenant_id, project_id) REFERENCES baeboo.projects(tenant_id, id) ON DELETE SET NULL (project_id),
  FOREIGN KEY (tenant_id, owner_user_id) REFERENCES baeboo.tenant_memberships(tenant_id, user_id) ON DELETE SET NULL (owner_user_id)
);

CREATE TABLE IF NOT EXISTS baeboo.connector_connections (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES baeboo.tenants(id) ON DELETE CASCADE,
  provider_key text NOT NULL,
  account_label text,
  granted_scopes text[] NOT NULL DEFAULT '{}',
  secret_ref text NOT NULL,
  status text NOT NULL DEFAULT 'pending' CHECK (status IN ('pending','connected','expired','revoked','error')),
  last_tested_at timestamptz,
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (tenant_id, provider_key, account_label)
);

CREATE TABLE IF NOT EXISTS baeboo.usage_ledger (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES baeboo.tenants(id) ON DELETE CASCADE,
  execution_id uuid,
  provider text,
  model text,
  input_tokens bigint NOT NULL DEFAULT 0 CHECK (input_tokens >= 0),
  output_tokens bigint NOT NULL DEFAULT 0 CHECK (output_tokens >= 0),
  estimated_cost_usd numeric(14,6) NOT NULL DEFAULT 0 CHECK (estimated_cost_usd >= 0),
  actual_cost_usd numeric(14,6) CHECK (actual_cost_usd IS NULL OR actual_cost_usd >= 0),
  compute_seconds numeric(14,3) NOT NULL DEFAULT 0 CHECK (compute_seconds >= 0),
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (tenant_id, execution_id) REFERENCES baeboo.agent_executions(tenant_id, id) ON DELETE SET NULL (execution_id)
);

CREATE TABLE IF NOT EXISTS baeboo.audit_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id uuid NOT NULL REFERENCES baeboo.tenants(id) ON DELETE CASCADE,
  actor_id uuid,
  execution_id uuid,
  event_type text NOT NULL,
  target_ref text,
  risk_level smallint CHECK (risk_level IS NULL OR risk_level BETWEEN 0 AND 3),
  action_digest text,
  result text,
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now(),
  FOREIGN KEY (tenant_id, execution_id) REFERENCES baeboo.agent_executions(tenant_id, id) ON DELETE SET NULL (execution_id),
  FOREIGN KEY (tenant_id, actor_id) REFERENCES baeboo.tenant_memberships(tenant_id, user_id) ON DELETE SET NULL (actor_id)
);

CREATE OR REPLACE FUNCTION baeboo.reject_audit_mutation()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
BEGIN
  RAISE EXCEPTION 'baeboo.audit_events is append-only';
END;
$$;

DROP TRIGGER IF EXISTS audit_events_no_mutation ON baeboo.audit_events;
CREATE TRIGGER audit_events_no_mutation
  BEFORE UPDATE OR DELETE ON baeboo.audit_events
  FOR EACH ROW EXECUTE FUNCTION baeboo.reject_audit_mutation();

DO $trigger$
DECLARE
  table_name text;
BEGIN
  FOREACH table_name IN ARRAY ARRAY[
    'tenants','users','projects','agent_profiles','agent_executions',
    'model_registry','memory_records','connector_connections'
  ] LOOP
    EXECUTE format('DROP TRIGGER IF EXISTS touch_updated_at ON baeboo.%I', table_name);
    EXECUTE format(
      'CREATE TRIGGER touch_updated_at BEFORE UPDATE ON baeboo.%I FOR EACH ROW EXECUTE FUNCTION baeboo.touch_updated_at()',
      table_name
    );
  END LOOP;
END;
$trigger$;

CREATE INDEX IF NOT EXISTS projects_tenant_status_idx ON baeboo.projects(tenant_id, status);
CREATE INDEX IF NOT EXISTS executions_tenant_status_created_idx ON baeboo.agent_executions(tenant_id, status, created_at DESC);
CREATE INDEX IF NOT EXISTS executions_parent_idx ON baeboo.agent_executions(tenant_id, parent_execution_id);
CREATE INDEX IF NOT EXISTS approvals_pending_idx ON baeboo.approval_requests(tenant_id, created_at DESC) WHERE approved IS NULL;
CREATE INDEX IF NOT EXISTS models_tenant_status_idx ON baeboo.model_registry(tenant_id, status);
CREATE INDEX IF NOT EXISTS datasets_tenant_status_idx ON baeboo.dataset_registry(tenant_id, status);
CREATE INDEX IF NOT EXISTS artifacts_project_created_idx ON baeboo.artifacts(tenant_id, project_id, created_at DESC);
CREATE INDEX IF NOT EXISTS knowledge_sources_project_idx ON baeboo.knowledge_sources(tenant_id, project_id, retrieved_at DESC);
CREATE INDEX IF NOT EXISTS memory_owner_type_idx ON baeboo.memory_records(tenant_id, owner_user_id, memory_type);
CREATE INDEX IF NOT EXISTS usage_tenant_created_idx ON baeboo.usage_ledger(tenant_id, created_at DESC);
CREATE INDEX IF NOT EXISTS audit_tenant_created_idx ON baeboo.audit_events(tenant_id, created_at DESC);

DO $$
DECLARE
  table_name text;
BEGIN
  FOREACH table_name IN ARRAY ARRAY[
    'tenant_memberships','projects','agent_profiles','workflow_definitions',
    'agent_executions','tool_grants','approval_requests','model_registry',
    'dataset_registry','artifacts','knowledge_sources','memory_records',
    'connector_connections','usage_ledger','audit_events'
  ] LOOP
    EXECUTE format('ALTER TABLE baeboo.%I ENABLE ROW LEVEL SECURITY', table_name);
    EXECUTE format('ALTER TABLE baeboo.%I FORCE ROW LEVEL SECURITY', table_name);
    EXECUTE format(
      'DROP POLICY IF EXISTS tenant_isolation ON baeboo.%I',
      table_name
    );
    EXECUTE format(
      'CREATE POLICY tenant_isolation ON baeboo.%I FOR ALL USING (tenant_id = baeboo.current_tenant_id()) WITH CHECK (tenant_id = baeboo.current_tenant_id())',
      table_name
    );
  END LOOP;
END;
$$;

COMMIT;
