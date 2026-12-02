-- Restaurar a interface rc.5. Revogar as rotas preserva agenda, histórico e auditoria.
begin;
revoke execute on function public.agenda_salvar_tipo(uuid,uuid,uuid,text,boolean),
  public.agenda_criar_atividade(uuid,uuid,jsonb),
  public.agenda_revisar_ocorrencia(uuid,uuid,uuid,date,integer,jsonb),
  public.agenda_consultar(uuid,date,date) from authenticated;
commit;
