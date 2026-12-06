-- Verificação somente leitura do incremento 01. Execute no projeto institucional.
-- Resultado esperado: todos os campos verdadeiros. Não modifica registros.
select
 (select count(*)=4 from public.campus) as quatro_campus,
 (select count(*)=6 from public.eixos) as seis_eixos,
 (select count(*)=25 from public.componentes_institucionais where ativo) as vinte_cinco_componentes_ativos,
 (select count(*)=10 from genesis_private.perfis_funcionais) as dez_perfis,
 (select count(*)=1 from public.campus where codigo='buenos_aires' and nome='Gênesis Argentina') as argentina,
 (select count(*)>=14 and bool_and(c.relrowsecurity) from pg_class c join pg_namespace n on n.oid=c.relnamespace where c.relkind='r' and n.nspname in ('public','genesis_private')) as rls_ativa,
 (select count(*)=4 and bool_and(not has_table_privilege('anon',c.oid,'SELECT,INSERT,UPDATE,DELETE') and not has_table_privilege('authenticated',c.oid,'SELECT,INSERT,UPDATE,DELETE')) from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname='genesis_private' and c.relname in ('perfis_funcionais','termos_lgpd','aceites_lgpd','batismos')) as novas_tabelas_sem_acesso_direto;
