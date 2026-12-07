-- A16-15 · Limpeza ordinária (Zeladoria · Limpeza).
-- Equipes de limpeza recorrentes, com composição editável e vigência, líder funcional escolhido entre os integrantes e
-- ambientes do cadastro de Igrejas. As datas e horários usam a Agenda institucional: cada programação é uma série
-- (agenda_atividades, visibilidade "gestao") e a edição de uma ocorrência usa a revisão por ocorrência da Agenda.
-- Mudar a programação encerra a série anterior a partir da nova data, sem reescrever o passado; a composição de cada
-- ocorrência segue a vigência dos integrantes naquela data. Não há escala de serviço da Zeladoria nem exigência de
-- vínculo ministerial, batismo ou Trilha: qualquer Genesiano com vínculo ativo no campus participa. Proteção de menores:
-- pessoa com nascimento informado e idade abaixo de 18 anos não é incluída nesta etapa (sem fluxo de responsável legal).
-- Sem autoescala, quantitativos ou periodicidade impostos. Frequência (A16-17) e mutirão (A16-16) ficam para as entregas próprias.
-- Reversão: supabase/homologacao/reverter-zeladoria-a16-15.sql.

create table genesis_private.zeladoria_limpeza_equipes (
  equipe_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  nome text not null check (char_length(btrim(nome)) between 2 and 80),
  criado_por uuid not null references genesis_private.usuarios(usuario_id),
  criado_em timestamptz not null default statement_timestamp(),
  encerrada_em timestamptz,
  encerrada_por uuid references genesis_private.usuarios(usuario_id),
  encerramento_motivo text check (encerramento_motivo is null or char_length(encerramento_motivo) between 3 and 500),
  check ((encerrada_em is null) = (encerrada_por is null) and (encerrada_em is null) = (encerramento_motivo is null)),
  unique (campus_id, equipe_id)
);
create unique index zeladoria_limpeza_equipes_nome on genesis_private.zeladoria_limpeza_equipes (campus_id, lower(btrim(nome))) where encerrada_em is null;

create table genesis_private.zeladoria_limpeza_ambientes (
  equipe_id uuid not null,
  campus_id uuid not null,
  espaco_id uuid not null,
  primary key (equipe_id, espaco_id),
  foreign key (campus_id, equipe_id) references genesis_private.zeladoria_limpeza_equipes(campus_id, equipe_id),
  foreign key (campus_id, espaco_id) references genesis_private.igrejas_espacos(campus_id, espaco_id)
);

create table genesis_private.zeladoria_limpeza_membros (
  membro_id uuid primary key default gen_random_uuid(),
  equipe_id uuid not null,
  campus_id uuid not null,
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  inicio_em timestamptz not null default statement_timestamp(),
  fim_em timestamptz,
  autor uuid not null references genesis_private.usuarios(usuario_id),
  encerrado_por uuid references genesis_private.usuarios(usuario_id),
  check ((fim_em is null) = (encerrado_por is null) and (fim_em is null or fim_em >= inicio_em)),
  foreign key (campus_id, equipe_id) references genesis_private.zeladoria_limpeza_equipes(campus_id, equipe_id)
);
create unique index zeladoria_limpeza_membros_vigente on genesis_private.zeladoria_limpeza_membros (equipe_id, pessoa_id) where fim_em is null;

-- Líder funcional da equipe (A16-15/A16-17): atribuição própria, sem vínculo com a Zeladoria nem liderança ministerial.
create table genesis_private.zeladoria_limpeza_lideres (
  lider_id uuid primary key default gen_random_uuid(),
  equipe_id uuid not null,
  campus_id uuid not null,
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  inicio_em timestamptz not null default statement_timestamp(),
  fim_em timestamptz,
  autor uuid not null references genesis_private.usuarios(usuario_id),
  encerrado_por uuid references genesis_private.usuarios(usuario_id),
  check ((fim_em is null) = (encerrado_por is null) and (fim_em is null or fim_em >= inicio_em)),
  foreign key (campus_id, equipe_id) references genesis_private.zeladoria_limpeza_equipes(campus_id, equipe_id)
);
create unique index zeladoria_limpeza_lideres_vigente on genesis_private.zeladoria_limpeza_lideres (equipe_id) where fim_em is null;

