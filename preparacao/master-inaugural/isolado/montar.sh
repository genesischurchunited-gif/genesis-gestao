#!/usr/bin/env bash
# Monta o RC78 isolado: Postgres local + Supabase Auth real + base 0.4.1 + catálogo institucional + migrações do repositório.
set -euo pipefail
D=${ISO:?defina ISO}; R=$(cd "$(dirname "$0")/../../.." && pwd)  # ISO contém esquema-0.4.1.sql e catalogos.sql
runuser -u postgres -- /usr/lib/postgresql/16/bin/pg_ctl -D /var/tmp/genesis-iso/pgdata stop -m fast >/dev/null 2>&1 || true
"$(dirname "$0")/pg.sh" >/dev/null
P="psql -X -q -h 127.0.0.1 -p 54329 -U postgres -v ON_ERROR_STOP=1"
$P -c "alter role supabase_auth_admin set search_path = auth; grant usage on schema auth to anon, authenticated, service_role;"
( . "$D/auth.env.sh"; cd "$D/authsrc"; "$D/bin/auth" migrate >/dev/null 2>&1 )
$P -1 -f "$D/esquema-0.4.1.sql" >/dev/null 2>"$D/base.err"
head -4 "$D/catalogos.sql" | $P -1 >/dev/null
n=0; for f in "$R"/supabase/migrations/*.sql; do
  [ "$(basename "$f" | cut -d_ -f1)" \< 20261201000000 ] && continue
  if ! $P -1 -f "$f" > "$D/mig.log" 2>&1; then echo "FALHA $(basename "$f")"; tail -6 "$D/mig.log"; exit 2; fi; n=$((n+1)); done
echo "MIGRACOES $n"
