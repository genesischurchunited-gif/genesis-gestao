-- A15-12, A15-13, A15-14 · Motor institucional de Cursos e Inscrições (Etapa 04).
-- Auditoria do esquema (A15-22): não havia cursos, turmas, aulas nem liderança de ministério por campus.
-- Reutiliza: catálogo (componentes_institucionais → eixos), campus, pessoas, cadastro_pessoal (WhatsApp),
-- connect_contatos (contato inicial), Agenda (tipo institucional "formacao") e eventos_auditoria.
-- Sem cobrança, sem lista de espera, sem link público (aguarda aviso de privacidade A01 §30), sem medalhas.

-- Liderança ministerial por campus e componente do catálogo (A01: liderança compartilhada; histórico).
create table genesis_private.ministerio_liderancas (
  designacao_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  componente_id uuid not null references public.componentes_institucionais(componente_id),
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  inicio_em timestamptz not null default statement_timestamp(),
  fim_em timestamptz,
  autor uuid not null references genesis_private.usuarios(usuario_id),
  encerrado_por uuid references genesis_private.usuarios(usuario_id),
  check (fim_em is null or fim_em>=inicio_em)
);
create unique index ministerio_liderancas_ativa on genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id) where fim_em is null;
alter table genesis_private.ministerio_liderancas enable row level security;
revoke all on genesis_private.ministerio_liderancas from public,anon,authenticated,service_role;

-- Catálogo único de cursos, ligado a um ministério do catálogo (e, por ele, ao eixo).
create table genesis_private.cursos (
  curso_id uuid primary key default gen_random_uuid(),
  componente_id uuid not null references public.componentes_institucionais(componente_id),
  titulo text not null check (char_length(btrim(titulo)) between 3 and 120),
  descricao text not null default '' check (char_length(descricao)<=2000),
  permite_reposicao boolean not null default false,
  ativo boolean not null default true,
  criado_por uuid not null references genesis_private.usuarios(usuario_id),
  criado_em timestamptz not null default statement_timestamp(),
  versao integer not null default 1
);
create unique index cursos_titulo on genesis_private.cursos(componente_id,lower(btrim(titulo)));
alter table genesis_private.cursos enable row level security;
revoke all on genesis_private.cursos from public,anon,authenticated,service_role;

-- Edição (turma) por campus. Identificação livre; o identificador interno é o UUID e o código do QR.
create table genesis_private.curso_edicoes (
  edicao_id uuid primary key default gen_random_uuid(),
  curso_id uuid not null references genesis_private.cursos(curso_id),
  campus_id uuid not null references public.campus(campus_id),
  identificacao text not null check (char_length(btrim(identificacao)) between 1 and 80),
  numero integer check (numero between 1 and 9999),
  codigo text not null unique default replace(gen_random_uuid()::text,'-',''),
  publico text not null default 'genesianos' check (publico in ('genesianos','externo')),
  limite integer not null check (limite between 1 and 5000),
  inscricao_inicio timestamptz,
  inscricao_fim timestamptz,
  situacao text not null default 'planejada' check (situacao in ('planejada','aberta','fechada','concluida','cancelada')),
  origem_edicao_id uuid references genesis_private.curso_edicoes(edicao_id),
  criado_por uuid not null references genesis_private.usuarios(usuario_id),
  criado_em timestamptz not null default statement_timestamp(),
  versao integer not null default 1,
  check (inscricao_inicio is null or inscricao_fim is null or inscricao_fim>inscricao_inicio)
);
create unique index curso_edicoes_identificacao on genesis_private.curso_edicoes(curso_id,campus_id,lower(btrim(identificacao)));
alter table genesis_private.curso_edicoes enable row level security;
revoke all on genesis_private.curso_edicoes from public,anon,authenticated,service_role;

-- Aulas da edição. "chave" identifica a mesma aula curricular entre edições (copiada na importação);
-- equivalência entre aulas diferentes não é presumida. Data, horário e visibilidade vivem na Agenda.
create table genesis_private.curso_aulas (
  aula_id uuid primary key default gen_random_uuid(),
  edicao_id uuid not null references genesis_private.curso_edicoes(edicao_id),
  ordem smallint not null check (ordem between 1 and 200),
  titulo text not null check (char_length(btrim(titulo)) between 2 and 140),
  chave uuid not null default gen_random_uuid(),
  local text not null default '' check (char_length(local)<=160),
  atividade_id uuid unique references genesis_private.agenda_atividades(atividade_id),
  removida_em timestamptz,
  removida_por uuid references genesis_private.usuarios(usuario_id),
  versao integer not null default 1
);
create index curso_aulas_edicao on genesis_private.curso_aulas(edicao_id);
create unique index curso_aulas_chave on genesis_private.curso_aulas(edicao_id,chave) where removida_em is null;
alter table genesis_private.curso_aulas enable row level security;
revoke all on genesis_private.curso_aulas from public,anon,authenticated,service_role;

-- Atuações (A15-14): designação e atuação efetiva registradas separadamente; sem pontuação ou medalha.
create table genesis_private.curso_atuacoes (
  atuacao_id uuid primary key default gen_random_uuid(),
  edicao_id uuid not null references genesis_private.curso_edicoes(edicao_id),
  aula_id uuid references genesis_private.curso_aulas(aula_id),
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  funcao text not null check (funcao in ('coordenador','adjunto','professor','monitor')),
  designado_em timestamptz not null default statement_timestamp(),
  designado_por uuid not null references genesis_private.usuarios(usuario_id),
  removido_em timestamptz,
  removido_por uuid references genesis_private.usuarios(usuario_id),
  efetiva_em timestamptz,
  efetiva_por uuid references genesis_private.usuarios(usuario_id),
  check ((funcao in ('coordenador','adjunto'))=(aula_id is null))
);
create unique index curso_atuacoes_coordenacao on genesis_private.curso_atuacoes(edicao_id,funcao) where removido_em is null and aula_id is null;
create unique index curso_atuacoes_aula on genesis_private.curso_atuacoes(aula_id,pessoa_id,funcao) where removido_em is null and aula_id is not null;
alter table genesis_private.curso_atuacoes enable row level security;
revoke all on genesis_private.curso_atuacoes from public,anon,authenticated,service_role;

-- Inscrições por turma (não por aula). Celular obrigatório. Pessoa ou contato inicial do Connect, nunca os dois.
create table genesis_private.curso_inscricoes (
  inscricao_id uuid primary key default gen_random_uuid(),
  edicao_id uuid not null references genesis_private.curso_edicoes(edicao_id),
  pessoa_id uuid references public.pessoas(pessoa_id),
  contato_id uuid references genesis_private.connect_contatos(contato_id),
  telefone text not null check (telefone ~ '^[0-9]{8,15}$'),
  origem text not null check (origem in ('proprio','lideranca')),
  situacao text not null default 'ativa' check (situacao in ('ativa','cancelada')),
  criado_em timestamptz not null default statement_timestamp(),
  criado_por uuid not null references genesis_private.usuarios(usuario_id),
  cancelado_em timestamptz,
  cancelado_por uuid references genesis_private.usuarios(usuario_id),
  check (num_nonnulls(pessoa_id,contato_id)=1),
  check ((situacao='cancelada')=(cancelado_em is not null))
);
create unique index curso_inscricoes_pessoa on genesis_private.curso_inscricoes(edicao_id,pessoa_id) where situacao='ativa' and pessoa_id is not null;
create unique index curso_inscricoes_contato on genesis_private.curso_inscricoes(edicao_id,contato_id) where situacao='ativa' and contato_id is not null;
alter table genesis_private.curso_inscricoes enable row level security;
revoke all on genesis_private.curso_inscricoes from public,anon,authenticated,service_role;

