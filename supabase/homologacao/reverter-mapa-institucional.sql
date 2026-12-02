-- Após restaurar os ativos da rc.4, revogue as rotas do mapa e preserve o histórico editorial.
begin;
revoke execute on function public.campus_mapa_institucional(), public.mapa_institucional(uuid),
  public.edicao_processo_institucional(uuid),
  public.salvar_processo_institucional(uuid,uuid,integer,integer,jsonb,text) from authenticated;
commit;