-- Programações da equipe: cada uma é uma série da Agenda; a mais recente é a vigente.
create table genesis_private.zeladoria_limpeza_series (
  serie_id uuid primary key default gen_random_uuid(),
  equipe_id uuid not null,
  campus_id uuid not null,
  atividade_id uuid not null unique references genesis_private.agenda_atividades(atividade_id),
  criada_em timestamptz not null default clock_timestamp(),
  autor uuid not null references genesis_private.usuarios(usuario_id),
  foreign key (campus_id, equipe_id) references genesis_private.zeladoria_limpeza_equipes(campus_id, equipe_id)
);

alter table genesis_private.zeladoria_limpeza_equipes enable row level security;
alter table genesis_private.zeladoria_limpeza_ambientes enable row level security;
alter table genesis_private.zeladoria_limpeza_membros enable row level security;
alter table genesis_private.zeladoria_limpeza_lideres enable row level security;
alter table genesis_private.zeladoria_limpeza_series enable row level security;

create function genesis_private.zeladoria_limpeza_menor(pessoa uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists(select 1 from genesis_private.cadastro_pessoal d where d.pessoa_id = pessoa and d.nascimento is not null
    and d.nascimento > current_date - interval '18 years')
$$;

-- Ocorrências das séries de limpeza no período (mesmo cálculo de recorrência e revisões da Agenda).
create function genesis_private.zeladoria_limpeza_ocorrencias(campus uuid, de date, ate date)
returns table(equipe_id uuid, atividade_id uuid, data_original date, inicio timestamp, fim timestamp, cancelada boolean, revisao integer)
language sql stable security definer set search_path = '' as $$
  select x.equipe_id, x.atividade_id, x.dia, x.inicio, x.fim, x.cancelada, x.revisao from (
    select s.equipe_id, a.atividade_id, d.dia,
      coalesce(r.inicio_local, d.dia + a.inicio_local::time) as inicio,
      coalesce(r.fim_local, d.dia + a.inicio_local::time + (a.fim_local - a.inicio_local)) as fim,
      coalesce(r.cancelada, false) as cancelada, coalesce(r.revisao, 0) as revisao
    from genesis_private.zeladoria_limpeza_series s
    join genesis_private.agenda_atividades a on a.atividade_id = s.atividade_id and a.estado <> 'cancelada'
    cross join lateral (
      select g::date as dia from generate_series(de::timestamp, ate::timestamp, interval '1 day') g
      union select v.data_original from genesis_private.agenda_revisoes_ocorrencia v
        where v.atividade_id = a.atividade_id and v.inicio_local >= de::timestamp and v.inicio_local < (ate + 1)::timestamp
    ) d
    left join lateral (select * from genesis_private.agenda_revisoes_ocorrencia v where v.atividade_id = a.atividade_id and v.data_original = d.dia
      order by v.revisao desc limit 1) r on true
    cross join lateral (select genesis_private.agenda_indice(a.inicio_local::date, d.dia, a.frequencia, a.intervalo) as i) ix
    where s.campus_id = campus and ix.i is not null and (a.limite_dia is null or d.dia <= a.limite_dia)
      and genesis_private.agenda_no_limite(a.inicio_local::date, d.dia, a.frequencia, ix.i, a.limite_quantidade)
  ) x where x.inicio::date between de and ate
$$;

-- Encerra uma série a partir de um corte local, sem apagar ocorrências anteriores.
create function genesis_private.zeladoria_limpeza_cortar_serie(atividade uuid, corte timestamp) returns void
language plpgsql security definer set search_path = '' as $$
declare a genesis_private.agenda_atividades%rowtype;
begin
  select * into a from genesis_private.agenda_atividades x where x.atividade_id = atividade for update;
  if a.atividade_id is null or a.estado = 'cancelada' then return; end if;
  if a.inicio_local >= corte then
    -- Série ainda não iniciada: nenhuma ocorrência passada; fica uma única ocorrência cancelada no histórico da Agenda.
    update genesis_private.agenda_atividades x set estado = 'cancelada',
      limite_dia = case when x.frequencia = 'unica' then null else x.inicio_local::date end, limite_quantidade = null
      where x.atividade_id = atividade;
  elsif a.frequencia <> 'unica' and (a.limite_dia is null or a.limite_dia >= corte::date) then
    update genesis_private.agenda_atividades x set limite_quantidade = null,
      limite_dia = greatest(x.inicio_local::date, corte::date - 1)
      where x.atividade_id = atividade;
  end if;
end $$;

create function genesis_private.zeladoria_limpeza_equipe_ativa(campus uuid, equipe uuid) returns genesis_private.zeladoria_limpeza_equipes
language plpgsql stable security definer set search_path = '' as $$
declare e genesis_private.zeladoria_limpeza_equipes%rowtype;
begin
  select * into e from genesis_private.zeladoria_limpeza_equipes x where x.equipe_id = equipe and x.campus_id = campus and x.encerrada_em is null;
  if e.equipe_id is null then raise exception 'Equipe de limpeza ativa não encontrada neste campus.' using errcode = '22023'; end if;
  return e;
end $$;

create function genesis_private.zeladoria_limpeza_exigir_gestor(campus uuid) returns void
language plpgsql stable security definer set search_path = '' as $$
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria do campus ou o Master organiza a limpeza.' using errcode = '42501'; end if;
end $$;

create function public.zeladoria_limpeza_equipe_salvar(op uuid, campus uuid, equipe uuid, nome text, espacos uuid[]) returns uuid
language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, equipe, nome, espacos); n text := btrim(coalesce(nome, '')); e genesis_private.zeladoria_limpeza_equipes%rowtype;
  a uuid; amb text;
