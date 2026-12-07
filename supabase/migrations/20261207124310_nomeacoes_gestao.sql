-- DIR-NOMEACOES-GESTAO-20261207 (+ complementos PERFIS e LIDERADOS): nomeação de liderança pela Gestão.
-- Nomeiam liderança (ministério e pastor(a) de eixo) somente: Master (united_gestao), Gestor (admin_campus) e Pastor local
-- (campus_responsaveis.pastor_responsavel), cada um no seu escopo. Secretaria autorizada: identificação ainda não definida
-- pela Arquitetura; nenhum acesso pelo rótulo. Pastor(a) de eixo e líder principal continuam vinculando liderados
-- (ministerio_vinculo_definir / ministerio_gestor_equipe, inalterados), mas deixam de nomear liderança ministerial.
-- Divergência registrada: a matriz CO-0006 (nota 1) permitia à liderança local do eixo designar liderança ministerial.

create function genesis_private.lideranca_nomeador(campus uuid) returns boolean
language sql stable security definer set search_path='' as $$
  select campus is not null and genesis_private.connect_pessoa() is not null
    and exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) and (
    genesis_private.pessoas_admin(campus)
    or (genesis_private.base_funcao(campus,'pastor_responsavel')
      and not genesis_private.modo_genesiano_ativo()
      and coalesce(auth.jwt()->>'aal' in ('aal1','aal2'),false)
      and exists(select 1 from auth.sessions s where s.user_id=auth.uid() and s.id::text=auth.jwt()->>'session_id'
        and (s.not_after is null or s.not_after>statement_timestamp()))))
$$;
revoke all on function genesis_private.lideranca_nomeador(uuid) from public, anon, authenticated;

-- Pastor local entra no Modo Gestão (elegibilidade não concede leitura; cada operação segue com a própria guarda).
create or replace function genesis_private.sessao_elegivel_para_modo() returns uuid
language sql stable security definer set search_path='' as $$
 select s.id
 from auth.sessions s join genesis_private.usuarios u on u.usuario_id=genesis_private.ator()
 where s.id::text=auth.jwt()->>'session_id' and s.user_id=auth.uid()
   and coalesce(auth.jwt()->>'aal','') in ('aal1','aal2')
   and (s.not_after is null or s.not_after>statement_timestamp())
   and (
     exists(select 1 from genesis_private.atribuicoes_acesso a
       where a.usuario_id=u.usuario_id and a.inicio_em<=statement_timestamp() and a.revogado_em is null
       and (a.escopo='global' or exists(select 1 from public.campus c where c.ativo and c.campus_id=a.campus_id)))
     or exists(select 1 from genesis_private.liderancas_eixo l
       left join genesis_private.vinculos_pessoa_campus v on v.vinculo_id=l.vinculo_local_id
       left join public.campus c on c.campus_id=v.campus_id
       where l.pessoa_id=u.pessoa_id and l.inicio_em<=statement_timestamp()
       and (l.fim_em is null or l.fim_em>statement_timestamp())
       and (l.vinculo_local_id is null or (c.ativo and v.pessoa_id=u.pessoa_id and v.inicio_em<=statement_timestamp()
         and (v.fim_em is null or v.fim_em>statement_timestamp()))))
     or exists(select 1 from genesis_private.gc_liderancas l join genesis_private.gcs g using(gc_id)
       where l.pessoa_id=u.pessoa_id and l.inicio<=statement_timestamp() and l.fim is null
       and genesis_private.gc_genesiano(u.pessoa_id,g.campus_id))
     or exists(select 1 from genesis_private.gc_coordenacoes c join genesis_private.gc_supervisoes p on p.id=c.supervisao
       where c.coordenador=u.pessoa_id and c.inicio<=statement_timestamp() and c.fim is null and p.fim is null
       and genesis_private.gc_genesiano(u.pessoa_id,c.campus_id))
     or exists(select 1 from genesis_private.gc_supervisoes p
       where u.pessoa_id in (p.pastor,p.supervisor) and p.inicio<=statement_timestamp() and p.fim is null
       and genesis_private.gc_genesiano(u.pessoa_id,p.campus_id))
     or exists(select 1 from genesis_private.comunicacao_equipe e
       where e.pessoa_id=u.pessoa_id and e.papel='lider' and e.fim is null
       and e.inicio<=statement_timestamp() and genesis_private.gc_genesiano(u.pessoa_id,e.campus_id))
     or exists(select 1 from genesis_private.connect_equipe e
       where e.pessoa_id=u.pessoa_id and e.fim_em is null and e.inicio_em<=statement_timestamp()
       and genesis_private.gc_genesiano(u.pessoa_id,e.campus_id))
     or exists(select 1 from genesis_private.ministerio_liderancas l
       where l.pessoa_id=u.pessoa_id and l.fim_em is null and l.inicio_em<=statement_timestamp()
       and genesis_private.gc_genesiano(u.pessoa_id,l.campus_id))
     or exists(select 1 from genesis_private.voluntario_designacoes a
       join genesis_private.voluntario_servicos v using(ocorrencia)
       where v.publicado and a.pessoa=u.pessoa_id
         and genesis_private.voluntario_elegivel(u.pessoa_id,v.campus_id,v.dia))
     or exists(select 1 from genesis_private.campus_responsaveis r join public.campus c using(campus_id)
       where r.pessoa_id=u.pessoa_id and r.funcao='pastor_responsavel' and r.fim_em is null
         and r.inicio_em<=statement_timestamp() and c.ativo and genesis_private.gc_genesiano(u.pessoa_id,r.campus_id))
   )
