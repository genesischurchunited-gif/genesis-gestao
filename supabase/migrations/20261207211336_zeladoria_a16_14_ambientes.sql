-- A16-14 · Espaços, suspensões e reservas (Zeladoria · Ambientes).
-- Reutiliza o cadastro de espaços de Igrejas (igrejas_espacos), as reservas da Agenda (agenda_reservas) e a mesma trava por
-- campus das reservas. Liderança da Zeladoria (Líder Principal e Liderança Compartilhada) e Master suspendem e liberam
-- ambiente com justificativa, período e histórico; o Obreiro solicita suspensão e não determina. Durante a suspensão,
-- novas reservas do ambiente são recusadas no servidor; as existentes são identificadas como remanejamento pendente e
-- não são canceladas. Avisos internos às lideranças da Zeladoria, à Secretaria do campus, às lideranças pastorais
-- (pastor responsável e eixo Administração) e aos responsáveis das atividades afetadas. A liberação mantém o histórico.
-- O cadastro e a gestão de ambientes continuam com a Secretaria e demais autorizados (A10). Inspeção não é reserva.
-- Reversão: supabase/homologacao/reverter-zeladoria-a16-14.sql.

alter table genesis_private.alertas_internos drop constraint alertas_internos_tipo_check;
alter table genesis_private.alertas_internos add constraint alertas_internos_tipo_check check (tipo in ('contribuicao_alterada',
  'zeladoria_estoque_minimo','zeladoria_baixa','zeladoria_inventario','zeladoria_emprestimo','zeladoria_manutencao','zeladoria_ambiente'));

create table genesis_private.zeladoria_suspensoes (
  suspensao_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  espaco_id uuid not null,
  periodo tstzrange not null check (not isempty(periodo) and lower(periodo) is not null),
  motivo text not null check (char_length(motivo) between 3 and 500),
  criado_por uuid not null references genesis_private.usuarios(usuario_id),
  criado_em timestamptz not null default statement_timestamp(),
  liberado_em timestamptz,
  liberado_por uuid references genesis_private.usuarios(usuario_id),
  liberacao_motivo text check (liberacao_motivo is null or char_length(liberacao_motivo) between 3 and 500),
  foreign key (campus_id, espaco_id) references genesis_private.igrejas_espacos(campus_id, espaco_id),
  check ((liberado_em is null) = (liberado_por is null) and (liberado_em is null) = (liberacao_motivo is null))
);
create index zeladoria_suspensoes_espaco on genesis_private.zeladoria_suspensoes(espaco_id) where liberado_em is null;
alter table genesis_private.zeladoria_suspensoes enable row level security;

create table genesis_private.zeladoria_suspensao_pedidos (
  pedido_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  espaco_id uuid not null,
  periodo tstzrange not null check (not isempty(periodo) and lower(periodo) is not null),
  motivo text not null check (char_length(motivo) between 3 and 500),
  solicitante_pessoa_id uuid not null references public.pessoas(pessoa_id),
  solicitante_usuario uuid not null references genesis_private.usuarios(usuario_id),
  estado text not null default 'pendente' check (estado in ('pendente','atendido','recusado')),
  resposta text check (resposta is null or char_length(resposta) <= 500),
  decidido_por uuid references genesis_private.usuarios(usuario_id),
  decidido_em timestamptz,
  suspensao_id uuid references genesis_private.zeladoria_suspensoes(suspensao_id),
  criado_em timestamptz not null default statement_timestamp(),
  foreign key (campus_id, espaco_id) references genesis_private.igrejas_espacos(campus_id, espaco_id),
  check ((estado = 'pendente') = (decidido_em is null)),
  check ((estado = 'atendido') = (suspensao_id is not null))
);
alter table genesis_private.zeladoria_suspensao_pedidos enable row level security;

