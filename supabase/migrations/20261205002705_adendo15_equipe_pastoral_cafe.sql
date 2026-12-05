-- A15 Etapa 03 · Equipe Pastoral de Acolhimento e Integração, Sala Pastoral, Café de Recepção e cuidado pastoral.
-- A10/A15-10: equipe paralela, não ministério. Designações por campus (responsável, participante, pastor, presbítero).
-- A15-11: Café com data na Agenda (fonte única de data/horário), convites, confirmações e presenças; sem bloqueio.
-- A15-08: cuidado pastoral confidencial, fora dos painéis gerais e da auditoria em texto (só hash).

create table genesis_private.pastoral_equipe(
  designacao_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  papel text not null check (papel in ('responsavel','participante','pastor','presbitero')),
  inicio_em timestamptz not null default statement_timestamp(),
  fim_em timestamptz check (fim_em is null or fim_em>=inicio_em),
  autor uuid not null references genesis_private.usuarios(usuario_id),
  encerrado_por uuid references genesis_private.usuarios(usuario_id)
);
create unique index pastoral_equipe_ativa on genesis_private.pastoral_equipe(campus_id,pessoa_id,papel) where fim_em is null;
alter table genesis_private.pastoral_equipe enable row level security;
revoke all on genesis_private.pastoral_equipe from public,anon,authenticated,service_role;

create table genesis_private.pastoral_cafes(
  cafe_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  atividade_id uuid not null unique references genesis_private.agenda_atividades(atividade_id),
  autor uuid not null references genesis_private.usuarios(usuario_id),
  criado_em timestamptz not null default statement_timestamp(),
  cancelado_em timestamptz
);
alter table genesis_private.pastoral_cafes enable row level security;
revoke all on genesis_private.pastoral_cafes from public,anon,authenticated,service_role;

create table genesis_private.pastoral_convites(
  cafe_id uuid not null references genesis_private.pastoral_cafes(cafe_id),
  contato_id uuid not null references genesis_private.connect_contatos(contato_id),
  estado text not null default 'convidado' check (estado in ('convidado','confirmado','recusou','presente','ausente')),
  atualizado_em timestamptz not null default statement_timestamp(),
  atualizado_por uuid not null references genesis_private.usuarios(usuario_id),
  primary key (cafe_id,contato_id)
);
alter table genesis_private.pastoral_convites enable row level security;
revoke all on genesis_private.pastoral_convites from public,anon,authenticated,service_role;

create table genesis_private.pastoral_cuidados(
  caso_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  contato_id uuid not null references genesis_private.connect_contatos(contato_id),
  solicitante uuid not null references genesis_private.usuarios(usuario_id),
  motivo text not null check (char_length(btrim(motivo)) between 3 and 1000),
  estado text not null default 'aberto' check (estado in ('aberto','em_atendimento','encerrado')),
  atribuido uuid references public.pessoas(pessoa_id),
  aberto_em timestamptz not null default statement_timestamp(),
  encerrado_em timestamptz,
  versao integer not null default 1,
  check ((estado='encerrado')=(encerrado_em is not null))
);
alter table genesis_private.pastoral_cuidados enable row level security;
revoke all on genesis_private.pastoral_cuidados from public,anon,authenticated,service_role;

create table genesis_private.pastoral_cuidado_registros(
  registro_id uuid primary key default gen_random_uuid(),
  caso_id uuid not null references genesis_private.pastoral_cuidados(caso_id),
  autor uuid not null references genesis_private.usuarios(usuario_id),
  tipo text not null check (tipo in ('nota','atribuicao','encerramento','reabertura')),
  texto text check (texto is null or char_length(btrim(texto)) between 1 and 2000),
  registrado_em timestamptz not null default statement_timestamp()
);
alter table genesis_private.pastoral_cuidado_registros enable row level security;
revoke all on genesis_private.pastoral_cuidado_registros from public,anon,authenticated,service_role;