-- Presença por aula. Única por participante e aula (sem dupla contagem), com responsável e data.
create table genesis_private.curso_presencas (
  presenca_id uuid primary key default gen_random_uuid(),
  aula_id uuid not null references genesis_private.curso_aulas(aula_id),
  inscricao_id uuid not null references genesis_private.curso_inscricoes(inscricao_id),
  pessoa_id uuid references public.pessoas(pessoa_id),
  contato_id uuid references genesis_private.connect_contatos(contato_id),
  reposicao boolean not null,
  registrado_por uuid not null references genesis_private.usuarios(usuario_id),
  registrado_em timestamptz not null default statement_timestamp(),
  check (num_nonnulls(pessoa_id,contato_id)=1)
);
create unique index curso_presencas_pessoa on genesis_private.curso_presencas(aula_id,pessoa_id) where pessoa_id is not null;
create unique index curso_presencas_contato on genesis_private.curso_presencas(aula_id,contato_id) where contato_id is not null;
alter table genesis_private.curso_presencas enable row level security;
revoke all on genesis_private.curso_presencas from public,anon,authenticated,service_role;

-- Histórico das edições (versionamento de aulas e mudanças de situação), com antes/depois.
create table genesis_private.curso_historico (
  evento_id uuid primary key default gen_random_uuid(),
  edicao_id uuid references genesis_private.curso_edicoes(edicao_id),
  curso_id uuid not null references genesis_private.cursos(curso_id),
  evento text not null,
  antes jsonb,
  depois jsonb,
  autor uuid not null references genesis_private.usuarios(usuario_id),
  em timestamptz not null default statement_timestamp()
);
create index curso_historico_edicao on genesis_private.curso_historico(edicao_id,em desc);
alter table genesis_private.curso_historico enable row level security;
revoke all on genesis_private.curso_historico from public,anon,authenticated,service_role;

-- ===== Auxiliares =====

-- Pessoa do usuário com sessão válida, em qualquer modo (inscrição própria no Modo Genesiano).
create or replace function genesis_private.curso_pessoa() returns uuid
language sql stable security definer set search_path to '' as $$
  select u.pessoa_id from genesis_private.usuarios u
  join auth.sessions s on s.user_id=auth.uid() and s.id::text=auth.jwt()->>'session_id'
  where u.usuario_id=genesis_private.ator() and u.ativo
    and (s.not_after is null or s.not_after>statement_timestamp())
$$;

create or replace function genesis_private.curso_lider(campus uuid, componente uuid) returns boolean
language sql stable security definer set search_path to '' as $$
  select genesis_private.connect_pessoa() is not null
    and exists(select 1 from genesis_private.ministerio_liderancas l join public.campus c on c.campus_id=l.campus_id and c.ativo
      where l.campus_id=campus and l.componente_id=componente and l.pessoa_id=genesis_private.connect_pessoa()
        and l.fim_em is null and l.inicio_em<=statement_timestamp())
    and genesis_private.gc_genesiano(genesis_private.connect_pessoa(),campus)
$$;

-- Quem designa a liderança ministerial: administrador do campus ou líder local do eixo do componente (A01).
create or replace function genesis_private.curso_designador(campus uuid, componente uuid) returns boolean
language sql stable security definer set search_path to '' as $$
  select genesis_private.connect_pessoa() is not null and (
    genesis_private.pessoas_admin(campus) or exists(
      select 1 from genesis_private.liderancas_eixo l
      join public.componentes_institucionais m on m.eixo_id=l.eixo_id and m.componente_id=componente
      join genesis_private.vinculos_pessoa_campus v on v.vinculo_id=l.vinculo_local_id
      where l.pessoa_id=genesis_private.connect_pessoa() and v.campus_id=campus and v.pessoa_id=l.pessoa_id
        and l.inicio_em<=statement_timestamp() and (l.fim_em is null or l.fim_em>statement_timestamp())
        and v.inicio_em<=statement_timestamp() and (v.fim_em is null or v.fim_em>statement_timestamp())))
$$;

-- Papel do ator na edição: lider (ministério), coordenacao (coordenador/adjunto) ou aula (professor/monitor).
create or replace function genesis_private.curso_papel(edicao uuid) returns text
language sql stable security definer set search_path to '' as $$
  select case
    when genesis_private.curso_lider(e.campus_id,c.componente_id) then 'lider'
    when exists(select 1 from genesis_private.curso_atuacoes a where a.edicao_id=e.edicao_id and a.aula_id is null
      and a.pessoa_id=genesis_private.connect_pessoa() and a.removido_em is null) then 'coordenacao'
    when exists(select 1 from genesis_private.curso_atuacoes a join genesis_private.curso_aulas au on au.aula_id=a.aula_id and au.removida_em is null
      where a.edicao_id=e.edicao_id and a.pessoa_id=genesis_private.connect_pessoa() and a.removido_em is null) then 'aula'
  end
  from genesis_private.curso_edicoes e
  join genesis_private.cursos c on c.curso_id=e.curso_id
  join public.campus k on k.campus_id=e.campus_id and k.ativo
  where e.edicao_id=edicao and genesis_private.connect_pessoa() is not null
$$;

create or replace function genesis_private.curso_aula_iniciada(aula uuid) returns boolean
language sql stable security definer set search_path to '' as $$
  select exists(select 1 from genesis_private.curso_aulas au join genesis_private.agenda_atividades a on a.atividade_id=au.atividade_id
    where au.aula_id=aula and a.estado<>'cancelada' and (a.inicio_local at time zone a.fuso)<=statement_timestamp())
$$;

create or replace function genesis_private.curso_local(valor text, campus uuid) returns timestamptz
language plpgsql stable security definer set search_path to '' as $$
declare fuso_campus text; t timestamp;
begin
  if valor is null or valor='' then return null; end if;
  if valor !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}$' then raise exception 'Data e horário inválidos' using errcode='22023'; end if;
  select c.fuso_iana into strict fuso_campus from public.campus c where c.campus_id=campus;
  t:=valor::timestamp;
  if (t at time zone fuso_campus) at time zone fuso_campus<>t then raise exception 'Horário inexistente no fuso do campus' using errcode='22023'; end if;
  return t at time zone fuso_campus;
end $$;

create or replace function genesis_private.curso_aula_json(au genesis_private.curso_aulas) returns jsonb
language sql stable security definer set search_path to '' as $$
  select jsonb_build_object('aula_id',au.aula_id,'ordem',au.ordem,'titulo',au.titulo,'chave',au.chave,'local',au.local,
    'versao',au.versao,'removida',au.removida_em is not null,
    'inicio',to_char(a.inicio_local,'YYYY-MM-DD"T"HH24:MI'),'fim',to_char(a.fim_local,'YYYY-MM-DD"T"HH24:MI'),
    'visibilidade',a.visibilidade,'estado',a.estado,'iniciada',genesis_private.curso_aula_iniciada(au.aula_id))
  from (select 1) x left join genesis_private.agenda_atividades a on a.atividade_id=au.atividade_id
$$;

-- ===== Liderança ministerial =====

create or replace function public.ministerio_lideranca_definir(op uuid, campus uuid, componente uuid, pessoa uuid, ativo boolean)
returns uuid language plpgsql security definer set search_path to '' as $$
declare id uuid; cmd jsonb:=jsonb_build_array(campus,componente,pessoa,ativo);
begin
  if campus is null or componente is null or not genesis_private.curso_designador(campus,componente)
    or genesis_private.connect_pessoa()=pessoa
    or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) then
    raise exception 'Designação indisponível' using errcode='42501';
  end if;
  if pessoa is null or ativo is null then raise exception 'Escolha uma designação válida' using errcode='22023'; end if;
  id:=genesis_private.iniciar('ministerio_lideranca_definir',op,cmd);
  if id is not null then return id; end if;
  if ativo then
    if not genesis_private.gc_genesiano(pessoa,campus) then raise exception 'A pessoa precisa possuir vínculo ativo neste campus' using errcode='42501'; end if;
    insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor)
      values(campus,componente,pessoa,genesis_private.ator()) on conflict do nothing returning designacao_id into id;
    if id is null then raise exception 'Liderança já ativa' using errcode='22023'; end if;
  else
    update genesis_private.ministerio_liderancas l set fim_em=statement_timestamp(),encerrado_por=genesis_private.ator()
      where l.campus_id=campus and l.componente_id=componente and l.pessoa_id=pessoa and l.fim_em is null returning designacao_id into id;
    if id is null then raise exception 'Liderança ativa não encontrada' using errcode='22023'; end if;
  end if;
  perform genesis_private.auditar('ministerio_lideranca_definir',op,cmd,'ministerio_lideranca',id,campus,null);
  return id;
