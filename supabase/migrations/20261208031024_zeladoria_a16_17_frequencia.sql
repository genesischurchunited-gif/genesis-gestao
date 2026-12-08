-- A16-17 · Líder funcional e frequência da limpeza (Zeladoria · Limpeza).
-- 1. Líder por ocorrência: a liderança da Zeladoria (ou o Master) pode designar, para uma data específica, outro integrante como
--    líder; sem designação, vale o líder da equipe vigente no início da ocorrência. Histórico preservado (a mais recente vale).
-- 2. Frequência: o líder da ocorrência registra presença, ausência justificada ou ausência não justificada dos integrantes daquela
--    data, somente da própria equipe e somente em ocorrências realizadas (iniciadas e não canceladas). A liderança da Zeladoria
--    supervisiona e pode corrigir; supervisão (pastor responsável, eixo Administração, Gestor) consulta. Correção substitui o
--    registro anterior, que fica no histórico.
-- 3. Alerta: duas ausências não justificadas consecutivas da mesma pessoa, na mesma equipe, considerando apenas ocorrências com
--    frequência registrada para ela, geram alerta interno à liderança da Zeladoria e ao pastor do eixo da Zeladoria (eixo do
--    componente no catálogo). Ocorrências canceladas ou sem registro não contam; presença ou justificativa interrompem a sequência.
--    Um alerta por par de ocorrências e pessoa. Sem punição automática nem efeito sobre vínculos ou frequência ministerial.
-- Reversão: supabase/homologacao/reverter-zeladoria-a16-17.sql.

alter table genesis_private.alertas_internos drop constraint alertas_internos_tipo_check;
alter table genesis_private.alertas_internos add constraint alertas_internos_tipo_check check (tipo in ('contribuicao_alterada',
  'zeladoria_estoque_minimo','zeladoria_baixa','zeladoria_inventario','zeladoria_emprestimo','zeladoria_manutencao','zeladoria_ambiente',
  'zeladoria_limpeza_ausencias'));

create table genesis_private.zeladoria_limpeza_lider_ocorrencias (
  designacao_id uuid primary key default gen_random_uuid(),
  equipe_id uuid not null,
  campus_id uuid not null,
  atividade_id uuid not null references genesis_private.agenda_atividades(atividade_id),
  data_original date not null,
  pessoa_id uuid references public.pessoas(pessoa_id),
  autor uuid not null references genesis_private.usuarios(usuario_id),
  criado_em timestamptz not null default clock_timestamp(),
  foreign key (campus_id, equipe_id) references genesis_private.zeladoria_limpeza_equipes(campus_id, equipe_id)
);
create index zeladoria_limpeza_lider_ocorrencias_busca on genesis_private.zeladoria_limpeza_lider_ocorrencias (atividade_id, data_original, criado_em desc);

create table genesis_private.zeladoria_limpeza_frequencias (
  registro_id uuid primary key default gen_random_uuid(),
  equipe_id uuid not null,
  campus_id uuid not null,
  atividade_id uuid not null references genesis_private.agenda_atividades(atividade_id),
  data_original date not null,
  ocorrencia_inicio timestamp not null,
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  situacao text not null check (situacao in ('presente','ausencia_justificada','ausencia_nao_justificada')),
  justificativa text check (justificativa is null or char_length(justificativa) between 1 and 300),
  autor uuid not null references genesis_private.usuarios(usuario_id),
  registrado_em timestamptz not null default clock_timestamp(),
  substituido_em timestamptz,
  substituido_por uuid references genesis_private.usuarios(usuario_id),
  check ((substituido_em is null) = (substituido_por is null)),
  foreign key (campus_id, equipe_id) references genesis_private.zeladoria_limpeza_equipes(campus_id, equipe_id)
);
create unique index zeladoria_limpeza_frequencias_vigente on genesis_private.zeladoria_limpeza_frequencias (atividade_id, data_original, pessoa_id)
  where substituido_em is null;
