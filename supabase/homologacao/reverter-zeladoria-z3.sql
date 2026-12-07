-- Reversão do A16 Z3 · Inventário semestral da Zeladoria (migração 20261207175050), somente homologação.
-- Executar em transação e conferir antes do COMMIT. Apaga inventários, itens e marcos de alerta (dados fictícios de homologação)
-- e os alertas internos de inventário. Mantém Z1 e Z2.
begin;
drop function if exists public.zeladoria_inventario_encerrar(uuid,uuid,uuid);
drop function if exists public.zeladoria_inventario_contar(uuid,uuid,uuid,uuid,uuid,integer,integer,integer,text);
drop function if exists public.zeladoria_inventario_iniciar(uuid,uuid);
drop function if exists public.zeladoria_inventario(uuid,uuid);
drop function if exists genesis_private.zeladoria_inv_itens(uuid);
drop function if exists genesis_private.zeladoria_inv_avaliar(uuid);
drop function if exists genesis_private.zeladoria_inv_alertar(uuid,date,text,text);
drop function if exists genesis_private.zeladoria_destinatarios(uuid);
drop function if exists genesis_private.zeladoria_inv_competencia(date);
drop table if exists genesis_private.zeladoria_inventario_alertas, genesis_private.zeladoria_inventario_itens, genesis_private.zeladoria_inventarios;
delete from genesis_private.alertas_internos where tipo = 'zeladoria_inventario';
alter table genesis_private.alertas_internos drop constraint alertas_internos_tipo_check;
alter table genesis_private.alertas_internos add constraint alertas_internos_tipo_check
  check (tipo = any (array['contribuicao_alterada'::text, 'zeladoria_estoque_minimo'::text, 'zeladoria_baixa'::text]));
delete from supabase_migrations.schema_migrations where version = '20261207175050';
-- Conferir: select count(*) from pg_proc where proname like 'zeladoria_inv%';  -- esperado 0
-- commit;  -- ou rollback;