begin
  perform genesis_private.zeladoria_limpeza_exigir_gestor(campus);
  if char_length(n) not between 2 and 80 then raise exception 'Informe o nome da equipe.' using errcode = '22023'; end if;
  if exists(select 1 from unnest(coalesce(espacos, '{}')) x where not exists(select 1 from genesis_private.igrejas_espacos s
      where s.espaco_id = x and s.campus_id = campus and s.ativo)) then
    raise exception 'Ambiente não encontrado neste campus.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_limpeza_equipe_salvar', op, cmd);
  if registro is not null then return registro; end if;
  if exists(select 1 from genesis_private.zeladoria_limpeza_equipes x where x.campus_id = campus and x.encerrada_em is null
      and lower(btrim(x.nome)) = lower(n) and x.equipe_id is distinct from equipe) then
    raise exception 'Já existe equipe ativa com este nome no campus.' using errcode = '23505'; end if;
  if equipe is null then
    insert into genesis_private.zeladoria_limpeza_equipes(campus_id, nome, criado_por) values (campus, n, genesis_private.ator()) returning * into e;
  else
    e := genesis_private.zeladoria_limpeza_equipe_ativa(campus, equipe);
    update genesis_private.zeladoria_limpeza_equipes x set nome = n where x.equipe_id = e.equipe_id;
    delete from genesis_private.zeladoria_limpeza_ambientes x where x.equipe_id = e.equipe_id;
  end if;
  insert into genesis_private.zeladoria_limpeza_ambientes(equipe_id, campus_id, espaco_id)
    select distinct e.equipe_id, campus, x from unnest(coalesce(espacos, '{}')) x;
  -- Título e descrição da série vigente acompanham a equipe (ocorrências passadas mantêm a data e o horário).
  select s.atividade_id into a from genesis_private.zeladoria_limpeza_series s where s.equipe_id = e.equipe_id order by s.criada_em desc limit 1;
  if a is not null then
    select string_agg(s.nome, ', ' order by s.nome) into amb from genesis_private.zeladoria_limpeza_ambientes x
      join genesis_private.igrejas_espacos s using (espaco_id) where x.equipe_id = e.equipe_id;
    update genesis_private.agenda_atividades x set titulo = left('Limpeza · ' || n, 140), descricao = left(coalesce('Ambientes: ' || amb, ''), 1500)
      where x.atividade_id = a;
  end if;
  perform genesis_private.auditar('zeladoria_limpeza_equipe_salvar', op, cmd, 'zeladoria_limpeza_equipe', e.equipe_id, campus, null);
  return e.equipe_id;
end $$;

create function public.zeladoria_limpeza_programar(op uuid, campus uuid, equipe uuid, inicio timestamp, fim timestamp, frequencia text,
  intervalo integer, limite date) returns uuid
language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, equipe, inicio, fim, frequencia, intervalo, limite);
  e genesis_private.zeladoria_limpeza_equipes%rowtype; tipo uuid; anterior uuid; agora timestamp; amb text; passo integer := coalesce(intervalo, 1);