create index zeladoria_limpeza_frequencias_pessoa on genesis_private.zeladoria_limpeza_frequencias (equipe_id, pessoa_id, ocorrencia_inicio)
  where substituido_em is null;

alter table genesis_private.zeladoria_limpeza_lider_ocorrencias enable row level security;
alter table genesis_private.zeladoria_limpeza_frequencias enable row level security;

-- Ocorrência de uma série da equipe (mesmo cálculo da Agenda).
create function genesis_private.zeladoria_limpeza_ocorrencia_de(campus uuid, equipe uuid, atividade uuid, dia date)
returns table(inicio timestamp, fim timestamp, cancelada boolean)
language sql stable security definer set search_path = '' as $$
  select o.inicio, o.fim, o.cancelada from genesis_private.zeladoria_limpeza_ocorrencias(campus, dia - 31, dia + 31) o
  where o.equipe_id = equipe and o.atividade_id = atividade and o.data_original = dia limit 1
$$;

-- Líder de uma ocorrência: designação específica mais recente; sem ela, líder da equipe vigente no início da ocorrência.
create function genesis_private.zeladoria_limpeza_lider_de(equipe uuid, atividade uuid, dia date, momento timestamptz) returns uuid
language sql stable security definer set search_path = '' as $$
  select coalesce(
    (select d.pessoa_id from genesis_private.zeladoria_limpeza_lider_ocorrencias d
      where d.equipe_id = equipe and d.atividade_id = atividade and d.data_original = dia order by d.criado_em desc limit 1),
    (select l.pessoa_id from genesis_private.zeladoria_limpeza_lideres l
      where l.equipe_id = equipe and l.inicio_em <= momento and (l.fim_em is null or l.fim_em > momento) limit 1))
$$;

-- Composição de uma ocorrência específica: integrantes vigentes no início e líder da ocorrência.
create function genesis_private.zeladoria_limpeza_composicao(equipe uuid, atividade uuid, dia date, momento timestamptz) returns jsonb
language sql stable security definer set search_path = '' as $$
  select genesis_private.zeladoria_limpeza_composicao(equipe, momento) || jsonb_build_object(
    'lider', (select p.nome from public.pessoas p where p.pessoa_id = k.lider),
    'lider_pessoa', k.lider,
    'lider_ocorrencia', exists(select 1 from genesis_private.zeladoria_limpeza_lider_ocorrencias d
      where d.equipe_id = equipe and d.atividade_id = atividade and d.data_original = dia and d.pessoa_id is not null
        and d.criado_em = (select max(x.criado_em) from genesis_private.zeladoria_limpeza_lider_ocorrencias x
          where x.equipe_id = equipe and x.atividade_id = atividade and x.data_original = dia)))
  from (select genesis_private.zeladoria_limpeza_lider_de(equipe, atividade, dia, momento) as lider) k
$$;

create function genesis_private.zeladoria_pastor_eixo_pessoas(campus uuid) returns setof uuid
language sql stable security definer set search_path = '' as $$
  select l.pessoa_id from genesis_private.liderancas_eixo l
    join public.componentes_institucionais c on c.eixo_id = l.eixo_id and c.componente_id = genesis_private.zeladoria_componente()
    left join genesis_private.vinculos_pessoa_campus v on v.vinculo_id = l.vinculo_local_id
    where l.inicio_em <= statement_timestamp() and (l.fim_em is null or l.fim_em > statement_timestamp())
      and (l.vinculo_local_id is null or (v.campus_id = campus and v.fim_em is null))
$$;

