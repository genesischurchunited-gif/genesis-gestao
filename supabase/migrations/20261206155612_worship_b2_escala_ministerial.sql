-- Worship B2 · escala por ministério: designação, publicação independente e confirmação individual.
-- Fontes: A05 §§11, 14–18, 20–28, 33, 45–46, 50–57; A10 Complemento Worship integrado v1.0 (deliberações 4, 5 e 7); matriz W04–W10, W21.
-- Reaproveita Agenda (ocorrências), vínculos e funções do B1 e necessidades existentes. Sem notificação por e-mail (A13 §9).
create table genesis_private.escala_designacoes (
  designacao_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  ocorrencia_id uuid not null,
  dia date not null,
  titulo text not null,
  inicio_local timestamp not null,
  fim_local timestamp,
  inicio_utc timestamptz not null,
  fim_utc timestamptz,
  componente_id uuid not null references public.componentes_institucionais(componente_id),
  funcao_id uuid not null references genesis_private.funcoes_ministeriais(funcao_id),
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  vinculo_id uuid not null references genesis_private.ministerio_vinculos(vinculo_id),
  criada_em timestamptz not null default statement_timestamp(),
  autor uuid not null references genesis_private.usuarios(usuario_id),
  publicada_em timestamptz,
  publicada_por uuid references genesis_private.usuarios(usuario_id),
  prazo_confirmacao timestamptz,
  resposta text check (resposta in ('confirmada','recusada')),
  respondida_em timestamptz,
  removida_em timestamptz,
  removida_por uuid references genesis_private.usuarios(usuario_id),
  motivo_remocao text,
  check (fim_utc is null or fim_utc>=inicio_utc),
  check ((publicada_em is null)=(publicada_por is null)),
  check (resposta is null or publicada_em is not null),
  check (removida_em is null or removida_por is not null)
);
create unique index escala_designacoes_vigente on genesis_private.escala_designacoes(ocorrencia_id,funcao_id,pessoa_id) where removida_em is null;
create index escala_designacoes_pessoa on genesis_private.escala_designacoes(pessoa_id,inicio_utc) where removida_em is null;
create index escala_designacoes_ocorrencia on genesis_private.escala_designacoes(ocorrencia_id,componente_id);

create table genesis_private.escala_publicacoes (
  publicacao_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  ocorrencia_id uuid not null,
  dia date not null,
  componente_id uuid not null references public.componentes_institucionais(componente_id),
  versao integer not null check (versao>0),
  designacoes integer not null check (designacoes>0),
  publicada_em timestamptz not null default statement_timestamp(),
  autor uuid not null references genesis_private.usuarios(usuario_id),
  unique (ocorrencia_id,componente_id,versao)
);
alter table genesis_private.escala_designacoes enable row level security;
alter table genesis_private.escala_publicacoes enable row level security;
revoke all on genesis_private.escala_designacoes, genesis_private.escala_publicacoes from public, anon, authenticated;

-- Elaboração (A05 §§14–15): lideranças do ministério (principal, compartilhada ou legado), admin do campus, United e liderança local do eixo.
create or replace function genesis_private.escala_editor(campus uuid, componente uuid)
 returns boolean language sql stable security definer set search_path to ''
as $function$
  select genesis_private.connect_pessoa() is not null
    and exists(select 1 from public.componentes_institucionais m where m.componente_id=componente and m.ativo)
    and (genesis_private.curso_designador(campus,componente)
      or genesis_private.lideranca_componente_vigente(genesis_private.connect_pessoa(),campus,componente))
$function$;

-- Escala integrada do Worship (deliberação 5): Vocal e Instrumental formam um grupo de leitura das partes publicadas.
-- Outros ministérios não ganham leitura cruzada (A05 §11).
create or replace function genesis_private.escala_grupo(componente uuid)
 returns text language sql stable security definer set search_path to ''
as $function$
  select case when m.codigo in ('worship_vocal','worship_instrumental') then 'worship' else m.componente_id::text end
  from public.componentes_institucionais m where m.componente_id=componente
$function$;

