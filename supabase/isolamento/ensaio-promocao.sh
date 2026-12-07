#!/usr/bin/env bash
# Ensaio isolado e não destrutivo da promoção de esquema (DIR-ISOLAMENTO-DADOS-FICTICIOS-PRODUCAO-20261207).
# Reaplica supabase/migrations/ num Postgres local descartável (stub Supabase), em dois modos:
#   completo  = todas as migrações, como estão no repositório;
#   promocao  = exclui as migrações classificadas como "somente homologação" em lista-somente-homologacao.txt.
# Após cada migração mede linhas em tabelas de pessoas, contas e derivados. Nenhuma conexão com Supabase remoto.
# LIMITAÇÃO (07/12/2026): o esquema-base anterior a 20261129172623 (campus, eixos, componentes, pessoas) não está versionado;
# o ensaio só roda após acrescentar um esquema-base sem dados (pg_dump --schema-only) antes do stub. Sem ele, falha na 1ª migração.
# Uso: PGHOST=... PGPORT=... ./ensaio-promocao.sh [completo|promocao]
set -euo pipefail
modo=${1:-promocao}
raiz=$(cd "$(dirname "$0")/../.." && pwd)
db=iso_${modo}
psql -X -q -U postgres -d postgres -c "drop database if exists $db" -c "create database $db"
psql -X -q -v ON_ERROR_STOP=1 -U postgres -d $db -f "$raiz/supabase/isolamento/supabase-stub.sql" >/dev/null
excluir=$(grep -vE '^\s*(#|$)' "$raiz/supabase/isolamento/lista-somente-homologacao.txt" | awk '{print $1}')
conta() {
  psql -X -tA -U postgres -d $db -c "select coalesce(string_agg(t||'='||n,' '),'0') from (
    select 'public.pessoas' t,(select count(*) from public.pessoas) n
    union all select 'auth.users',(select count(*) from auth.users)
    union all select x.t, (xpath('/row/n/text()',query_to_xml('select count(*) n from '||x.t,false,false,'')))[1]::text::int
      from (select n.nspname||'.'||c.relname t from pg_class c join pg_namespace n on n.oid=c.relnamespace
            where c.relkind='r' and n.nspname='genesis_private' and c.relname in ('usuarios','cadastro_pessoal','vinculos_pessoa_campus',
            'aceites_lgpd','batismos','historico_situacao_eclesiastica','trilha_excecoes','ministerio_vinculos','ministerio_vinculo_funcoes',
            'ministerio_liderancas','comunicacao_equipe','escala_designacoes','termos_lgpd','registros_ficticios','dados_ficticios',
            'contas_teste_credenciais','eventos_auditoria')) x
  ) z where n>0" 2>/dev/null || echo "(tabelas ainda inexistentes)"
}
for f in "$raiz"/supabase/migrations/*.sql; do
  v=$(basename "$f" | cut -d_ -f1)
  if [ "$modo" = promocao ] && grep -qx "$v" <<<"$excluir"; then echo "PULADA  $(basename "$f")"; continue; fi
  if ! psql -X -q -v ON_ERROR_STOP=1 -U postgres -d $db -f "$f" >/tmp/iso_$$.log 2>&1; then
    echo "FALHA   $(basename "$f")"; tail -5 /tmp/iso_$$.log; exit 2
  fi
  echo "OK      $(basename "$f") | linhas: $(conta)"
done
echo "FINAL $modo | $(conta)"