-- Avalia a sequência de ausências não justificadas de uma pessoa em torno de um registro e alerta (uma vez por par).
create function genesis_private.zeladoria_limpeza_avaliar_sequencia(campus uuid, equipe uuid, pessoa uuid, atividade uuid, dia date)
returns integer language plpgsql security definer set search_path = '' as $$
declare atual genesis_private.zeladoria_limpeza_frequencias%rowtype; vizinho genesis_private.zeladoria_limpeza_frequencias%rowtype;
  segundo genesis_private.zeladoria_limpeza_frequencias%rowtype; primeiro genesis_private.zeladoria_limpeza_frequencias%rowtype;
  chave text; n integer := 0; k integer; nome_p text; nome_e text; fuso text;
begin
  select * into atual from genesis_private.zeladoria_limpeza_frequencias f
    where f.atividade_id = atividade and f.data_original = dia and f.pessoa_id = pessoa and f.substituido_em is null;
  if atual.registro_id is null or atual.situacao <> 'ausencia_nao_justificada' then return 0; end if;
  select c.fuso_iana into fuso from public.campus c where c.campus_id = campus;
  select p.nome into nome_p from public.pessoas p where p.pessoa_id = pessoa;
  select q.nome into nome_e from genesis_private.zeladoria_limpeza_equipes q where q.equipe_id = equipe;
  for vizinho in select z.* from (
    (select * from genesis_private.zeladoria_limpeza_frequencias f where f.equipe_id = equipe and f.pessoa_id = pessoa and f.substituido_em is null
      and (f.ocorrencia_inicio, f.registro_id) < (atual.ocorrencia_inicio, atual.registro_id) order by f.ocorrencia_inicio desc, f.registro_id desc limit 1)
    union all
    (select * from genesis_private.zeladoria_limpeza_frequencias f where f.equipe_id = equipe and f.pessoa_id = pessoa and f.substituido_em is null
      and (f.ocorrencia_inicio, f.registro_id) > (atual.ocorrencia_inicio, atual.registro_id) order by f.ocorrencia_inicio, f.registro_id limit 1)) z
  loop
    if vizinho.situacao <> 'ausencia_nao_justificada' then continue; end if;
    if vizinho.ocorrencia_inicio < atual.ocorrencia_inicio then primeiro := vizinho; segundo := atual; else primeiro := atual; segundo := vizinho; end if;
    chave := md5(equipe || ':' || pessoa || ':' || primeiro.atividade_id || ':' || primeiro.data_original || ':' || segundo.atividade_id || ':' || segundo.data_original);
    if exists(select 1 from genesis_private.alertas_internos a where a.tipo = 'zeladoria_limpeza_ausencias' and a.campus_id = campus and a.dados->>'chave' = chave) then
      continue; end if;
    insert into genesis_private.alertas_internos(campus_id, pessoa_id, tipo, titulo, dados)
    select distinct campus, x, 'zeladoria_limpeza_ausencias',
      left('Limpeza: duas ausências seguidas sem justificativa · ' || nome_p || ' (' || nome_e || ', ' || to_char(primeiro.ocorrencia_inicio, 'DD/MM')
        || ' e ' || to_char(segundo.ocorrencia_inicio, 'DD/MM') || ')', 160),
      jsonb_build_object('chave', chave, 'equipe', equipe, 'pessoa', pessoa,
        'ocorrencias', jsonb_build_array(jsonb_build_object('atividade', primeiro.atividade_id, 'data', primeiro.data_original),
          jsonb_build_object('atividade', segundo.atividade_id, 'data', segundo.data_original)))
    from (select genesis_private.zeladoria_emp_lideranca(campus) as x union select genesis_private.zeladoria_pastor_eixo_pessoas(campus)) d
    where x is not null;
    get diagnostics k = row_count; n := n + k;
  end loop;
  return n;
end $$;