-- Histórico: a suspensão só recebe a liberação, uma vez; não é apagada.
create function genesis_private.zeladoria_suspensao_imutavel() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if tg_op = 'DELETE' then raise exception 'O histórico de suspensões não é apagado.' using errcode = '42501'; end if;
  if old.liberado_em is not null or new.suspensao_id <> old.suspensao_id or new.campus_id <> old.campus_id or new.espaco_id <> old.espaco_id
    or new.periodo <> old.periodo or new.motivo <> old.motivo or new.criado_por <> old.criado_por or new.criado_em <> old.criado_em then
    raise exception 'A suspensão registrada não é alterada; libere e registre outra.' using errcode = '42501';
  end if;
  return new;
end $$;
create trigger zeladoria_suspensao_imutavel before update or delete on genesis_private.zeladoria_suspensoes
  for each row execute function genesis_private.zeladoria_suspensao_imutavel();

-- Bloqueio de novas reservas incompatíveis (Agenda, ensaios e remarcações) durante a suspensão.
create function genesis_private.zeladoria_bloquear_reserva_suspensa() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if exists(select 1 from genesis_private.zeladoria_suspensoes s where s.espaco_id = new.espaco_id and s.liberado_em is null
      and s.periodo && new.periodo) then
    raise exception 'Ambiente suspenso pela Zeladoria neste período. Escolha outro ambiente ou horário.' using errcode = '23P01';
  end if;
  return new;
end $$;
create trigger zeladoria_bloquear_reserva_suspensa before insert on genesis_private.agenda_reservas
  for each row execute function genesis_private.zeladoria_bloquear_reserva_suspensa();

create function genesis_private.zeladoria_local_tz(campus uuid, valor timestamp) returns timestamptz
language sql stable security definer set search_path = '' as $$
  select valor at time zone (select c.fuso_iana from public.campus c where c.campus_id = campus)
$$;

-- Destinatários: Secretaria do campus (liderança e integrantes) e lideranças pastorais (pastor responsável e eixo Administração).
create function genesis_private.zeladoria_secretaria_pessoas(campus uuid) returns setof uuid
language sql stable security definer set search_path = '' as $$
  select x.pessoa_id from (
    select v.pessoa_id from genesis_private.ministerio_vinculos v join public.componentes_institucionais m using(componente_id)
      where m.codigo = 'secretaria' and m.ativo and v.campus_id = campus and v.fim_em is null and v.inicio_em <= statement_timestamp()
    union
    select l.pessoa_id from genesis_private.ministerio_liderancas l join public.componentes_institucionais m using(componente_id)
      where m.codigo = 'secretaria' and m.ativo and l.campus_id = campus and l.fim_em is null and l.inicio_em <= statement_timestamp()
        and l.classe in ('principal','compartilhada')) x
  where genesis_private.gc_genesiano(x.pessoa_id, campus)
$$;

create function genesis_private.zeladoria_pastoral_pessoas(campus uuid) returns setof uuid
language sql stable security definer set search_path = '' as $$
  select r.pessoa_id from genesis_private.campus_responsaveis r
    where r.campus_id = campus and r.funcao = 'pastor_responsavel' and r.fim_em is null and r.inicio_em <= statement_timestamp()
  union
  select l.pessoa_id from genesis_private.liderancas_eixo l join public.eixos e using(eixo_id)
    left join genesis_private.vinculos_pessoa_campus v on v.vinculo_id = l.vinculo_local_id
    where e.codigo = 'administracao' and l.inicio_em <= statement_timestamp() and (l.fim_em is null or l.fim_em > statement_timestamp())
      and (l.vinculo_local_id is null or (v.campus_id = campus and v.fim_em is null))
$$;

-- Reservas vigentes do ambiente que coincidem com a suspensão (remanejamento pendente; nada é cancelado).
create function genesis_private.zeladoria_suspensao_afetadas(s genesis_private.zeladoria_suspensoes) returns setof genesis_private.agenda_reservas
language sql stable security definer set search_path = '' as $$
  select r.* from genesis_private.agenda_reservas r
  where r.espaco_id = s.espaco_id and r.campus_id = s.campus_id and r.liberado_em is null and r.periodo && s.periodo
    and upper(r.periodo) > statement_timestamp()
