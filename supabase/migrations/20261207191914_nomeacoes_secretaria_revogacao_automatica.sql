-- DIR-NOMEACOES-GESTAO-20261207 · COMPLEMENTO SECRETARIA RC42 (ARQUITETURA.txt 5d4f9d4; regras aprovadas pelo Diretor).
-- 1. Elegibilidade: genesiano do campus com vínculo ministerial ativo na Secretaria OU liderança vigente (principal ou
--    compartilhada) nesse ministério. Nenhuma das duas, sozinha, permite nomear: segue exigida a permissão específica.
-- 2. Perda da última condição revoga a permissão de forma efetiva (data e causa 'perda_elegibilidade'); o retorno não
--    reativa nada: exige nova concessão de Master/Gestor com autenticador. Troca de função interna (ministerio_vinculo_funcoes
--    ou troca de classe da liderança na mesma transação) não é saída: a conferência roda no fim da transação (gatilho adiado).
-- Corrida concessão × saída: ambas tomam a mesma trava consultiva por pessoa; quem vem depois enxerga o que o outro gravou.

alter table genesis_private.nomeacao_permissoes add column revogacao_causa text
  check (revogacao_causa in ('manual','perda_elegibilidade'));
update genesis_private.nomeacao_permissoes set revogacao_causa='manual' where revogado_em is not null;
do $$ declare c text; begin
  for c in select conname from pg_constraint where conrelid='genesis_private.nomeacao_permissoes'::regclass and contype='c'
    and pg_get_constraintdef(oid) like '%revogado_por IS NULL%' loop
    execute format('alter table genesis_private.nomeacao_permissoes drop constraint %I',c);
  end loop;
end $$;
alter table genesis_private.nomeacao_permissoes
  add constraint nomeacao_permissoes_revogacao check ((revogado_em is null) = (revogacao_causa is null)
    and (revogado_em is not null or revogado_por is null)
    and (revogacao_causa is distinct from 'manual' or revogado_por is not null));

create or replace function genesis_private.secretaria_do_campus(pessoa uuid, campus uuid) returns boolean
language sql stable security definer set search_path='' as $$
  select pessoa is not null and campus is not null and genesis_private.gc_genesiano(pessoa,campus) and exists(
    select 1 from public.componentes_institucionais m where m.codigo='secretaria' and m.ativo and (
      exists(select 1 from genesis_private.ministerio_vinculos v where v.componente_id=m.componente_id and v.campus_id=campus
        and v.pessoa_id=pessoa and v.fim_em is null and v.inicio_em<=statement_timestamp())
      or exists(select 1 from genesis_private.ministerio_liderancas l where l.componente_id=m.componente_id and l.campus_id=campus
        and l.pessoa_id=pessoa and l.fim_em is null and l.inicio_em<=statement_timestamp()
        and l.classe in ('principal','compartilhada'))))
$$;

create function genesis_private.secretaria_trava(pessoa uuid) returns void
language sql volatile security definer set search_path='' as $$
  select pg_advisory_xact_lock(hashtextextended('nomeacao_permissoes:'||pessoa::text,0))
$$;
revoke all on function genesis_private.secretaria_trava(uuid) from public, anon, authenticated;

-- Revoga, com data e causa, as permissões vigentes de quem deixou de ser elegível. Nunca reativa nem apaga.
create function genesis_private.secretaria_revogar_inelegiveis(pessoa uuid) returns integer
language plpgsql volatile security definer set search_path='' as $$
declare r record; n integer:=0; quem uuid:=genesis_private.ator();
begin
  if pessoa is null then return 0; end if;
  perform genesis_private.secretaria_trava(pessoa);
  for r in update genesis_private.nomeacao_permissoes x set revogado_em=greatest(clock_timestamp(),x.inicio_em),
      revogado_por=quem,revogacao_causa='perda_elegibilidade'
    where x.pessoa_id=pessoa and x.revogado_em is null and not genesis_private.secretaria_do_campus(x.pessoa_id,x.campus_id)
    returning x.permissao_id,x.campus_id loop
    n:=n+1;
    if quem is not null then
      perform genesis_private.auditar('secretaria_nomeacao_revogacao_automatica',gen_random_uuid(),
        jsonb_build_array(r.campus_id,pessoa,'perda_elegibilidade'),'nomeacao_permissao',r.permissao_id,r.campus_id,null);
    end if;
  end loop;
  return n;
end $$;
revoke all on function genesis_private.secretaria_revogar_inelegiveis(uuid) from public, anon, authenticated;