-- Designa (ou retorna ao líder da equipe, com pessoa nula) o líder de uma ocorrência. Liderança da Zeladoria ou Master.
create function public.zeladoria_limpeza_lider_ocorrencia(op uuid, campus uuid, equipe uuid, atividade uuid, data_original date, pessoa uuid)
returns uuid language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, equipe, atividade, data_original, pessoa); o record; fuso text;
begin
  perform genesis_private.zeladoria_limpeza_exigir_gestor(campus);
  perform genesis_private.zeladoria_limpeza_equipe_ativa(campus, equipe);
  select * into o from genesis_private.zeladoria_limpeza_ocorrencia_de(campus, equipe, atividade, data_original);
  if o.inicio is null then raise exception 'Ocorrência não encontrada nesta equipe.' using errcode = '22023'; end if;
  if o.cancelada then raise exception 'Ocorrência cancelada.' using errcode = '22023'; end if;
  select c.fuso_iana into fuso from public.campus c where c.campus_id = campus;
  if pessoa is not null and not (genesis_private.zeladoria_limpeza_composicao(equipe, o.inicio at time zone fuso)->'pessoas' @> to_jsonb(array[pessoa])) then
    raise exception 'O líder da ocorrência é escolhido entre os integrantes daquela data.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_limpeza_lider_ocorrencia', op, cmd);
  if registro is not null then return registro; end if;
  perform pg_advisory_xact_lock(hashtextextended('zeladoria-limpeza:' || equipe, 0));
  insert into genesis_private.zeladoria_limpeza_lider_ocorrencias(equipe_id, campus_id, atividade_id, data_original, pessoa_id, autor)
    values (equipe, campus, atividade, data_original, pessoa, genesis_private.ator()) returning designacao_id into registro;
  perform genesis_private.auditar('zeladoria_limpeza_lider_ocorrencia', op, cmd, 'zeladoria_limpeza_equipe', equipe, campus, null);
  return registro;
end $$;

-- Registra a frequência de uma ocorrência realizada: [{pessoa, situacao, justificativa}].
create function public.zeladoria_limpeza_frequencia_registrar(op uuid, campus uuid, equipe uuid, atividade uuid, data_original date, registros jsonb)
returns integer language plpgsql security definer set search_path = '' as $$
declare cmd jsonb := jsonb_build_array(campus, equipe, atividade, data_original, registros); registro uuid; o record; fuso text; agora timestamp;
  comp jsonb; lider uuid; gestor boolean := genesis_private.zeladoria_gestor(campus); eu uuid := genesis_private.curso_pessoa();
  r jsonb; p uuid; sit text; jus text; ant genesis_private.zeladoria_limpeza_frequencias%rowtype; alterados integer := 0;