$$;

create or replace function public.ministerio_lideranca_definir(op uuid, campus uuid, componente uuid, pessoa uuid, ativo boolean, classe text default null)
returns uuid language plpgsql security definer set search_path='' as $function$
declare id uuid; atual genesis_private.ministerio_liderancas%rowtype; restricao text;
  cmd jsonb:=jsonb_build_array(campus,componente,pessoa,ativo)||case when classe is null then '[]'::jsonb else jsonb_build_array(classe) end;
begin
  if campus is null or componente is null or not genesis_private.lideranca_nomeador(campus)
    or genesis_private.connect_pessoa()=pessoa
    or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) then
    raise exception 'Designação indisponível' using errcode='42501';
  end if;
  if pessoa is null or ativo is null or (classe is not null and classe not in ('principal','compartilhada')) then
    raise exception 'Escolha uma designação válida' using errcode='22023';
  end if;
  if ativo and not exists(select 1 from public.componentes_institucionais m where m.componente_id=componente and m.ativo) then
    raise exception 'Ministério preservado só para histórico; escolha um ministério ativo' using errcode='22023';
  end if;
  id:=genesis_private.iniciar('ministerio_lideranca_definir',op,cmd);
  if id is not null then return id; end if;
  select * into atual from genesis_private.ministerio_liderancas l
    where l.campus_id=campus and l.componente_id=componente and l.pessoa_id=pessoa and l.fim_em is null for update;
  if ativo then
    if not genesis_private.gc_genesiano(pessoa,campus) then raise exception 'A pessoa precisa possuir vínculo ativo neste campus' using errcode='42501'; end if;
    if atual.designacao_id is not null then
      if classe is null or atual.classe is not distinct from classe then raise exception 'Liderança já ativa' using errcode='22023'; end if;
      -- Reclassificação: encerra a designação vigente e abre outra, preservando o histórico.
      update genesis_private.ministerio_liderancas l set fim_em=statement_timestamp(),encerrado_por=genesis_private.ator()
        where l.designacao_id=atual.designacao_id;
    end if;
    begin
      insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor,classe)
        values(campus,componente,pessoa,genesis_private.ator(),classe) returning designacao_id into id;
    exception when unique_violation then
      get stacked diagnostics restricao=constraint_name;
      if restricao='ministerio_liderancas_principal_vigente' then
        raise exception 'Já existe líder principal vigente neste componente e campus' using errcode='23505';
      end if;
      raise exception 'Liderança já ativa' using errcode='22023';
    end;
  else
    if atual.designacao_id is null then raise exception 'Liderança ativa não encontrada' using errcode='22023'; end if;
    update genesis_private.ministerio_liderancas l set fim_em=statement_timestamp(),encerrado_por=genesis_private.ator()
      where l.designacao_id=atual.designacao_id returning designacao_id into id;
  end if;
  perform genesis_private.auditar('ministerio_lideranca_definir',op,cmd,'ministerio_lideranca',id,campus,null);
  return id;
end $function$;