create function genesis_private.secretaria_revogacao_gatilho() returns trigger
language plpgsql security definer set search_path='' as $$
begin
  if tg_op in ('UPDATE','DELETE') then perform genesis_private.secretaria_revogar_inelegiveis(old.pessoa_id); end if;
  if tg_op in ('INSERT','UPDATE') and (tg_op='INSERT' or new.pessoa_id is distinct from old.pessoa_id) then
    perform genesis_private.secretaria_revogar_inelegiveis(new.pessoa_id);
  end if;
  return null;
end $$;
revoke all on function genesis_private.secretaria_revogacao_gatilho() from public, anon, authenticated;

create constraint trigger secretaria_revogacao after update or delete on genesis_private.ministerio_vinculos
  deferrable initially deferred for each row execute function genesis_private.secretaria_revogacao_gatilho();
create constraint trigger secretaria_revogacao after update or delete on genesis_private.ministerio_liderancas
  deferrable initially deferred for each row execute function genesis_private.secretaria_revogacao_gatilho();
create constraint trigger secretaria_revogacao after update or delete on genesis_private.vinculos_pessoa_campus
  deferrable initially deferred for each row execute function genesis_private.secretaria_revogacao_gatilho();
-- Situação eclesiástica é histórico só de inserção: a nova linha pode tirar a condição de genesiano.
create constraint trigger secretaria_revogacao after insert or update or delete on genesis_private.historico_situacao_eclesiastica
  deferrable initially deferred for each row execute function genesis_private.secretaria_revogacao_gatilho();

-- Concessão: mesma regra da rc.42, agora sob a trava da pessoa (sem reativar registro antigo: sempre nova linha).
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
  perform genesis_private.secretaria_trava(pessoa);
  perform genesis_private.secretaria_revogar_inelegiveis(pessoa);
  select n.permissao_id into atual from genesis_private.nomeacao_permissoes n
    where n.campus_id=campus and n.pessoa_id=pessoa and n.revogado_em is null for update;
  if ativo then
    if atual is not null then raise exception 'Permissão já concedida' using errcode='22023'; end if;
    if not genesis_private.secretaria_do_campus(pessoa,campus) then
      raise exception 'A pessoa precisa integrar ou liderar a Secretaria deste campus' using errcode='22023';
    end if;
    begin
      insert into genesis_private.nomeacao_permissoes(campus_id,pessoa_id,concedido_por)
        values(campus,pessoa,genesis_private.ator()) returning permissao_id into id;
    exception when unique_violation then raise exception 'Permissão já concedida' using errcode='22023';
    end;
  else
    if atual is null then raise exception 'Permissão vigente não encontrada' using errcode='22023'; end if;
    update genesis_private.nomeacao_permissoes n set revogado_em=clock_timestamp(),revogado_por=genesis_private.ator(),revogacao_causa='manual'
      where n.permissao_id=atual returning permissao_id into id;
  end if;
  perform genesis_private.auditar('secretaria_nomeacao_definir',op,cmd,'nomeacao_permissao',id,campus,null);
  return id;
end $function$;

-- Contexto: inclui o histórico recente (data e causa) no bloco que só Master/Gestor recebem.
do $$ declare def text; begin
  def:=pg_get_functiondef('public.nomeacoes_contexto(uuid,uuid)'::regprocedure);
  if position('revogacao_causa' in def)=0 then
    def:=replace(def,
      E'where n.campus_id=campus and n.revogado_em is null),''[]''::jsonb),',
      E'where n.campus_id=campus and n.revogado_em is null),''[]''::jsonb),\n'
      ||E'      ''historico'',coalesce((select jsonb_agg(jsonb_build_object(''pessoa_id'',h.pessoa_id,''nome'',h.nome,''desde'',h.inicio_em,\n'
      ||E'          ''revogado_em'',h.revogado_em,''causa'',h.revogacao_causa) order by h.revogado_em desc)\n'
      ||E'        from (select n.pessoa_id,p.nome,n.inicio_em,n.revogado_em,n.revogacao_causa from genesis_private.nomeacao_permissoes n\n'
      ||E'          join public.pessoas p using(pessoa_id) where n.campus_id=campus and n.revogado_em is not null\n'
      ||E'          order by n.revogado_em desc limit 10) h),''[]''::jsonb),');
    if position('revogacao_causa' in def)=0 then raise exception 'nomeacoes_contexto: ponto de inserção não encontrado'; end if;
    execute def;
  end if;
end $$;