begin
  select c.fuso_iana into fuso from public.campus c where c.campus_id = campus;
  if fuso is null then raise exception 'Campus inválido.' using errcode = '22023'; end if;
  select * into o from genesis_private.zeladoria_limpeza_ocorrencia_de(campus, equipe, atividade, data_original);
  if o.inicio is null or not exists(select 1 from genesis_private.zeladoria_limpeza_equipes q where q.equipe_id = equipe and q.campus_id = campus) then
    raise exception 'Ocorrência não encontrada nesta equipe.' using errcode = '22023'; end if;
  lider := genesis_private.zeladoria_limpeza_lider_de(equipe, atividade, data_original, o.inicio at time zone fuso);
  if not (gestor or (eu is not null and eu = lider)) then
    raise exception 'Somente o líder desta limpeza registra a frequência da própria equipe; a liderança da Zeladoria supervisiona.' using errcode = '42501'; end if;
  agora := statement_timestamp() at time zone fuso;
  if o.cancelada then raise exception 'Ocorrência cancelada não tem frequência.' using errcode = '22023'; end if;
  if o.inicio > agora then raise exception 'A frequência é registrada somente depois do início da limpeza.' using errcode = '22023'; end if;
  if jsonb_typeof(registros) <> 'array' or jsonb_array_length(registros) = 0 or jsonb_array_length(registros) > 200 then
    raise exception 'Informe a frequência dos integrantes.' using errcode = '22023'; end if;
  comp := genesis_private.zeladoria_limpeza_composicao(equipe, o.inicio at time zone fuso);
  for r in select * from jsonb_array_elements(registros) loop
    p := nullif(r->>'pessoa', '')::uuid; sit := r->>'situacao'; jus := nullif(btrim(coalesce(r->>'justificativa', '')), '');
    if p is null or not (comp->'pessoas' @> to_jsonb(array[p])) then
      raise exception 'Pessoa fora da composição desta limpeza.' using errcode = '22023'; end if;
    if coalesce(sit, '') not in ('presente','ausencia_justificada','ausencia_nao_justificada') then
      raise exception 'Situação de frequência inválida.' using errcode = '22023'; end if;
    if jus is not null and char_length(jus) > 300 then raise exception 'Justificativa muito longa.' using errcode = '22023'; end if;
  end loop;
  if (select count(distinct x->>'pessoa') from jsonb_array_elements(registros) x) <> jsonb_array_length(registros) then
    raise exception 'Pessoa repetida no registro.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_limpeza_frequencia_registrar', op, cmd);
  if registro is not null then return 0; end if;
  perform pg_advisory_xact_lock(hashtextextended('zeladoria-limpeza:' || equipe, 0));
  for r in select * from jsonb_array_elements(registros) loop
    p := (r->>'pessoa')::uuid; sit := r->>'situacao'; jus := nullif(btrim(coalesce(r->>'justificativa', '')), '');
    select * into ant from genesis_private.zeladoria_limpeza_frequencias f
      where f.atividade_id = atividade and f.data_original = zeladoria_limpeza_frequencia_registrar.data_original and f.pessoa_id = p and f.substituido_em is null for update;
    if ant.registro_id is not null and ant.situacao = sit and ant.justificativa is not distinct from jus then continue; end if;
    if ant.registro_id is not null then
      update genesis_private.zeladoria_limpeza_frequencias f set substituido_em = clock_timestamp(), substituido_por = genesis_private.ator()
        where f.registro_id = ant.registro_id;
    end if;
    insert into genesis_private.zeladoria_limpeza_frequencias(equipe_id, campus_id, atividade_id, data_original, ocorrencia_inicio, pessoa_id, situacao, justificativa, autor)
      values (equipe, campus, atividade, data_original, o.inicio, p, sit, jus, genesis_private.ator());
    alterados := alterados + 1;
    perform genesis_private.zeladoria_limpeza_avaliar_sequencia(campus, equipe, p, atividade, data_original);
  end loop;
  perform genesis_private.auditar('zeladoria_limpeza_frequencia_registrar', op, cmd, 'zeladoria_limpeza_equipe', equipe, campus, null);
  return alterados;
end $$;

-- Detalhe de uma ocorrência: composição, líder, frequência vigente e histórico.
create function public.zeladoria_limpeza_frequencia(campus uuid, equipe uuid, atividade uuid, data_original date) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare gestor boolean := genesis_private.zeladoria_gestor(campus); supervisor boolean := genesis_private.zeladoria_supervisor(campus);
  eu uuid := genesis_private.curso_pessoa(); o record; fuso text; lider uuid; momento timestamptz; q genesis_private.zeladoria_limpeza_equipes%rowtype;