alter table genesis_private.connect_historico drop constraint if exists connect_historico_tipo_check;
alter table genesis_private.connect_historico add constraint connect_historico_tipo_check check (tipo = any (array[
  'acolhimento','atribuicao','contato','revisao','encerramento','reabertura','prorrogacao','vinculacao','ciencia','cafe','trilha']));

-- Papéis pastorais ativos da pessoa no campus (exige vínculo genesiano ativo, como no Connect).
create function genesis_private.pastoral_papeis(campus uuid, pessoa uuid) returns text[]
language sql stable security definer set search_path to '' as $$
  select coalesce(array_agg(e.papel order by e.papel),'{}'::text[]) from genesis_private.pastoral_equipe e
  where e.campus_id=campus and e.pessoa_id=pessoa and e.fim_em is null and e.inicio_em<=statement_timestamp()
    and genesis_private.gc_genesiano(pessoa,campus)
$$;

create function genesis_private.pastoral_responsavel(campus uuid) returns boolean
language sql stable security definer set search_path to '' as $$
  select genesis_private.connect_pessoa() is not null
    and 'responsavel'=any(genesis_private.pastoral_papeis(campus,genesis_private.connect_pessoa()))
$$;

create or replace function public.pastoral_contexto() returns jsonb
language sql stable security definer set search_path to '' as $$
  select coalesce(jsonb_agg(c.campus_id order by c.nome),'[]'::jsonb) from public.campus c
  where c.ativo and genesis_private.connect_pessoa() is not null
    and (cardinality(genesis_private.pastoral_papeis(c.campus_id,genesis_private.connect_pessoa()))>0
      or genesis_private.pessoas_admin(c.campus_id))
$$;

create or replace function public.pastoral_designar(op uuid, campus uuid, pessoa uuid, papel text, ativo boolean) returns uuid
language plpgsql security definer set search_path to '' as $$
declare ator uuid:=genesis_private.connect_pessoa(); id uuid; cmd jsonb:=jsonb_build_array(campus,pessoa,papel,ativo);
begin
  if ator is null or ator=pessoa or not genesis_private.pessoas_admin(campus)
    or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) then
    raise exception 'Designação indisponível' using errcode='42501';
  end if;
  if pessoa is null or ativo is null or papel is null or papel not in ('responsavel','participante','pastor','presbitero') then
    raise exception 'Escolha uma designação válida' using errcode='22023';
  end if;
  id:=genesis_private.iniciar('pastoral_designar',op,cmd);
  if id is not null then return id; end if;
  if ativo then
    if not genesis_private.gc_genesiano(pessoa,campus) then
      raise exception 'A pessoa precisa possuir vínculo ativo neste campus' using errcode='42501';
    end if;
    insert into genesis_private.pastoral_equipe(campus_id,pessoa_id,papel,autor)
      values(campus,pessoa,papel,genesis_private.ator()) on conflict do nothing returning designacao_id into id;
    if id is null then raise exception 'Designação já ativa' using errcode='22023'; end if;
  else
    update genesis_private.pastoral_equipe e set fim_em=statement_timestamp(),encerrado_por=genesis_private.ator()
      where e.campus_id=campus and e.pessoa_id=pessoa and e.papel=pastoral_designar.papel and e.fim_em is null
      returning designacao_id into id;
    if id is null then raise exception 'Designação ativa não encontrada' using errcode='22023'; end if;
  end if;
  perform genesis_private.auditar('pastoral_designar',op,cmd,'pastoral_equipe',id,campus,null);
  return id;
end $$;

