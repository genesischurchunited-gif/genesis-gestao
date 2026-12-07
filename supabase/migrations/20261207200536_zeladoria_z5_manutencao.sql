-- A16 Z5 · Inspeções, solicitações e manutenção preventiva (A16-12, A16-13). DIR-DELIBERACOES-MENORES-ZELADORIA-ALERTAS-20261206 item 4.
-- A16-12: registram inspeção/solicitação a liderança da Zeladoria e o Master (origem "inspeção") e as lideranças vigentes dos demais
--   ministérios do campus (origem "solicitação", A10 §20). Local: ambiente cadastrado em igrejas_espacos ou Templo; equipamento em texto.
--   Prioridade Normal, Urgente ou Crítica. Alerta à liderança da Zeladoria; supervisão (pastores, Gestor, Master) consulta.
--   A Zeladoria (liderança ou Master) faz a triagem, reclassifica, encaminha e acompanha. Registro não é aprovação financeira.
--   Obreiro: sem identificação no banco (dependência registrada).
-- A16-13: situações Pendente, Encaminhada, Em execução, Concluída, Cancelada; cada mudança fica no histórico com autor, data,
--   responsável e descrição. Concluída e Cancelada encerram (exigem descrição) e avisam o solicitante. Preventiva: serviço, local,
--   recorrência (mensal, trimestral, semestral, anual) e data inicial; na data, gera uma manutenção pendente e um alerta à liderança,
--   uma única vez por data (avaliado ao abrir a tela; agendamento com a Central de Alertas). Sem fotos. Ocupação na Agenda: A16-14.
-- Reversão: supabase/homologacao/reverter-zeladoria-z5.sql.

create sequence genesis_private.zeladoria_manutencoes_codigo_seq;

create table genesis_private.zeladoria_preventivas (
  preventiva_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  servico text not null check (char_length(btrim(servico)) between 3 and 160),
  espaco_id uuid,
  recorrencia text not null check (recorrencia in ('mensal','trimestral','semestral','anual')),
  inicio date not null,
  proxima_data date not null,
  ativo boolean not null default true,
  criado_por uuid not null references genesis_private.usuarios(usuario_id),
  criado_em timestamptz not null default now(),
  encerrado_por uuid references genesis_private.usuarios(usuario_id),
  encerrado_em timestamptz,
  foreign key (campus_id, espaco_id) references genesis_private.igrejas_espacos(campus_id, espaco_id)
);

create table genesis_private.zeladoria_manutencoes (
  manutencao_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  codigo text not null unique default 'MAN-' || lpad(nextval('genesis_private.zeladoria_manutencoes_codigo_seq')::text, 6, '0'),
  origem text not null check (origem in ('inspecao','solicitacao','preventiva')),
  titulo text not null check (char_length(btrim(titulo)) between 3 and 160),
  descricao text not null check (char_length(btrim(descricao)) between 3 and 2000),
  espaco_id uuid,
  equipamento text check (equipamento is null or char_length(btrim(equipamento)) between 1 and 160),
  prioridade text not null check (prioridade in ('normal','urgente','critica')),
  estado text not null default 'pendente' check (estado in ('pendente','encaminhada','em_execucao','concluida','cancelada')),
  responsavel text check (responsavel is null or char_length(btrim(responsavel)) between 1 and 160),
  solicitante_pessoa_id uuid references public.pessoas(pessoa_id),
  solicitante_usuario uuid references genesis_private.usuarios(usuario_id),
  preventiva_id uuid references genesis_private.zeladoria_preventivas(preventiva_id),
  preventiva_data date,
  resolucao text,
  criado_em timestamptz not null default now(),
  atualizado_em timestamptz not null default now(),
  encerrado_em timestamptz,
  unique (preventiva_id, preventiva_data),
  check ((origem = 'preventiva') = (preventiva_id is not null)),
  check ((estado in ('concluida','cancelada')) = (encerrado_em is not null)),
  foreign key (campus_id, espaco_id) references genesis_private.igrejas_espacos(campus_id, espaco_id)
);
create index zeladoria_manutencoes_campus on genesis_private.zeladoria_manutencoes(campus_id, estado, criado_em desc);
create index zeladoria_manutencoes_solicitante on genesis_private.zeladoria_manutencoes(solicitante_pessoa_id);