end $$;

-- ===== Contexto de gestão =====

create or replace function public.cursos_contexto(campus uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare p uuid:=genesis_private.connect_pessoa(); lidera uuid[]; designa uuid[];
begin
  if p is null or campus is null or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) then return '{}'::jsonb; end if;
  select coalesce(array_agg(m.componente_id),'{}') into lidera from public.componentes_institucionais m where genesis_private.curso_lider(campus,m.componente_id);
  select coalesce(array_agg(m.componente_id),'{}') into designa from public.componentes_institucionais m where genesis_private.curso_designador(campus,m.componente_id);
  if cardinality(lidera)=0 and cardinality(designa)=0 and not exists(
    select 1 from genesis_private.curso_atuacoes a join genesis_private.curso_edicoes e using(edicao_id)
    where a.pessoa_id=p and a.removido_em is null and e.campus_id=campus and e.situacao<>'cancelada') then
    return '{}'::jsonb;
  end if;
  return jsonb_build_object(
    'componentes',coalesce((select jsonb_agg(jsonb_build_object('componente_id',m.componente_id,'nome',m.nome,'eixo',e.nome,
        'lidera',m.componente_id=any(lidera),'designa',m.componente_id=any(designa),
        'liderancas',case when m.componente_id=any(designa) or m.componente_id=any(lidera) then coalesce((
          select jsonb_agg(jsonb_build_object('pessoa_id',l.pessoa_id,'nome',pp.nome,'desde',l.inicio_em) order by pp.nome)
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
end $$;

-- ===== Catálogo =====

create or replace function public.curso_salvar(op uuid, campus uuid, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare id uuid:=nullif(dados->>'curso_id','')::uuid; atual genesis_private.cursos; componente uuid; cmd jsonb:=jsonb_build_array(campus,dados); previa uuid;
  titulo text:=btrim(coalesce(dados->>'titulo','')); descricao text:=btrim(coalesce(dados->>'descricao',''));
begin
  if id is null then componente:=nullif(dados->>'componente_id','')::uuid;
  else select * into atual from genesis_private.cursos c where c.curso_id=id; componente:=atual.componente_id; end if;
  if componente is null or not genesis_private.curso_lider(campus,componente) then raise exception 'Curso indisponível' using errcode='42501'; end if;
  if char_length(titulo) not between 3 and 120 or char_length(descricao)>2000 then raise exception 'Informe um título entre 3 e 120 caracteres' using errcode='22023'; end if;
  previa:=genesis_private.iniciar('curso_salvar',op,cmd);
  if previa is not null then return previa; end if;
  if atual.curso_id is null then
    insert into genesis_private.cursos(componente_id,titulo,descricao,permite_reposicao,criado_por)
      values(componente,titulo,descricao,coalesce((dados->>'permite_reposicao')::boolean,false),genesis_private.ator()) returning curso_id into id;
    insert into genesis_private.curso_historico(curso_id,evento,depois,autor) values(id,'curso_criado',jsonb_build_object('titulo',titulo),genesis_private.ator());
  else
    if atual.versao<>coalesce((dados->>'versao')::int,-1) then raise exception 'O curso foi alterado por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
    update genesis_private.cursos c set titulo=curso_salvar.titulo,descricao=curso_salvar.descricao,
      permite_reposicao=coalesce((dados->>'permite_reposicao')::boolean,c.permite_reposicao),ativo=coalesce((dados->>'ativo')::boolean,c.ativo),versao=c.versao+1
      where c.curso_id=id;
    insert into genesis_private.curso_historico(curso_id,evento,antes,depois,autor) values(id,'curso_alterado',
      jsonb_build_object('titulo',atual.titulo,'descricao',atual.descricao,'permite_reposicao',atual.permite_reposicao,'ativo',atual.ativo),
      jsonb_build_object('titulo',titulo,'descricao',descricao,'permite_reposicao',coalesce((dados->>'permite_reposicao')::boolean,atual.permite_reposicao),'ativo',coalesce((dados->>'ativo')::boolean,atual.ativo)),
      genesis_private.ator());
  end if;
  perform genesis_private.auditar('curso_salvar',op,cmd,'curso',id,campus,null);
  return id;
exception when unique_violation then raise exception 'Já existe um curso com este título neste ministério' using errcode='23505';
end $$;

-- Sugestão de identificação da próxima turma a partir da última persistida (editável).
create or replace function public.curso_edicao_sugestao(campus uuid, curso uuid) returns jsonb
language sql stable security definer set search_path to '' as $$
  select jsonb_build_object('numero',n,'identificacao','Turma '||n)
  from (select coalesce(max(e.numero),0)+1 n from genesis_private.curso_edicoes e where e.curso_id=curso and e.campus_id=campus) x
  where exists(select 1 from genesis_private.cursos c where c.curso_id=curso and genesis_private.curso_lider(campus,c.componente_id))
$$;

-- ===== Edições =====

create or replace function public.curso_edicao_salvar(op uuid, campus uuid, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare id uuid:=nullif(dados->>'edicao_id','')::uuid; e genesis_private.curso_edicoes; c genesis_private.cursos; origem genesis_private.curso_edicoes;
  cmd jsonb:=jsonb_build_array(campus,dados); papel text; nova text; ini timestamptz; fim timestamptz; ident text; lim int; ativos int; previa uuid;
begin
  if id is null then
    select * into c from genesis_private.cursos k where k.curso_id=nullif(dados->>'curso_id','')::uuid;
    if c.curso_id is null or not genesis_private.curso_lider(campus,c.componente_id) then raise exception 'Turma indisponível' using errcode='42501'; end if;
    if not c.ativo then raise exception 'Curso inativo' using errcode='22023'; end if;
  else
    papel:=genesis_private.curso_papel(id);
    select * into e from genesis_private.curso_edicoes k where k.edicao_id=id and k.campus_id=campus for update;
    if e.edicao_id is null or coalesce(papel,'') not in ('lider','coordenacao') then raise exception 'Turma indisponível' using errcode='42501'; end if;
  end if;
  previa:=genesis_private.iniciar('curso_edicao_salvar',op,cmd);
  if previa is not null then return previa; end if;
  ident:=btrim(coalesce(dados->>'identificacao',e.identificacao,''));
  lim:=coalesce(nullif(dados->>'limite','')::int,e.limite);
  ini:=case when dados ? 'inscricao_inicio' then genesis_private.curso_local(dados->>'inscricao_inicio',campus) else e.inscricao_inicio end;
  fim:=case when dados ? 'inscricao_fim' then genesis_private.curso_local(dados->>'inscricao_fim',campus) else e.inscricao_fim end;
  if char_length(ident) not between 1 and 80 or lim is null or lim not between 1 and 5000 or (ini is not null and fim is not null and fim<=ini)
    or coalesce(dados->>'publico',e.publico,'genesianos') not in ('genesianos','externo')
    or (dados ? 'numero' and nullif(dados->>'numero','') is not null and (dados->>'numero')::int not between 1 and 9999) then
    raise exception 'Revise identificação, limite, público e período de inscrição' using errcode='22023';
  end if;
  if id is null then
    if nullif(dados->>'importar_de','') is not null then
      select * into origem from genesis_private.curso_edicoes k where k.edicao_id=(dados->>'importar_de')::uuid and k.curso_id=c.curso_id and k.campus_id=campus;
      if origem.edicao_id is null then raise exception 'Turma de origem não encontrada neste curso e campus' using errcode='22023'; end if;
    end if;
    insert into genesis_private.curso_edicoes(curso_id,campus_id,identificacao,numero,publico,limite,inscricao_inicio,inscricao_fim,origem_edicao_id,criado_por)
      values(c.curso_id,campus,ident,nullif(dados->>'numero','')::int,coalesce(dados->>'publico','genesianos'),lim,ini,fim,origem.edicao_id,genesis_private.ator())
      returning edicao_id into id;
    if origem.edicao_id is not null then
      insert into genesis_private.curso_aulas(edicao_id,ordem,titulo,chave,local)
        select id,a.ordem,a.titulo,a.chave,a.local from genesis_private.curso_aulas a where a.edicao_id=origem.edicao_id and a.removida_em is null;
    end if;
    insert into genesis_private.curso_historico(edicao_id,curso_id,evento,depois,autor) values(id,c.curso_id,'turma_criada',
      jsonb_build_object('identificacao',ident,'limite',lim,'importada_de',origem.edicao_id),genesis_private.ator());
  else
    if e.versao<>coalesce((dados->>'versao')::int,-1) then raise exception 'A turma foi alterada por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
    nova:=coalesce(nullif(dados->>'situacao',''),e.situacao);
    if nova<>e.situacao and not (
      (e.situacao='planejada' and nova in ('aberta','cancelada')) or (e.situacao='aberta' and nova in ('fechada','cancelada'))
      or (e.situacao='fechada' and nova in ('aberta','concluida','cancelada'))) then
      raise exception 'Mudança de situação não permitida' using errcode='22023';
    end if;
    if e.situacao in ('concluida','cancelada') then raise exception 'Turma encerrada não pode ser alterada' using errcode='22023'; end if;
    select count(*) into ativos from genesis_private.curso_inscricoes i where i.edicao_id=id and i.situacao='ativa';
    if lim<ativos then raise exception 'O limite não pode ficar abaixo das % inscrições ativas',ativos using errcode='22023'; end if;
    update genesis_private.curso_edicoes k set identificacao=ident,numero=case when dados ? 'numero' then nullif(dados->>'numero','')::int else k.numero end,
      publico=coalesce(dados->>'publico',k.publico),limite=lim,inscricao_inicio=ini,inscricao_fim=fim,situacao=nova,versao=k.versao+1
      where k.edicao_id=id;
    if nova='cancelada' then
      update genesis_private.agenda_atividades a set estado='cancelada' from genesis_private.curso_aulas au
        where au.edicao_id=id and au.atividade_id=a.atividade_id and not genesis_private.curso_aula_iniciada(au.aula_id);
    end if;
    insert into genesis_private.curso_historico(edicao_id,curso_id,evento,antes,depois,autor) values(id,e.curso_id,'turma_alterada',
      jsonb_build_object('identificacao',e.identificacao,'numero',e.numero,'limite',e.limite,'publico',e.publico,'situacao',e.situacao,'inscricao_inicio',e.inscricao_inicio,'inscricao_fim',e.inscricao_fim),
      jsonb_build_object('identificacao',ident,'numero',case when dados ? 'numero' then nullif(dados->>'numero','')::int else e.numero end,'limite',lim,'publico',coalesce(dados->>'publico',e.publico),'situacao',nova,'inscricao_inicio',ini,'inscricao_fim',fim),
      genesis_private.ator());
  end if;
  perform genesis_private.auditar('curso_edicao_salvar',op,cmd,'curso_edicao',id,campus,null);
  return id;
exception when unique_violation then raise exception 'Já existe uma turma com esta identificação neste curso e campus' using errcode='23505';
end $$;

-- ===== Aulas (Agenda) =====

create or replace function public.curso_aula_salvar(op uuid, campus uuid, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare id uuid:=nullif(dados->>'aula_id','')::uuid; edicao uuid; e genesis_private.curso_edicoes; au genesis_private.curso_aulas; c genesis_private.cursos;
  cmd jsonb:=jsonb_build_array(campus,dados); previa uuid; tipo uuid; fuso_campus text; ini timestamp; fim timestamp; atividade uuid;
  vis text:=coalesce(nullif(dados->>'visibilidade',''),'campus'); titulo text:=btrim(coalesce(dados->>'titulo','')); ordem int; antes jsonb;
begin
  if id is not null then
    select * into au from genesis_private.curso_aulas a where a.aula_id=id for update;
    edicao:=au.edicao_id;
  else edicao:=nullif(dados->>'edicao_id','')::uuid; end if;
  select * into e from genesis_private.curso_edicoes k where k.edicao_id=edicao and k.campus_id=campus;
  if e.edicao_id is null or coalesce(genesis_private.curso_papel(edicao),'') not in ('lider','coordenacao') then raise exception 'Aula indisponível' using errcode='42501'; end if;
  if e.situacao in ('concluida','cancelada') or au.removida_em is not null then raise exception 'Turma ou aula encerrada' using errcode='22023'; end if;
  ordem:=coalesce(nullif(dados->>'ordem','')::int,au.ordem,(select coalesce(max(a.ordem),0)+1 from genesis_private.curso_aulas a where a.edicao_id=edicao));
  if char_length(titulo) not between 2 and 140 or ordem not between 1 and 200 or vis not in ('gestao','liderancas','campus')
    or char_length(coalesce(dados->>'local',''))>160 then
    raise exception 'Informe título, ordem, local e visibilidade válidos' using errcode='22023';
  end if;
  if (coalesce(dados->>'inicio','')='')<>(coalesce(dados->>'fim','')='') then raise exception 'Informe início e fim' using errcode='22023'; end if;
  previa:=genesis_private.iniciar('curso_aula_salvar',op,cmd);
  if previa is not null then return previa; end if;
  select * into strict c from genesis_private.cursos k where k.curso_id=e.curso_id;
  select k.fuso_iana into strict fuso_campus from public.campus k where k.campus_id=campus;
  if coalesce(dados->>'inicio','')<>'' then
    if dados->>'inicio' !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}$' or dados->>'fim' !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}$' then
      raise exception 'Data e horário inválidos' using errcode='22023';
    end if;
    ini:=(dados->>'inicio')::timestamp; fim:=(dados->>'fim')::timestamp;
    if (ini at time zone fuso_campus) at time zone fuso_campus<>ini or (fim at time zone fuso_campus) at time zone fuso_campus<>fim
      or fim<=ini or fim-ini>interval '12 hours' then
      raise exception 'Selecione um horário válido no fuso do campus' using errcode='22023';
    end if;
  end if;
  if id is not null and exists(select 1 from genesis_private.curso_presencas p where p.aula_id=id) then
    if ini is not null and ini is distinct from (select a.inicio_local from genesis_private.agenda_atividades a where a.atividade_id=au.atividade_id) then
      raise exception 'Aula com presenças registradas não pode mudar de data' using errcode='22023';
    end if;
  end if;
  if id is not null then
    if au.versao<>coalesce((dados->>'versao')::int,-1) then raise exception 'A aula foi alterada por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
    antes:=genesis_private.curso_aula_json(au);
  end if;
  atividade:=au.atividade_id;
  if ini is not null then
    if atividade is null then
      select t.tipo_id into tipo from genesis_private.agenda_tipos t where t.campus_id=campus and t.referencia='formacao' and t.ativo;
      if tipo is null then raise exception 'Tipo Formação inativo na Agenda deste campus' using errcode='22023'; end if;
      insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,fuso,frequencia,intervalo,estado,visibilidade,autor)
        values(campus,tipo,left(c.titulo||' · '||e.identificacao||' · '||curso_aula_salvar.titulo,140),left(btrim(coalesce(dados->>'local','')),1500),'presencial',ini,fim,fuso_campus,'unica',1,'confirmada',vis,genesis_private.ator())
        returning atividade_id into atividade;
      perform genesis_private.auditar('agenda_criar_atividade',op,cmd,'agenda_atividade',atividade,campus,null);
    else
      update genesis_private.agenda_atividades a set titulo=left(c.titulo||' · '||e.identificacao||' · '||curso_aula_salvar.titulo,140),descricao=left(btrim(coalesce(dados->>'local','')),1500),
        inicio_local=ini,fim_local=fim,visibilidade=vis,estado=case when a.estado='cancelada' then 'confirmada' else a.estado end
        where a.atividade_id=atividade;
    end if;
  end if;
  if id is null then
    insert into genesis_private.curso_aulas(edicao_id,ordem,titulo,local,atividade_id) values(edicao,ordem,titulo,btrim(coalesce(dados->>'local','')),atividade) returning aula_id into id;
  else
    update genesis_private.curso_aulas a set ordem=curso_aula_salvar.ordem,titulo=curso_aula_salvar.titulo,local=btrim(coalesce(dados->>'local','')),
      atividade_id=atividade,versao=a.versao+1 where a.aula_id=id;
  end if;
  select * into au from genesis_private.curso_aulas a where a.aula_id=id;
  insert into genesis_private.curso_historico(edicao_id,curso_id,evento,antes,depois,autor)
    values(edicao,e.curso_id,case when antes is null then 'aula_criada' else 'aula_alterada' end,antes,genesis_private.curso_aula_json(au),genesis_private.ator());
  perform genesis_private.auditar('curso_aula_salvar',op,cmd,'curso_aula',id,campus,null);
  return id;
end $$;

-- Remoção preserva a aula e suas presenças no histórico; a atividade futura é cancelada na Agenda.
create or replace function public.curso_aula_remover(op uuid, campus uuid, aula uuid, versao integer) returns uuid
language plpgsql security definer set search_path to '' as $$
declare au genesis_private.curso_aulas; e genesis_private.curso_edicoes; cmd jsonb:=jsonb_build_array(campus,aula,versao); previa uuid;
begin
  select * into au from genesis_private.curso_aulas a where a.aula_id=aula for update;
  select * into e from genesis_private.curso_edicoes k where k.edicao_id=au.edicao_id and k.campus_id=campus;
  if e.edicao_id is null or coalesce(genesis_private.curso_papel(e.edicao_id),'') not in ('lider','coordenacao') then raise exception 'Aula indisponível' using errcode='42501'; end if;
  previa:=genesis_private.iniciar('curso_aula_remover',op,cmd);
  if previa is not null then return previa; end if;
  if au.removida_em is not null or e.situacao in ('concluida','cancelada') then raise exception 'Aula já removida ou turma encerrada' using errcode='22023'; end if;
  if au.versao<>versao then raise exception 'A aula foi alterada por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
  if not genesis_private.curso_aula_iniciada(aula) then
    update genesis_private.agenda_atividades a set estado='cancelada' where a.atividade_id=au.atividade_id;
  end if;
  update genesis_private.curso_aulas a set removida_em=statement_timestamp(),removida_por=genesis_private.ator(),versao=a.versao+1 where a.aula_id=aula;
  update genesis_private.curso_atuacoes t set removido_em=statement_timestamp(),removido_por=genesis_private.ator()
    where t.aula_id=aula and t.removido_em is null and t.efetiva_em is null;
  insert into genesis_private.curso_historico(edicao_id,curso_id,evento,antes,autor) values(e.edicao_id,e.curso_id,'aula_removida',genesis_private.curso_aula_json(au),genesis_private.ator());
  perform genesis_private.auditar('curso_aula_remover',op,cmd,'curso_aula',aula,campus,null);
  return aula;
end $$;

-- ===== Atuações =====

create or replace function public.curso_atuacao_definir(op uuid, campus uuid, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare e genesis_private.curso_edicoes; papel text; funcao text:=dados->>'funcao'; pessoa uuid:=nullif(dados->>'pessoa_id','')::uuid;
  aula uuid:=nullif(dados->>'aula_id','')::uuid; ativo boolean:=coalesce((dados->>'ativo')::boolean,true); id uuid; cmd jsonb:=jsonb_build_array(campus,dados); previa uuid;
begin
  select * into e from genesis_private.curso_edicoes k where k.edicao_id=nullif(dados->>'edicao_id','')::uuid and k.campus_id=campus for update;
  papel:=genesis_private.curso_papel(e.edicao_id);
  if e.edicao_id is null or coalesce(papel,'') not in ('lider','coordenacao')
    or (funcao in ('coordenador','adjunto') and papel<>'lider') then raise exception 'Atuação indisponível' using errcode='42501'; end if;
  if funcao is null or funcao not in ('coordenador','adjunto','professor','monitor') or pessoa is null
    or ((funcao in ('coordenador','adjunto'))<>(aula is null))
    or (aula is not null and not exists(select 1 from genesis_private.curso_aulas a where a.aula_id=aula and a.edicao_id=e.edicao_id and a.removida_em is null)) then
    raise exception 'Escolha uma atuação válida' using errcode='22023';
  end if;
  if e.situacao='cancelada' then raise exception 'Turma cancelada' using errcode='22023'; end if;
  previa:=genesis_private.iniciar('curso_atuacao_definir',op,cmd);
  if previa is not null then return previa; end if;
  if ativo then
    if not genesis_private.gc_genesiano(pessoa,campus) then raise exception 'A pessoa precisa ser genesiana com vínculo ativo neste campus' using errcode='42501'; end if;
    if funcao in ('coordenador','adjunto') and exists(select 1 from genesis_private.curso_atuacoes t where t.edicao_id=e.edicao_id and t.aula_id is null
      and t.removido_em is null and t.pessoa_id=pessoa) then
      raise exception 'Coordenador e coordenador adjunto devem ser pessoas distintas' using errcode='22023';
    end if;
    insert into genesis_private.curso_atuacoes(edicao_id,aula_id,pessoa_id,funcao,designado_por)
      values(e.edicao_id,aula,pessoa,funcao,genesis_private.ator()) returning atuacao_id into id;
  else
    update genesis_private.curso_atuacoes t set removido_em=statement_timestamp(),removido_por=genesis_private.ator()
      where t.edicao_id=e.edicao_id and t.pessoa_id=pessoa and t.funcao=curso_atuacao_definir.funcao and t.aula_id is not distinct from aula and t.removido_em is null
      returning atuacao_id into id;
    if id is null then raise exception 'Atuação ativa não encontrada' using errcode='22023'; end if;
  end if;
  insert into genesis_private.curso_historico(edicao_id,curso_id,evento,depois,autor) values(e.edicao_id,e.curso_id,
    case when ativo then 'atuacao_designada' else 'atuacao_removida' end,jsonb_build_object('pessoa_id',pessoa,'funcao',funcao,'aula_id',aula),genesis_private.ator());
  perform genesis_private.auditar('curso_atuacao_definir',op,cmd,'curso_atuacao',id,campus,null);
  return id;
exception when unique_violation then raise exception 'Atuação já designada' using errcode='23505';
end $$;

-- Atuação efetiva (A15-14): registrada à parte da designação, após o início da aula (ou de alguma aula da turma).
create or replace function public.curso_atuacao_efetivar(op uuid, campus uuid, atuacao uuid) returns uuid
language plpgsql security definer set search_path to '' as $$
declare t genesis_private.curso_atuacoes; e genesis_private.curso_edicoes; cmd jsonb:=jsonb_build_array(campus,atuacao); previa uuid;
begin
  select * into t from genesis_private.curso_atuacoes a where a.atuacao_id=atuacao for update;
  select * into e from genesis_private.curso_edicoes k where k.edicao_id=t.edicao_id and k.campus_id=campus;
  if e.edicao_id is null or coalesce(genesis_private.curso_papel(e.edicao_id),'') not in ('lider','coordenacao')
    or t.pessoa_id=genesis_private.connect_pessoa() then raise exception 'Confirmação indisponível' using errcode='42501'; end if;
  previa:=genesis_private.iniciar('curso_atuacao_efetivar',op,cmd);
  if previa is not null then return previa; end if;
  if t.removido_em is not null or t.efetiva_em is not null then raise exception 'Atuação removida ou já confirmada' using errcode='22023'; end if;
  if (t.aula_id is not null and not genesis_private.curso_aula_iniciada(t.aula_id))
    or (t.aula_id is null and not exists(select 1 from genesis_private.curso_aulas a where a.edicao_id=e.edicao_id and a.removida_em is null and genesis_private.curso_aula_iniciada(a.aula_id))) then
    raise exception 'A atuação só pode ser confirmada após o início da aula' using errcode='22023';
  end if;
  update genesis_private.curso_atuacoes a set efetiva_em=statement_timestamp(),efetiva_por=genesis_private.ator() where a.atuacao_id=atuacao;
  insert into genesis_private.curso_historico(edicao_id,curso_id,evento,depois,autor) values(e.edicao_id,e.curso_id,'atuacao_efetiva',
    jsonb_build_object('pessoa_id',t.pessoa_id,'funcao',t.funcao,'aula_id',t.aula_id),genesis_private.ator());
  perform genesis_private.auditar('curso_atuacao_efetivar',op,cmd,'curso_atuacao',atuacao,campus,null);
  return atuacao;
end $$;

-- ===== Inscrições =====

-- Busca autorizada (não pública) de genesianos do campus ou de contatos do Connect, para a coordenação inscrever.
create or replace function public.curso_candidatos(campus uuid, edicao uuid, busca text) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare e genesis_private.curso_edicoes; q text:=lower(btrim(coalesce(busca,'')));
begin
  select * into e from genesis_private.curso_edicoes k where k.edicao_id=edicao and k.campus_id=campus;
  if e.edicao_id is null or coalesce(genesis_private.curso_papel(edicao),'') not in ('lider','coordenacao') or char_length(q)<3 then return '[]'::jsonb; end if;
  return coalesce((select jsonb_agg(x order by x->>'nome') from (
    (select jsonb_build_object('tipo','pessoa','id',p.pessoa_id,'nome',p.nome,
        'telefone_final',right(regexp_replace(coalesce(cp.whatsapp,''),'[^0-9]','','g'),4)) x
      from public.pessoas p left join genesis_private.cadastro_pessoal cp using(pessoa_id)
      where lower(p.nome) like '%'||q||'%' and genesis_private.gc_genesiano(p.pessoa_id,campus) limit 15)
    union all
    (select jsonb_build_object('tipo','contato','id',c.contato_id,'nome',c.nome,'telefone_final',right(c.telefone,4))
      from genesis_private.connect_contatos c
      where e.publico='externo' and c.campus_id=campus and c.pessoa_id is null and c.encerrado_em is null and lower(c.nome) like '%'||q||'%' limit 15)
  ) s),'[]'::jsonb);
end $$;

create or replace function public.curso_inscrever(op uuid, campus uuid, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare e genesis_private.curso_edicoes; eu uuid:=genesis_private.curso_pessoa(); papel text; pessoa uuid:=nullif(dados->>'pessoa_id','')::uuid;
  contato uuid:=nullif(dados->>'contato_id','')::uuid; fone text:=regexp_replace(coalesce(dados->>'telefone',''),'[^0-9]','','g');
  origem text; id uuid; cmd jsonb:=jsonb_build_array(campus,dados); previa uuid; ativos int; genesiano boolean;
begin
  if eu is null or num_nonnulls(pessoa,contato)<>1 then raise exception 'Inscrição indisponível' using errcode='42501'; end if;
  -- Bloqueio da turma: vagas e situação são validadas atomicamente.
  select * into e from genesis_private.curso_edicoes k where k.edicao_id=nullif(dados->>'edicao_id','')::uuid and k.campus_id=campus for update;
  if e.edicao_id is null then raise exception 'Inscrição indisponível' using errcode='42501'; end if;
  papel:=genesis_private.curso_papel(e.edicao_id);
  if pessoa=eu and contato is null then origem:='proprio';
  elsif coalesce(papel,'') in ('lider','coordenacao') then origem:='lideranca';
  else raise exception 'Inscrição indisponível' using errcode='42501'; end if;
  if contato is not null then
    select c.pessoa_id into pessoa from genesis_private.connect_contatos c where c.contato_id=contato and c.campus_id=campus and c.encerrado_em is null;
    if not found then raise exception 'Contato não encontrado neste campus' using errcode='22023'; end if;
    if pessoa is not null then contato:=null; end if;
  end if;
  genesiano:=pessoa is not null and genesis_private.gc_genesiano(pessoa,campus);
  if origem='proprio' and not genesiano then raise exception 'A inscrição própria exige vínculo genesiano ativo neste campus' using errcode='42501'; end if;
  if not genesiano and e.publico<>'externo' then raise exception 'Esta turma é exclusiva para genesianos' using errcode='22023'; end if;
  if fone='' and pessoa is not null then
    select regexp_replace(coalesce(cp.whatsapp,''),'[^0-9]','','g') into fone from genesis_private.cadastro_pessoal cp where cp.pessoa_id=pessoa;
  elsif fone='' then
    select c.telefone into fone from genesis_private.connect_contatos c where c.contato_id=contato;
  end if;
  if coalesce(fone,'') !~ '^[0-9]{8,15}$' then raise exception 'Informe um celular válido para a inscrição' using errcode='22023'; end if;
  previa:=genesis_private.iniciar('curso_inscrever',op,cmd);
  if previa is not null then return previa; end if;
  if e.situacao<>'aberta' or (e.inscricao_inicio is not null and statement_timestamp()<e.inscricao_inicio)
    or (e.inscricao_fim is not null and statement_timestamp()>e.inscricao_fim) then
    raise exception 'Inscrições fechadas para esta turma' using errcode='22023';
  end if;
  select count(*) into ativos from genesis_private.curso_inscricoes i where i.edicao_id=e.edicao_id and i.situacao='ativa';
  if ativos>=e.limite then raise exception 'Turma lotada' using errcode='22023'; end if;
  insert into genesis_private.curso_inscricoes(edicao_id,pessoa_id,contato_id,telefone,origem,criado_por)
    values(e.edicao_id,pessoa,contato,fone,origem,genesis_private.ator()) returning inscricao_id into id;
  perform genesis_private.auditar('curso_inscrever',op,cmd,'curso_inscricao',id,campus,null);
  return id;
exception when unique_violation then raise exception 'Inscrição já registrada nesta turma' using errcode='23505';
end $$;

create or replace function public.curso_inscricao_cancelar(op uuid, campus uuid, inscricao uuid) returns uuid
language plpgsql security definer set search_path to '' as $$
declare i genesis_private.curso_inscricoes; e genesis_private.curso_edicoes; cmd jsonb:=jsonb_build_array(campus,inscricao); previa uuid;
begin
  select * into i from genesis_private.curso_inscricoes k where k.inscricao_id=inscricao for update;
  select * into e from genesis_private.curso_edicoes k where k.edicao_id=i.edicao_id and k.campus_id=campus;
  if e.edicao_id is null or not (i.pessoa_id=genesis_private.curso_pessoa() or coalesce(genesis_private.curso_papel(e.edicao_id),'') in ('lider','coordenacao')) then
    raise exception 'Inscrição indisponível' using errcode='42501';
  end if;
  previa:=genesis_private.iniciar('curso_inscricao_cancelar',op,cmd);
  if previa is not null then return previa; end if;
  if i.situacao<>'ativa' then raise exception 'Inscrição já cancelada' using errcode='22023'; end if;
  update genesis_private.curso_inscricoes k set situacao='cancelada',cancelado_em=statement_timestamp(),cancelado_por=genesis_private.ator() where k.inscricao_id=inscricao;
  perform genesis_private.auditar('curso_inscricao_cancelar',op,cmd,'curso_inscricao',inscricao,campus,null);
  return inscricao;
end $$;

-- ===== Presenças =====

create or replace function public.curso_presenca_registrar(op uuid, campus uuid, aula uuid, inscricao uuid, presente boolean) returns uuid
language plpgsql security definer set search_path to '' as $$
declare au genesis_private.curso_aulas; e genesis_private.curso_edicoes; i genesis_private.curso_inscricoes; ie genesis_private.curso_edicoes; c genesis_private.cursos;
  papel text; id uuid; cmd jsonb:=jsonb_build_array(campus,aula,inscricao,presente); previa uuid; repo boolean;
begin
  select * into au from genesis_private.curso_aulas a where a.aula_id=aula;
  select * into e from genesis_private.curso_edicoes k where k.edicao_id=au.edicao_id and k.campus_id=campus;
  papel:=genesis_private.curso_papel(e.edicao_id);
  if e.edicao_id is null or papel is null or (papel='aula' and not exists(select 1 from genesis_private.curso_atuacoes t
    where t.aula_id=aula and t.pessoa_id=genesis_private.connect_pessoa() and t.removido_em is null)) then
    raise exception 'Presença indisponível' using errcode='42501';
  end if;
  if presente is null or au.removida_em is not null or e.situacao='cancelada' then raise exception 'Aula indisponível para presença' using errcode='22023'; end if;
  if not genesis_private.curso_aula_iniciada(aula) then raise exception 'A presença só pode ser registrada após o início da aula' using errcode='22023'; end if;
  select * into i from genesis_private.curso_inscricoes k where k.inscricao_id=inscricao;
  select * into ie from genesis_private.curso_edicoes k where k.edicao_id=i.edicao_id;
  select * into strict c from genesis_private.cursos k where k.curso_id=e.curso_id;
  repo:=i.edicao_id is distinct from e.edicao_id;
  if i.inscricao_id is null or i.situacao<>'ativa' or ie.curso_id<>e.curso_id or ie.campus_id<>campus or (repo and not c.permite_reposicao) then
    raise exception 'Participante sem inscrição válida neste curso' using errcode='22023';
  end if;
  previa:=genesis_private.iniciar('curso_presenca_registrar',op,cmd);
  if previa is not null then return previa; end if;
  if presente then
    insert into genesis_private.curso_presencas(aula_id,inscricao_id,pessoa_id,contato_id,reposicao,registrado_por)
      values(aula,inscricao,i.pessoa_id,i.contato_id,repo,genesis_private.ator()) returning presenca_id into id;
  else
    if e.situacao='concluida' then raise exception 'Turma concluída: presença não pode ser retirada' using errcode='22023'; end if;
    delete from genesis_private.curso_presencas p where p.aula_id=aula and p.inscricao_id=inscricao returning presenca_id into id;
    if id is null then raise exception 'Presença não encontrada' using errcode='22023'; end if;
  end if;
  insert into genesis_private.curso_historico(edicao_id,curso_id,evento,depois,autor) values(e.edicao_id,e.curso_id,
    case when presente then 'presenca_registrada' else 'presenca_retirada' end,jsonb_build_object('aula_id',aula,'inscricao_id',inscricao,'reposicao',repo),genesis_private.ator());
  perform genesis_private.auditar('curso_presenca_registrar',op,cmd,'curso_presenca',id,campus,null);
  return id;
exception when unique_violation then raise exception 'Presença já registrada para esta pessoa nesta aula' using errcode='23505';
end $$;

-- Inscrições ativas em outras turmas do mesmo curso e campus, para reposição (somente se o curso permitir).
create or replace function public.curso_reposicao_candidatos(campus uuid, aula uuid, busca text) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare au genesis_private.curso_aulas; e genesis_private.curso_edicoes; q text:=lower(btrim(coalesce(busca,'')));
begin
  select * into au from genesis_private.curso_aulas a where a.aula_id=aula;
  select * into e from genesis_private.curso_edicoes k where k.edicao_id=au.edicao_id and k.campus_id=campus;
  if e.edicao_id is null or genesis_private.curso_papel(e.edicao_id) is null or char_length(q)<3
    or not exists(select 1 from genesis_private.cursos c where c.curso_id=e.curso_id and c.permite_reposicao) then return '[]'::jsonb; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('inscricao_id',i.inscricao_id,'nome',coalesce(p.nome,ct.nome),'turma',o.identificacao) order by coalesce(p.nome,ct.nome))
    from genesis_private.curso_inscricoes i join genesis_private.curso_edicoes o on o.edicao_id=i.edicao_id
    left join public.pessoas p on p.pessoa_id=i.pessoa_id left join genesis_private.connect_contatos ct on ct.contato_id=i.contato_id
    where o.curso_id=e.curso_id and o.campus_id=campus and o.edicao_id<>e.edicao_id and i.situacao='ativa'
      and lower(coalesce(p.nome,ct.nome)) like '%'||q||'%'
      and not exists(select 1 from genesis_private.curso_presencas x where x.aula_id=aula and (x.pessoa_id=i.pessoa_id or x.contato_id=i.contato_id))
    limit 20),'[]'::jsonb);
end $$;

-- ===== Detalhe da turma =====

create or replace function public.curso_edicao_detalhe(campus uuid, edicao uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare e genesis_private.curso_edicoes; c genesis_private.cursos; papel text; gestor boolean;
begin
  select * into e from genesis_private.curso_edicoes k where k.edicao_id=edicao and k.campus_id=campus;
  papel:=genesis_private.curso_papel(edicao);
  if e.edicao_id is null or papel is null then return '{}'::jsonb; end if;
  select * into strict c from genesis_private.cursos k where k.curso_id=e.curso_id;
  gestor:=papel in ('lider','coordenacao');
  return jsonb_build_object('papel',papel,
    'curso',jsonb_build_object('curso_id',c.curso_id,'titulo',c.titulo,'permite_reposicao',c.permite_reposicao),
    'edicao',jsonb_build_object('edicao_id',e.edicao_id,'identificacao',e.identificacao,'numero',e.numero,'codigo',e.codigo,'publico',e.publico,
      'limite',e.limite,'situacao',e.situacao,'versao',e.versao,'origem_edicao_id',e.origem_edicao_id,
      'inscricao_inicio',to_char(e.inscricao_inicio at time zone (select k.fuso_iana from public.campus k where k.campus_id=campus),'YYYY-MM-DD"T"HH24:MI'),
      'inscricao_fim',to_char(e.inscricao_fim at time zone (select k.fuso_iana from public.campus k where k.campus_id=campus),'YYYY-MM-DD"T"HH24:MI')),
    'aulas',coalesce((select jsonb_agg(genesis_private.curso_aula_json(a) order by a.removida_em nulls first,a.ordem)
      from genesis_private.curso_aulas a where a.edicao_id=edicao),'[]'::jsonb),
    'atuacoes',coalesce((select jsonb_agg(jsonb_build_object('atuacao_id',t.atuacao_id,'pessoa_id',t.pessoa_id,'nome',p.nome,'funcao',t.funcao,
        'aula_id',t.aula_id,'efetiva',t.efetiva_em is not null) order by t.funcao,p.nome)
      from genesis_private.curso_atuacoes t join public.pessoas p using(pessoa_id) where t.edicao_id=edicao and t.removido_em is null),'[]'::jsonb),
    'inscricoes',coalesce((select jsonb_agg(jsonb_build_object('inscricao_id',i.inscricao_id,'nome',coalesce(p.nome,ct.nome),
        'tipo',case when i.pessoa_id is null then 'contato' else 'pessoa' end,'origem',i.origem,
        'telefone',case when gestor then i.telefone end) order by coalesce(p.nome,ct.nome))
      from genesis_private.curso_inscricoes i left join public.pessoas p on p.pessoa_id=i.pessoa_id
      left join genesis_private.connect_contatos ct on ct.contato_id=i.contato_id
      where i.edicao_id=edicao and i.situacao='ativa'),'[]'::jsonb),
    'presencas',coalesce((select jsonb_agg(jsonb_build_object('aula_id',x.aula_id,'inscricao_id',x.inscricao_id,'reposicao',x.reposicao,
        'nome',coalesce(p.nome,ct.nome)))
      from genesis_private.curso_presencas x join genesis_private.curso_aulas a on a.aula_id=x.aula_id
      left join public.pessoas p on p.pessoa_id=x.pessoa_id left join genesis_private.connect_contatos ct on ct.contato_id=x.contato_id
      where a.edicao_id=edicao),'[]'::jsonb),
    'historico',case when gestor then coalesce((select jsonb_agg(jsonb_build_object('evento',h.evento,'em',h.em) order by h.em desc)
      from (select * from genesis_private.curso_historico h where h.edicao_id=edicao order by h.em desc limit 40) h),'[]'::jsonb) end
  );
end $$;

-- ===== Genesiano: turmas disponíveis, inscrições e atuações próprias =====

create or replace function public.cursos_meus() returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare p uuid:=genesis_private.curso_pessoa();
begin
  if p is null then return '{}'::jsonb; end if;
  return jsonb_build_object(
    'tem_celular',coalesce((select regexp_replace(coalesce(cp.whatsapp,''),'[^0-9]','','g') ~ '^[0-9]{8,15}$' from genesis_private.cadastro_pessoal cp where cp.pessoa_id=p),false),
    'disponiveis',coalesce((select jsonb_agg(jsonb_build_object('edicao_id',e.edicao_id,'campus_id',e.campus_id,'campus',k.nome,'curso',c.titulo,
        'descricao',c.descricao,'identificacao',e.identificacao,'vagas',e.limite-(select count(*) from genesis_private.curso_inscricoes i where i.edicao_id=e.edicao_id and i.situacao='ativa'),
        'aulas',coalesce((select jsonb_agg(genesis_private.curso_aula_json(a) order by a.ordem) from genesis_private.curso_aulas a where a.edicao_id=e.edicao_id and a.removida_em is null),'[]'::jsonb))
        order by c.titulo,e.identificacao)
      from genesis_private.curso_edicoes e join genesis_private.cursos c on c.curso_id=e.curso_id and c.ativo join public.campus k on k.campus_id=e.campus_id and k.ativo
      where e.situacao='aberta' and genesis_private.gc_genesiano(p,e.campus_id)
        and (e.inscricao_inicio is null or e.inscricao_inicio<=statement_timestamp()) and (e.inscricao_fim is null or e.inscricao_fim>=statement_timestamp())
        and not exists(select 1 from genesis_private.curso_inscricoes i where i.edicao_id=e.edicao_id and i.pessoa_id=p and i.situacao='ativa')),'[]'::jsonb),
    'inscricoes',coalesce((select jsonb_agg(jsonb_build_object('inscricao_id',i.inscricao_id,'campus_id',e.campus_id,'curso',c.titulo,'identificacao',e.identificacao,'situacao',e.situacao,
        'aulas',coalesce((select jsonb_agg(genesis_private.curso_aula_json(a)||jsonb_build_object('presente',exists(select 1 from genesis_private.curso_presencas x where x.aula_id=a.aula_id and x.pessoa_id=p)) order by a.ordem)
          from genesis_private.curso_aulas a where a.edicao_id=e.edicao_id and a.removida_em is null),'[]'::jsonb))
        order by i.criado_em desc)
      from genesis_private.curso_inscricoes i join genesis_private.curso_edicoes e using(edicao_id) join genesis_private.cursos c on c.curso_id=e.curso_id
      where i.pessoa_id=p and i.situacao='ativa'),'[]'::jsonb),
    'atuacoes',coalesce((select jsonb_agg(jsonb_build_object('curso',c.titulo,'identificacao',e.identificacao,'funcao',t.funcao,
        'aula',a.titulo,'designado_em',t.designado_em,'efetiva',t.efetiva_em is not null) order by t.designado_em desc)
      from genesis_private.curso_atuacoes t join genesis_private.curso_edicoes e using(edicao_id) join genesis_private.cursos c on c.curso_id=e.curso_id
      left join genesis_private.curso_aulas a on a.aula_id=t.aula_id
      where t.pessoa_id=p and (t.removido_em is null or t.efetiva_em is not null)),'[]'::jsonb)
  );
end $$;

-- QR/link real da turma: o genesiano autenticado abre a turma pelo código.
create or replace function public.curso_turma_por_codigo(codigo text) returns jsonb
language sql stable security definer set search_path to '' as $$
  select jsonb_build_object('edicao_id',e.edicao_id,'campus_id',e.campus_id,'curso',c.titulo,'identificacao',e.identificacao,'situacao',e.situacao,
    'inscrito',exists(select 1 from genesis_private.curso_inscricoes i where i.edicao_id=e.edicao_id and i.pessoa_id=genesis_private.curso_pessoa() and i.situacao='ativa'))
  from genesis_private.curso_edicoes e join genesis_private.cursos c on c.curso_id=e.curso_id
  where e.codigo=curso_turma_por_codigo.codigo and genesis_private.curso_pessoa() is not null
    and genesis_private.gc_genesiano(genesis_private.curso_pessoa(),e.campus_id)
$$;

-- ===== Privilégios =====
revoke all on function genesis_private.curso_pessoa(),genesis_private.curso_lider(uuid,uuid),genesis_private.curso_designador(uuid,uuid),
  genesis_private.curso_papel(uuid),genesis_private.curso_aula_iniciada(uuid),genesis_private.curso_local(text,uuid),
  genesis_private.curso_aula_json(genesis_private.curso_aulas) from public,anon,authenticated;
revoke all on function public.ministerio_lideranca_definir(uuid,uuid,uuid,uuid,boolean),public.cursos_contexto(uuid),public.curso_salvar(uuid,uuid,jsonb),
  public.curso_edicao_sugestao(uuid,uuid),public.curso_edicao_salvar(uuid,uuid,jsonb),public.curso_aula_salvar(uuid,uuid,jsonb),
  public.curso_aula_remover(uuid,uuid,uuid,integer),public.curso_atuacao_definir(uuid,uuid,jsonb),public.curso_atuacao_efetivar(uuid,uuid,uuid),
  public.curso_candidatos(uuid,uuid,text),public.curso_inscrever(uuid,uuid,jsonb),public.curso_inscricao_cancelar(uuid,uuid,uuid),
  public.curso_presenca_registrar(uuid,uuid,uuid,uuid,boolean),public.curso_reposicao_candidatos(uuid,uuid,text),public.curso_edicao_detalhe(uuid,uuid),
  public.cursos_meus(),public.curso_turma_por_codigo(text) from public,anon;
grant execute on function public.ministerio_lideranca_definir(uuid,uuid,uuid,uuid,boolean),public.cursos_contexto(uuid),public.curso_salvar(uuid,uuid,jsonb),
  public.curso_edicao_sugestao(uuid,uuid),public.curso_edicao_salvar(uuid,uuid,jsonb),public.curso_aula_salvar(uuid,uuid,jsonb),
  public.curso_aula_remover(uuid,uuid,uuid,integer),public.curso_atuacao_definir(uuid,uuid,jsonb),public.curso_atuacao_efetivar(uuid,uuid,uuid),
  public.curso_candidatos(uuid,uuid,text),public.curso_inscrever(uuid,uuid,jsonb),public.curso_inscricao_cancelar(uuid,uuid,uuid),
  public.curso_presenca_registrar(uuid,uuid,uuid,uuid,boolean),public.curso_reposicao_candidatos(uuid,uuid,text),public.curso_edicao_detalhe(uuid,uuid),
  public.cursos_meus(),public.curso_turma_por_codigo(text) to authenticated;