begin
  perform genesis_private.zeladoria_limpeza_exigir_gestor(campus);
  if frequencia is null or frequencia not in ('unica', 'diaria', 'semanal', 'quinzenal', 'mensal', 'personalizada') then
    raise exception 'Escolha a recorrência.' using errcode = '22023'; end if;
  if frequencia = 'personalizada' and passo not between 1 and 366 then raise exception 'Informe o intervalo em dias (1 a 366).' using errcode = '22023'; end if;
  if frequencia <> 'personalizada' then passo := 1; end if;
  if inicio is null or fim is null or fim <= inicio or fim - inicio > interval '24 hours' then
    raise exception 'Informe início e fim válidos (até 24 horas).' using errcode = '22023'; end if;
  agora := (statement_timestamp() at time zone (select c.fuso_iana from public.campus c where c.campus_id = campus));
  if inicio <= agora then raise exception 'A programação começa em data e horário futuros; o passado não é reescrito.' using errcode = '22023'; end if;
  if limite is not null and (frequencia = 'unica' or limite < inicio::date) then raise exception 'Data final inválida.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_limpeza_programar', op, cmd);
  if registro is not null then return registro; end if;
  perform pg_advisory_xact_lock(hashtextextended('zeladoria-limpeza:' || equipe, 0));
  e := genesis_private.zeladoria_limpeza_equipe_ativa(campus, equipe);
  insert into genesis_private.agenda_tipos(campus_id, referencia, nome, ativo) values (campus, 'zeladoria_limpeza', 'Limpeza', false)
    on conflict (campus_id, referencia) do nothing;
  select t.tipo_id into tipo from genesis_private.agenda_tipos t where t.campus_id = campus and t.referencia = 'zeladoria_limpeza';
  for anterior in select s.atividade_id from genesis_private.zeladoria_limpeza_series s where s.equipe_id = e.equipe_id loop
    perform genesis_private.zeladoria_limpeza_cortar_serie(anterior, inicio);
  end loop;
  select string_agg(s.nome, ', ' order by s.nome) into amb from genesis_private.zeladoria_limpeza_ambientes x
    join genesis_private.igrejas_espacos s using (espaco_id) where x.equipe_id = e.equipe_id;
  insert into genesis_private.agenda_atividades(campus_id, tipo_id, titulo, descricao, modalidade, inicio_local, fim_local, fuso, frequencia,
      intervalo, limite_dia, estado, visibilidade, autor)
    values (campus, tipo, left('Limpeza · ' || e.nome, 140), left(coalesce('Ambientes: ' || amb, ''), 1500), 'presencial', inicio, fim,
      (select c.fuso_iana from public.campus c where c.campus_id = campus), frequencia, passo, limite, 'confirmada', 'gestao', genesis_private.ator())
    returning atividade_id into registro;
  insert into genesis_private.zeladoria_limpeza_series(equipe_id, campus_id, atividade_id, autor) values (e.equipe_id, campus, registro, genesis_private.ator());
  perform genesis_private.auditar('zeladoria_limpeza_programar', op, cmd, 'zeladoria_limpeza_equipe', e.equipe_id, campus, null);
  return registro;
end $$;

-- Edição de uma única ocorrência futura (novo horário ou cancelamento), pela revisão da Agenda.
create function public.zeladoria_limpeza_ocorrencia(op uuid, campus uuid, equipe uuid, atividade uuid, data_original date, inicio timestamp,
  fim timestamp, cancelar boolean, motivo text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, equipe, atividade, data_original, inicio, fim, cancelar, motivo);
  m text := btrim(coalesce(motivo, '')); o record; agora timestamp; proxima integer;
begin
  perform genesis_private.zeladoria_limpeza_exigir_gestor(campus);
  if char_length(m) not between 3 and 300 then raise exception 'Informe o motivo da alteração.' using errcode = '22023'; end if;
  if not coalesce(cancelar, false) and (inicio is null or fim is null or fim <= inicio or fim - inicio > interval '24 hours') then
    raise exception 'Informe início e fim válidos.' using errcode = '22023'; end if;
  perform genesis_private.zeladoria_limpeza_equipe_ativa(campus, equipe);
  agora := (statement_timestamp() at time zone (select c.fuso_iana from public.campus c where c.campus_id = campus));
  select * into o from genesis_private.zeladoria_limpeza_ocorrencias(campus, data_original - 31, data_original + 31) x
    where x.equipe_id = equipe and x.atividade_id = atividade and x.data_original = zeladoria_limpeza_ocorrencia.data_original;
  if o.atividade_id is null then raise exception 'Ocorrência não encontrada nesta equipe.' using errcode = '22023'; end if;
  if o.inicio <= agora or (not coalesce(cancelar, false) and inicio <= agora) then
    raise exception 'Somente ocorrências futuras podem ser alteradas.' using errcode = '22023'; end if;
  if o.cancelada then raise exception 'Ocorrência já cancelada.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_limpeza_ocorrencia', op, cmd);
  if registro is not null then return registro; end if;
  perform pg_advisory_xact_lock(hashtextextended('zeladoria-limpeza:' || equipe, 0));
  select coalesce(max(v.revisao), 0) + 1 into proxima from genesis_private.agenda_revisoes_ocorrencia v
    where v.atividade_id = atividade and v.data_original = zeladoria_limpeza_ocorrencia.data_original;
  insert into genesis_private.agenda_revisoes_ocorrencia(atividade_id, data_original, revisao, inicio_local, fim_local, cancelada, motivo, autor)
    values (atividade, data_original, proxima, case when cancelar then o.inicio else inicio end, case when cancelar then o.fim else fim end,
      coalesce(cancelar, false), m, genesis_private.ator());
  perform genesis_private.auditar('zeladoria_limpeza_ocorrencia', op, cmd, 'zeladoria_limpeza_equipe', equipe, campus, null);
  return equipe;
