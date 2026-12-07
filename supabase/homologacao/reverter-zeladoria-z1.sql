-- Reversão do A16 Z1 · Estoque da Zeladoria (migrações 20261207134321 e 20261207144300), somente homologação.
-- Executar em transação e conferir antes do COMMIT. Apaga os registros de estoque, conferência e designação da Zeladoria
-- (dados fictícios de homologação) e os alertas internos do tipo novo. Não reaplica nem altera outras migrações.
begin;
drop function if exists public.zeladoria_designar(uuid,uuid,uuid,text,boolean);
drop function if exists public.zeladoria_conferencia_concluir(uuid,uuid,uuid);
drop function if exists public.zeladoria_conferencia_contar(uuid,uuid,uuid,uuid,numeric);
drop function if exists public.zeladoria_conferencia_iniciar(uuid,uuid);
drop function if exists public.zeladoria_conferencia_configurar(uuid,uuid,integer);
drop function if exists public.zeladoria_movimentar(uuid,uuid,uuid,text,numeric,text);
drop function if exists public.zeladoria_material_desativar(uuid,uuid,uuid);
drop function if exists public.zeladoria_material_salvar(uuid,uuid,uuid,text,text,text,numeric);
drop function if exists public.zeladoria_movimentos(uuid,uuid);
drop function if exists public.zeladoria_contexto(uuid);
drop function if exists genesis_private.zeladoria_avaliar_minimo(uuid);
drop function if exists genesis_private.zeladoria_hoje(uuid);
drop function if exists genesis_private.zeladoria_supervisor(uuid);
drop function if exists genesis_private.zeladoria_designado(uuid,text);
drop function if exists genesis_private.zeladoria_gestor(uuid);
drop function if exists genesis_private.zeladoria_componente();
drop table if exists genesis_private.zeladoria_alerta_minimo, genesis_private.zeladoria_designacoes,
  genesis_private.zeladoria_conferencia_config, genesis_private.zeladoria_movimentos, genesis_private.zeladoria_conferencia_itens,
  genesis_private.zeladoria_conferencias, genesis_private.zeladoria_materiais;
delete from genesis_private.alertas_internos where tipo = 'zeladoria_estoque_minimo';
alter table genesis_private.alertas_internos drop constraint alertas_internos_tipo_check;
alter table genesis_private.alertas_internos add constraint alertas_internos_tipo_check check (tipo in ('contribuicao_alterada'));
delete from supabase_migrations.schema_migrations where version in ('20261207134321','20261207144300');
-- Conferir: select count(*) from pg_proc where proname like 'zeladoria%';  -- esperado 0
-- commit;  -- ou rollback;
