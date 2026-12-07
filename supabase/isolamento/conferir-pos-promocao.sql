-- DIR-ISOLAMENTO-DADOS-FICTICIOS-PRODUCAO-20261207 · conferência SOMENTE LEITURA, após cada promoção autorizada (DEC-014).
-- Retorna apenas contagens agregadas; nenhum nome, e-mail ou identificador. Não altera dados.
-- Esperado em produção: todas as linhas com valor 0 (ou 'ausente' para as estruturas exclusivas do Homologa).
-- Em homologação, os valores positivos mostram o cenário fictício marcado (referência da rc.37 em diante).
select 'marcas_registros_ficticios' item,
       case when to_regclass('genesis_private.registros_ficticios') is null then 'ausente'
            else (xpath('//n/text()', query_to_xml('select count(*) n from genesis_private.registros_ficticios', false, false, '')))[1]::text end valor
union all select 'tabela_credenciais_teste',
       case when to_regclass('genesis_private.contas_teste_credenciais') is null then 'ausente'
            else 'presente: ' || (xpath('//n/text()', query_to_xml('select count(*) n from genesis_private.contas_teste_credenciais', false, false, '')))[1]::text end
union all select 'marcador_duplicado_dados_ficticios', case when to_regclass('genesis_private.dados_ficticios') is null then 'ausente' else 'presente' end
union all select 'funcoes_de_cenario_ficticio', count(*)::text from pg_proc p join pg_namespace n on n.oid = p.pronamespace
       where n.nspname = 'genesis_private' and p.proname in ('cenario_worship_bahia_aplicar', 'cenario_ficticio_remover', 'pessoa_ficticia')
union all select 'termos_lgpd_ficticios', count(*)::text from genesis_private.termos_lgpd where versao like 'ficticio-%'
union all select 'contas_auth_dominio_de_teste', count(*)::text from auth.users where email ~* '@example\.(com|invalid)$'
union all select 'migracoes_somente_homologacao_aplicadas', count(*)::text from supabase_migrations.schema_migrations
       where version in ('20261207110523', '20261207110847', '20261207115052');
