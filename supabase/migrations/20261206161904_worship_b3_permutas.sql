-- Worship B3 · permutas entre Genesianos (A09 §14; matriz W11). Solicitação no Modo Genesiano, concordância das duas pessoas,
-- validação automática e troca atômica, sem aprovação adicional da liderança. A designação original vale até a efetivação.
-- Reaproveita escala_designacoes e servico_pendencias (B2). Sem e-mail (A13 §9); avisos dependem da Central de Alertas.
create table genesis_private.escala_permutas (
  permuta_id uuid primary key default gen_random_uuid(),
  designacao_solicitante uuid not null references genesis_private.escala_designacoes(designacao_id),
  designacao_destinatario uuid not null references genesis_private.escala_designacoes(designacao_id),
  solicitante uuid not null references public.pessoas(pessoa_id),
  destinatario uuid not null references public.pessoas(pessoa_id),
  criada_em timestamptz not null default statement_timestamp(),
  estado text not null default 'pendente' check (estado in ('pendente','efetivada','recusada','cancelada','invalidada')),
  encerrada_em timestamptz,
  motivo text,
  nova_solicitante uuid references genesis_private.escala_designacoes(designacao_id),
  nova_destinatario uuid references genesis_private.escala_designacoes(designacao_id),
  check (designacao_solicitante<>designacao_destinatario and solicitante<>destinatario),
  check ((estado='pendente')=(encerrada_em is null)),
  check ((estado='efetivada')=(nova_solicitante is not null and nova_destinatario is not null))
);
create unique index escala_permutas_par_pendente on genesis_private.escala_permutas(designacao_solicitante,designacao_destinatario) where estado='pendente';
create index escala_permutas_destinatario on genesis_private.escala_permutas(destinatario) where estado='pendente';
create index escala_permutas_solicitante on genesis_private.escala_permutas(solicitante,criada_em);
alter table genesis_private.escala_permutas enable row level security;
revoke all on genesis_private.escala_permutas from public, anon, authenticated;

-- Impedimento de uma pessoa assumir a designação "alvo" deixando a designação "sai" (A09 §14; A05 §§20, 33, 45).
-- Devolve rótulo funcional ou null. Não revela motivos pastorais (A05 §28).
create or replace function genesis_private.escala_permuta_impedimento(pessoa uuid, alvo uuid, sai uuid)
 returns text language plpgsql stable security definer set search_path to ''
as $function$
declare a genesis_private.escala_designacoes%rowtype; pend text[];
begin
  select * into a from genesis_private.escala_designacoes x where x.designacao_id=alvo;
  if a.designacao_id is null or a.removida_em is not null or a.publicada_em is null or a.inicio_utc<=statement_timestamp() then
    return 'Designação indisponível para permuta';
  end if;
  if exists(select 1 from genesis_private.escala_designacoes d where d.pessoa_id=pessoa and d.removida_em is null and d.designacao_id<>sai
      and d.ocorrencia_id=a.ocorrencia_id and d.funcao_id=a.funcao_id) then
    return 'Já designado nesta função';
  end if;
  pend:=genesis_private.servico_pendencias(a.campus_id,pessoa,a.componente_id,a.funcao_id);
  if cardinality(pend)>0 then return 'Pendente: '||array_to_string(pend,', '); end if;
  if exists(select 1 from genesis_private.escala_designacoes d
      where d.pessoa_id=pessoa and d.removida_em is null and d.resposta is distinct from 'recusada' and d.designacao_id<>sai and d.ocorrencia_id<>a.ocorrencia_id
        and tstzrange(d.inicio_utc,coalesce(d.fim_utc,d.inicio_utc),'[]') && tstzrange(a.inicio_utc,coalesce(a.fim_utc,a.inicio_utc),'[]')) then
    return 'Conflito de horário';
  end if;
  if exists(select 1 from genesis_private.disponibilidade_ministerial x
      where x.pessoa_id=pessoa and x.ativa and x.tipo='indisponivel' and tsrange(x.inicio,x.fim,'[)') && tsrange(a.inicio_local,coalesce(a.fim_local,a.inicio_local),'[]')) then
    return 'Indisponibilidade declarada';
  end if;
  return null;
end $function$;

-- Designação própria apta a ser oferecida: publicada, vigente, não recusada e antes do início.
create or replace function genesis_private.escala_permuta_propria(designacao uuid, pessoa uuid)
 returns genesis_private.escala_designacoes language sql stable security definer set search_path to ''
as $function$
  select d.* from genesis_private.escala_designacoes d
  where d.designacao_id=designacao and d.pessoa_id=pessoa and d.publicada_em is not null and d.removida_em is null
    and d.resposta is distinct from 'recusada' and d.inicio_utc>statement_timestamp()
