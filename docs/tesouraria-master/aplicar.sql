begin;
do $check$
begin
 if (select prosrc from pg_catalog.pg_proc where oid = 'public.cadastro_responsavel_definir(uuid,uuid,uuid,text,boolean)'::regprocedure) is distinct from $expected$
declare cmd jsonb:=jsonb_build_array(campus,pessoa,funcao,ativo); id uuid;
begin
  if genesis_private.connect_pessoa() is null or genesis_private.connect_pessoa()=pessoa or not genesis_private.pessoas_admin(campus) then
    raise exception 'Designação indisponível' using errcode='42501';
  end if;
  if pessoa is null or ativo is null or funcao is null or funcao not in ('pastor_responsavel','tesouraria') then
    raise exception 'Escolha uma designação válida' using errcode='22023';
  end if;
  perform genesis_private.exigir_totp_recente();
  id:=genesis_private.iniciar('cadastro_responsavel_definir',op,cmd);
  if id is not null then return id; end if;
  if ativo then
    if not genesis_private.gc_genesiano(pessoa,campus) then raise exception 'A pessoa precisa possuir vínculo ativo neste campus' using errcode='42501'; end if;
    insert into genesis_private.campus_responsaveis(campus_id,pessoa_id,funcao,autor) values(campus,pessoa,funcao,genesis_private.ator())
      on conflict do nothing returning designacao_id into id;
    if id is null then raise exception 'Designação já ativa' using errcode='22023'; end if;
  else
    update genesis_private.campus_responsaveis r set fim_em=statement_timestamp(),encerrado_por=genesis_private.ator()
      where r.campus_id=campus and r.pessoa_id=pessoa and r.funcao=cadastro_responsavel_definir.funcao and r.fim_em is null returning designacao_id into id;
    if id is null then raise exception 'Designação ativa não encontrada' using errcode='22023'; end if;
  end if;
  perform genesis_private.auditar('cadastro_responsavel_definir',op,cmd,'campus_responsavel',id,campus,null);
  return id;
end $expected$ then
 raise exception 'Definição divergente; operação interrompida';
 end if;
end $check$;
create or replace function public.cadastro_responsavel_definir(op uuid, campus uuid, pessoa uuid, funcao text, ativo boolean) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,pessoa,funcao,ativo); id uuid;
begin
  if genesis_private.connect_pessoa() is null or (
    (genesis_private.connect_pessoa() = pessoa or genesis_private.pessoas_admin(campus) is not true)
    and not (
      ativo is true and funcao is not distinct from 'tesouraria'
      and public.meu_titular_united() is true
      and exists (select 1 from public.campus c where c.campus_id = cadastro_responsavel_definir.campus and c.ativo is true)
    )
  ) then
    raise exception 'Designação indisponível' using errcode='42501';
  end if;
  if pessoa is null or ativo is null or funcao is null or funcao not in ('pastor_responsavel','tesouraria') then
    raise exception 'Escolha uma designação válida' using errcode='22023';
  end if;
  perform genesis_private.exigir_totp_recente();
  id:=genesis_private.iniciar('cadastro_responsavel_definir',op,cmd);
  if id is not null then return id; end if;
  if ativo then
    if not genesis_private.gc_genesiano(pessoa,campus) then raise exception 'A pessoa precisa possuir vínculo ativo neste campus' using errcode='42501'; end if;
    insert into genesis_private.campus_responsaveis(campus_id,pessoa_id,funcao,autor) values(campus,pessoa,funcao,genesis_private.ator())
      on conflict do nothing returning designacao_id into id;
    if id is null then raise exception 'Designação já ativa' using errcode='22023'; end if;
  else
    update genesis_private.campus_responsaveis r set fim_em=statement_timestamp(),encerrado_por=genesis_private.ator()
      where r.campus_id=campus and r.pessoa_id=pessoa and r.funcao=cadastro_responsavel_definir.funcao and r.fim_em is null returning designacao_id into id;
    if id is null then raise exception 'Designação ativa não encontrada' using errcode='22023'; end if;
  end if;
  perform genesis_private.auditar('cadastro_responsavel_definir',op,cmd,'campus_responsavel',id,campus,null);
  return id;
end $$;
commit;