-- Cursos: a aba "Lideranças ministeriais" segue a mesma competência de nomeação.
create or replace function public.cursos_contexto(campus uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $function$
declare p uuid:=genesis_private.connect_pessoa(); lidera uuid[]; designa uuid[];
begin
  if p is null or campus is null or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) then return '{}'::jsonb; end if;
  select coalesce(array_agg(m.componente_id),'{}') into lidera from public.componentes_institucionais m where genesis_private.curso_lider(campus,m.componente_id);
  select coalesce(array_agg(m.componente_id),'{}') into designa from public.componentes_institucionais m
    where genesis_private.lideranca_nomeador(campus)
      and (m.ativo or exists(select 1 from genesis_private.ministerio_liderancas l where l.campus_id=campus and l.componente_id=m.componente_id and l.fim_em is null));
  if cardinality(lidera)=0 and cardinality(designa)=0 and not exists(
    select 1 from genesis_private.curso_atuacoes a join genesis_private.curso_edicoes e using(edicao_id)
    where a.pessoa_id=p and a.removido_em is null and e.campus_id=campus and e.situacao<>'cancelada') then
    return '{}'::jsonb;
  end if;
  return jsonb_build_object(
    'componentes',coalesce((select jsonb_agg(jsonb_build_object('componente_id',m.componente_id,'nome',m.nome,'eixo',e.nome,'ativo',m.ativo,
        'lidera',m.componente_id=any(lidera),'designa',m.componente_id=any(designa),
        'liderancas',case when m.componente_id=any(designa) or m.componente_id=any(lidera) then coalesce((
          select jsonb_agg(jsonb_build_object('pessoa_id',l.pessoa_id,'nome',pp.nome,'desde',l.inicio_em,'classe',l.classe)
            order by case l.classe when 'principal' then 0 when 'compartilhada' then 1 else 2 end, pp.nome)
          from genesis_private.ministerio_liderancas l join public.pessoas pp using(pessoa_id)
          where l.campus_id=campus and l.componente_id=m.componente_id and l.fim_em is null),'[]'::jsonb) end)
        order by e.ordem,m.nome)
      from public.componentes_institucionais m join public.eixos e using(eixo_id)
      where m.componente_id=any(lidera) or m.componente_id=any(designa)),'[]'::jsonb),
    'cursos',coalesce((select jsonb_agg(jsonb_build_object('curso_id',c.curso_id,'componente_id',c.componente_id,'titulo',c.titulo,
        'descricao',c.descricao,'permite_reposicao',c.permite_reposicao,'ativo',c.ativo,'versao',c.versao,
        'edicoes',coalesce((select jsonb_agg(jsonb_build_object('edicao_id',e.edicao_id,'identificacao',e.identificacao,'numero',e.numero,
            'situacao',e.situacao,'limite',e.limite,'publico',e.publico,
            'inscritos',(select count(*) from genesis_private.curso_inscricoes i where i.edicao_id=e.edicao_id and i.situacao='ativa'))
            order by e.criado_em desc)
          from genesis_private.curso_edicoes e where e.curso_id=c.curso_id and e.campus_id=campus),'[]'::jsonb))
        order by c.titulo)
      from genesis_private.cursos c where c.componente_id=any(lidera)),'[]'::jsonb),
    'atuacoes',coalesce((select jsonb_agg(distinct jsonb_build_object('edicao_id',e.edicao_id,'curso',c.titulo,'identificacao',e.identificacao,
        'situacao',e.situacao,'papel',genesis_private.curso_papel(e.edicao_id)))
      from genesis_private.curso_atuacoes a join genesis_private.curso_edicoes e using(edicao_id) join genesis_private.cursos c on c.curso_id=e.curso_id
      where a.pessoa_id=p and a.removido_em is null and e.campus_id=campus and e.situacao<>'cancelada'
        and not (c.componente_id=any(lidera))),'[]'::jsonb)
  );
end $function$;

-- Pastor(a) de eixo: local (campus) por Master, Gestor ou Pastor local do campus; United (global) só por Master.
create function public.eixo_lideranca_definir(op uuid, eixo uuid, campus uuid, pessoa uuid, ativo boolean) returns uuid
language plpgsql security definer set search_path='' as $function$
declare id uuid; atual uuid; vinc uuid; cmd jsonb:=jsonb_build_array(eixo,campus,pessoa,ativo);
begin
  if eixo is null or genesis_private.connect_pessoa() is null or genesis_private.connect_pessoa()=pessoa
    or not exists(select 1 from public.eixos e where e.eixo_id=eixo)
    or (campus is null and not genesis_private.permite('gestao',null))
    or (campus is not null and not genesis_private.lideranca_nomeador(campus)) then
    raise exception 'Nomeação indisponível' using errcode='42501';
  end if;
  if pessoa is null or ativo is null then raise exception 'Escolha uma nomeação válida' using errcode='22023'; end if;
  id:=genesis_private.iniciar('eixo_lideranca_definir',op,cmd);
  if id is not null then return id; end if;
  if campus is null then
    select l.lideranca_id into atual from genesis_private.liderancas_eixo l
      where l.eixo_id=eixo and l.pessoa_id=pessoa and l.vinculo_local_id is null and l.fim_em is null for update;
  else
    select l.lideranca_id into atual from genesis_private.liderancas_eixo l
      join genesis_private.vinculos_pessoa_campus v on v.vinculo_id=l.vinculo_local_id
      where l.eixo_id=eixo and l.pessoa_id=pessoa and v.campus_id=campus and l.fim_em is null for update of l;
  end if;
  if ativo then
    if atual is not null then raise exception 'Pastor(a) de eixo já nomeado(a)' using errcode='22023'; end if;
    if campus is not null then
      if not genesis_private.gc_genesiano(pessoa,campus) then
        raise exception 'A pessoa precisa possuir vínculo ativo neste campus' using errcode='42501';
      end if;
      select v.vinculo_id into vinc from genesis_private.vinculos_pessoa_campus v
        where v.pessoa_id=pessoa and v.campus_id=campus and v.inicio_em<=statement_timestamp()
          and (v.fim_em is null or v.fim_em>statement_timestamp())
        order by v.inicio_em desc limit 1;
      if vinc is null then raise exception 'A pessoa precisa possuir vínculo ativo neste campus' using errcode='42501'; end if;
    elsif not exists(select 1 from public.campus c where c.ativo and genesis_private.gc_genesiano(pessoa,c.campus_id)) then
      raise exception 'A pessoa precisa possuir vínculo ativo em um campus' using errcode='42501';
    end if;
    begin
      insert into genesis_private.liderancas_eixo(eixo_id,pessoa_id,vinculo_local_id) values(eixo,pessoa,vinc) returning lideranca_id into id;
    exception when unique_violation then
      raise exception 'Já existe pastor(a) de eixo United vigente neste eixo' using errcode='23505';
    end;
  else
    if atual is null then raise exception 'Nomeação ativa não encontrada' using errcode='22023'; end if;
    update genesis_private.liderancas_eixo l set fim_em=clock_timestamp() where l.lideranca_id=atual returning lideranca_id into id;
  end if;
  perform genesis_private.auditar('eixo_lideranca_definir',op,cmd,'lideranca_eixo',id,campus,null);
  return id;