$$;

create function genesis_private.zeladoria_reserva_titulo(r genesis_private.agenda_reservas, detalhe boolean) returns text
language sql stable security definer set search_path = '' as $$
  select case when r.fonte = 'agenda' then (select case when a.visibilidade = 'campus' or detalhe then a.titulo else 'Atividade reservada à gestão' end
      from genesis_private.agenda_atividades a where a.atividade_id = r.origem_id)
    when r.fonte = 'igrejas' then (select t.nome from genesis_private.tipos_culto t where t.tipo_id = r.origem_id) end
$$;

create function genesis_private.zeladoria_ambiente_alertar(s genesis_private.zeladoria_suspensoes, pessoas uuid[], titulo text, marco text, extra jsonb default '{}'::jsonb)
returns void language sql security definer set search_path = '' as $$
  insert into genesis_private.alertas_internos(campus_id, pessoa_id, tipo, titulo, dados)
  select distinct s.campus_id, x, 'zeladoria_ambiente', left(titulo, 160),
    jsonb_build_object('suspensao', s.suspensao_id, 'espaco', s.espaco_id, 'marco', marco) || extra
  from unnest(pessoas) x where x is not null and x is distinct from genesis_private.curso_pessoa()
$$;

create function genesis_private.zeladoria_periodo_texto(campus uuid, p tstzrange) returns text
language sql stable security definer set search_path = '' as $$
  select to_char(lower(p) at time zone c.fuso_iana, 'DD/MM HH24:MI') || case when upper(p) is null then ' sem data de término'
    else ' a ' || to_char(upper(p) at time zone c.fuso_iana, 'DD/MM HH24:MI') end
  from public.campus c where c.campus_id = campus
$$;

-- Registro comum da suspensão (direta ou por pedido atendido), sob a trava das reservas do campus.
create function genesis_private.zeladoria_suspender(campus uuid, espaco uuid, faixa tstzrange, motivo text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare s genesis_private.zeladoria_suspensoes%rowtype; nome text; afetadas int; responsaveis uuid[]; texto text;
begin
  perform pg_advisory_xact_lock(hashtextextended('agenda-espacos:' || campus, 0));
  select e.nome into nome from genesis_private.igrejas_espacos e where e.espaco_id = espaco and e.campus_id = campus and e.ativo;
  if nome is null then raise exception 'Ambiente não encontrado neste campus.' using errcode = '22023'; end if;
  if exists(select 1 from genesis_private.zeladoria_suspensoes x where x.espaco_id = espaco and x.liberado_em is null and x.periodo && faixa) then
    raise exception 'Já existe suspensão vigente deste ambiente no período.' using errcode = '23P01';
  end if;
  insert into genesis_private.zeladoria_suspensoes(campus_id, espaco_id, periodo, motivo, criado_por)
    values (campus, espaco, faixa, motivo, genesis_private.ator()) returning * into s;
  select count(distinct r.reserva_id), array_agg(distinct u.pessoa_id) filter (where u.pessoa_id is not null)
    into afetadas, responsaveis
    from genesis_private.zeladoria_suspensao_afetadas(s) r
    left join genesis_private.agenda_atividades a on r.fonte = 'agenda' and a.atividade_id = r.origem_id
    left join genesis_private.usuarios u on u.usuario_id in (r.criado_por, a.autor);
  texto := genesis_private.zeladoria_periodo_texto(campus, faixa);
  perform genesis_private.zeladoria_ambiente_alertar(s, array(select genesis_private.zeladoria_emp_lideranca(campus)
      union select genesis_private.zeladoria_secretaria_pessoas(campus) union select genesis_private.zeladoria_pastoral_pessoas(campus)),
    'Ambiente suspenso: ' || nome || ' (' || texto || ')' || case when afetadas > 0 then ' · ' || afetadas || ' reserva(s) a remanejar' else '' end,
    'suspensao', jsonb_build_object('afetadas', afetadas));
  if afetadas > 0 then
    perform genesis_private.zeladoria_ambiente_alertar(s, responsaveis,
      'Sua atividade precisa de remanejamento: ' || nome || ' suspenso (' || texto || ')', 'remanejamento', jsonb_build_object('afetadas', afetadas));
  end if;
  return s.suspensao_id;
end $$;

create function public.zeladoria_espaco_suspender(op uuid, campus uuid, espaco uuid, inicio timestamp, fim timestamp, motivo text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, espaco, inicio, fim, motivo); m text := nullif(btrim(coalesce(motivo, '')), '');
  faixa tstzrange;
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria do campus ou o Master suspende ambiente.' using errcode = '42501'; end if;
  if char_length(coalesce(m, '')) not between 3 and 500 then raise exception 'Informe a justificativa da suspensão.' using errcode = '22023'; end if;
  if inicio is null or (fim is not null and fim <= inicio) then raise exception 'Informe um período válido.' using errcode = '22023'; end if;
  faixa := tstzrange(genesis_private.zeladoria_local_tz(campus, inicio), genesis_private.zeladoria_local_tz(campus, fim), '[)');
  if upper(faixa) is not null and upper(faixa) <= statement_timestamp() then
    raise exception 'O período da suspensão já terminou.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_espaco_suspender', op, cmd);
  if registro is not null then return registro; end if;
  registro := genesis_private.zeladoria_suspender(campus, espaco, faixa, m);
  perform genesis_private.auditar('zeladoria_espaco_suspender', op, cmd, 'zeladoria_suspensao', registro, campus, null);
  return registro;
