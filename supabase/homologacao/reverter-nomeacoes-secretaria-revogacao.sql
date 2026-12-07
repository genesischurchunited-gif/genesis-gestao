-- Reversão de 20261207191914_nomeacoes_secretaria_revogacao_automatica (complemento Secretaria rc.42). Somente Homologa.
-- Volta ao comportamento da rc.42 (5be8d65): mantém a tabela, as permissões e o histórico; remove gatilhos, causa e trava.
-- Interface: git revert do commit da rc.45 (public/nomeacoes.js volta ao da rc.42).
begin;
do $$ begin
  if exists(select 1 from genesis_private.nomeacao_permissoes where revogado_em is not null and revogado_por is null) then
    raise exception 'Há revogações automáticas sem autor; a regra da rc.42 exige autor. Resolver antes de reverter.';
  end if;
end $$;
drop trigger if exists secretaria_revogacao on genesis_private.ministerio_vinculos;
drop trigger if exists secretaria_revogacao on genesis_private.ministerio_liderancas;
drop trigger if exists secretaria_revogacao on genesis_private.vinculos_pessoa_campus;
drop trigger if exists secretaria_revogacao on genesis_private.historico_situacao_eclesiastica;
drop function if exists genesis_private.secretaria_revogacao_gatilho();

create or replace function public.secretaria_nomeacao_definir(op uuid, campus uuid, pessoa uuid, ativo boolean) returns uuid
language plpgsql security definer set search_path='' as $function$
declare id uuid; atual uuid; eu uuid:=genesis_private.connect_pessoa(); cmd jsonb:=jsonb_build_array(campus,pessoa,ativo);
begin
  if campus is null or eu is null or eu=pessoa or not genesis_private.secretaria_permissao_gestor(campus) then
    raise exception 'Operação indisponível' using errcode='42501';
  end if;
  if pessoa is null or ativo is null then raise exception 'Escolha uma ficha válida' using errcode='22023'; end if;
  perform genesis_private.exigir_totp_recente();
  id:=genesis_private.iniciar('secretaria_nomeacao_definir',op,cmd);
  if id is not null then return id; end if;
  select n.permissao_id into atual from genesis_private.nomeacao_permissoes n
    where n.campus_id=campus and n.pessoa_id=pessoa and n.revogado_em is null for update;
  if ativo then
    if atual is not null then raise exception 'Permissão já concedida' using errcode='22023'; end if;
    if not genesis_private.secretaria_do_campus(pessoa,campus) then
      raise exception 'A pessoa precisa integrar a Secretaria deste campus' using errcode='22023';
    end if;
    begin
      insert into genesis_private.nomeacao_permissoes(campus_id,pessoa_id,concedido_por)
        values(campus,pessoa,genesis_private.ator()) returning permissao_id into id;
    exception when unique_violation then raise exception 'Permissão já concedida' using errcode='22023';
    end;
  else
    if atual is null then raise exception 'Permissão vigente não encontrada' using errcode='22023'; end if;
    update genesis_private.nomeacao_permissoes n set revogado_em=clock_timestamp(),revogado_por=genesis_private.ator()
      where n.permissao_id=atual returning permissao_id into id;
  end if;
  perform genesis_private.auditar('secretaria_nomeacao_definir',op,cmd,'nomeacao_permissao',id,campus,null);
  return id;
end $function$;
drop function if exists genesis_private.secretaria_revogar_inelegiveis(uuid);
drop function if exists genesis_private.secretaria_trava(uuid);

create or replace function genesis_private.secretaria_do_campus(pessoa uuid, campus uuid) returns boolean
language sql stable security definer set search_path='' as $$
  select pessoa is not null and campus is not null and genesis_private.gc_genesiano(pessoa,campus) and exists(
    select 1 from public.componentes_institucionais m where m.codigo='secretaria' and m.ativo and (
      exists(select 1 from genesis_private.ministerio_vinculos v where v.componente_id=m.componente_id and v.campus_id=campus
        and v.pessoa_id=pessoa and v.fim_em is null and v.inicio_em<=statement_timestamp())
      or exists(select 1 from genesis_private.ministerio_liderancas l where l.componente_id=m.componente_id and l.campus_id=campus
        and l.pessoa_id=pessoa and l.fim_em is null and l.inicio_em<=statement_timestamp())))
$$;

do $$ declare def text; i int; j int; begin
  def:=pg_get_functiondef('public.nomeacoes_contexto(uuid,uuid)'::regprocedure);
  i:=position('''historico''' in def);
  if i>0 then
    j:=position('limit 10) h),''[]''::jsonb),' in def);
    if j=0 then raise exception 'nomeacoes_contexto: fim do bloco histórico não encontrado'; end if;
    def:=substr(def,1,i-1)||substr(def,j+length('limit 10) h),''[]''::jsonb),'));
    execute def;
  end if;
end $$;

alter table genesis_private.nomeacao_permissoes drop constraint if exists nomeacao_permissoes_revogacao;
alter table genesis_private.nomeacao_permissoes drop column if exists revogacao_causa;
alter table genesis_private.nomeacao_permissoes add check ((revogado_em is null) = (revogado_por is null));
commit;