end $$;

create function public.zeladoria_limpeza_participante(op uuid, campus uuid, equipe uuid, pessoa uuid, ativo boolean) returns uuid
language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, equipe, pessoa, ativo);
begin
  perform genesis_private.zeladoria_limpeza_exigir_gestor(campus);
  if ativo is null or pessoa is null then raise exception 'Informe a pessoa.' using errcode = '22023'; end if;
  if ativo and not genesis_private.gc_genesiano(pessoa, campus) then
    raise exception 'A pessoa precisa ser Genesiana com vínculo ativo neste campus.' using errcode = '22023'; end if;
  if ativo and genesis_private.zeladoria_limpeza_menor(pessoa) then
    raise exception 'Menores de 18 anos não são incluídos na escala de limpeza nesta etapa (proteção de menores).' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_limpeza_participante', op, cmd);
  if registro is not null then return registro; end if;
  perform pg_advisory_xact_lock(hashtextextended('zeladoria-limpeza:' || equipe, 0));
  perform genesis_private.zeladoria_limpeza_equipe_ativa(campus, equipe);
  if ativo then
    insert into genesis_private.zeladoria_limpeza_membros(equipe_id, campus_id, pessoa_id, autor)
      select equipe, campus, pessoa, genesis_private.ator()
      where not exists(select 1 from genesis_private.zeladoria_limpeza_membros x where x.equipe_id = equipe and x.pessoa_id = pessoa and x.fim_em is null);
  else
    update genesis_private.zeladoria_limpeza_membros x set fim_em = statement_timestamp(), encerrado_por = genesis_private.ator()
      where x.equipe_id = equipe and x.pessoa_id = pessoa and x.fim_em is null;
    if not found then raise exception 'A pessoa não integra esta equipe.' using errcode = '22023'; end if;
    update genesis_private.zeladoria_limpeza_lideres x set fim_em = statement_timestamp(), encerrado_por = genesis_private.ator()
      where x.equipe_id = equipe and x.pessoa_id = pessoa and x.fim_em is null;
  end if;
  perform genesis_private.auditar('zeladoria_limpeza_participante', op, cmd, 'zeladoria_limpeza_equipe', equipe, campus, null);
  return equipe;
end $$;

create function public.zeladoria_limpeza_lider(op uuid, campus uuid, equipe uuid, pessoa uuid) returns uuid
language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, equipe, pessoa);
begin
  perform genesis_private.zeladoria_limpeza_exigir_gestor(campus);
  registro := genesis_private.iniciar('zeladoria_limpeza_lider', op, cmd);
  if registro is not null then return registro; end if;
  perform pg_advisory_xact_lock(hashtextextended('zeladoria-limpeza:' || equipe, 0));
  perform genesis_private.zeladoria_limpeza_equipe_ativa(campus, equipe);
  if pessoa is not null and not exists(select 1 from genesis_private.zeladoria_limpeza_membros x where x.equipe_id = equipe and x.pessoa_id = pessoa and x.fim_em is null) then
    raise exception 'O líder da equipe é escolhido entre os integrantes da equipe.' using errcode = '22023'; end if;
  update genesis_private.zeladoria_limpeza_lideres x set fim_em = statement_timestamp(), encerrado_por = genesis_private.ator()
    where x.equipe_id = equipe and x.fim_em is null and x.pessoa_id is distinct from pessoa;
  if pessoa is not null then
    insert into genesis_private.zeladoria_limpeza_lideres(equipe_id, campus_id, pessoa_id, autor)
      select equipe, campus, pessoa, genesis_private.ator()
      where not exists(select 1 from genesis_private.zeladoria_limpeza_lideres x where x.equipe_id = equipe and x.fim_em is null);
  end if;
  perform genesis_private.auditar('zeladoria_limpeza_lider', op, cmd, 'zeladoria_limpeza_equipe', equipe, campus, null);
  return equipe;
