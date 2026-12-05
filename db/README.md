# weather database

Source of truth for the weather Postgres schema and PowerSync sync rules.

| Path | Purpose |
|---|---|
| `init.sql` | Full current schema (fresh DB bootstrap) |
| `migrations/` | Incremental numbered SQL migrations |
| `powersync.yaml` | PowerSync service config + sync rules |
| `bootstrap.sql` | Role setup (`weather` login + replication) |
| `infra.yaml` | Compose ports (PowerSync 8089, PostgREST 3012) |

## Migrations

From this app repo:

```bash
./scripts/migrate.sh --full migrations/001_initial.sql
```