begin
  select c.fuso_iana into fuso from public.campus c where c.campus_id = campus;
  select * into q from genesis_private.zeladoria_limpeza_equipes x where x.equipe_id = equipe and x.campus_id = campus;
  select * into o from genesis_private.zeladoria_limpeza_ocorrencia_de(campus, equipe, atividade, data_original);
  if fuso is null or q.equipe_id is null or o.inicio is null then raise exception 'Ocorrência não encontrada nesta equipe.' using errcode = '22023'; end if;
  momento := o.inicio at time zone fuso;
  lider := genesis_private.zeladoria_limpeza_lider_de(equipe, atividade, data_original, momento);
  if not (gestor or supervisor or (eu is not null and eu = lider)) then
    raise exception 'Frequência disponível ao líder desta limpeza e à liderança da Zeladoria.' using errcode = '42501'; end if;
  return jsonb_build_object(
    'equipe', q.nome, 'equipe_id', equipe, 'atividade', atividade, 'data_original', data_original,
    'inicio', to_char(o.inicio, 'YYYY-MM-DD"T"HH24:MI'), 'fim', to_char(o.fim, 'YYYY-MM-DD"T"HH24:MI'), 'cancelada', o.cancelada,
    'realizada', not o.cancelada and o.inicio <= statement_timestamp() at time zone fuso,
    'lider', (select p.nome from public.pessoas p where p.pessoa_id = lider), 'lider_pessoa', lider,
    'lider_ocorrencia', genesis_private.zeladoria_limpeza_composicao(equipe, atividade, data_original, momento)->'lider_ocorrencia',
    'pode_registrar', (gestor or (eu is not null and eu = lider)) and not o.cancelada and o.inicio <= statement_timestamp() at time zone fuso,
    'pode_designar', gestor and q.encerrada_em is null and not o.cancelada,
    'integrantes', coalesce((select jsonb_agg(jsonb_build_object('pessoa', m.pessoa_id, 'nome', p.nome, 'lider', m.pessoa_id = lider,
        'situacao', f.situacao, 'justificativa', f.justificativa, 'por', genesis_private.zeladoria_man_nome(f.autor), 'em', f.registrado_em) order by p.nome)
      from genesis_private.zeladoria_limpeza_membros m join public.pessoas p using (pessoa_id)
      left join genesis_private.zeladoria_limpeza_frequencias f on f.atividade_id = atividade and f.data_original = zeladoria_limpeza_frequencia.data_original
        and f.pessoa_id = m.pessoa_id and f.substituido_em is null
      where m.equipe_id = equipe and m.inicio_em <= momento and (m.fim_em is null or m.fim_em > momento)), '[]'::jsonb),
    'historico', coalesce((select jsonb_agg(jsonb_build_object('nome', p.nome, 'situacao', f.situacao, 'justificativa', f.justificativa,
        'por', genesis_private.zeladoria_man_nome(f.autor), 'em', f.registrado_em, 'substituido_em', f.substituido_em) order by f.registrado_em desc)
      from genesis_private.zeladoria_limpeza_frequencias f join public.pessoas p using (pessoa_id)
      where f.atividade_id = atividade and f.data_original = zeladoria_limpeza_frequencia.data_original and f.equipe_id = equipe), '[]'::jsonb));
end $$;