end $$;

create function public.zeladoria_limpeza_encerrar(op uuid, campus uuid, equipe uuid, motivo text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, equipe, motivo); m text := btrim(coalesce(motivo, '')); a uuid; agora timestamp;
begin
  perform genesis_private.zeladoria_limpeza_exigir_gestor(campus);
  if char_length(m) not between 3 and 500 then raise exception 'Informe o motivo do encerramento.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_limpeza_encerrar', op, cmd);
  if registro is not null then return registro; end if;
  perform pg_advisory_xact_lock(hashtextextended('zeladoria-limpeza:' || equipe, 0));
  perform genesis_private.zeladoria_limpeza_equipe_ativa(campus, equipe);
  agora := (statement_timestamp() at time zone (select c.fuso_iana from public.campus c where c.campus_id = campus));
  for a in select s.atividade_id from genesis_private.zeladoria_limpeza_series s where s.equipe_id = equipe loop
    perform genesis_private.zeladoria_limpeza_cortar_serie(a, agora);
  end loop;
  update genesis_private.zeladoria_limpeza_lideres x set fim_em = statement_timestamp(), encerrado_por = genesis_private.ator() where x.equipe_id = equipe and x.fim_em is null;
  update genesis_private.zeladoria_limpeza_membros x set fim_em = statement_timestamp(), encerrado_por = genesis_private.ator() where x.equipe_id = equipe and x.fim_em is null;
  update genesis_private.zeladoria_limpeza_equipes x set encerrada_em = statement_timestamp(), encerrada_por = genesis_private.ator(), encerramento_motivo = m
    where x.equipe_id = equipe;
  perform genesis_private.auditar('zeladoria_limpeza_encerrar', op, cmd, 'zeladoria_limpeza_equipe', equipe, campus, null);
  return equipe;
end $$;

create function public.zeladoria_limpeza_pessoas(campus uuid, busca text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  perform genesis_private.zeladoria_limpeza_exigir_gestor(campus);
  if char_length(btrim(coalesce(busca, ''))) < 2 then return '[]'::jsonb; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('id', x.pessoa_id, 'nome', x.nome, 'menor', genesis_private.zeladoria_limpeza_menor(x.pessoa_id)) order by x.nome) from (
    select p.pessoa_id, p.nome from public.pessoas p
    where p.nome ilike '%' || btrim(busca) || '%' and genesis_private.gc_genesiano(p.pessoa_id, campus)
    order by p.nome limit 20) x), '[]'::jsonb);
end $$;

-- Composição de uma ocorrência: integrantes e líder vigentes no início dela.
create function genesis_private.zeladoria_limpeza_composicao(equipe uuid, momento timestamptz) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'participantes', coalesce((select jsonb_agg(p.nome order by p.nome) from genesis_private.zeladoria_limpeza_membros m
      join public.pessoas p using (pessoa_id) where m.equipe_id = equipe and m.inicio_em <= momento and (m.fim_em is null or m.fim_em > momento)), '[]'::jsonb),
    'pessoas', coalesce((select jsonb_agg(m.pessoa_id) from genesis_private.zeladoria_limpeza_membros m
      where m.equipe_id = equipe and m.inicio_em <= momento and (m.fim_em is null or m.fim_em > momento)), '[]'::jsonb),
    'lider', (select p.nome from genesis_private.zeladoria_limpeza_lideres l join public.pessoas p using (pessoa_id)
      where l.equipe_id = equipe and l.inicio_em <= momento and (l.fim_em is null or l.fim_em > momento) limit 1),
    'lider_pessoa', (select l.pessoa_id from genesis_private.zeladoria_limpeza_lideres l
      where l.equipe_id = equipe and l.inicio_em <= momento and (l.fim_em is null or l.fim_em > momento) limit 1))
$$;

