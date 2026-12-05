-- weather role bootstrap
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'weather') THEN
    CREATE ROLE weather LOGIN;
  END IF;
END
$$;

ALTER ROLE weather WITH REPLICATION;