$function$;
revoke all on function genesis_private.escala_permuta_impedimento(uuid,uuid,uuid), genesis_private.escala_permuta_propria(uuid,uuid) from public, anon, authenticated;

-- Opções de troca para uma designação própria: designações publicadas de outros integrantes do mesmo grupo ministerial e campus
-- (Worship Vocal e Instrumental formam um grupo), nos próximos 60 dias, já validadas nos dois sentidos.
create or replace function public.escala_permuta_opcoes(designacao uuid)
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare eu uuid:=genesis_private.curso_pessoa(); m genesis_private.escala_designacoes%rowtype;
begin
  if eu is null then raise exception 'Permuta indisponível' using errcode='42501'; end if;
  m:=genesis_private.escala_permuta_propria(designacao,eu);
  if m.designacao_id is null then raise exception 'Designação indisponível para permuta' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('designacao_id',o.designacao_id,'nome',p.nome,'titulo',o.titulo,'dia',o.dia,
      'inicio_local',o.inicio_local,'ministerio',c.nome,'funcao',f.nome) order by o.inicio_utc,c.nome,f.nome,p.nome)
    from (select o.* from genesis_private.escala_designacoes o
      where o.campus_id=m.campus_id and o.pessoa_id<>eu and o.publicada_em is not null and o.removida_em is null
        and o.resposta is distinct from 'recusada' and o.inicio_utc>statement_timestamp() and o.inicio_utc<statement_timestamp()+interval '60 days'
        and genesis_private.escala_grupo(o.componente_id)=genesis_private.escala_grupo(m.componente_id)
        and not (o.ocorrencia_id=m.ocorrencia_id and o.funcao_id=m.funcao_id)
      order by o.inicio_utc limit 200) o
    join public.pessoas p on p.pessoa_id=o.pessoa_id
    join public.componentes_institucionais c on c.componente_id=o.componente_id
    join genesis_private.funcoes_ministeriais f on f.funcao_id=o.funcao_id
    where genesis_private.escala_permuta_impedimento(eu,o.designacao_id,m.designacao_id) is null
      and genesis_private.escala_permuta_impedimento(o.pessoa_id,m.designacao_id,o.designacao_id) is null),'[]'::jsonb);
end $function$;

create or replace function public.escala_permuta_solicitar(op uuid, designacao uuid, outra uuid)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare eu uuid:=genesis_private.curso_pessoa(); m genesis_private.escala_designacoes%rowtype; o genesis_private.escala_designacoes%rowtype;
  imp text; id uuid; cmd jsonb:=jsonb_build_array(designacao,outra);
begin
  if eu is null then raise exception 'Permuta indisponível' using errcode='42501'; end if;
  m:=genesis_private.escala_permuta_propria(designacao,eu);
  if m.designacao_id is null then raise exception 'Designação indisponível para permuta' using errcode='42501'; end if;
  select * into o from genesis_private.escala_designacoes x where x.designacao_id=outra;
  if o.designacao_id is null or o.pessoa_id=eu or o.campus_id<>m.campus_id or o.publicada_em is null or o.removida_em is not null
     or o.resposta is not distinct from 'recusada' or o.inicio_utc<=statement_timestamp()
     or genesis_private.escala_grupo(o.componente_id)<>genesis_private.escala_grupo(m.componente_id) then
    raise exception 'Designação indisponível para permuta' using errcode='22023';
  end if;
  id:=genesis_private.iniciar('escala_permuta_solicitar',op,cmd);
  if id is not null then return id; end if;
  imp:=genesis_private.escala_permuta_impedimento(eu,o.designacao_id,m.designacao_id);
  if imp is not null then raise exception 'Permuta não permitida para você: %',imp using errcode='22023'; end if;
  imp:=genesis_private.escala_permuta_impedimento(o.pessoa_id,m.designacao_id,o.designacao_id);
  if imp is not null then raise exception 'Permuta não permitida para o outro Genesiano: %',imp using errcode='22023'; end if;
  begin
    insert into genesis_private.escala_permutas(designacao_solicitante,designacao_destinatario,solicitante,destinatario)
      values(m.designacao_id,o.designacao_id,eu,o.pessoa_id) returning permuta_id into id;
  exception when unique_violation then raise exception 'Já existe uma solicitação pendente para esta troca' using errcode='22023';
  end;
  perform genesis_private.auditar('escala_permuta_solicitar',op,cmd,'escala_permuta',id,m.campus_id,null);
  return id;
end $function$;

