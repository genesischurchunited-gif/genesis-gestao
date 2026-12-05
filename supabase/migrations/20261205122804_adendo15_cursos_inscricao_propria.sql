-- A15-13 · Inscrição própria pela tela do Genesiano sem expor o identificador da pessoa ao navegador.
-- Encapsula public.curso_inscrever com a pessoa da sessão; todas as regras (vínculo, janela, lotação, celular) seguem no servidor.
create or replace function public.curso_inscrever_proprio(op uuid, campus uuid, edicao uuid, telefone text default null) returns uuid
language plpgsql security definer set search_path to '' as $$
declare eu uuid:=genesis_private.curso_pessoa();
begin
  if eu is null then raise exception 'Inscrição indisponível' using errcode='42501'; end if;
  return public.curso_inscrever(op,campus,jsonb_strip_nulls(jsonb_build_object('edicao_id',edicao,'pessoa_id',eu,'telefone',nullif(btrim(coalesce(telefone,'')),''))));
end $$;

revoke all on function public.curso_inscrever_proprio(uuid,uuid,uuid,text) from public, anon;
grant execute on function public.curso_inscrever_proprio(uuid,uuid,uuid,text) to authenticated;