-- A05 §20: requisitos que impedem a designação. Devolve só rótulos funcionais (A05 §28), nunca motivos pastorais.
-- Impedimentos e autorização de serviço de menor não têm registro no sistema: menor de 18 anos fica pendente (sem presumir autorização).
create or replace function genesis_private.servico_pendencias(campus uuid, pessoa uuid, componente uuid, funcao uuid)
 returns text[] language plpgsql stable security definer set search_path to ''
as $function$
declare s jsonb; nasc date; idade int; minima int; p text[]:='{}';
begin
  if not genesis_private.gc_genesiano(pessoa,campus) then p:=p||'Cadastro e situação eclesiástica no campus'::text; end if;
  if not exists(select 1 from genesis_private.batismos b where b.pessoa_id=pessoa) then p:=p||'Batismo reconhecido'::text; end if;
  if not exists(select 1 from genesis_private.ministerio_vinculos v where v.pessoa_id=pessoa and v.campus_id=campus and v.componente_id=componente and v.fim_em is null) then
    p:=p||'Vínculo ativo no ministério'::text;
  elsif funcao is not null and not exists(select 1 from genesis_private.ministerio_vinculos v join genesis_private.ministerio_vinculo_funcoes f using(vinculo_id)
      where v.pessoa_id=pessoa and v.campus_id=campus and v.componente_id=componente and v.fim_em is null and f.funcao_id=funcao and f.fim_em is null) then
    p:=p||'Função atribuída'::text;
  end if;
  select d.nascimento into nasc from genesis_private.cadastro_pessoal d where d.pessoa_id=pessoa;
  select m.idade_minima_servico into minima from public.componentes_institucionais m where m.componente_id=componente;
  if nasc is null then p:=p||'Data de nascimento no cadastro'::text;
  else
    idade:=extract(year from age(current_date,nasc))::int;
    if minima is not null and idade<minima then p:=p||'Idade mínima do ministério'::text; end if;
    if idade<18 then p:=p||'Autorização do responsável legal para o serviço'::text; end if;
  end if;
  s:=genesis_private.trilha_situacao(pessoa,null,campus);
  if not coalesce((s->>'termo')::boolean,false) then p:=p||'Termo do Genesiano'::text; end if;
  if not (jsonb_array_length(coalesce(s->'aulas','[]'::jsonb))=3 or coalesce((s->>'excecao_trilha')::boolean,false)) then p:=p||'Trilha ou excepcionalidade vigente'::text; end if;
  if not (s#>>'{gabinete,situacao}'='realizado' or coalesce((s->>'dispensa_gabinete')::boolean,false)) then p:=p||'Gabinete ou excepcionalidade vigente'::text; end if;
  return p;
end $function$;
revoke all on function genesis_private.escala_editor(uuid,uuid), genesis_private.escala_grupo(uuid), genesis_private.servico_pendencias(uuid,uuid,uuid,uuid) from public, anon, authenticated;

create or replace function public.escala_designar(op uuid, campus uuid, ocorrencia uuid, dia date, componente uuid, funcao uuid, pessoa uuid)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare id uuid; item jsonb; pend text[]; vinc uuid; ini timestamptz; fim timestamptz; ini_l timestamp; fim_l timestamp;
  cmd jsonb:=jsonb_build_array(campus,ocorrencia,dia,componente,funcao,pessoa);
begin
  if not coalesce(genesis_private.escala_editor(campus,componente),false) then raise exception 'Escala indisponível' using errcode='42501'; end if;
  if ocorrencia is null or dia is null or funcao is null or pessoa is null then raise exception 'Escolha ocorrência, função e Genesiano' using errcode='22023'; end if;
  if not exists(select 1 from genesis_private.funcoes_ministeriais f where f.funcao_id=funcao and f.componente_id=componente and f.ativo) then
    raise exception 'Função indisponível neste ministério' using errcode='22023';
  end if;
  id:=genesis_private.iniciar('escala_designar',op,cmd);
  if id is not null then return id; end if;
  item:=genesis_private.agenda_resolver(campus,ocorrencia,dia);
  if item is null or item->>'estado' in ('cancelada','realizada') then raise exception 'Ocorrência indisponível para escala' using errcode='22023'; end if;
  ini:=(item->>'inicio_utc')::timestamptz; fim:=(item->>'fim_utc')::timestamptz;
  ini_l:=(item->>'inicio_local')::timestamp; fim_l:=(item->>'fim_local')::timestamp;
  -- A05 §50: concorrência no servidor; duas lideranças não produzem escalas incompatíveis para a mesma pessoa.
  perform pg_advisory_xact_lock(19472026,hashtext(pessoa::text));
  pend:=genesis_private.servico_pendencias(campus,pessoa,componente,funcao);
  if cardinality(pend)>0 then
    raise exception 'Genesiano temporariamente não elegível para esta designação. Pendente: %',array_to_string(pend,', ') using errcode='22023';
  end if;
  -- A05 §45: conflito com outra ocorrência no mesmo horário (qualquer ministério ou campus). A mesma ocorrência não conflita
  -- (deliberação 7: Vocal e instrumento no mesmo culto, quando compatível; a liderança valida a acumulação, A05 §46).
  if exists(select 1 from genesis_private.escala_designacoes d
      where d.pessoa_id=pessoa and d.removida_em is null and d.resposta is distinct from 'recusada' and d.ocorrencia_id<>ocorrencia
        and tstzrange(d.inicio_utc,coalesce(d.fim_utc,d.inicio_utc),'[]') && tstzrange(ini,coalesce(fim,ini),'[]')) then
    raise exception 'Conflito: o Genesiano já está escalado em outra atividade neste horário' using errcode='22023';
  end if;
  -- A05 §33: indisponibilidade declarada impede designação incompatível.
  if exists(select 1 from genesis_private.disponibilidade_ministerial x
      where x.pessoa_id=pessoa and x.ativa and x.tipo='indisponivel' and tsrange(x.inicio,x.fim,'[)') && tsrange(ini_l,coalesce(fim_l,ini_l),'[]')) then
    raise exception 'O Genesiano declarou indisponibilidade neste horário' using errcode='22023';
  end if;
  select v.vinculo_id into strict vinc from genesis_private.ministerio_vinculos v
    where v.pessoa_id=pessoa and v.campus_id=campus and v.componente_id=componente and v.fim_em is null;
  begin
    insert into genesis_private.escala_designacoes(campus_id,ocorrencia_id,dia,titulo,inicio_local,fim_local,inicio_utc,fim_utc,componente_id,funcao_id,pessoa_id,vinculo_id,autor)
      values(campus,ocorrencia,dia,item->>'titulo',ini_l,fim_l,ini,fim,componente,funcao,pessoa,vinc,genesis_private.ator()) returning designacao_id into id;
  exception when unique_violation then raise exception 'Esta designação já existe' using errcode='22023';
  end;
  perform genesis_private.auditar('escala_designar',op,cmd,'escala_designacao',id,campus,null);
  return id;
end $function$;

create or replace function public.escala_remover(op uuid, campus uuid, designacao uuid, motivo text default null)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare d genesis_private.escala_designacoes%rowtype; id uuid; cmd jsonb:=jsonb_build_array(campus,designacao,nullif(btrim(motivo),''));
begin
  select * into d from genesis_private.escala_designacoes x where x.designacao_id=designacao and x.campus_id=campus;
  if d.designacao_id is null or not coalesce(genesis_private.escala_editor(campus,d.componente_id),false) then raise exception 'Escala indisponível' using errcode='42501'; end if;
  -- A05 §13: não remover silenciosamente pessoa de escala publicada.
  if d.publicada_em is not null and char_length(btrim(coalesce(motivo,''))) not between 3 and 500 then
    raise exception 'Informe o motivo para retirar uma designação publicada' using errcode='22023';
  end if;
  id:=genesis_private.iniciar('escala_remover',op,cmd);
  if id is not null then return id; end if;
  update genesis_private.escala_designacoes x set removida_em=statement_timestamp(),removida_por=genesis_private.ator(),motivo_remocao=nullif(btrim(motivo),'')
    where x.designacao_id=designacao and x.removida_em is null returning designacao_id into id;
  if id is null then raise exception 'Designação já retirada' using errcode='22023'; end if;
  perform genesis_private.auditar('escala_remover',op,cmd,'escala_designacao',id,campus,null);
  return id;
end $function$;

-- Publicação independente por ministério (deliberação 4; A05 §§18, 52, 57): publica só os rascunhos, revalidando cada um (A05 §26).
create or replace function public.escala_publicar(op uuid, campus uuid, ocorrencia uuid, dia date, componente uuid)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare id uuid; n int; v int; bloqueados text; cmd jsonb:=jsonb_build_array(campus,ocorrencia,dia,componente);
begin
  if not coalesce(genesis_private.escala_editor(campus,componente),false) then raise exception 'Escala indisponível' using errcode='42501'; end if;
  id:=genesis_private.iniciar('escala_publicar',op,cmd);
  if id is not null then return id; end if;
  perform pg_advisory_xact_lock(19472027,hashtext(ocorrencia::text||componente::text));
  select string_agg(p.nome,', ' order by p.nome) into bloqueados from genesis_private.escala_designacoes d join public.pessoas p using(pessoa_id)
    where d.ocorrencia_id=ocorrencia and d.campus_id=campus and d.componente_id=componente and d.removida_em is null and d.publicada_em is null
      and cardinality(genesis_private.servico_pendencias(campus,d.pessoa_id,d.componente_id,d.funcao_id))>0;
  if bloqueados is not null then
    raise exception 'Revise antes de publicar; temporariamente não elegível: %',bloqueados using errcode='22023';
  end if;
  update genesis_private.escala_designacoes d set publicada_em=statement_timestamp(),publicada_por=genesis_private.ator(),
      prazo_confirmacao=least(statement_timestamp()+interval '48 hours',d.inicio_utc)
    where d.ocorrencia_id=ocorrencia and d.campus_id=campus and d.componente_id=componente and d.removida_em is null and d.publicada_em is null;
  get diagnostics n=row_count;
  if n=0 then raise exception 'Não há designações novas para publicar' using errcode='22023'; end if;
  select coalesce(max(x.versao),0)+1 into v from genesis_private.escala_publicacoes x where x.ocorrencia_id=ocorrencia and x.componente_id=componente;
  insert into genesis_private.escala_publicacoes(campus_id,ocorrencia_id,dia,componente_id,versao,designacoes,autor)
    values(campus,ocorrencia,dia,componente,v,n,genesis_private.ator()) returning publicacao_id into id;
  perform genesis_private.auditar('escala_publicar',op,cmd,'escala_publicacao',id,campus,null);
  return id;
end $function$;

-- Confirmação individual (A05 §§53–56): só a própria pessoa, só designação publicada e antes do início; recusa sem justificativa.
create or replace function public.escala_responder(op uuid, designacao uuid, resposta text)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare d genesis_private.escala_designacoes%rowtype; id uuid; cmd jsonb:=jsonb_build_array(designacao,resposta);
begin
  select * into d from genesis_private.escala_designacoes x where x.designacao_id=designacao;
  if d.designacao_id is null or d.pessoa_id is distinct from genesis_private.connect_pessoa() or d.publicada_em is null or d.removida_em is not null then
    raise exception 'Designação indisponível' using errcode='42501';
  end if;
  if resposta not in ('confirmada','recusada') then raise exception 'Resposta inválida' using errcode='22023'; end if;
  if d.inicio_utc<=statement_timestamp() then raise exception 'A atividade já começou; fale com a liderança' using errcode='22023'; end if;
  id:=genesis_private.iniciar('escala_responder',op,cmd);
  if id is not null then return id; end if;
  update genesis_private.escala_designacoes x set resposta=escala_responder.resposta,respondida_em=statement_timestamp()
    where x.designacao_id=designacao returning designacao_id into id;
  perform genesis_private.auditar('escala_responder',op,cmd,'escala_designacao',id,d.campus_id,null);
  return id;
end $function$;

-- Visão do culto: cada ministério com o próprio estado. Quem edita vê rascunhos e candidatos do seu ministério; no grupo Worship,
-- as partes publicadas do outro ministério aparecem só para leitura. Integrante escalado vê as partes publicadas do grupo.
create or replace function public.escala_culto(campus uuid, ocorrencia uuid, dia date)
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare eu uuid:=genesis_private.connect_pessoa(); item jsonb; grupos text[]; comps uuid[];
begin
  if eu is null then raise exception 'Escala indisponível' using errcode='42501'; end if;
  select coalesce(array_agg(distinct genesis_private.escala_grupo(m.componente_id)),'{}') into grupos
    from public.componentes_institucionais m
   where genesis_private.escala_editor(campus,m.componente_id)
      or exists(select 1 from genesis_private.escala_designacoes d where d.ocorrencia_id=ocorrencia and d.campus_id=campus
        and d.pessoa_id=eu and d.componente_id=m.componente_id and d.publicada_em is not null and d.removida_em is null);
  if cardinality(grupos)=0 then raise exception 'Escala indisponível' using errcode='42501'; end if;
  item:=genesis_private.agenda_resolver(campus,ocorrencia,dia);
  if item is null then raise exception 'Ocorrência indisponível' using errcode='22023'; end if;
  select coalesce(array_agg(m.componente_id order by m.nome),'{}') into comps from public.componentes_institucionais m
   where m.ativo and genesis_private.escala_grupo(m.componente_id)=any(grupos)
     and (genesis_private.escala_editor(campus,m.componente_id) or exists(select 1 from genesis_private.escala_designacoes d
       where d.ocorrencia_id=ocorrencia and d.campus_id=campus and d.componente_id=m.componente_id and d.publicada_em is not null and d.removida_em is null));
  return jsonb_build_object('ocorrencia',jsonb_build_object('id',ocorrencia,'dia',dia,'titulo',item->>'titulo','inicio_local',item->>'inicio_local',
      'fim_local',item->>'fim_local','estado',item->>'estado'),
    'ministerios',coalesce((select jsonb_agg(x.j order by x.nome) from (
      select m.nome, jsonb_build_object('componente_id',m.componente_id,'nome',m.nome,'pode_editar',ed.ok,
        'estado',case
          when not exists(select 1 from genesis_private.escala_designacoes d where d.ocorrencia_id=ocorrencia and d.componente_id=m.componente_id and d.removida_em is null) then 'sem_designacoes'
          when not exists(select 1 from genesis_private.escala_designacoes d where d.ocorrencia_id=ocorrencia and d.componente_id=m.componente_id and d.removida_em is null and d.publicada_em is not null) then 'rascunho'
          when exists(select 1 from genesis_private.escala_designacoes d where d.ocorrencia_id=ocorrencia and d.componente_id=m.componente_id and d.removida_em is null and d.publicada_em is null) then 'publicada_com_alteracoes'
          else 'publicada' end,
        'vagas',coalesce((select jsonb_agg(jsonb_build_object('funcao_id',n.funcao_id,'funcao',f.nome,'vagas',n.vagas,
            'preenchidas',(select count(*) from genesis_private.escala_designacoes d where d.ocorrencia_id=ocorrencia and d.funcao_id=n.funcao_id
              and d.removida_em is null and d.resposta is distinct from 'recusada')) order by f.nome)
          from (select distinct on(v.funcao_id) v.funcao_id,v.vagas from genesis_private.escala_necessidades v
                 where v.ocorrencia_id=ocorrencia and v.campus_id=campus order by v.funcao_id,v.versao desc) n
          join genesis_private.funcoes_ministeriais f on f.funcao_id=n.funcao_id where f.componente_id=m.componente_id and n.vagas>0),'[]'::jsonb),
        'designacoes',coalesce((select jsonb_agg(jsonb_build_object('designacao_id',d.designacao_id,'pessoa_id',d.pessoa_id,'nome',p.nome,
            'funcao_id',d.funcao_id,'funcao',f.nome,'publicada',d.publicada_em is not null,'resposta',d.resposta,'prazo',d.prazo_confirmacao,
            'bloqueada',case when ed.ok then cardinality(genesis_private.servico_pendencias(campus,d.pessoa_id,d.componente_id,d.funcao_id))>0 end,
            'disponibilidade_informada',case when ed.ok then exists(select 1 from genesis_private.disponibilidade_ministerial x
              where x.pessoa_id=d.pessoa_id and x.ativa and x.tipo in ('habitual','indisponivel')) end) order by f.nome,p.nome)
          from genesis_private.escala_designacoes d join public.pessoas p using(pessoa_id) join genesis_private.funcoes_ministeriais f on f.funcao_id=d.funcao_id
          where d.ocorrencia_id=ocorrencia and d.campus_id=campus and d.componente_id=m.componente_id and d.removida_em is null
            and (ed.ok or d.publicada_em is not null)),'[]'::jsonb),
        'candidatos',case when ed.ok then coalesce((select jsonb_agg(jsonb_build_object('pessoa_id',v.pessoa_id,'nome',p.nome,
            'funcoes',(select coalesce(jsonb_agg(jsonb_build_object('funcao_id',f.funcao_id,'nome',fm.nome) order by fm.nome),'[]'::jsonb)
              from genesis_private.ministerio_vinculo_funcoes f join genesis_private.funcoes_ministeriais fm using(funcao_id)
              where f.vinculo_id=v.vinculo_id and f.fim_em is null and fm.ativo),
            'pendencias',to_jsonb(genesis_private.servico_pendencias(campus,v.pessoa_id,m.componente_id,null))) order by p.nome)
          from genesis_private.ministerio_vinculos v join public.pessoas p using(pessoa_id)
          where v.campus_id=campus and v.componente_id=m.componente_id and v.fim_em is null),'[]'::jsonb) else '[]'::jsonb end) j
      from public.componentes_institucionais m cross join lateral (select genesis_private.escala_editor(campus,m.componente_id) ok) ed
      where m.componente_id=any(comps)) x),'[]'::jsonb));
end $function$;

-- Minha escala: designações publicadas da própria pessoa a partir de ontem (todos os campi).
create or replace function public.minha_escala()
 returns jsonb language sql stable security definer set search_path to ''
as $function$
  select coalesce(jsonb_agg(jsonb_build_object('designacao_id',d.designacao_id,'campus_id',d.campus_id,'campus',c.nome,'ocorrencia_id',d.ocorrencia_id,
      'dia',d.dia,'titulo',d.titulo,'inicio_local',d.inicio_local,'ministerio',m.nome,'funcao',f.nome,'resposta',d.resposta,'prazo',d.prazo_confirmacao,
      'iniciada',d.inicio_utc<=statement_timestamp()) order by d.inicio_utc),'[]'::jsonb)
  from genesis_private.escala_designacoes d join public.campus c using(campus_id)
  join public.componentes_institucionais m on m.componente_id=d.componente_id join genesis_private.funcoes_ministeriais f on f.funcao_id=d.funcao_id
  where d.pessoa_id=genesis_private.connect_pessoa() and d.publicada_em is not null and d.removida_em is null
    and d.inicio_utc>=statement_timestamp()-interval '1 day'
$function$;

revoke all on function public.escala_designar(uuid,uuid,uuid,date,uuid,uuid,uuid), public.escala_remover(uuid,uuid,uuid,text),
  public.escala_publicar(uuid,uuid,uuid,date,uuid), public.escala_responder(uuid,uuid,text), public.escala_culto(uuid,uuid,date),
  public.minha_escala() from public, anon;
grant execute on function public.escala_designar(uuid,uuid,uuid,date,uuid,uuid,uuid), public.escala_remover(uuid,uuid,uuid,text),
  public.escala_publicar(uuid,uuid,uuid,date,uuid), public.escala_responder(uuid,uuid,text), public.escala_culto(uuid,uuid,date),
  public.minha_escala() to authenticated;