-- Resposta do destinatário. Ao aceitar: revalida, retira as duas designações originais e cria as duas novas na mesma transação.
create or replace function public.escala_permuta_responder(op uuid, permuta uuid, aceitar boolean)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare eu uuid:=genesis_private.curso_pessoa(); p genesis_private.escala_permutas%rowtype;
  a genesis_private.escala_designacoes%rowtype; b genesis_private.escala_designacoes%rowtype;
  imp text; id uuid; na uuid; nb uuid; va uuid; vb uuid; cmd jsonb:=jsonb_build_array(permuta,aceitar);
begin
  if eu is null or aceitar is null then raise exception 'Permuta indisponível' using errcode='42501'; end if;
  select * into p from genesis_private.escala_permutas x where x.permuta_id=permuta for update;
  if p.permuta_id is null or p.destinatario<>eu then raise exception 'Permuta indisponível' using errcode='42501'; end if;
  id:=genesis_private.iniciar('escala_permuta_responder',op,cmd);
  if id is not null then return id; end if;
  if p.estado<>'pendente' then raise exception 'Esta solicitação já foi encerrada' using errcode='22023'; end if;
  if not aceitar then
    update genesis_private.escala_permutas x set estado='recusada',encerrada_em=statement_timestamp() where x.permuta_id=permuta;
    perform genesis_private.auditar('escala_permuta_responder',op,cmd,'escala_permuta',permuta,
      (select d.campus_id from genesis_private.escala_designacoes d where d.designacao_id=p.designacao_solicitante),null);
    return permuta;
  end if;
  -- A05 §50: as duas pessoas na mesma ordem de trava, sem troca parcial.
  perform pg_advisory_xact_lock(19472026,hashtext(least(p.solicitante::text,p.destinatario::text)));
  perform pg_advisory_xact_lock(19472026,hashtext(greatest(p.solicitante::text,p.destinatario::text)));
  select * into a from genesis_private.escala_designacoes x where x.designacao_id=p.designacao_solicitante for update;
  select * into b from genesis_private.escala_designacoes x where x.designacao_id=p.designacao_destinatario for update;
  if a.pessoa_id<>p.solicitante or b.pessoa_id<>p.destinatario or a.removida_em is not null or b.removida_em is not null
     or a.resposta is not distinct from 'recusada' or b.resposta is not distinct from 'recusada' then
    raise exception 'A escala mudou desde a solicitação; a permuta não pode ser efetivada' using errcode='22023';
  end if;
  imp:=genesis_private.escala_permuta_impedimento(p.solicitante,b.designacao_id,a.designacao_id);
  if imp is not null then raise exception 'Permuta não pode ser efetivada para quem solicitou: %',imp using errcode='22023'; end if;
  imp:=genesis_private.escala_permuta_impedimento(p.destinatario,a.designacao_id,b.designacao_id);
  if imp is not null then raise exception 'Permuta não pode ser efetivada para você: %',imp using errcode='22023'; end if;
  select v.vinculo_id into strict va from genesis_private.ministerio_vinculos v
    where v.pessoa_id=p.solicitante and v.campus_id=b.campus_id and v.componente_id=b.componente_id and v.fim_em is null;
  select v.vinculo_id into strict vb from genesis_private.ministerio_vinculos v
    where v.pessoa_id=p.destinatario and v.campus_id=a.campus_id and v.componente_id=a.componente_id and v.fim_em is null;
  update genesis_private.escala_designacoes x set removida_em=statement_timestamp(),removida_por=genesis_private.ator(),motivo_remocao='Permuta efetivada'
    where x.designacao_id in (a.designacao_id,b.designacao_id);
  -- As duas pessoas concordaram: as novas designações nascem publicadas e confirmadas, com a publicação original.
  insert into genesis_private.escala_designacoes(campus_id,ocorrencia_id,dia,titulo,inicio_local,fim_local,inicio_utc,fim_utc,componente_id,funcao_id,
      pessoa_id,vinculo_id,autor,publicada_em,publicada_por,resposta,respondida_em)
    values(b.campus_id,b.ocorrencia_id,b.dia,b.titulo,b.inicio_local,b.fim_local,b.inicio_utc,b.fim_utc,b.componente_id,b.funcao_id,
      p.solicitante,va,genesis_private.ator(),b.publicada_em,b.publicada_por,'confirmada',statement_timestamp()) returning designacao_id into na;
  insert into genesis_private.escala_designacoes(campus_id,ocorrencia_id,dia,titulo,inicio_local,fim_local,inicio_utc,fim_utc,componente_id,funcao_id,
      pessoa_id,vinculo_id,autor,publicada_em,publicada_por,resposta,respondida_em)
    values(a.campus_id,a.ocorrencia_id,a.dia,a.titulo,a.inicio_local,a.fim_local,a.inicio_utc,a.fim_utc,a.componente_id,a.funcao_id,
      p.destinatario,vb,genesis_private.ator(),a.publicada_em,a.publicada_por,'confirmada',statement_timestamp()) returning designacao_id into nb;
  update genesis_private.escala_permutas x set estado='efetivada',encerrada_em=statement_timestamp(),nova_solicitante=na,nova_destinatario=nb
    where x.permuta_id=permuta;
  -- Outras solicitações pendentes com as designações trocadas deixam de valer.
  update genesis_private.escala_permutas x set estado='invalidada',encerrada_em=statement_timestamp(),motivo='Designação trocada em outra permuta'
    where x.estado='pendente' and x.permuta_id<>permuta
      and (x.designacao_solicitante in (a.designacao_id,b.designacao_id) or x.designacao_destinatario in (a.designacao_id,b.designacao_id));
  perform genesis_private.auditar('escala_permuta_responder',op,cmd,'escala_permuta',permuta,a.campus_id,null);
  return permuta;