create table genesis_private.zeladoria_manutencao_eventos (
  evento_id uuid primary key default gen_random_uuid(),
  manutencao_id uuid not null references genesis_private.zeladoria_manutencoes(manutencao_id),
  estado_anterior text,
  estado text not null,
  prioridade_anterior text,
  prioridade text not null,
  responsavel text,
  observacao text,
  autor uuid references genesis_private.usuarios(usuario_id),
  em timestamptz not null default now()
);
create index zeladoria_manutencao_eventos_m on genesis_private.zeladoria_manutencao_eventos(manutencao_id, em);

alter table genesis_private.zeladoria_preventivas enable row level security;
alter table genesis_private.zeladoria_manutencoes enable row level security;
alter table genesis_private.zeladoria_manutencao_eventos enable row level security;
revoke all on genesis_private.zeladoria_preventivas, genesis_private.zeladoria_manutencoes, genesis_private.zeladoria_manutencao_eventos
  from public, anon, authenticated;
revoke all on sequence genesis_private.zeladoria_manutencoes_codigo_seq from public, anon, authenticated;

-- Histórico permanente: eventos não são alterados nem apagados.
create function genesis_private.zeladoria_man_evento_imutavel() returns trigger
language plpgsql set search_path = '' as $$
begin
  raise exception 'O histórico da manutenção é permanente.' using errcode = '42501';
end $$;
create trigger zeladoria_man_evento_imutavel before update or delete on genesis_private.zeladoria_manutencao_eventos
  for each row execute function genesis_private.zeladoria_man_evento_imutavel();

alter table genesis_private.alertas_internos drop constraint alertas_internos_tipo_check;
alter table genesis_private.alertas_internos add constraint alertas_internos_tipo_check
  check (tipo = any (array['contribuicao_alterada'::text, 'zeladoria_estoque_minimo'::text, 'zeladoria_baixa'::text, 'zeladoria_inventario'::text,
    'zeladoria_emprestimo'::text, 'zeladoria_manutencao'::text]));

