# Ambiente isolado do ensaio r1

Postgres 16 local + Supabase Auth v2.182.0 (compilado da tag oficial) + gateway local. Somente loopback; dados fictícios; R$ 0.
Segredos (`jwt.secret`, `anon.key`, `service.key`) são gerados localmente no diretório `ISO` e ficam fora do Git.

1. `ISO=<dir> ./montar.sh` reconstrói o banco (base 0.4.1 + catálogo + migrações ≥ 20261201) e as migrações do Auth.
2. Instale `instalar-inativo.sql` (2745131) e depois `../delta-r1.sql` com `psql`.
3. `servir.sh` sobe o Auth e `gateway.mjs` em 127.0.0.1:54321.
4. `ISO=<dir> node ../e2e-isolado.mjs circular|r1|validade` e `ISO=<dir> node ../ui-isolado.mjs`.
5. `impressao-catalogo.sql` compara catálogo e dados `pa_v02` antes e depois da reversão.