end $$;

create function public.zeladoria_espaco_liberar(op uuid, campus uuid, suspensao uuid, motivo text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, suspensao, motivo); m text := nullif(btrim(coalesce(motivo, '')), '');
  s genesis_private.zeladoria_suspensoes%rowtype; nome text;
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria do campus ou o Master libera ambiente.' using errcode = '42501'; end if;
  if char_length(coalesce(m, '')) not between 3 and 500 then raise exception 'Informe o motivo da liberação.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_espaco_liberar', op, cmd);
  if registro is not null then return registro; end if;
  perform pg_advisory_xact_lock(hashtextextended('agenda-espacos:' || campus, 0));
  update genesis_private.zeladoria_suspensoes x set liberado_em = statement_timestamp(), liberado_por = genesis_private.ator(), liberacao_motivo = m
    where x.suspensao_id = suspensao and x.campus_id = campus and x.liberado_em is null returning * into s;
  if s.suspensao_id is null then raise exception 'Suspensão vigente não encontrada neste campus.' using errcode = '22023'; end if;
  select e.nome into nome from genesis_private.igrejas_espacos e where e.espaco_id = s.espaco_id;
  perform genesis_private.zeladoria_ambiente_alertar(s, array(select genesis_private.zeladoria_emp_lideranca(campus)
      union select genesis_private.zeladoria_secretaria_pessoas(campus) union select genesis_private.zeladoria_pastoral_pessoas(campus)),
    'Ambiente liberado: ' || nome || ' (' || m || ')', 'liberacao');
  perform genesis_private.auditar('zeladoria_espaco_liberar', op, cmd, 'zeladoria_suspensao', s.suspensao_id, campus, null);
  return s.suspensao_id;
end $$;

-- Obreiro solicita suspensão; a liderança decide.
create function public.zeladoria_suspensao_solicitar(op uuid, campus uuid, espaco uuid, inicio timestamp, fim timestamp, motivo text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, espaco, inicio, fim, motivo); m text := nullif(btrim(coalesce(motivo, '')), '');
  faixa tstzrange; nome text;
