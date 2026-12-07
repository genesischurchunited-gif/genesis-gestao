-- Reversão do A16 Z2 · Patrimônio da Zeladoria (migração 20261207150234), somente homologação.
-- Executar em transação e conferir antes do COMMIT. Apaga bens, saldos e movimentos (dados fictícios de homologação) e os
-- alertas internos de baixa. Mantém o Z1. Para reverter também o Z1, executar depois reverter-zeladoria-z1.sql.
begin;
drop function if exists public.zeladoria_bem_baixar(uuid,uuid,uuid,integer,uuid,text,text);
drop function if exists public.zeladoria_bem_transferir(uuid,uuid,uuid,integer,uuid,text,uuid,text);
drop function if exists public.zeladoria_bem_salvar(uuid,uuid,uuid,text,numeric,boolean,jsonb);
drop function if exists public.zeladoria_bem_historico(uuid,uuid);
drop function if exists public.zeladoria_patrimonio(uuid);
drop function if exists genesis_private.zeladoria_bem_somar(uuid,uuid,text,integer);
drop function if exists genesis_private.zeladoria_bem_retirar(uuid,uuid,text,integer);
drop function if exists genesis_private.zeladoria_espaco_valido(uuid,uuid);
drop table if exists genesis_private.zeladoria_bens_movimentos, genesis_private.zeladoria_bens_saldos, genesis_private.zeladoria_bens;
drop sequence if exists genesis_private.zeladoria_bem_codigo_seq;
delete from genesis_private.alertas_internos where tipo = 'zeladoria_baixa';
alter table genesis_private.alertas_internos drop constraint alertas_internos_tipo_check;
alter table genesis_private.alertas_internos add constraint alertas_internos_tipo_check
  check (tipo = any (array['contribuicao_alterada'::text, 'zeladoria_estoque_minimo'::text]));
delete from supabase_migrations.schema_migrations where version = '20261207150234';
-- Conferir: select count(*) from pg_proc where proname like 'zeladoria_bem%';  -- esperado 0
-- commit;  -- ou rollback;