-- Liderança vigente de outro ministério do campus (A10 §20): pode registrar e acompanhar as próprias solicitações.
create function genesis_private.zeladoria_man_solicitante(campus uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select campus is not null and genesis_private.connect_pessoa() is not null and exists(
    select 1 from genesis_private.ministerio_liderancas l join public.componentes_institucionais c using(componente_id)
    where l.campus_id = campus and l.pessoa_id = genesis_private.connect_pessoa() and c.ativo
      and l.componente_id <> genesis_private.zeladoria_componente()
      and coalesce(l.classe, 'principal') in ('principal','compartilhada')
      and l.fim_em is null and l.inicio_em <= statement_timestamp()
      and genesis_private.gc_genesiano(l.pessoa_id, campus))
$$;

create function genesis_private.zeladoria_man_alertar(m genesis_private.zeladoria_manutencoes, pessoas uuid[], titulo text, marco text) returns void
language sql security definer set search_path = '' as $$
  insert into genesis_private.alertas_internos(campus_id, pessoa_id, tipo, titulo, dados)
  select distinct m.campus_id, x, 'zeladoria_manutencao', left(titulo, 160),
    jsonb_build_object('manutencao', m.manutencao_id, 'codigo', m.codigo, 'marco', marco, 'prioridade', m.prioridade)
  from unnest(pessoas) x where x is not null
$$;

-- Próxima data da série (âncora no início, sem deslizar no fim do mês) estritamente posterior a "depois".
create function genesis_private.zeladoria_prev_proxima(inicio date, recorrencia text, depois date) returns date
language plpgsql immutable set search_path = '' as $$
declare passo int := case recorrencia when 'mensal' then 1 when 'trimestral' then 3 when 'semestral' then 6 else 12 end; k int := 0; d date := inicio;
begin
  while d <= depois loop
    k := k + 1;
    d := (inicio + make_interval(months => k * passo))::date;
  end loop;
  return d;
end $$;

-- Preventivas vencidas: uma manutenção pendente e um alerta à liderança por data; a série avança para a próxima data futura.
create function genesis_private.zeladoria_man_avaliar(campus uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare p genesis_private.zeladoria_preventivas%rowtype; hoje date := genesis_private.zeladoria_hoje(campus); m genesis_private.zeladoria_manutencoes%rowtype;
begin
  for p in select x.* from genesis_private.zeladoria_preventivas x
    where x.campus_id = campus and x.ativo and x.proxima_data <= hoje order by x.preventiva_id for update skip locked
  loop
    m := null;
    insert into genesis_private.zeladoria_manutencoes(campus_id, origem, titulo, descricao, espaco_id, prioridade, preventiva_id, preventiva_data)
      values (campus, 'preventiva', p.servico,
        'Manutenção preventiva programada (' || p.recorrencia || ') para ' || to_char(p.proxima_data, 'DD/MM/YYYY') || '.',
        p.espaco_id, 'normal', p.preventiva_id, p.proxima_data)
      on conflict (preventiva_id, preventiva_data) do nothing returning * into m;
    if m.manutencao_id is not null then
      insert into genesis_private.zeladoria_manutencao_eventos(manutencao_id, estado, prioridade, observacao)
        values (m.manutencao_id, 'pendente', 'normal', 'Gerada pela recorrência preventiva.');
      perform genesis_private.zeladoria_man_alertar(m, array(select genesis_private.zeladoria_emp_lideranca(campus)),
        'Manutenção preventiva: ' || p.servico || ' (' || to_char(p.proxima_data, 'DD/MM/YYYY') || ')', 'preventiva');
    end if;
    update genesis_private.zeladoria_preventivas set proxima_data = genesis_private.zeladoria_prev_proxima(p.inicio, p.recorrencia, hoje)
      where preventiva_id = p.preventiva_id;
  end loop;
end $$;

create function genesis_private.zeladoria_man_nome(usuario uuid) returns text
language sql stable security definer set search_path = '' as $$
  select coalesce((select p.nome from genesis_private.usuarios u join public.pessoas p using(pessoa_id) where u.usuario_id = usuario),
    case when usuario is null then 'Sistema' else 'Gestão' end)
$$;

create function genesis_private.zeladoria_man_json(m genesis_private.zeladoria_manutencoes) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('id', m.manutencao_id, 'codigo', m.codigo, 'origem', m.origem, 'titulo', m.titulo, 'descricao', m.descricao,
    'espaco', m.espaco_id, 'local', coalesce((select e.nome from genesis_private.igrejas_espacos e where e.espaco_id = m.espaco_id), 'Templo'),
    'equipamento', m.equipamento, 'prioridade', m.prioridade, 'estado', m.estado, 'responsavel', m.responsavel,
    'solicitante', (select p.nome from public.pessoas p where p.pessoa_id = m.solicitante_pessoa_id),
    'resolucao', m.resolucao, 'criado_em', m.criado_em, 'encerrado_em', m.encerrado_em,
    'eventos', coalesce((select jsonb_agg(jsonb_build_object('estado_anterior', v.estado_anterior, 'estado', v.estado,
        'prioridade_anterior', v.prioridade_anterior, 'prioridade', v.prioridade, 'responsavel', v.responsavel, 'observacao', v.observacao,
        'autor', genesis_private.zeladoria_man_nome(v.autor), 'em', v.em) order by v.em, v.evento_id)
      from genesis_private.zeladoria_manutencao_eventos v where v.manutencao_id = m.manutencao_id), '[]'::jsonb))
$$;

create function public.zeladoria_manutencoes(campus uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare gestor boolean := genesis_private.zeladoria_gestor(campus);
  supervisor boolean := genesis_private.zeladoria_supervisor(campus);
  solicitante boolean := genesis_private.zeladoria_man_solicitante(campus);
  eu uuid := genesis_private.connect_pessoa();
begin
  if not (gestor or supervisor or solicitante) then
    return jsonb_build_object('perfil', jsonb_build_object('gestor', false, 'supervisor', false, 'solicitante', false));
  end if;
  perform genesis_private.zeladoria_man_avaliar(campus);
  return jsonb_build_object(
    'perfil', jsonb_build_object('gestor', gestor, 'supervisor', supervisor, 'solicitante', solicitante),
    'hoje', genesis_private.zeladoria_hoje(campus),
    'espacos', coalesce((select jsonb_agg(jsonb_build_object('id', e.espaco_id, 'nome', e.nome) order by lower(e.nome))
      from genesis_private.igrejas_espacos e where e.campus_id = campus and e.ativo), '[]'::jsonb),
    'manutencoes', coalesce((select jsonb_agg(genesis_private.zeladoria_man_json(x) order by
        (x.estado in ('concluida','cancelada')), case x.prioridade when 'critica' then 0 when 'urgente' then 1 else 2 end, x.criado_em desc)
      from (select y.* from genesis_private.zeladoria_manutencoes y where y.campus_id = campus
          and (gestor or supervisor or y.solicitante_pessoa_id = eu)
          and (y.estado not in ('concluida','cancelada') or y.encerrado_em > now() - interval '180 days')
        order by y.criado_em desc limit 300) x), '[]'::jsonb),
    'preventivas', case when gestor or supervisor then coalesce((select jsonb_agg(jsonb_build_object('id', p.preventiva_id, 'servico', p.servico,
        'espaco', p.espaco_id, 'local', coalesce((select e.nome from genesis_private.igrejas_espacos e where e.espaco_id = p.espaco_id), 'Templo'),
        'recorrencia', p.recorrencia, 'inicio', p.inicio, 'proxima_data', p.proxima_data) order by p.proxima_data, lower(p.servico))
      from genesis_private.zeladoria_preventivas p where p.campus_id = campus and p.ativo), '[]'::jsonb) else null end
  );
end $$;

create function public.zeladoria_manutencao_registrar(op uuid, campus uuid, espaco uuid, equipamento text, titulo text, descricao text, prioridade text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, espaco, equipamento, titulo, descricao, prioridade);
  gestor boolean := genesis_private.zeladoria_gestor(campus); m genesis_private.zeladoria_manutencoes%rowtype; eu uuid := genesis_private.connect_pessoa();
begin
  if not (gestor or genesis_private.zeladoria_man_solicitante(campus)) then
    raise exception 'Somente a liderança da Zeladoria, o Master ou lideranças dos ministérios do campus registram manutenção.' using errcode = '42501';
  end if;
  if char_length(btrim(coalesce(titulo, ''))) < 3 then raise exception 'Informe o problema identificado.' using errcode = '22023'; end if;
  if char_length(btrim(coalesce(descricao, ''))) < 3 then raise exception 'Descreva o problema.' using errcode = '22023'; end if;
  if coalesce(prioridade, '') not in ('normal','urgente','critica') then raise exception 'Prioridade inválida.' using errcode = '22023'; end if;
  if espaco is not null and not exists(select 1 from genesis_private.igrejas_espacos e where e.espaco_id = espaco and e.campus_id = campus and e.ativo) then
    raise exception 'Ambiente não encontrado neste campus.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_manutencao_registrar', op, cmd);
  if registro is not null then return registro; end if;
  insert into genesis_private.zeladoria_manutencoes(campus_id, origem, titulo, descricao, espaco_id, equipamento, prioridade, solicitante_pessoa_id, solicitante_usuario)
    values (campus, case when gestor then 'inspecao' else 'solicitacao' end, btrim(titulo), btrim(descricao), espaco,
      nullif(btrim(coalesce(equipamento, '')), ''), prioridade, eu, genesis_private.ator())
    returning * into m;
  insert into genesis_private.zeladoria_manutencao_eventos(manutencao_id, estado, prioridade, observacao, autor)
    values (m.manutencao_id, 'pendente', prioridade, 'Registro ' || case when gestor then 'de inspeção.' else 'de solicitação.' end, genesis_private.ator());
  perform genesis_private.zeladoria_man_alertar(m, array(select x from genesis_private.zeladoria_emp_lideranca(campus) x where x is distinct from eu),
    case prioridade when 'critica' then 'Manutenção CRÍTICA: ' when 'urgente' then 'Manutenção urgente: ' else 'Nova manutenção: ' end || m.titulo, 'registro');
  perform genesis_private.auditar('zeladoria_manutencao_registrar', op, cmd, 'zeladoria_manutencao', m.manutencao_id, campus, null);
  return m.manutencao_id;
end $$;

create function public.zeladoria_manutencao_atualizar(op uuid, campus uuid, manutencao uuid, estado text, prioridade text, responsavel text, observacao text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, manutencao, estado, prioridade, responsavel, observacao);
  m genesis_private.zeladoria_manutencoes%rowtype; resp text := nullif(btrim(coalesce(responsavel, '')), ''); obs text := nullif(btrim(coalesce(observacao, '')), '');
  final boolean := coalesce(estado, '') in ('concluida','cancelada');
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria do campus ou o Master conduz a manutenção.' using errcode = '42501';
  end if;
  if coalesce(estado, '') not in ('pendente','encaminhada','em_execucao','concluida','cancelada') then raise exception 'Situação inválida.' using errcode = '22023'; end if;
  if coalesce(prioridade, '') not in ('normal','urgente','critica') then raise exception 'Prioridade inválida.' using errcode = '22023'; end if;
  if estado in ('encaminhada','em_execucao') and resp is null then raise exception 'Informe o responsável pelo encaminhamento.' using errcode = '22023'; end if;
  if final and char_length(coalesce(obs, '')) < 3 then
    raise exception 'Descreva a resolução ou o motivo do cancelamento.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_manutencao_atualizar', op, cmd);
  if registro is not null then return registro; end if;
  select x.* into m from genesis_private.zeladoria_manutencoes x where x.manutencao_id = manutencao and x.campus_id = campus for update;
  if m.manutencao_id is null then raise exception 'Manutenção não encontrada neste campus.' using errcode = '22023'; end if;
  if m.estado in ('concluida','cancelada') then raise exception 'Manutenção encerrada: o histórico não é reaberto.' using errcode = '22023'; end if;
  if m.estado = estado and m.prioridade = prioridade and m.responsavel is not distinct from resp and obs is null then
    raise exception 'Nada a atualizar.' using errcode = '22023'; end if;
  insert into genesis_private.zeladoria_manutencao_eventos(manutencao_id, estado_anterior, estado, prioridade_anterior, prioridade, responsavel, observacao, autor)
    values (m.manutencao_id, m.estado, estado, m.prioridade, prioridade, resp, obs, genesis_private.ator());
  update genesis_private.zeladoria_manutencoes x set estado = zeladoria_manutencao_atualizar.estado, prioridade = zeladoria_manutencao_atualizar.prioridade,
      responsavel = resp, atualizado_em = now(),
      resolucao = case when final then obs else x.resolucao end, encerrado_em = case when final then now() end
    where x.manutencao_id = m.manutencao_id returning * into m;
  if final and m.solicitante_pessoa_id is not null and m.solicitante_pessoa_id is distinct from genesis_private.connect_pessoa() then
    perform genesis_private.zeladoria_man_alertar(m, array[m.solicitante_pessoa_id],
      'Manutenção ' || m.codigo || case when estado = 'concluida' then ' concluída: ' else ' cancelada: ' end || obs, estado);
  end if;
  perform genesis_private.auditar('zeladoria_manutencao_atualizar', op, cmd, 'zeladoria_manutencao', m.manutencao_id, campus, null);
  return m.manutencao_id;
end $$;

create function public.zeladoria_preventiva_salvar(op uuid, campus uuid, preventiva uuid, servico text, espaco uuid, recorrencia text, inicio date)
returns uuid language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, preventiva, servico, espaco, recorrencia, inicio);
  hoje date := genesis_private.zeladoria_hoje(campus); p genesis_private.zeladoria_preventivas%rowtype;
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria do campus ou o Master programa manutenção preventiva.' using errcode = '42501';
  end if;
  if char_length(btrim(coalesce(servico, ''))) < 3 then raise exception 'Informe o serviço.' using errcode = '22023'; end if;
  if coalesce(recorrencia, '') not in ('mensal','trimestral','semestral','anual') then raise exception 'Recorrência inválida.' using errcode = '22023'; end if;
  if inicio is null then raise exception 'Informe a data da primeira execução.' using errcode = '22023'; end if;
  if espaco is not null and not exists(select 1 from genesis_private.igrejas_espacos e where e.espaco_id = espaco and e.campus_id = campus and e.ativo) then
    raise exception 'Ambiente não encontrado neste campus.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_preventiva_salvar', op, cmd);
  if registro is not null then return registro; end if;
  if preventiva is null then
    insert into genesis_private.zeladoria_preventivas(campus_id, servico, espaco_id, recorrencia, inicio, proxima_data, criado_por)
      values (campus, btrim(servico), espaco, recorrencia, inicio,
        case when inicio >= hoje then inicio else genesis_private.zeladoria_prev_proxima(inicio, recorrencia, hoje - 1) end, genesis_private.ator())
      returning * into p;
  else
    update genesis_private.zeladoria_preventivas x set servico = btrim(zeladoria_preventiva_salvar.servico), espaco_id = espaco,
        recorrencia = zeladoria_preventiva_salvar.recorrencia, inicio = zeladoria_preventiva_salvar.inicio,
        proxima_data = case when zeladoria_preventiva_salvar.inicio >= hoje then zeladoria_preventiva_salvar.inicio
          else genesis_private.zeladoria_prev_proxima(zeladoria_preventiva_salvar.inicio, zeladoria_preventiva_salvar.recorrencia, hoje - 1) end
      where x.preventiva_id = preventiva and x.campus_id = campus and x.ativo returning * into p;
    if p.preventiva_id is null then raise exception 'Recorrência não encontrada neste campus.' using errcode = '22023'; end if;
  end if;
  perform genesis_private.auditar('zeladoria_preventiva_salvar', op, cmd, 'zeladoria_preventiva', p.preventiva_id, campus, null);
  return p.preventiva_id;
