\set ON_ERROR_STOP on
BEGIN;
SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '30s';
SELECT
    set_config('jobsim_reset.role', :'reset_role', true),
    set_config('jobsim_reset.deployment', :'reset_deployment', true),
    set_config('jobsim_reset.data', :'reset_data_dir', true),
    set_config('jobsim_reset.windows', :'reset_windows', true),
    set_config('jobsim_reset.apply', :'reset_apply', true)
\gset

DO $reset$
DECLARE
    target_role text := current_setting('jobsim_reset.role');
    expected_deployment text := current_setting('jobsim_reset.deployment');
    expected_data text := current_setting('jobsim_reset.data');
    actual_data text := current_setting('data_directory');
    schemas text[];
    schema_name text;
    actual_deployment text;
    owner_schema text;
    reset_revision bigint;
    target_oids oid[];
    qualified_tables text;
BEGIN
    IF current_setting('jobsim_reset.windows') = '1' THEN
        expected_data := lower(replace(expected_data, chr(92), '/'));
        actual_data := lower(replace(actual_data, chr(92), '/'));
    END IF;
    IF actual_data <> expected_data OR
        target_role NOT IN ('identity', 'directory', 'conversation', 'message', 'media', 'control', 'sync') OR
        current_database() <> 'jobsim_' || target_role OR
        NOT EXISTS (
            SELECT 1 FROM pg_database
            WHERE datname = current_database() AND pg_get_userbyid(datdba) = current_database()
        )
    THEN
        RAISE EXCEPTION '数据库名称、物理目录或归属不符';
    END IF;

    schemas := CASE target_role WHEN 'identity' THEN ARRAY['auth', 'governance'] ELSE ARRAY[target_role] END;
    FOREACH schema_name IN ARRAY schemas LOOP
        EXECUTE format('SELECT deployment_id FROM %I.instance WHERE singleton', schema_name) INTO STRICT actual_deployment;
        IF actual_deployment <> expected_deployment THEN
            RAISE EXCEPTION '域 % 的部署身份不符', schema_name;
        END IF;
        IF schema_name IN ('auth', 'directory', 'conversation', 'message', 'sync') THEN
            owner_schema := schema_name;
            IF (SELECT count(*) FROM pg_class c JOIN pg_namespace n ON n.oid = c.relnamespace
                WHERE n.nspname = owner_schema AND c.relkind = 'r'
                  AND c.relname IN ('sync_clock', 'sync_outbox', 'sync_publication')
                  AND pg_get_userbyid(c.relowner) = current_database()) <> 3 THEN
                RAISE EXCEPTION '域 % 的同步表缺失或归属不符', owner_schema;
            END IF;
            EXECUTE format('SELECT revision FROM %I.sync_clock WHERE singleton', owner_schema) INTO STRICT reset_revision;
        END IF;
    END LOOP;

    -- Preserve migration identity, configuration, and monotonic/recovery metadata.
    SELECT array_agg(c.oid), string_agg(format('ONLY %I.%I', n.nspname, c.relname), ', ' ORDER BY n.nspname, c.relname)
    INTO target_oids, qualified_tables
    FROM pg_class AS c JOIN pg_namespace AS n ON n.oid = c.relnamespace
    WHERE n.nspname = ANY(schemas)
      AND c.relkind IN ('r', 'p')
      AND c.relname NOT IN (
          'instance', 'capabilities', 'sync_clock', 'sync_publication', 'owner_import',
          'lifecycle_clock', 'retention_activation', 'identity_reservations',
          'account_erasure_floors', 'retention_floors', 'draft_floors'
      );
    IF target_oids IS NULL OR EXISTS (
        SELECT 1 FROM pg_class
        WHERE oid = ANY(target_oids) AND pg_get_userbyid(relowner) <> current_database()
    ) OR EXISTS (
        SELECT 1 FROM pg_constraint
        WHERE contype = 'f' AND confrelid = ANY(target_oids) AND NOT (conrelid = ANY(target_oids))
    ) OR EXISTS (
        SELECT 1 FROM pg_inherits WHERE inhparent = ANY(target_oids) AND NOT (inhrelid = ANY(target_oids))
    ) THEN
        RAISE EXCEPTION '业务表缺失、归属不符或存在范围外依赖';
    END IF;

    IF current_setting('jobsim_reset.apply') = '1' THEN
        EXECUTE 'TRUNCATE TABLE ' || qualified_tables || ' RESTART IDENTITY RESTRICT';
        IF owner_schema IS NOT NULL THEN
            -- Reset can run before the new server has migrated a previous deployment.
            EXECUTE format('ALTER TABLE %I.sync_clock ADD COLUMN IF NOT EXISTS reset_revision bigint
                NOT NULL DEFAULT 0 CHECK (reset_revision BETWEEN 0 AND revision)', owner_schema);
            EXECUTE format('UPDATE %I.sync_clock SET reset_revision = revision WHERE singleton RETURNING revision',
                           owner_schema) INTO STRICT reset_revision;
            EXECUTE format('INSERT INTO %I.sync_publication(singleton, revision) VALUES (true, $1)
                ON CONFLICT (singleton) DO UPDATE SET revision = EXCLUDED.revision', owner_schema) USING reset_revision;
        END IF;
    END IF;
END;
$reset$;
COMMIT;