end $function$;

create or replace function public.escala_permuta_cancelar(op uuid, permuta uuid)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare eu uuid:=genesis_private.curso_pessoa(); p genesis_private.escala_permutas%rowtype; c uuid; id uuid; cmd jsonb:=jsonb_build_array(permuta);
begin
  select * into p from genesis_private.escala_permutas x where x.permuta_id=permuta for update;
  if eu is null or p.permuta_id is null or p.solicitante<>eu then raise exception 'Permuta indisponível' using errcode='42501'; end if;
  id:=genesis_private.iniciar('escala_permuta_cancelar',op,cmd);
  if id is not null then return id; end if;
  if p.estado<>'pendente' then raise exception 'Esta solicitação já foi encerrada' using errcode='22023'; end if;
  update genesis_private.escala_permutas x set estado='cancelada',encerrada_em=statement_timestamp() where x.permuta_id=permuta;
  select d.campus_id into strict c from genesis_private.escala_designacoes d where d.designacao_id=p.designacao_solicitante;
  perform genesis_private.auditar('escala_permuta_cancelar',op,cmd,'escala_permuta',permuta,c,null);
  return permuta;
end $function$;

-- Permutas da própria pessoa: pendentes recebidas e enviadas, e as encerradas nos últimos 30 dias.
create or replace function public.minhas_permutas()
 returns jsonb language sql stable security definer set search_path to ''
as $function$
  select coalesce(jsonb_agg(jsonb_build_object('permuta_id',p.permuta_id,'estado',p.estado,'motivo',p.motivo,'criada_em',p.criada_em,
      'encerrada_em',p.encerrada_em,'recebida',p.destinatario=genesis_private.curso_pessoa(),
      'outro',case when p.destinatario=genesis_private.curso_pessoa() then ps.nome else pd.nome end,
      'minha',jsonb_build_object('titulo',x.titulo,'dia',x.dia,'inicio_local',x.inicio_local,'ministerio',cx.nome,'funcao',fx.nome),
      'outra',jsonb_build_object('titulo',y.titulo,'dia',y.dia,'inicio_local',y.inicio_local,'ministerio',cy.nome,'funcao',fy.nome))
    order by (p.estado='pendente') desc,p.criada_em desc),'[]'::jsonb)
  from genesis_private.escala_permutas p
  join public.pessoas ps on ps.pessoa_id=p.solicitante join public.pessoas pd on pd.pessoa_id=p.destinatario
  join genesis_private.escala_designacoes x on x.designacao_id=case when p.destinatario=genesis_private.curso_pessoa() then p.designacao_destinatario else p.designacao_solicitante end
  join genesis_private.escala_designacoes y on y.designacao_id=case when p.destinatario=genesis_private.curso_pessoa() then p.designacao_solicitante else p.designacao_destinatario end
  join public.componentes_institucionais cx on cx.componente_id=x.componente_id join genesis_private.funcoes_ministeriais fx on fx.funcao_id=x.funcao_id
  join public.componentes_institucionais cy on cy.componente_id=y.componente_id join genesis_private.funcoes_ministeriais fy on fy.funcao_id=y.funcao_id
  where genesis_private.curso_pessoa() is not null and genesis_private.curso_pessoa() in (p.solicitante,p.destinatario)
    and (p.estado='pendente' or p.encerrada_em>statement_timestamp()-interval '30 days')
$function$;

revoke all on function public.escala_permuta_opcoes(uuid), public.escala_permuta_solicitar(uuid,uuid,uuid), public.escala_permuta_responder(uuid,uuid,boolean),
  public.escala_permuta_cancelar(uuid,uuid), public.minhas_permutas() from public, anon;
grant execute on function public.escala_permuta_opcoes(uuid), public.escala_permuta_solicitar(uuid,uuid,uuid), public.escala_permuta_responder(uuid,uuid,boolean),
  public.escala_permuta_cancelar(uuid,uuid), public.minhas_permutas() to authenticated;
