-- Reversão da Intercessão V01 (migração 20261216120000_intercessao_v01), somente homologação.
-- Executar inteiro no SQL Editor. Interrompe se houver pedido, testemunho, registro ou encorajamento (preservação de dados
-- possivelmente sensíveis): nesse caso, decida antes o destino desses registros. A migração não altera objeto existente,
-- então a reversão só remove o que ela criou. O histórico de auditoria é mantido.
begin;
do $$
begin
  if exists(select 1 from genesis_private.intercessao_pedidos) or exists(select 1 from genesis_private.intercessao_registros)
     or exists(select 1 from genesis_private.intercessao_encorajamentos) then
    raise exception 'Há pedidos, testemunhos, registros ou encorajamentos da Intercessão; trate-os antes de reverter';
  end if;
end $$;

drop function public.intercessao_contexto(), public.intercessao_enviar(uuid,uuid,jsonb), public.intercessao_caixa(uuid),
  public.intercessao_registrar(uuid,uuid), public.intercessao_painel(uuid,date,date), public.intercessao_reativar(uuid,uuid),
  public.intercessao_extrato(uuid,uuid,text), public.intercessao_encorajar(uuid,uuid,text,text), public.intercessao_meus_pedidos(),
  public.intercessao_marcar_lidos();
drop function genesis_private.intercessao_componente(), genesis_private.intercessao_intercessor(uuid,uuid),
  genesis_private.intercessao_lider(uuid), genesis_private.intercessao_arquivado(timestamptz), genesis_private.intercessao_categoria_nome(text);
drop table genesis_private.intercessao_encorajamentos, genesis_private.intercessao_registros, genesis_private.intercessao_ciclos,
  genesis_private.intercessao_envios_dia, genesis_private.intercessao_pedidos;

do $$
begin
  if exists(select 1 from pg_proc where proname like 'intercessao\_%') or exists(select 1 from pg_class where relname like 'intercessao\_%') then
    raise exception 'Reversão incompleta';
  end if;
  raise notice 'REVERSAO_INTERCESSAO_OK';
end $$;
commit;