-- Área Limpeza da Zeladoria: liderança e Master organizam; supervisão e Obreiro consultam a escala.
create function public.zeladoria_limpeza(campus uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare gestor boolean := genesis_private.zeladoria_gestor(campus);
  supervisor boolean := genesis_private.zeladoria_supervisor(campus);
  obreiro boolean := genesis_private.zeladoria_obreiro(campus);
  fuso text; hoje date;
begin
  if not (gestor or supervisor or obreiro) then
    return jsonb_build_object('perfil', jsonb_build_object('gestor', false, 'supervisor', false, 'obreiro', false));
  end if;
  select c.fuso_iana into fuso from public.campus c where c.campus_id = campus;
  hoje := (statement_timestamp() at time zone fuso)::date;
  return jsonb_build_object(
    'perfil', jsonb_build_object('gestor', gestor, 'supervisor', supervisor, 'obreiro', obreiro),
    'campus', (select c.nome from public.campus c where c.campus_id = campus),
    'agora', to_char(statement_timestamp() at time zone fuso, 'YYYY-MM-DD"T"HH24:MI'),
    'espacos', case when gestor then coalesce((select jsonb_agg(jsonb_build_object('id', e.espaco_id, 'nome', e.nome) order by lower(e.nome))
      from genesis_private.igrejas_espacos e where e.campus_id = campus and e.ativo), '[]'::jsonb) end,
    'equipes', coalesce((select jsonb_agg(jsonb_build_object('id', q.equipe_id, 'nome', q.nome,
        'ambientes', coalesce((select jsonb_agg(jsonb_build_object('id', s.espaco_id, 'nome', s.nome) order by s.nome)
          from genesis_private.zeladoria_limpeza_ambientes x join genesis_private.igrejas_espacos s using (espaco_id) where x.equipe_id = q.equipe_id), '[]'::jsonb),
        'integrantes', coalesce((select jsonb_agg(jsonb_build_object('pessoa', m.pessoa_id, 'nome', p.nome, 'desde', m.inicio_em,
            'lider', exists(select 1 from genesis_private.zeladoria_limpeza_lideres l where l.equipe_id = q.equipe_id and l.pessoa_id = m.pessoa_id and l.fim_em is null),
            'vinculo', genesis_private.gc_genesiano(m.pessoa_id, campus)) order by p.nome)
          from genesis_private.zeladoria_limpeza_membros m join public.pessoas p using (pessoa_id) where m.equipe_id = q.equipe_id and m.fim_em is null), '[]'::jsonb),
        'programacao', (select jsonb_build_object('atividade', a.atividade_id, 'inicio', to_char(a.inicio_local, 'YYYY-MM-DD"T"HH24:MI'),
            'fim', to_char(a.fim_local, 'YYYY-MM-DD"T"HH24:MI'), 'frequencia', a.frequencia, 'intervalo', a.intervalo, 'limite', a.limite_dia)
          from genesis_private.zeladoria_limpeza_series s join genesis_private.agenda_atividades a using (atividade_id)
          where s.equipe_id = q.equipe_id and a.estado <> 'cancelada' order by s.criada_em desc limit 1)) order by lower(q.nome))
      from genesis_private.zeladoria_limpeza_equipes q where q.campus_id = campus and q.encerrada_em is null), '[]'::jsonb),
    'ocorrencias', coalesce((select jsonb_agg(jsonb_build_object('equipe', o.equipe_id, 'nome', q.nome, 'atividade', o.atividade_id,
        'data_original', o.data_original, 'inicio', to_char(o.inicio, 'YYYY-MM-DD"T"HH24:MI'), 'fim', to_char(o.fim, 'YYYY-MM-DD"T"HH24:MI'),
        'cancelada', o.cancelada, 'alterada', o.revisao > 0,
        'ambientes', (select string_agg(s.nome, ', ' order by s.nome) from genesis_private.zeladoria_limpeza_ambientes x
          join genesis_private.igrejas_espacos s using (espaco_id) where x.equipe_id = o.equipe_id))
        || (genesis_private.zeladoria_limpeza_composicao(o.equipe_id, o.inicio at time zone fuso) - 'pessoas' - 'lider_pessoa')
        order by o.inicio, q.nome)
      from genesis_private.zeladoria_limpeza_ocorrencias(campus, hoje, hoje + 41) o
      join genesis_private.zeladoria_limpeza_equipes q on q.equipe_id = o.equipe_id
      where o.inicio >= (statement_timestamp() at time zone fuso) - interval '12 hours'), '[]'::jsonb),
    'encerradas', case when gestor or supervisor then coalesce((select jsonb_agg(jsonb_build_object('id', q.equipe_id, 'nome', q.nome,
        'encerrada_em', q.encerrada_em, 'motivo', q.encerramento_motivo, 'por', genesis_private.zeladoria_man_nome(q.encerrada_por)) order by q.encerrada_em desc)
      from (select * from genesis_private.zeladoria_limpeza_equipes x where x.campus_id = campus and x.encerrada_em is not null
        order by x.encerrada_em desc limit 30) q), '[]'::jsonb) end);
end $$;

-- Área pessoal: as próprias escalas de limpeza (em qualquer modo), nos campus em que a pessoa integra equipe.
create function public.zeladoria_limpeza_minha() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare eu uuid := genesis_private.curso_pessoa();
begin
  if eu is null then return jsonb_build_object('ocorrencias', '[]'::jsonb); end if;
  return jsonb_build_object('ocorrencias', coalesce((select jsonb_agg(y.item order by y.inicio) from (
    select o.inicio, jsonb_build_object('campus', c.nome, 'equipe', q.nome, 'inicio', to_char(o.inicio, 'YYYY-MM-DD"T"HH24:MI'),
        'fim', to_char(o.fim, 'YYYY-MM-DD"T"HH24:MI'), 'cancelada', o.cancelada,
        'ambientes', (select string_agg(s.nome, ', ' order by s.nome) from genesis_private.zeladoria_limpeza_ambientes x
          join genesis_private.igrejas_espacos s using (espaco_id) where x.equipe_id = o.equipe_id),
        'participantes', k.comp->'participantes', 'lider', k.comp->'lider', 'sou_lider', (k.comp->>'lider_pessoa')::uuid = eu) as item
    from (select distinct m.campus_id from genesis_private.zeladoria_limpeza_membros m where m.pessoa_id = eu
        and (m.fim_em is null or m.fim_em > statement_timestamp() - interval '1 day')) cm
    join public.campus c on c.campus_id = cm.campus_id
    cross join lateral genesis_private.zeladoria_limpeza_ocorrencias(cm.campus_id, (statement_timestamp() at time zone c.fuso_iana)::date,
      (statement_timestamp() at time zone c.fuso_iana)::date + 41) o
    join genesis_private.zeladoria_limpeza_equipes q on q.equipe_id = o.equipe_id
    cross join lateral (select genesis_private.zeladoria_limpeza_composicao(o.equipe_id, o.inicio at time zone c.fuso_iana) as comp) k
    where o.inicio >= (statement_timestamp() at time zone c.fuso_iana) - interval '12 hours'
      and k.comp->'pessoas' @> to_jsonb(array[eu])) y), '[]'::jsonb));
end $$;

do $$ begin
  execute 'revoke all on table genesis_private.zeladoria_limpeza_equipes, genesis_private.zeladoria_limpeza_ambientes, genesis_private.zeladoria_limpeza_membros,
    genesis_private.zeladoria_limpeza_lideres, genesis_private.zeladoria_limpeza_series from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_limpeza_menor(uuid), genesis_private.zeladoria_limpeza_ocorrencias(uuid,date,date),
    genesis_private.zeladoria_limpeza_cortar_serie(uuid,timestamp), genesis_private.zeladoria_limpeza_equipe_ativa(uuid,uuid),
    genesis_private.zeladoria_limpeza_exigir_gestor(uuid), genesis_private.zeladoria_limpeza_composicao(uuid,timestamptz) from public, anon, authenticated';
  execute 'revoke all on function public.zeladoria_limpeza_equipe_salvar(uuid,uuid,uuid,text,uuid[]),
    public.zeladoria_limpeza_programar(uuid,uuid,uuid,timestamp,timestamp,text,integer,date),
    public.zeladoria_limpeza_ocorrencia(uuid,uuid,uuid,uuid,date,timestamp,timestamp,boolean,text),
    public.zeladoria_limpeza_participante(uuid,uuid,uuid,uuid,boolean), public.zeladoria_limpeza_lider(uuid,uuid,uuid,uuid),
    public.zeladoria_limpeza_encerrar(uuid,uuid,uuid,text), public.zeladoria_limpeza_pessoas(uuid,text),
    public.zeladoria_limpeza(uuid), public.zeladoria_limpeza_minha() from public, anon';
  execute 'grant execute on function public.zeladoria_limpeza_equipe_salvar(uuid,uuid,uuid,text,uuid[]),
    public.zeladoria_limpeza_programar(uuid,uuid,uuid,timestamp,timestamp,text,integer,date),
    public.zeladoria_limpeza_ocorrencia(uuid,uuid,uuid,uuid,date,timestamp,timestamp,boolean,text),
    public.zeladoria_limpeza_participante(uuid,uuid,uuid,uuid,boolean), public.zeladoria_limpeza_lider(uuid,uuid,uuid,uuid),
    public.zeladoria_limpeza_encerrar(uuid,uuid,uuid,text), public.zeladoria_limpeza_pessoas(uuid,text),
    public.zeladoria_limpeza(uuid), public.zeladoria_limpeza_minha() to authenticated';
end $$;