end $$;

create function public.zeladoria_preventiva_encerrar(op uuid, campus uuid, preventiva uuid)
returns uuid language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, preventiva); alvo uuid;
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria do campus ou o Master encerra a recorrência.' using errcode = '42501';
  end if;
  registro := genesis_private.iniciar('zeladoria_preventiva_encerrar', op, cmd);
  if registro is not null then return registro; end if;
  update genesis_private.zeladoria_preventivas x set ativo = false, encerrado_em = now(), encerrado_por = genesis_private.ator()
    where x.preventiva_id = preventiva and x.campus_id = campus and x.ativo returning x.preventiva_id into alvo;
  if alvo is null then raise exception 'Recorrência não encontrada neste campus.' using errcode = '22023'; end if;
  perform genesis_private.auditar('zeladoria_preventiva_encerrar', op, cmd, 'zeladoria_preventiva', alvo, campus, null);
  return alvo;
end $$;

-- Contexto: liderança de outro ministério do campus abre a Zeladoria só para as próprias solicitações (sem estoque nem patrimônio).
create or replace function public.zeladoria_contexto(campus uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare gestor boolean := genesis_private.zeladoria_gestor(campus);
  contagem boolean := genesis_private.zeladoria_designado(campus, 'contagem');
  entrega boolean := genesis_private.zeladoria_designado(campus, 'entrega');
  supervisor boolean := genesis_private.zeladoria_supervisor(campus);
  solicitante boolean := genesis_private.zeladoria_man_solicitante(campus);
  hoje date; comp date; dia smallint; dia_efetivo int; conf genesis_private.zeladoria_conferencias%rowtype;
begin
  if not (gestor or contagem or entrega or supervisor) then
    return jsonb_build_object('perfil', jsonb_build_object('gestor', false, 'contagem', false, 'entrega', false, 'supervisor', false, 'solicitante', solicitante));
  end if;
  hoje := genesis_private.zeladoria_hoje(campus);
  comp := date_trunc('month', hoje)::date;
  select x.dia into dia from genesis_private.zeladoria_conferencia_config x where x.campus_id = campus;
  dia_efetivo := case when dia is null then null else least(dia, extract(day from (comp + interval '1 month' - interval '1 day'))::int) end;
  select * into conf from genesis_private.zeladoria_conferencias x where x.campus_id = campus and x.competencia = comp;
  return jsonb_build_object(
    'perfil', jsonb_build_object('gestor', gestor, 'contagem', contagem, 'entrega', entrega, 'supervisor', supervisor, 'solicitante', solicitante),
    'hoje', hoje, 'competencia', comp, 'dia_conferencia', dia, 'dia_efetivo', dia_efetivo,
    'conferencia_pendente', dia is not null and extract(day from hoje) >= dia_efetivo and coalesce(conf.estado, '') <> 'concluida',
    'materiais', coalesce((select jsonb_agg(jsonb_build_object('id', m.material_id, 'nome', m.nome, 'descricao', m.descricao,
        'unidade', m.unidade, 'saldo', m.saldo, 'minimo', m.minimo, 'abaixo', m.saldo <= m.minimo) order by lower(m.nome))
      from genesis_private.zeladoria_materiais m where m.campus_id = campus and m.ativo), '[]'::jsonb),
    'conferencia', case when conf.conferencia_id is null then null else jsonb_build_object('id', conf.conferencia_id,
      'estado', conf.estado, 'iniciada_em', conf.iniciada_em, 'concluida_em', conf.concluida_em,
      'itens', coalesce((select jsonb_agg(jsonb_build_object('material', i.material_id, 'nome', m.nome, 'unidade', m.unidade,
          'saldo_sistema', i.saldo_sistema, 'contagem', i.contagem, 'divergencia', i.contagem - i.saldo_sistema) order by lower(m.nome))
        from genesis_private.zeladoria_conferencia_itens i join genesis_private.zeladoria_materiais m using(material_id)
        where i.conferencia_id = conf.conferencia_id), '[]'::jsonb)) end,
    'historico_conferencias', coalesce((select jsonb_agg(jsonb_build_object('id', x.conferencia_id, 'competencia', x.competencia,
        'estado', x.estado, 'concluida_em', x.concluida_em,
        'divergencias', (select count(*) from genesis_private.zeladoria_conferencia_itens i where i.conferencia_id = x.conferencia_id and i.contagem <> i.saldo_sistema))
        order by x.competencia desc) from (select * from genesis_private.zeladoria_conferencias y where y.campus_id = campus
        order by y.competencia desc limit 12) x), '[]'::jsonb),
    'integrantes', case when gestor then coalesce((select jsonb_agg(jsonb_build_object('pessoa', v.pessoa_id, 'nome', p.nome,
        'contagem', exists(select 1 from genesis_private.zeladoria_designacoes d where d.campus_id = campus and d.pessoa_id = v.pessoa_id
          and d.atividade = 'contagem' and d.fim_em is null),
        'entrega', exists(select 1 from genesis_private.zeladoria_designacoes d where d.campus_id = campus and d.pessoa_id = v.pessoa_id
          and d.atividade = 'entrega' and d.fim_em is null)) order by p.nome)
      from genesis_private.ministerio_vinculos v join public.pessoas p using(pessoa_id)
      where v.campus_id = campus and v.componente_id = genesis_private.zeladoria_componente() and v.fim_em is null), '[]'::jsonb) else null end
  );
end $$;

do $$ begin
  execute 'revoke all on function genesis_private.zeladoria_man_evento_imutavel() from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_man_solicitante(uuid) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_man_alertar(genesis_private.zeladoria_manutencoes,uuid[],text,text) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_prev_proxima(date,text,date) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_man_avaliar(uuid) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_man_nome(uuid) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_man_json(genesis_private.zeladoria_manutencoes) from public, anon, authenticated';
  execute 'revoke all on function public.zeladoria_manutencoes(uuid) from public, anon';
  execute 'revoke all on function public.zeladoria_manutencao_registrar(uuid,uuid,uuid,text,text,text,text) from public, anon';
  execute 'revoke all on function public.zeladoria_manutencao_atualizar(uuid,uuid,uuid,text,text,text,text) from public, anon';
  execute 'revoke all on function public.zeladoria_preventiva_salvar(uuid,uuid,uuid,text,uuid,text,date) from public, anon';
  execute 'revoke all on function public.zeladoria_preventiva_encerrar(uuid,uuid,uuid) from public, anon';
  execute 'grant execute on function public.zeladoria_manutencoes(uuid), public.zeladoria_manutencao_registrar(uuid,uuid,uuid,text,text,text,text),
    public.zeladoria_manutencao_atualizar(uuid,uuid,uuid,text,text,text,text), public.zeladoria_preventiva_salvar(uuid,uuid,uuid,text,uuid,text,date),
    public.zeladoria_preventiva_encerrar(uuid,uuid,uuid) to authenticated';
end $$;
