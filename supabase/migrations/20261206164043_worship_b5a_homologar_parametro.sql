-- Worship B5a · correção: o parâmetro "versao" de repertorio_homologar colidia com a coluna repertorio_versoes.versao (42702).
-- Mesma assinatura e mesmas regras; o parâmetro passa a ser qualificado pelo nome da função.
create or replace function public.repertorio_homologar(op uuid, campus uuid, versao uuid)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare r genesis_private.repertorio_versoes%rowtype; id uuid; alvo uuid:=repertorio_homologar.versao; cmd jsonb:=jsonb_build_array(campus,alvo);
begin
  if not genesis_private.repertorio_homologador(campus) then raise exception 'Somente a liderança do Worship Vocal homologa o repertório' using errcode='42501'; end if;
  id:=genesis_private.iniciar('repertorio_homologar',op,cmd);
  if id is not null then return id; end if;
  select * into r from genesis_private.repertorio_versoes x where x.versao_id=alvo and x.campus_id=campus for update;
  if r.versao_id is null then raise exception 'Versão indisponível' using errcode='22023'; end if;
  perform pg_advisory_xact_lock(19472028,hashtext(r.ocorrencia_id::text));
  if r.homologada_em is not null then raise exception 'Esta versão já está homologada' using errcode='22023'; end if;
  if exists(select 1 from genesis_private.repertorio_versoes x where x.ocorrencia_id=r.ocorrencia_id and x.versao>r.versao) then
    raise exception 'Há uma proposta mais recente; homologue a última versão' using errcode='22023';
  end if;
  update genesis_private.repertorio_versoes x set homologada_por=genesis_private.ator(),homologada_em=statement_timestamp() where x.versao_id=alvo;
  perform genesis_private.auditar('repertorio_homologar',op,cmd,'repertorio_versao',alvo,campus,null);
  return alvo;
end $function$;
revoke all on function public.repertorio_homologar(uuid,uuid,uuid) from public, anon;
grant execute on function public.repertorio_homologar(uuid,uuid,uuid) to authenticated;