-- Limpezas realizadas nos últimos 60 dias, com resumo de frequência e sequências abertas (liderança e supervisão).
create function public.zeladoria_limpeza_realizadas(campus uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare fuso text; hoje date; agora timestamp;
begin
  if not (genesis_private.zeladoria_gestor(campus) or genesis_private.zeladoria_supervisor(campus)) then
    raise exception 'Consulta restrita à liderança e à supervisão da Zeladoria.' using errcode = '42501'; end if;
  select c.fuso_iana into fuso from public.campus c where c.campus_id = campus;
  agora := statement_timestamp() at time zone fuso; hoje := agora::date;
  return jsonb_build_object(
    'ocorrencias', coalesce((select jsonb_agg(y.item order by y.inicio desc) from (
      select o.inicio, jsonb_build_object('equipe', o.equipe_id, 'nome', q.nome, 'atividade', o.atividade_id, 'data_original', o.data_original,
        'inicio', to_char(o.inicio, 'YYYY-MM-DD"T"HH24:MI'), 'fim', to_char(o.fim, 'YYYY-MM-DD"T"HH24:MI'),
        'lider', k.comp->'lider', 'total', jsonb_array_length(k.comp->'pessoas'),
        'registrados', (select count(*) from genesis_private.zeladoria_limpeza_frequencias f where f.atividade_id = o.atividade_id
          and f.data_original = o.data_original and f.substituido_em is null),
        'presentes', (select count(*) from genesis_private.zeladoria_limpeza_frequencias f where f.atividade_id = o.atividade_id
          and f.data_original = o.data_original and f.substituido_em is null and f.situacao = 'presente'),
        'nao_justificadas', (select count(*) from genesis_private.zeladoria_limpeza_frequencias f where f.atividade_id = o.atividade_id
          and f.data_original = o.data_original and f.substituido_em is null and f.situacao = 'ausencia_nao_justificada')) as item
      from genesis_private.zeladoria_limpeza_ocorrencias(campus, hoje - 60, hoje) o
      join genesis_private.zeladoria_limpeza_equipes q on q.equipe_id = o.equipe_id
      cross join lateral (select genesis_private.zeladoria_limpeza_composicao(o.equipe_id, o.atividade_id, o.data_original, o.inicio at time zone fuso) as comp) k
      where not o.cancelada and o.inicio <= agora) y), '[]'::jsonb),
    'sequencias', coalesce((select jsonb_agg(jsonb_build_object('nome', p.nome, 'equipe', q.nome, 'desde', to_char(s.primeira, 'YYYY-MM-DD"T"HH24:MI'),
        'quantidade', s.n) order by p.nome)
      from (select z.equipe_id, z.pessoa_id, count(*) n, min(z.ocorrencia_inicio) primeira from (
          select f.*, sum(case when f.situacao = 'ausencia_nao_justificada' then 0 else 1 end)
            over (partition by f.equipe_id, f.pessoa_id order by f.ocorrencia_inicio desc, f.registro_id desc) quebra
          from genesis_private.zeladoria_limpeza_frequencias f where f.campus_id = campus and f.substituido_em is null) z
        where z.quebra = 0 group by z.equipe_id, z.pessoa_id having count(*) >= 2) s
      join public.pessoas p on p.pessoa_id = s.pessoa_id join genesis_private.zeladoria_limpeza_equipes q on q.equipe_id = s.equipe_id), '[]'::jsonb));
end $$;

-- Área pessoal do líder funcional: limpezas realizadas (60 dias) em que a pessoa é o líder, com frequência pendente.
create function public.zeladoria_limpeza_lideradas() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare eu uuid := genesis_private.curso_pessoa();
begin
  if eu is null then return jsonb_build_object('ocorrencias', '[]'::jsonb); end if;
  return jsonb_build_object('ocorrencias', coalesce((select jsonb_agg(y.item order by y.inicio desc) from (
    select o.inicio, jsonb_build_object('campus_id', c.campus_id, 'campus', c.nome, 'equipe', o.equipe_id, 'nome', q.nome, 'atividade', o.atividade_id,
        'data_original', o.data_original, 'inicio', to_char(o.inicio, 'YYYY-MM-DD"T"HH24:MI'), 'fim', to_char(o.fim, 'YYYY-MM-DD"T"HH24:MI'),
        'total', jsonb_array_length(genesis_private.zeladoria_limpeza_composicao(o.equipe_id, o.inicio at time zone c.fuso_iana)->'pessoas'),
        'registrados', (select count(*) from genesis_private.zeladoria_limpeza_frequencias f where f.atividade_id = o.atividade_id
          and f.data_original = o.data_original and f.substituido_em is null)) as item
    from (select distinct x.campus_id from (
        select m.campus_id from genesis_private.zeladoria_limpeza_membros m where m.pessoa_id = eu
          and (m.fim_em is null or m.fim_em > statement_timestamp() - interval '61 days')
        union select d.campus_id from genesis_private.zeladoria_limpeza_lider_ocorrencias d where d.pessoa_id = eu) x) cm
    join public.campus c on c.campus_id = cm.campus_id
    cross join lateral genesis_private.zeladoria_limpeza_ocorrencias(cm.campus_id, (statement_timestamp() at time zone c.fuso_iana)::date - 60,
      (statement_timestamp() at time zone c.fuso_iana)::date) o
    join genesis_private.zeladoria_limpeza_equipes q on q.equipe_id = o.equipe_id
    where not o.cancelada and o.inicio <= statement_timestamp() at time zone c.fuso_iana
      and genesis_private.zeladoria_limpeza_lider_de(o.equipe_id, o.atividade_id, o.data_original, o.inicio at time zone c.fuso_iana) = eu) y), '[]'::jsonb));
end $$;

-- A área Limpeza e a escala pessoal passam a mostrar o líder de cada ocorrência (designação específica ou líder da equipe).
create or replace function public.zeladoria_limpeza(campus uuid) returns jsonb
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
        || (genesis_private.zeladoria_limpeza_composicao(o.equipe_id, o.atividade_id, o.data_original, o.inicio at time zone fuso) - 'pessoas' - 'lider_pessoa')
        order by o.inicio, q.nome)
      from genesis_private.zeladoria_limpeza_ocorrencias(campus, hoje, hoje + 41) o
      join genesis_private.zeladoria_limpeza_equipes q on q.equipe_id = o.equipe_id
      where o.inicio >= (statement_timestamp() at time zone fuso) - interval '12 hours'), '[]'::jsonb),
    'encerradas', case when gestor or supervisor then coalesce((select jsonb_agg(jsonb_build_object('id', q.equipe_id, 'nome', q.nome,
        'encerrada_em', q.encerrada_em, 'motivo', q.encerramento_motivo, 'por', genesis_private.zeladoria_man_nome(q.encerrada_por)) order by q.encerrada_em desc)
      from (select * from genesis_private.zeladoria_limpeza_equipes x where x.campus_id = campus and x.encerrada_em is not null
        order by x.encerrada_em desc limit 30) q), '[]'::jsonb) end);
