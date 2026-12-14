#!/usr/bin/env bash
# Postgres 16 descartável, só loopback, sem dados reais.
set -euo pipefail
D=/var/tmp/genesis-iso; B=/usr/lib/postgresql/16/bin
rm -rf "$D/pgdata"; runuser -u postgres -- mkdir -p "$D/run"
runuser -u postgres -- $B/initdb -U postgres -D "$D/pgdata" -A trust --no-locale --encoding=UTF8 >/dev/null
runuser -u postgres -- $B/pg_ctl -D "$D/pgdata" -l "$D/pg.log" -o "-c listen_addresses=127.0.0.1 -p 54329 -c unix_socket_directories=$D/run -c fsync=off" start >/dev/null
sleep 2
psql -X -q -h 127.0.0.1 -p 54329 -U postgres -v ON_ERROR_STOP=1 <<'SQL'
create role anon nologin noinherit; create role authenticated nologin noinherit; create role service_role nologin noinherit bypassrls;
create role authenticator login noinherit; grant anon, authenticated, service_role to authenticator;
create role supabase_auth_admin login createrole noinherit;
create schema auth authorization supabase_auth_admin;
create schema extensions; create extension pgcrypto with schema extensions; create extension "uuid-ossp" with schema extensions;
grant usage on schema extensions to public;
alter database postgres set search_path to "$user", public, extensions;
grant usage on schema public to anon, authenticated, service_role;
alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
alter default privileges in schema public grant all on functions to anon, authenticated, service_role;
alter default privileges in schema public grant all on sequences to anon, authenticated, service_role;
SQL
echo PG_OK