-- A15-06/A15-10: pastores, presbíteros e equipe pastoral registram o acolhimento com a mesma ferramenta do Connect.
create or replace function public.connect_acolher(op uuid, campus uuid, ficha jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare p uuid:=genesis_private.connect_pessoa(); papel text:=genesis_private.connect_papel(campus,p);
  pastorais text[]:=genesis_private.pastoral_papeis(campus,p); id uuid;
  nome_normal text:=regexp_replace(btrim(ficha->>'nome'),'[[:space:]]+',' ','g');
  cel text:=regexp_replace(ficha->>'telefone','[^0-9]','','g');
  nascimento_local date:=(ficha->>'nascimento')::date;
  canal text:=ficha->>'canal';
  cmd jsonb:=jsonb_build_array(campus,ficha);
begin
  if p is null or (papel is null and cardinality(pastorais)=0) then raise exception 'Acolhimento indisponível' using errcode='42501'; end if;
  if canal is null or canal not in ('recepcao','sala_pastoral','connect','outro')
    or jsonb_typeof(ficha->'primeira_visita') is distinct from 'boolean'
    or nascimento_local is null or nascimento_local<date '1900-01-01'
    or nascimento_local>(select (statement_timestamp() at time zone c.fuso_iana)::date from public.campus c where c.campus_id=campus) then
    raise exception 'Verifique data, origem e primeira visita' using errcode='22023';
  end if;
  id:=genesis_private.iniciar('connect_acolher',op,cmd);
  if id is not null then return op; end if;
  insert into genesis_private.connect_contatos(campus_id,nome,sexo,nascimento,telefone,cidade,bairro,classificacao,intencao)
  values(campus,nome_normal,ficha->>'sexo',nascimento_local,cel,btrim(ficha->>'cidade'),btrim(ficha->>'bairro'),ficha->>'classificacao',ficha->>'intencao')
  on conflict (campus_id,lower(nome),nascimento,telefone) do nothing returning contato_id into id;
  if id is null then
    select c.contato_id into strict id from genesis_private.connect_contatos c where c.campus_id=campus
      and lower(c.nome)=lower(nome_normal) and c.nascimento=nascimento_local and c.telefone=cel;
  end if;
  insert into genesis_private.connect_historico(contato_id,tipo,autor,dados)
    values(id,'acolhimento',genesis_private.ator(),jsonb_build_object('canal',canal,'primeira_visita',ficha->'primeira_visita',
      'classificacao_informada',ficha->>'classificacao','intencao_informada',ficha->>'intencao',
      'atuacao',case when papel is not null then 'connect' else 'equipe_pastoral' end));
  perform genesis_private.auditar('connect_acolher',op,cmd,'connect_contato',id,campus,null);
  -- O operador não recebe identificadores de contatos de outros integrantes.
  return op;
end $$;

-- Painel da equipe: fila de interessados, cafés e convites. Cuidado pastoral só aos autorizados.
create or replace function public.pastoral_painel(campus uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare p uuid:=genesis_private.connect_pessoa(); papeis text[]:=genesis_private.pastoral_papeis(campus,p);
  admin boolean:=genesis_private.pessoas_admin(campus); gestor boolean; fuso_campus text;
begin
  if p is null or (cardinality(papeis)=0 and not admin) then raise exception 'Equipe Pastoral indisponível' using errcode='42501'; end if;
  gestor:='responsavel'=any(papeis) or admin;
  select c.fuso_iana into strict fuso_campus from public.campus c where c.campus_id=campus;
  return jsonb_build_object('papeis',to_jsonb(papeis),'admin',admin,'gestor',gestor,'fuso',fuso_campus,
    'equipe',coalesce((select jsonb_agg(jsonb_build_object('pessoa',e.pessoa_id,'nome',x.nome,'papel',e.papel,'inicio',e.inicio_em) order by x.nome,e.papel)
      from genesis_private.pastoral_equipe e join public.pessoas x using(pessoa_id)
      where gestor and e.campus_id=campus and e.fim_em is null),'[]'::jsonb),
    'fila',case when gestor then coalesce((select jsonb_agg(jsonb_build_object(
        'contato_id',c.contato_id,'nome',c.nome,'telefone',c.telefone,'cidade',c.cidade,'bairro',c.bairro,
        'classificacao',c.classificacao,'recebido_em',c.recebido_em,'encerrado_em',c.encerrado_em,'motivo',c.motivo,
        'responsavel_connect',r.nome,
        'acolhido_por',(select px.nome from genesis_private.connect_historico h join genesis_private.usuarios u on u.usuario_id=h.autor
          join public.pessoas px on px.pessoa_id=u.pessoa_id where h.contato_id=c.contato_id and h.tipo='acolhimento' order by h.registrado_em limit 1),
        'origem',(select h.dados->>'canal' from genesis_private.connect_historico h where h.contato_id=c.contato_id and h.tipo='acolhimento' order by h.registrado_em limit 1),
        'cafe',(select v.estado from genesis_private.pastoral_convites v join genesis_private.pastoral_cafes f using(cafe_id)
          where v.contato_id=c.contato_id and f.cancelado_em is null order by v.atualizado_em desc limit 1),
        'trilha',exists(select 1 from genesis_private.connect_historico h where h.contato_id=c.contato_id and h.tipo='trilha')
      ) order by c.recebido_em desc)
      from genesis_private.connect_contatos c left join public.pessoas r on r.pessoa_id=c.responsavel
      where c.campus_id=campus and c.intencao='integrar'
        and (c.encerrado_em is null or c.encerrado_em>statement_timestamp()-interval '90 days')),'[]'::jsonb) else '[]'::jsonb end,
    'cafes',case when gestor then coalesce((select jsonb_agg(jsonb_build_object('cafe_id',f.cafe_id,'titulo',a.titulo,'inicio',a.inicio_local,'fim',a.fim_local,
        'cancelado',f.cancelado_em is not null,'iniciado',a.inicio_local<=(statement_timestamp() at time zone fuso_campus),
        'convites',coalesce((select jsonb_agg(jsonb_build_object('contato_id',v.contato_id,'nome',c.nome,'estado',v.estado) order by c.nome)
          from genesis_private.pastoral_convites v join genesis_private.connect_contatos c using(contato_id) where v.cafe_id=f.cafe_id),'[]'::jsonb)
      ) order by a.inicio_local desc)
      from genesis_private.pastoral_cafes f join genesis_private.agenda_atividades a using(atividade_id)
      where f.campus_id=campus and a.inicio_local>(statement_timestamp() at time zone fuso_campus)-interval '180 days'),'[]'::jsonb) else '[]'::jsonb end,
    'cuidados',coalesce((select jsonb_agg(jsonb_build_object('caso_id',k.caso_id,'contato',c.nome,'telefone',c.telefone,'motivo',k.motivo,'estado',k.estado,
        'atribuido',k.atribuido,'atribuido_nome',ap.nome,'aberto_em',k.aberto_em,'versao',k.versao,
        'registros',coalesce((select jsonb_agg(jsonb_build_object('tipo',g.tipo,'texto',g.texto,'em',g.registrado_em,'autor',gp.nome) order by g.registrado_em)
          from genesis_private.pastoral_cuidado_registros g join genesis_private.usuarios gu on gu.usuario_id=g.autor
          join public.pessoas gp on gp.pessoa_id=gu.pessoa_id where g.caso_id=k.caso_id),'[]'::jsonb)
      ) order by k.estado='encerrado',k.aberto_em desc)
      from genesis_private.pastoral_cuidados k join genesis_private.connect_contatos c using(contato_id) left join public.pessoas ap on ap.pessoa_id=k.atribuido
      where k.campus_id=campus and ('responsavel'=any(papeis) or (k.atribuido=p and cardinality(papeis)>0))),'[]'::jsonb),
    'atendentes',case when 'responsavel'=any(papeis) then coalesce((select jsonb_agg(distinct jsonb_build_object('pessoa',e.pessoa_id,'nome',x.nome))
      from genesis_private.pastoral_equipe e join public.pessoas x using(pessoa_id)
      where e.campus_id=campus and e.fim_em is null and e.papel in ('responsavel','pastor','presbitero')
        and genesis_private.gc_genesiano(e.pessoa_id,campus)),'[]'::jsonb) else '[]'::jsonb end);
end $$;

-- A15-11: o Café nasce como atividade única da Agenda (tipo institucional "evento"); data e horário vivem na Agenda.
create or replace function public.pastoral_cafe_criar(op uuid, campus uuid, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare id uuid; atividade uuid; tipo uuid; fuso_campus text; ini timestamp; fim timestamp; cmd jsonb:=jsonb_build_array(campus,dados);
  vis text:=coalesce(dados->>'visibilidade','gestao');
begin
  if not genesis_private.pastoral_responsavel(campus) then raise exception 'Café indisponível' using errcode='42501'; end if;
  if coalesce(dados->>'inicio','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}$'
    or coalesce(dados->>'fim','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}$'
    or vis not in ('gestao','liderancas','campus') or char_length(btrim(coalesce(dados->>'titulo','')))<3 then
    raise exception 'Informe título, data, horário e visibilidade' using errcode='22023';
  end if;
  id:=genesis_private.iniciar('pastoral_cafe_criar',op,cmd);
  if id is not null then return id; end if;
  select c.fuso_iana into strict fuso_campus from public.campus c where c.campus_id=campus;
  ini:=(dados->>'inicio')::timestamp; fim:=(dados->>'fim')::timestamp;
  if (ini at time zone fuso_campus) at time zone fuso_campus<>ini or (fim at time zone fuso_campus) at time zone fuso_campus<>fim
    or fim<=ini or fim-ini>interval '12 hours' then
    raise exception 'Selecione um horário válido no fuso do campus' using errcode='22023';
  end if;
  select t.tipo_id into tipo from genesis_private.agenda_tipos t where t.campus_id=campus and t.referencia='evento' and t.ativo;
  if tipo is null then raise exception 'Tipo Eventos inativo na Agenda deste campus' using errcode='22023'; end if;
  insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,fuso,frequencia,intervalo,estado,visibilidade,autor)
    values(campus,tipo,left(btrim(dados->>'titulo'),140),left(btrim(coalesce(dados->>'descricao','')),1500),'presencial',ini,fim,fuso_campus,'unica',1,'confirmada',vis,genesis_private.ator())
    returning atividade_id into atividade;
  insert into genesis_private.pastoral_cafes(campus_id,atividade_id,autor) values(campus,atividade,genesis_private.ator()) returning cafe_id into id;
  perform genesis_private.auditar('agenda_criar_atividade',op,cmd,'agenda_atividade',atividade,campus,null);
  perform genesis_private.auditar('pastoral_cafe_criar',op,cmd,'pastoral_cafe',id,campus,null);
  return id;
end $$;

create or replace function public.pastoral_cafe_cancelar(op uuid, campus uuid, cafe uuid) returns uuid
language plpgsql security definer set search_path to '' as $$
declare id uuid; atividade uuid; cmd jsonb:=jsonb_build_array(campus,cafe);
begin
  if not genesis_private.pastoral_responsavel(campus) then raise exception 'Café indisponível' using errcode='42501'; end if;
  id:=genesis_private.iniciar('pastoral_cafe_cancelar',op,cmd);
  if id is not null then return id; end if;
  update genesis_private.pastoral_cafes f set cancelado_em=statement_timestamp()
    where f.cafe_id=cafe and f.campus_id=campus and f.cancelado_em is null returning f.cafe_id,f.atividade_id into id,atividade;
  if id is null then raise exception 'Café não encontrado ou já cancelado' using errcode='22023'; end if;
  update genesis_private.agenda_atividades a set estado='cancelada' where a.atividade_id=atividade;
  perform genesis_private.auditar('pastoral_cafe_cancelar',op,cmd,'pastoral_cafe',id,campus,null);
  return id;
end $$;

-- Convites: contatos do Connect no campus. Participação e ausência entram no histórico, sem bloquear nada.
create or replace function public.pastoral_convidar(op uuid, campus uuid, cafe uuid, contatos uuid[]) returns integer
language plpgsql security definer set search_path to '' as $$
declare total integer; cmd jsonb:=jsonb_build_array(campus,cafe,contatos);
begin
  if not genesis_private.pastoral_responsavel(campus) then raise exception 'Café indisponível' using errcode='42501'; end if;
  if contatos is null or cardinality(contatos) not between 1 and 200 then raise exception 'Selecione de 1 a 200 contatos' using errcode='22023'; end if;
  if genesis_private.iniciar('pastoral_convidar',op,cmd) is not null then return 0; end if;
  if not exists(select 1 from genesis_private.pastoral_cafes f join genesis_private.agenda_atividades a using(atividade_id)
    join public.campus c on c.campus_id=f.campus_id
    where f.cafe_id=cafe and f.campus_id=campus and f.cancelado_em is null and a.fim_local>(statement_timestamp() at time zone c.fuso_iana)) then
    raise exception 'Café encerrado ou indisponível' using errcode='22023';
  end if;
  if exists(select 1 from unnest(contatos) x where not exists(select 1 from genesis_private.connect_contatos c where c.contato_id=x and c.campus_id=campus)) then
    raise exception 'Contato fora do campus' using errcode='42501';
  end if;
  with novos as (
    insert into genesis_private.pastoral_convites(cafe_id,contato_id,atualizado_por)
    select cafe,x,genesis_private.ator() from (select distinct unnest(contatos) x) s
    on conflict do nothing returning contato_id)
  , hist as (insert into genesis_private.connect_historico(contato_id,tipo,autor,dados)
    select n.contato_id,'cafe',genesis_private.ator(),jsonb_build_object('cafe',cafe,'estado','convidado') from novos n returning 1)
  select count(*) into total from hist;
  perform genesis_private.auditar('pastoral_convidar',op,cmd,'pastoral_cafe',cafe,campus,null);
  return total;
end $$;

create or replace function public.pastoral_convite(op uuid, campus uuid, cafe uuid, contato uuid, estado text) returns uuid
language plpgsql security definer set search_path to '' as $$
declare iniciado boolean; achou uuid; cmd jsonb:=jsonb_build_array(campus,cafe,contato,estado);
begin
  if not genesis_private.pastoral_responsavel(campus) then raise exception 'Café indisponível' using errcode='42501'; end if;
  if estado is null or estado not in ('convidado','confirmado','recusou','presente','ausente') then raise exception 'Situação inválida' using errcode='22023'; end if;
  if genesis_private.iniciar('pastoral_convite',op,cmd) is not null then return cafe; end if;
  select a.inicio_local<=(statement_timestamp() at time zone c.fuso_iana) into iniciado
    from genesis_private.pastoral_cafes f join genesis_private.agenda_atividades a using(atividade_id) join public.campus c on c.campus_id=f.campus_id
    where f.cafe_id=cafe and f.campus_id=campus and f.cancelado_em is null;
  if iniciado is null then raise exception 'Café indisponível' using errcode='22023'; end if;
  if estado in ('presente','ausente') and not iniciado then raise exception 'Presença só após o início do café' using errcode='22023'; end if;
  update genesis_private.pastoral_convites v set estado=pastoral_convite.estado,atualizado_em=statement_timestamp(),atualizado_por=genesis_private.ator()
    where v.cafe_id=cafe and v.contato_id=contato returning v.contato_id into achou;
  if achou is null then raise exception 'Convite não encontrado' using errcode='22023'; end if;
  insert into genesis_private.connect_historico(contato_id,tipo,autor,dados)
    values(contato,'cafe',genesis_private.ator(),jsonb_build_object('cafe',cafe,'estado',estado));
  perform genesis_private.auditar('pastoral_convite',op,cmd,'pastoral_cafe',cafe,campus,null);
  return cafe;
end $$;

-- Encaminhamento à Trilha: registro no histórico; a equipe não controla o ministério Trilha.
create or replace function public.pastoral_trilha(op uuid, campus uuid, contato uuid) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,contato);
begin
  if not genesis_private.pastoral_responsavel(campus) then raise exception 'Encaminhamento indisponível' using errcode='42501'; end if;
  if genesis_private.iniciar('pastoral_trilha',op,cmd) is not null then return contato; end if;
  if not exists(select 1 from genesis_private.connect_contatos c where c.contato_id=contato and c.campus_id=campus) then
    raise exception 'Contato fora do campus' using errcode='42501';
  end if;
  if exists(select 1 from genesis_private.connect_historico h where h.contato_id=contato and h.tipo='trilha') then
    raise exception 'Contato já encaminhado à Trilha' using errcode='22023';
  end if;
  insert into genesis_private.connect_historico(contato_id,tipo,autor,dados)
    values(contato,'trilha',genesis_private.ator(),jsonb_build_object('situacao','encaminhado'));
  perform genesis_private.auditar('pastoral_trilha',op,cmd,'connect_contato',contato,campus,null);
  return contato;
end $$;

-- Cuidado pastoral: Connect (responsável do contato ou liderança) e equipe pastoral solicitam; só autorizados leem.
create or replace function public.pastoral_cuidado_solicitar(op uuid, campus uuid, contato uuid, motivo text) returns uuid
language plpgsql security definer set search_path to '' as $$
declare p uuid:=genesis_private.connect_pessoa(); papel text:=genesis_private.connect_papel(campus,p); id uuid;
  cmd jsonb:=jsonb_build_array(campus,contato,motivo); alvo genesis_private.connect_contatos;
begin
  if p is null then raise exception 'Encaminhamento indisponível' using errcode='42501'; end if;
  select * into alvo from genesis_private.connect_contatos c where c.contato_id=contato and c.campus_id=campus;
  if not found or not (papel in ('lider','auxiliar') or (papel='integrante' and alvo.responsavel=p)
    or cardinality(genesis_private.pastoral_papeis(campus,p))>0) then
    raise exception 'Encaminhamento indisponível' using errcode='42501';
  end if;
  if motivo is null or char_length(btrim(motivo)) not between 3 and 1000 then raise exception 'Descreva o motivo (3 a 1000 caracteres)' using errcode='22023'; end if;
  id:=genesis_private.iniciar('pastoral_cuidado_solicitar',op,cmd);
  if id is not null then return id; end if;
  insert into genesis_private.pastoral_cuidados(campus_id,contato_id,solicitante,motivo)
    values(campus,contato,genesis_private.ator(),btrim(motivo)) returning caso_id into id;
  perform genesis_private.auditar('pastoral_cuidado_solicitar',op,cmd,'pastoral_cuidado',id,campus,null);
  return id;
end $$;

create or replace function public.pastoral_cuidado_atualizar(op uuid, campus uuid, caso uuid, versao integer, acao text, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare p uuid:=genesis_private.connect_pessoa(); papeis text[]:=genesis_private.pastoral_papeis(campus,p);
  k genesis_private.pastoral_cuidados; cmd jsonb:=jsonb_build_array(campus,caso,versao,acao,dados); alvo uuid; texto text:=nullif(btrim(dados->>'texto'),'');
begin
  if p is null or cardinality(papeis)=0 then raise exception 'Cuidado pastoral indisponível' using errcode='42501'; end if;
  select * into k from genesis_private.pastoral_cuidados c where c.caso_id=caso and c.campus_id=campus for update;
  if not found or not ('responsavel'=any(papeis) or k.atribuido=p) then raise exception 'Cuidado pastoral indisponível' using errcode='42501'; end if;
  if genesis_private.iniciar('pastoral_cuidado_atualizar',op,cmd) is not null then return caso; end if;
  if k.versao<>versao then raise exception 'O caso foi alterado por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
  if acao='atribuir' then
    alvo:=(dados->>'pessoa')::uuid;
    if not 'responsavel'=any(papeis) then raise exception 'Somente responsáveis atribuem casos' using errcode='42501'; end if;
    if alvo is null or not (genesis_private.pastoral_papeis(campus,alvo) && array['responsavel','pastor','presbitero']) then
      raise exception 'Atribua a um responsável, pastor ou presbítero do campus' using errcode='22023';
    end if;
    update genesis_private.pastoral_cuidados c set atribuido=alvo,estado=case when c.estado='aberto' then 'em_atendimento' else c.estado end,versao=c.versao+1 where c.caso_id=caso;
    insert into genesis_private.pastoral_cuidado_registros(caso_id,autor,tipo,texto) values(caso,genesis_private.ator(),'atribuicao',null);
  elsif acao='nota' then
    if texto is null or char_length(texto)>2000 then raise exception 'Escreva a anotação (até 2000 caracteres)' using errcode='22023'; end if;
    update genesis_private.pastoral_cuidados c set versao=c.versao+1 where c.caso_id=caso;
    insert into genesis_private.pastoral_cuidado_registros(caso_id,autor,tipo,texto) values(caso,genesis_private.ator(),'nota',texto);
  elsif acao='encerrar' then
    if k.estado='encerrado' then raise exception 'Caso já encerrado' using errcode='22023'; end if;
    update genesis_private.pastoral_cuidados c set estado='encerrado',encerrado_em=statement_timestamp(),versao=c.versao+1 where c.caso_id=caso;
    insert into genesis_private.pastoral_cuidado_registros(caso_id,autor,tipo,texto) values(caso,genesis_private.ator(),'encerramento',texto);
  elsif acao='reabrir' then
    if k.estado<>'encerrado' then raise exception 'Caso não está encerrado' using errcode='22023'; end if;
    update genesis_private.pastoral_cuidados c set estado=case when c.atribuido is null then 'aberto' else 'em_atendimento' end,encerrado_em=null,versao=c.versao+1 where c.caso_id=caso;
    insert into genesis_private.pastoral_cuidado_registros(caso_id,autor,tipo,texto) values(caso,genesis_private.ator(),'reabertura',texto);
  else
    raise exception 'Ação inválida' using errcode='22023';
  end if;
  perform genesis_private.auditar('pastoral_cuidado_atualizar',op,cmd,'pastoral_cuidado',caso,campus,null);
  return caso;
end $$;

revoke all on function genesis_private.pastoral_papeis(uuid,uuid),genesis_private.pastoral_responsavel(uuid) from public,anon,authenticated;
revoke all on function public.pastoral_contexto(),public.pastoral_designar(uuid,uuid,uuid,text,boolean),public.connect_acolher(uuid,uuid,jsonb),
  public.pastoral_painel(uuid),public.pastoral_cafe_criar(uuid,uuid,jsonb),public.pastoral_cafe_cancelar(uuid,uuid,uuid),
  public.pastoral_convidar(uuid,uuid,uuid,uuid[]),public.pastoral_convite(uuid,uuid,uuid,uuid,text),public.pastoral_trilha(uuid,uuid,uuid),
  public.pastoral_cuidado_solicitar(uuid,uuid,uuid,text),public.pastoral_cuidado_atualizar(uuid,uuid,uuid,integer,text,jsonb) from public,anon;
grant execute on function public.pastoral_contexto(),public.pastoral_designar(uuid,uuid,uuid,text,boolean),public.connect_acolher(uuid,uuid,jsonb),
  public.pastoral_painel(uuid),public.pastoral_cafe_criar(uuid,uuid,jsonb),public.pastoral_cafe_cancelar(uuid,uuid,uuid),
  public.pastoral_convidar(uuid,uuid,uuid,uuid[]),public.pastoral_convite(uuid,uuid,uuid,uuid,text),public.pastoral_trilha(uuid,uuid,uuid),
  public.pastoral_cuidado_solicitar(uuid,uuid,uuid,text),public.pastoral_cuidado_atualizar(uuid,uuid,uuid,integer,text,jsonb) to authenticated;

insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
select v.codigo,v.processo,v.alteracao,'Adendo 15 · Equipe Pastoral','0.5.8-rc.3','0.5.8-rc.4','A designar',date '2026-12-05'
from (values
  ('pastoral-acolhimento','Acolhimento na Sala Pastoral','Pastores, presbíteros e equipe pastoral designados registram o acolhimento na ferramenta do Connect; fila de interessados para os responsáveis.'),
  ('pastoral-cafe','Café de Recepção','Café criado como atividade da Agenda; convites, confirmações e presenças no histórico, sem pré-requisito para a Trilha.'),
  ('pastoral-cuidado','Cuidado pastoral','Encaminhamento confidencial do Connect ou da equipe; leitura restrita a responsáveis e ao atendente atribuído.')
) v(codigo,processo,alteracao)
where not exists(select 1 from genesis_private.impactos_processos i where i.regra_codigo=v.codigo and i.nova_versao='0.5.8-rc.4');