begin
  if not genesis_private.zeladoria_obreiro(campus) then
    raise exception 'Somente o Obreiro do campus solicita suspensão; a liderança da Zeladoria suspende diretamente.' using errcode = '42501'; end if;
  if char_length(coalesce(m, '')) not between 3 and 500 then raise exception 'Informe a justificativa.' using errcode = '22023'; end if;
  if inicio is null or (fim is not null and fim <= inicio) then raise exception 'Informe um período válido.' using errcode = '22023'; end if;
  select e.nome into nome from genesis_private.igrejas_espacos e where e.espaco_id = espaco and e.campus_id = campus and e.ativo;
  if nome is null then raise exception 'Ambiente não encontrado neste campus.' using errcode = '22023'; end if;
  faixa := tstzrange(genesis_private.zeladoria_local_tz(campus, inicio), genesis_private.zeladoria_local_tz(campus, fim), '[)');
  if upper(faixa) is not null and upper(faixa) <= statement_timestamp() then raise exception 'O período já terminou.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_suspensao_solicitar', op, cmd);
  if registro is not null then return registro; end if;
  insert into genesis_private.zeladoria_suspensao_pedidos(campus_id, espaco_id, periodo, motivo, solicitante_pessoa_id, solicitante_usuario)
    values (campus, espaco, faixa, m, genesis_private.curso_pessoa(), genesis_private.ator()) returning pedido_id into registro;
  insert into genesis_private.alertas_internos(campus_id, pessoa_id, tipo, titulo, dados)
    select distinct campus, x, 'zeladoria_ambiente', left('Pedido de suspensão: ' || nome || ' (' || genesis_private.zeladoria_periodo_texto(campus, faixa) || ')', 160),
      jsonb_build_object('pedido', registro, 'espaco', espaco, 'marco', 'pedido')
    from genesis_private.zeladoria_emp_lideranca(campus) x where x is distinct from genesis_private.curso_pessoa();
  perform genesis_private.auditar('zeladoria_suspensao_solicitar', op, cmd, 'zeladoria_suspensao_pedido', registro, campus, null);
  return registro;
end $$;

create function public.zeladoria_suspensao_decidir(op uuid, campus uuid, pedido uuid, aprovar boolean, resposta text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, pedido, aprovar, resposta); r text := nullif(btrim(coalesce(resposta, '')), '');
  p genesis_private.zeladoria_suspensao_pedidos%rowtype; s uuid; nome text;
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria do campus ou o Master decide o pedido.' using errcode = '42501'; end if;
  if aprovar is null or (not aprovar and char_length(coalesce(r, '')) < 3) then
    raise exception 'Informe o motivo da recusa.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_suspensao_decidir', op, cmd);
  if registro is not null then return registro; end if;
  select x.* into p from genesis_private.zeladoria_suspensao_pedidos x where x.pedido_id = pedido and x.campus_id = campus for update;
  if p.pedido_id is null or p.estado <> 'pendente' then raise exception 'Pedido pendente não encontrado neste campus.' using errcode = '22023'; end if;
  if aprovar then
    if upper(p.periodo) is not null and upper(p.periodo) <= statement_timestamp() then
      raise exception 'O período pedido já terminou; recuse com justificativa.' using errcode = '22023'; end if;
    s := genesis_private.zeladoria_suspender(campus, p.espaco_id, p.periodo, p.motivo);
  end if;
  update genesis_private.zeladoria_suspensao_pedidos x set estado = case when aprovar then 'atendido' else 'recusado' end, resposta = r,
      decidido_por = genesis_private.ator(), decidido_em = statement_timestamp(), suspensao_id = s
    where x.pedido_id = p.pedido_id;
  select e.nome into nome from genesis_private.igrejas_espacos e where e.espaco_id = p.espaco_id;
  if p.solicitante_pessoa_id is distinct from genesis_private.curso_pessoa() then
    insert into genesis_private.alertas_internos(campus_id, pessoa_id, tipo, titulo, dados)
      values (campus, p.solicitante_pessoa_id, 'zeladoria_ambiente',
        left(case when aprovar then 'Pedido atendido: ' || nome || ' suspenso' else 'Pedido de suspensão recusado: ' || nome || ' (' || r || ')' end, 160),
        jsonb_build_object('pedido', p.pedido_id, 'espaco', p.espaco_id, 'marco', case when aprovar then 'pedido_atendido' else 'pedido_recusado' end));
  end if;
  perform genesis_private.auditar('zeladoria_suspensao_decidir', op, cmd, 'zeladoria_suspensao_pedido', p.pedido_id, campus, null);
  return p.pedido_id;