end $$;

create or replace function public.zeladoria_limpeza_minha() returns jsonb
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
    cross join lateral (select genesis_private.zeladoria_limpeza_composicao(o.equipe_id, o.atividade_id, o.data_original, o.inicio at time zone c.fuso_iana) as comp) k
    where o.inicio >= (statement_timestamp() at time zone c.fuso_iana) - interval '12 hours'
      and k.comp->'pessoas' @> to_jsonb(array[eu])) y), '[]'::jsonb));
end $$;

do $$ begin
  execute 'revoke all on table genesis_private.zeladoria_limpeza_lider_ocorrencias, genesis_private.zeladoria_limpeza_frequencias from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_limpeza_ocorrencia_de(uuid,uuid,uuid,date), genesis_private.zeladoria_limpeza_lider_de(uuid,uuid,date,timestamptz),
    genesis_private.zeladoria_limpeza_composicao(uuid,uuid,date,timestamptz), genesis_private.zeladoria_pastor_eixo_pessoas(uuid),
    genesis_private.zeladoria_limpeza_avaliar_sequencia(uuid,uuid,uuid,uuid,date) from public, anon, authenticated';
  execute 'revoke all on function public.zeladoria_limpeza_lider_ocorrencia(uuid,uuid,uuid,uuid,date,uuid),
    public.zeladoria_limpeza_frequencia_registrar(uuid,uuid,uuid,uuid,date,jsonb), public.zeladoria_limpeza_frequencia(uuid,uuid,uuid,date),
    public.zeladoria_limpeza_realizadas(uuid), public.zeladoria_limpeza_lideradas() from public, anon';
  execute 'grant execute on function public.zeladoria_limpeza_lider_ocorrencia(uuid,uuid,uuid,uuid,date,uuid),
    public.zeladoria_limpeza_frequencia_registrar(uuid,uuid,uuid,uuid,date,jsonb), public.zeladoria_limpeza_frequencia(uuid,uuid,uuid,date),
    public.zeladoria_limpeza_realizadas(uuid), public.zeladoria_limpeza_lideradas() to authenticated';
end $$;