end $function$;
revoke all on function public.eixo_lideranca_definir(uuid,uuid,uuid,uuid,boolean) from public, anon;
grant execute on function public.eixo_lideranca_definir(uuid,uuid,uuid,uuid,boolean) to authenticated;

-- Contexto da tela "Nomear liderança" no eixo. Só devolve dados a quem pode nomear no escopo pedido.
create function public.nomeacoes_contexto(eixo uuid, campus uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $function$
declare eu uuid:=genesis_private.connect_pessoa(); global boolean; local boolean;
begin
  if eu is null or eixo is null or not exists(select 1 from public.eixos e where e.eixo_id=eixo) then return jsonb_build_object('pode_nomear',false); end if;
  global:=genesis_private.permite('gestao',null);
  local:=campus is not null and genesis_private.lideranca_nomeador(campus);
  if not (local or (campus is null and global)) then return jsonb_build_object('pode_nomear',false); end if;
  return jsonb_build_object('pode_nomear',true,'pode_global',global,'campus',campus,
    'pastores',coalesce((select jsonb_agg(jsonb_build_object('pessoa_id',l.pessoa_id,'nome',p.nome,'global',l.vinculo_local_id is null,'desde',l.inicio_em)
        order by l.vinculo_local_id is not null, p.nome)
      from genesis_private.liderancas_eixo l join public.pessoas p using(pessoa_id)
      left join genesis_private.vinculos_pessoa_campus v on v.vinculo_id=l.vinculo_local_id
      where l.eixo_id=eixo and l.fim_em is null and l.inicio_em<=statement_timestamp()
        and (l.vinculo_local_id is null or (campus is not null and v.campus_id=campus))),'[]'::jsonb),
    'componentes',case when campus is null then '[]'::jsonb else coalesce((select jsonb_agg(jsonb_build_object('componente_id',m.componente_id,'nome',m.nome,
        'liderancas',coalesce((select jsonb_agg(jsonb_build_object('pessoa_id',l.pessoa_id,'nome',p.nome,'classe',l.classe,'desde',l.inicio_em)
            order by case l.classe when 'principal' then 0 when 'compartilhada' then 1 else 2 end, p.nome)
          from genesis_private.ministerio_liderancas l join public.pessoas p using(pessoa_id)
          where l.campus_id=campus and l.componente_id=m.componente_id and l.fim_em is null),'[]'::jsonb)) order by m.nome)
      from public.componentes_institucionais m where m.eixo_id=eixo and m.ativo),'[]'::jsonb) end,
    'candidatos',coalesce((select jsonb_agg(jsonb_build_object('pessoa_id',p.pessoa_id,'nome',p.nome) order by p.nome)
      from public.pessoas p where p.pessoa_id<>eu and (
        (campus is not null and genesis_private.gc_genesiano(p.pessoa_id,campus))
        or (campus is null and exists(select 1 from public.campus c where c.ativo and genesis_private.gc_genesiano(p.pessoa_id,c.campus_id))))),'[]'::jsonb));
end $function$;
revoke all on function public.nomeacoes_contexto(uuid,uuid) from public, anon;
grant execute on function public.nomeacoes_contexto(uuid,uuid) to authenticated;