end $$;

-- Área Ambientes da Zeladoria: situação dos ambientes, suspensões, remanejamentos pendentes, pedidos e histórico.
create function public.zeladoria_ambientes(campus uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare gestor boolean := genesis_private.zeladoria_gestor(campus);
  supervisor boolean := genesis_private.zeladoria_supervisor(campus);
  obreiro boolean := genesis_private.zeladoria_obreiro(campus);
  detalhe boolean := gestor or supervisor;
  agenda boolean := genesis_private.pode_gerir_agenda(campus);
  fuso text; eu uuid := genesis_private.curso_pessoa();
begin
  if not (gestor or supervisor or obreiro) then
    return jsonb_build_object('perfil', jsonb_build_object('gestor', false, 'supervisor', false, 'obreiro', false));
  end if;
  select c.fuso_iana into fuso from public.campus c where c.campus_id = campus;
  return jsonb_build_object(
    'perfil', jsonb_build_object('gestor', gestor, 'supervisor', supervisor, 'obreiro', obreiro),
    'agora', to_char(statement_timestamp() at time zone fuso, 'YYYY-MM-DD"T"HH24:MI'),
    'espacos', coalesce((select jsonb_agg(jsonb_build_object('id', e.espaco_id, 'nome', e.nome, 'compartilhavel', e.compartilhavel,
        'suspenso', exists(select 1 from genesis_private.zeladoria_suspensoes s where s.espaco_id = e.espaco_id and s.liberado_em is null
          and s.periodo @> statement_timestamp()),
        'programada', exists(select 1 from genesis_private.zeladoria_suspensoes s where s.espaco_id = e.espaco_id and s.liberado_em is null
          and lower(s.periodo) > statement_timestamp())) order by lower(e.nome))
      from genesis_private.igrejas_espacos e where e.campus_id = campus and e.ativo), '[]'::jsonb),
    'suspensoes', coalesce((select jsonb_agg(jsonb_build_object('id', s.suspensao_id, 'espaco', s.espaco_id, 'nome', e.nome,
        'inicio', to_char(lower(s.periodo) at time zone fuso, 'YYYY-MM-DD"T"HH24:MI'),
        'fim', to_char(upper(s.periodo) at time zone fuso, 'YYYY-MM-DD"T"HH24:MI'), 'motivo', s.motivo,
        'vigente', s.periodo @> statement_timestamp(), 'autor', genesis_private.zeladoria_man_nome(s.criado_por), 'criado_em', s.criado_em,
        'afetadas', case when detalhe then coalesce((select jsonb_agg(jsonb_build_object('reserva', r.reserva_id, 'ocorrencia', r.ocorrencia_id,
            'titulo', coalesce(genesis_private.zeladoria_reserva_titulo(r, agenda), 'Atividade'),
            'inicio', to_char(lower(r.periodo) at time zone fuso, 'YYYY-MM-DD"T"HH24:MI'),
            'fim', to_char(upper(r.periodo) at time zone fuso, 'YYYY-MM-DD"T"HH24:MI')) order by lower(r.periodo))
          from genesis_private.zeladoria_suspensao_afetadas(s) r), '[]'::jsonb) end,
        'n_afetadas', (select count(*) from genesis_private.zeladoria_suspensao_afetadas(s) r)) order by lower(s.periodo), e.nome)
      from genesis_private.zeladoria_suspensoes s join genesis_private.igrejas_espacos e using(campus_id, espaco_id)
      where s.campus_id = campus and s.liberado_em is null and (upper(s.periodo) is null or upper(s.periodo) > statement_timestamp())), '[]'::jsonb),
    'pedidos', coalesce((select jsonb_agg(jsonb_build_object('id', p.pedido_id, 'espaco', p.espaco_id, 'nome', e.nome,
        'inicio', to_char(lower(p.periodo) at time zone fuso, 'YYYY-MM-DD"T"HH24:MI'),
        'fim', to_char(upper(p.periodo) at time zone fuso, 'YYYY-MM-DD"T"HH24:MI'), 'motivo', p.motivo, 'estado', p.estado, 'resposta', p.resposta,
        'solicitante', (select x.nome from public.pessoas x where x.pessoa_id = p.solicitante_pessoa_id), 'criado_em', p.criado_em,
        'decidido_em', p.decidido_em) order by (p.estado <> 'pendente'), p.criado_em desc)
      from (select y.* from genesis_private.zeladoria_suspensao_pedidos y where y.campus_id = campus
          and (detalhe or y.solicitante_pessoa_id = eu) and (y.estado = 'pendente' or y.decidido_em > statement_timestamp() - interval '90 days')
        order by y.criado_em desc limit 100) p join genesis_private.igrejas_espacos e on e.espaco_id = p.espaco_id), '[]'::jsonb),
    'historico', case when detalhe then coalesce((select jsonb_agg(jsonb_build_object('id', h.suspensao_id, 'nome', h.nome,
        'inicio', to_char(lower(h.periodo) at time zone fuso, 'YYYY-MM-DD"T"HH24:MI'),
        'fim', to_char(upper(h.periodo) at time zone fuso, 'YYYY-MM-DD"T"HH24:MI'), 'motivo', h.motivo,
        'autor', genesis_private.zeladoria_man_nome(h.criado_por), 'liberado_em', h.liberado_em,
        'liberado_por', genesis_private.zeladoria_man_nome(h.liberado_por), 'liberacao_motivo', h.liberacao_motivo) order by h.criado_em desc)
      from (select s.*, e.nome from genesis_private.zeladoria_suspensoes s join genesis_private.igrejas_espacos e using(campus_id, espaco_id)
        where s.campus_id = campus and (s.liberado_em is not null or upper(s.periodo) <= statement_timestamp())
        order by s.criado_em desc limit 50) h), '[]'::jsonb) end);
end $$;

-- Agenda: suspensões do período na consulta de espaços (indicação visual); demais campos inalterados.
create or replace function public.agenda_espacos(campus_alvo uuid,de date,ate date) returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare fuso text; gerir boolean;
begin
  if not genesis_private.pode_consultar_mapa(campus_alvo) then
    raise exception 'Espaços indisponíveis para este campus' using errcode='42501';
  end if;
  if de is null or ate is null or ate<de or ate-de>70 then
    raise exception 'Período inválido para consulta de espaços' using errcode='22023';
  end if;
  select c.fuso_iana into strict fuso from public.campus c where c.campus_id=campus_alvo;
  gerir:=genesis_private.pode_gerir_agenda(campus_alvo);
  return jsonb_build_object('gerir',gerir,'excepcao',genesis_private.permite('gestao',campus_alvo),
    'espacos',coalesce((select jsonb_agg(jsonb_build_object('id',e.espaco_id,'nome',e.nome,'ativo',e.ativo,
      'compartilhavel',e.compartilhavel,
      'suspenso',exists(select 1 from genesis_private.zeladoria_suspensoes s where s.espaco_id=e.espaco_id and s.liberado_em is null
        and s.periodo @> statement_timestamp())) order by e.nome)
      from genesis_private.igrejas_espacos e where e.campus_id=campus_alvo and (gerir or e.ativo)),'[]'::jsonb),
    'ocupacao',coalesce((select jsonb_agg(
      jsonb_build_object('espaco',e.nome,'inicio',lower(r.periodo) at time zone fuso,'fim',upper(r.periodo) at time zone fuso)
      || case when gerir then jsonb_build_object('reserva',r.reserva_id,'ocorrencia',r.ocorrencia_id,
           'excecao',r.usa_excecao,'conflitos',cardinality(r.conflitos),
           'suspensa',exists(select 1 from genesis_private.zeladoria_suspensoes s where s.espaco_id=r.espaco_id and s.liberado_em is null
             and s.periodo && r.periodo)) else '{}'::jsonb end
      order by lower(r.periodo),e.nome)
      from genesis_private.agenda_reservas r join genesis_private.igrejas_espacos e using(campus_id,espaco_id)
      where r.campus_id=campus_alvo and r.liberado_em is null
        and r.periodo && tstzrange(de::timestamp at time zone fuso,(ate+1)::timestamp at time zone fuso,'[)')),'[]'::jsonb),
    'suspensoes',coalesce((select jsonb_agg(jsonb_build_object('espaco',e.nome,'inicio',lower(s.periodo) at time zone fuso,
      'fim',upper(s.periodo) at time zone fuso) order by lower(s.periodo),e.nome)
      from genesis_private.zeladoria_suspensoes s join genesis_private.igrejas_espacos e using(campus_id,espaco_id)
      where s.campus_id=campus_alvo and s.liberado_em is null
        and s.periodo && tstzrange(de::timestamp at time zone fuso,(ate+1)::timestamp at time zone fuso,'[)')),'[]'::jsonb));
end;
$$;

do $$ begin
  execute 'revoke all on table genesis_private.zeladoria_suspensoes, genesis_private.zeladoria_suspensao_pedidos from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_suspensao_imutavel(), genesis_private.zeladoria_bloquear_reserva_suspensa(),
    genesis_private.zeladoria_local_tz(uuid,timestamp), genesis_private.zeladoria_secretaria_pessoas(uuid), genesis_private.zeladoria_pastoral_pessoas(uuid),
    genesis_private.zeladoria_suspensao_afetadas(genesis_private.zeladoria_suspensoes),
    genesis_private.zeladoria_reserva_titulo(genesis_private.agenda_reservas,boolean),
    genesis_private.zeladoria_ambiente_alertar(genesis_private.zeladoria_suspensoes,uuid[],text,text,jsonb),
    genesis_private.zeladoria_periodo_texto(uuid,tstzrange), genesis_private.zeladoria_suspender(uuid,uuid,tstzrange,text) from public, anon, authenticated';
  execute 'revoke all on function public.zeladoria_espaco_suspender(uuid,uuid,uuid,timestamp,timestamp,text), public.zeladoria_espaco_liberar(uuid,uuid,uuid,text),
    public.zeladoria_suspensao_solicitar(uuid,uuid,uuid,timestamp,timestamp,text), public.zeladoria_suspensao_decidir(uuid,uuid,uuid,boolean,text),
    public.zeladoria_ambientes(uuid) from public, anon';
  execute 'grant execute on function public.zeladoria_espaco_suspender(uuid,uuid,uuid,timestamp,timestamp,text), public.zeladoria_espaco_liberar(uuid,uuid,uuid,text),
    public.zeladoria_suspensao_solicitar(uuid,uuid,uuid,timestamp,timestamp,text), public.zeladoria_suspensao_decidir(uuid,uuid,uuid,boolean,text),
    public.zeladoria_ambientes(uuid) to authenticated';
end $$;
