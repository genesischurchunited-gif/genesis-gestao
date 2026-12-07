-- A16 Z5 · Alinhamento da rc.47 (DIR-A16-Z5-MANUTENCAO-RC47-20261207 e COMPLEMENTO OBREIRO).
-- 1. Obreiro: atribuição institucional por campus no cadastro existente de funções do campus (campus_responsaveis, função
--    "obreiro"), com início, fim, autor e encerramento. Designam e destituem o pastor responsável local, o Gestor (admin_campus)
--    e o Master, cada um no seu escopo; sem autoelevação; 2FA e auditoria. Não dá Modo Gestão, perfil administrativo nem vínculo
--    ministerial. Acesso operacional próprio, em qualquer modo, enquanto a atribuição estiver vigente e a pessoa for Genesiana do
--    campus: consulta o estoque e recebe o alerta de mínimo (A16-02); vê a manutenção do campus, registra inspeção e recebe os
--    alertas de manutenção (A16-12). Destituição revoga na hora; o histórico permanece. Não se infere de título, vínculo ou escala.
-- 2. Reincidência: novo registro com referência opcional à manutenção encerrada anterior; o histórico não é sobrescrito.
-- 4. Preventiva vencida após intervalo sem acesso: uma pendência representativa por série, que informa as datas vencidas;
--    a programação vai para a próxima data futura sem mudar a âncora (avaliação ao abrir a tela até a Central de Alertas).
-- 5. Master opera integralmente (inalterado; coberto por teste). Itens 3 e demais regras da rc.47 preservados.
-- Reversão: supabase/homologacao/reverter-zeladoria-z5-alinhamento.sql.

alter table genesis_private.campus_responsaveis drop constraint campus_responsaveis_funcao_check;
alter table genesis_private.campus_responsaveis add constraint campus_responsaveis_funcao_check
  check (funcao in ('pastor_responsavel','tesouraria','obreiro'));

alter table genesis_private.zeladoria_manutencoes add column manutencao_anterior_id uuid references genesis_private.zeladoria_manutencoes(manutencao_id);

-- Obreiro com atribuição vigente no campus (qualquer modo da sessão).
create function genesis_private.zeladoria_obreiro(campus uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select campus is not null and genesis_private.curso_pessoa() is not null and exists(
    select 1 from genesis_private.campus_responsaveis r
    where r.campus_id = campus and r.funcao = 'obreiro' and r.pessoa_id = genesis_private.curso_pessoa()
      and r.fim_em is null and r.inicio_em <= statement_timestamp())
    and genesis_private.gc_genesiano(genesis_private.curso_pessoa(), campus)
$$;

-- Competência de designar e destituir Obreiro: pastor responsável local, Gestor do campus e Master (aprovação do Diretor).
create function genesis_private.zeladoria_obreiro_designador(campus uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select campus is not null and (genesis_private.zeladoria_master(campus) or genesis_private.pessoas_admin(campus)
    or genesis_private.base_funcao(campus, 'pastor_responsavel'))
$$;

create function genesis_private.zeladoria_obreiros_do_campus(campus uuid) returns setof uuid
language sql stable security definer set search_path = '' as $$
  select r.pessoa_id from genesis_private.campus_responsaveis r
  where r.campus_id = campus and r.funcao = 'obreiro' and r.fim_em is null and r.inicio_em <= statement_timestamp()
    and genesis_private.gc_genesiano(r.pessoa_id, campus)
$$;

-- Destinatários dos alertas de manutenção: liderança da Zeladoria e obreiros do campus.
create function genesis_private.zeladoria_man_destinatarios(campus uuid) returns setof uuid
language sql stable security definer set search_path = '' as $$
  select genesis_private.zeladoria_emp_lideranca(campus) union select genesis_private.zeladoria_obreiros_do_campus(campus)
$$;

create function public.zeladoria_obreiros(campus uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not genesis_private.zeladoria_obreiro_designador(campus) then raise exception 'Operação indisponível' using errcode = '42501'; end if;
  return jsonb_build_object(
    'obreiros', coalesce((select jsonb_agg(jsonb_build_object('pessoa', r.pessoa_id, 'nome', p.nome, 'inicio', r.inicio_em,
        'autor', genesis_private.zeladoria_man_nome(r.autor), 'vinculo', genesis_private.gc_genesiano(r.pessoa_id, campus)) order by p.nome)
      from genesis_private.campus_responsaveis r join public.pessoas p using(pessoa_id)
      where r.campus_id = campus and r.funcao = 'obreiro' and r.fim_em is null), '[]'::jsonb),
    'historico', coalesce((select jsonb_agg(jsonb_build_object('nome', x.nome, 'inicio', x.inicio_em, 'fim', x.fim_em,
        'autor', genesis_private.zeladoria_man_nome(x.autor), 'encerrado_por', genesis_private.zeladoria_man_nome(x.encerrado_por)) order by x.fim_em desc)
      from (select r.*, p.nome from genesis_private.campus_responsaveis r join public.pessoas p using(pessoa_id)
        where r.campus_id = campus and r.funcao = 'obreiro' and r.fim_em is not null order by r.fim_em desc limit 50) x), '[]'::jsonb));
end $$;

create function public.zeladoria_obreiro_pessoas(campus uuid, busca text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not genesis_private.zeladoria_obreiro_designador(campus) then raise exception 'Operação indisponível' using errcode = '42501'; end if;
  if char_length(btrim(coalesce(busca, ''))) < 2 then return '[]'::jsonb; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('id', x.pessoa_id, 'nome', x.nome) order by x.nome) from (
    select p.pessoa_id, p.nome from public.pessoas p
    where p.nome ilike '%' || btrim(busca) || '%' and genesis_private.gc_genesiano(p.pessoa_id, campus)
    order by p.nome limit 20) x), '[]'::jsonb);
end $$;

create function public.zeladoria_obreiro_definir(op uuid, campus uuid, pessoa uuid, ativo boolean) returns uuid
language plpgsql security definer set search_path = '' as $$
declare id uuid; eu uuid := genesis_private.curso_pessoa(); cmd jsonb := jsonb_build_array(campus, pessoa, ativo);
begin
  if campus is null or not genesis_private.zeladoria_obreiro_designador(campus) or eu = pessoa
    or (eu is null and not genesis_private.zeladoria_master(campus)) then
    raise exception 'Somente o pastor responsável, o Gestor do campus ou o Master designam Obreiro, e nunca a si mesmos.' using errcode = '42501';
  end if;
  if pessoa is null or ativo is null then raise exception 'Escolha uma pessoa válida.' using errcode = '22023'; end if;
  perform genesis_private.exigir_totp_recente();
  id := genesis_private.iniciar('zeladoria_obreiro_definir', op, cmd);
  if id is not null then return id; end if;
  if ativo then
    if not genesis_private.gc_genesiano(pessoa, campus) then
      raise exception 'A pessoa precisa ser Genesiana com vínculo ativo neste campus.' using errcode = '22023'; end if;
    insert into genesis_private.campus_responsaveis(campus_id, pessoa_id, funcao, autor) values (campus, pessoa, 'obreiro', genesis_private.ator())
      on conflict do nothing returning designacao_id into id;
    if id is null then raise exception 'Obreiro já designado neste campus.' using errcode = '22023'; end if;
  else
    update genesis_private.campus_responsaveis r set fim_em = statement_timestamp(), encerrado_por = genesis_private.ator()
      where r.campus_id = campus and r.pessoa_id = pessoa and r.funcao = 'obreiro' and r.fim_em is null returning designacao_id into id;
    if id is null then raise exception 'Designação vigente não encontrada.' using errcode = '22023'; end if;
  end if;
  perform genesis_private.auditar('zeladoria_obreiro_definir', op, cmd, 'campus_responsavel', id, campus, null);
  return id;
end $$;

-- A16-02: alerta de estoque mínimo também aos obreiros do campus.
create or replace function genesis_private.zeladoria_avaliar_minimo(material uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare m genesis_private.zeladoria_materiais%rowtype;
begin
  select * into m from genesis_private.zeladoria_materiais where material_id = material;
  if m.material_id is null then return; end if;
  if m.ativo and m.saldo <= m.minimo then
    insert into genesis_private.zeladoria_alerta_minimo(material_id) values (m.material_id) on conflict do nothing;
    if found then
      insert into genesis_private.alertas_internos(campus_id, pessoa_id, tipo, titulo, dados)
      select distinct m.campus_id, x, 'zeladoria_estoque_minimo',
        left('Estoque no mínimo: ' || m.nome || ' (' || trim_scale(m.saldo)::text || ' ' || m.unidade || ')', 160),
        jsonb_build_object('material', m.material_id, 'saldo', m.saldo, 'minimo', m.minimo)
      from genesis_private.zeladoria_man_destinatarios(m.campus_id) x where x is not null;
    end if;
  else
    delete from genesis_private.zeladoria_alerta_minimo where material_id = m.material_id;
  end if;
end $$;

-- Preventiva: uma pendência representativa por série vencida, com as datas vencidas informadas; âncora preservada.
create or replace function genesis_private.zeladoria_man_avaliar(campus uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare p genesis_private.zeladoria_preventivas%rowtype; hoje date := genesis_private.zeladoria_hoje(campus); m genesis_private.zeladoria_manutencoes%rowtype;
  n int; d date; ultima date;
begin
  for p in select x.* from genesis_private.zeladoria_preventivas x
    where x.campus_id = campus and x.ativo and x.proxima_data <= hoje order by x.preventiva_id for update skip locked
  loop
    n := 0; d := p.proxima_data;
    while d <= hoje loop n := n + 1; ultima := d; d := genesis_private.zeladoria_prev_proxima(p.inicio, p.recorrencia, d); end loop;
    m := null;
    insert into genesis_private.zeladoria_manutencoes(campus_id, origem, titulo, descricao, espaco_id, prioridade, preventiva_id, preventiva_data)
      values (campus, 'preventiva', p.servico,
        'Manutenção preventiva programada (' || p.recorrencia || ') para ' || to_char(p.proxima_data, 'DD/MM/YYYY') || '.'
          || case when n > 1 then ' Pendência representativa de ' || n || ' datas vencidas sem registro, de ' || to_char(p.proxima_data, 'DD/MM/YYYY')
            || ' a ' || to_char(ultima, 'DD/MM/YYYY') || '.' else '' end,
        p.espaco_id, 'normal', p.preventiva_id, p.proxima_data)
      on conflict (preventiva_id, preventiva_data) do nothing returning * into m;
    if m.manutencao_id is not null then
      insert into genesis_private.zeladoria_manutencao_eventos(manutencao_id, estado, prioridade, observacao)
        values (m.manutencao_id, 'pendente', 'normal', 'Gerada pela recorrência preventiva' || case when n > 1 then ' (' || n || ' datas vencidas).' else '.' end);
      perform genesis_private.zeladoria_man_alertar(m, array(select genesis_private.zeladoria_man_destinatarios(campus)),
        'Manutenção preventiva: ' || p.servico || ' (' || to_char(p.proxima_data, 'DD/MM/YYYY') || case when n > 1 then ', ' || n || ' datas vencidas' else '' end || ')', 'preventiva');
    end if;
    update genesis_private.zeladoria_preventivas set proxima_data = d where preventiva_id = p.preventiva_id;
  end loop;
end $$;

create or replace function genesis_private.zeladoria_man_json(m genesis_private.zeladoria_manutencoes) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('id', m.manutencao_id, 'codigo', m.codigo, 'origem', m.origem, 'titulo', m.titulo, 'descricao', m.descricao,
    'espaco', m.espaco_id, 'local', coalesce((select e.nome from genesis_private.igrejas_espacos e where e.espaco_id = m.espaco_id), 'Templo'),
    'equipamento', m.equipamento, 'prioridade', m.prioridade, 'estado', m.estado, 'responsavel', m.responsavel,
    'solicitante', (select p.nome from public.pessoas p where p.pessoa_id = m.solicitante_pessoa_id),
    'anterior', (select a.codigo from genesis_private.zeladoria_manutencoes a where a.manutencao_id = m.manutencao_anterior_id),
    'resolucao', m.resolucao, 'criado_em', m.criado_em, 'encerrado_em', m.encerrado_em,
    'eventos', coalesce((select jsonb_agg(jsonb_build_object('estado_anterior', v.estado_anterior, 'estado', v.estado,
        'prioridade_anterior', v.prioridade_anterior, 'prioridade', v.prioridade, 'responsavel', v.responsavel, 'observacao', v.observacao,
        'autor', genesis_private.zeladoria_man_nome(v.autor), 'em', v.em) order by v.em, v.evento_id)
      from genesis_private.zeladoria_manutencao_eventos v where v.manutencao_id = m.manutencao_id), '[]'::jsonb))
$$;

create or replace function public.zeladoria_manutencoes(campus uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare gestor boolean := genesis_private.zeladoria_gestor(campus);
  supervisor boolean := genesis_private.zeladoria_supervisor(campus);
  solicitante boolean := genesis_private.zeladoria_man_solicitante(campus);
  obreiro boolean := genesis_private.zeladoria_obreiro(campus);
  eu uuid := genesis_private.curso_pessoa();
  amplo boolean := gestor or supervisor or obreiro;
begin
  if not (gestor or supervisor or solicitante or obreiro) then
    return jsonb_build_object('perfil', jsonb_build_object('gestor', false, 'supervisor', false, 'solicitante', false, 'obreiro', false));
  end if;
  perform genesis_private.zeladoria_man_avaliar(campus);
  return jsonb_build_object(
    'perfil', jsonb_build_object('gestor', gestor, 'supervisor', supervisor, 'solicitante', solicitante, 'obreiro', obreiro),
    'hoje', genesis_private.zeladoria_hoje(campus),
    'espacos', coalesce((select jsonb_agg(jsonb_build_object('id', e.espaco_id, 'nome', e.nome) order by lower(e.nome))
      from genesis_private.igrejas_espacos e where e.campus_id = campus and e.ativo), '[]'::jsonb),
    'manutencoes', coalesce((select jsonb_agg(genesis_private.zeladoria_man_json(x) order by
        (x.estado in ('concluida','cancelada')), case x.prioridade when 'critica' then 0 when 'urgente' then 1 else 2 end, x.criado_em desc)
      from (select y.* from genesis_private.zeladoria_manutencoes y where y.campus_id = campus
          and (amplo or y.solicitante_pessoa_id = eu)
          and (y.estado not in ('concluida','cancelada') or y.encerrado_em > now() - interval '180 days')
        order by y.criado_em desc limit 300) x), '[]'::jsonb),
    'preventivas', case when amplo then coalesce((select jsonb_agg(jsonb_build_object('id', p.preventiva_id, 'servico', p.servico,
        'espaco', p.espaco_id, 'local', coalesce((select e.nome from genesis_private.igrejas_espacos e where e.espaco_id = p.espaco_id), 'Templo'),
        'recorrencia', p.recorrencia, 'inicio', p.inicio, 'proxima_data', p.proxima_data) order by p.proxima_data, lower(p.servico))
      from genesis_private.zeladoria_preventivas p where p.campus_id = campus and p.ativo), '[]'::jsonb) else null end
  );
end $$;

drop function public.zeladoria_manutencao_registrar(uuid,uuid,uuid,text,text,text,text);
create function public.zeladoria_manutencao_registrar(op uuid, campus uuid, espaco uuid, equipamento text, titulo text, descricao text, prioridade text,
  anterior uuid default null)
returns uuid language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, espaco, equipamento, titulo, descricao, prioridade, anterior);
  gestor boolean := genesis_private.zeladoria_gestor(campus); obreiro boolean := genesis_private.zeladoria_obreiro(campus);
  m genesis_private.zeladoria_manutencoes%rowtype; eu uuid := genesis_private.curso_pessoa();
begin
  if not (gestor or obreiro or genesis_private.zeladoria_man_solicitante(campus)) then
    raise exception 'Somente a liderança da Zeladoria, o Master, obreiros ou lideranças dos ministérios do campus registram manutenção.' using errcode = '42501';
  end if;
  if char_length(btrim(coalesce(titulo, ''))) < 3 then raise exception 'Informe o problema identificado.' using errcode = '22023'; end if;
  if char_length(btrim(coalesce(descricao, ''))) < 3 then raise exception 'Descreva o problema.' using errcode = '22023'; end if;
  if coalesce(prioridade, '') not in ('normal','urgente','critica') then raise exception 'Prioridade inválida.' using errcode = '22023'; end if;
  if espaco is not null and not exists(select 1 from genesis_private.igrejas_espacos e where e.espaco_id = espaco and e.campus_id = campus and e.ativo) then
    raise exception 'Ambiente não encontrado neste campus.' using errcode = '22023'; end if;
  if anterior is not null and not exists(select 1 from genesis_private.zeladoria_manutencoes a where a.manutencao_id = anterior and a.campus_id = campus
      and a.estado in ('concluida','cancelada') and (gestor or obreiro or a.solicitante_pessoa_id = eu)) then
    raise exception 'A reincidência deve referir uma manutenção encerrada deste campus.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_manutencao_registrar', op, cmd);
  if registro is not null then return registro; end if;
  insert into genesis_private.zeladoria_manutencoes(campus_id, origem, titulo, descricao, espaco_id, equipamento, prioridade, solicitante_pessoa_id,
      solicitante_usuario, manutencao_anterior_id)
    values (campus, case when gestor or obreiro then 'inspecao' else 'solicitacao' end, btrim(titulo), btrim(descricao), espaco,
      nullif(btrim(coalesce(equipamento, '')), ''), prioridade, eu, genesis_private.ator(), anterior)
    returning * into m;
  insert into genesis_private.zeladoria_manutencao_eventos(manutencao_id, estado, prioridade, observacao, autor)
    values (m.manutencao_id, 'pendente', prioridade, 'Registro ' || case when gestor or obreiro then 'de inspeção' else 'de solicitação' end
      || case when anterior is not null then ' (reincidência de ' || (select a.codigo from genesis_private.zeladoria_manutencoes a where a.manutencao_id = anterior) || ').' else '.' end,
      genesis_private.ator());
  perform genesis_private.zeladoria_man_alertar(m, array(select x from genesis_private.zeladoria_man_destinatarios(campus) x where x is distinct from eu),
    case prioridade when 'critica' then 'Manutenção CRÍTICA: ' when 'urgente' then 'Manutenção urgente: ' else 'Nova manutenção: ' end || m.titulo, 'registro');
  perform genesis_private.auditar('zeladoria_manutencao_registrar', op, cmd, 'zeladoria_manutencao', m.manutencao_id, campus, null);
  return m.manutencao_id;
end $$;

create or replace function public.zeladoria_manutencao_atualizar(op uuid, campus uuid, manutencao uuid, estado text, prioridade text, responsavel text, observacao text)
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
  if final and m.solicitante_pessoa_id is not null and m.solicitante_pessoa_id is distinct from genesis_private.curso_pessoa() then
    perform genesis_private.zeladoria_man_alertar(m, array[m.solicitante_pessoa_id],
      'Manutenção ' || m.codigo || case when estado = 'concluida' then ' concluída: ' else ' cancelada: ' end || obs, estado);
  end if;
  perform genesis_private.auditar('zeladoria_manutencao_atualizar', op, cmd, 'zeladoria_manutencao', m.manutencao_id, campus, null);
  return m.manutencao_id;
end $$;

-- Contexto: perfis de Obreiro e de quem designa Obreiro.
create or replace function public.zeladoria_contexto(campus uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare gestor boolean := genesis_private.zeladoria_gestor(campus);
  contagem boolean := genesis_private.zeladoria_designado(campus, 'contagem');
  entrega boolean := genesis_private.zeladoria_designado(campus, 'entrega');
  supervisor boolean := genesis_private.zeladoria_supervisor(campus);
  solicitante boolean := genesis_private.zeladoria_man_solicitante(campus);
  obreiro boolean := genesis_private.zeladoria_obreiro(campus);
  designa boolean := genesis_private.zeladoria_obreiro_designador(campus);
  hoje date; comp date; dia smallint; dia_efetivo int; conf genesis_private.zeladoria_conferencias%rowtype;
begin
  if not (gestor or contagem or entrega or supervisor) then
    -- Obreiro: consulta operacional do estoque (A16-01/02), sem conferência, histórico ou equipe.
    return jsonb_build_object('perfil', jsonb_build_object('gestor', false, 'contagem', false, 'entrega', false, 'supervisor', false,
        'solicitante', solicitante, 'obreiro', obreiro, 'designa_obreiro', designa),
      'hoje', genesis_private.zeladoria_hoje(campus),
      'materiais', case when obreiro then coalesce((select jsonb_agg(jsonb_build_object('id', m.material_id, 'nome', m.nome, 'descricao', m.descricao,
          'unidade', m.unidade, 'saldo', m.saldo, 'minimo', m.minimo, 'abaixo', m.saldo <= m.minimo) order by lower(m.nome))
        from genesis_private.zeladoria_materiais m where m.campus_id = campus and m.ativo), '[]'::jsonb) end);
  end if;
  hoje := genesis_private.zeladoria_hoje(campus);
  comp := date_trunc('month', hoje)::date;
  select x.dia into dia from genesis_private.zeladoria_conferencia_config x where x.campus_id = campus;
  dia_efetivo := case when dia is null then null else least(dia, extract(day from (comp + interval '1 month' - interval '1 day'))::int) end;
  select * into conf from genesis_private.zeladoria_conferencias x where x.campus_id = campus and x.competencia = comp;
  return jsonb_build_object(
    'perfil', jsonb_build_object('gestor', gestor, 'contagem', contagem, 'entrega', entrega, 'supervisor', supervisor, 'solicitante', solicitante,
      'obreiro', obreiro, 'designa_obreiro', designa),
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
  execute 'revoke all on function genesis_private.zeladoria_obreiro(uuid) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_obreiro_designador(uuid) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_obreiros_do_campus(uuid) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_man_destinatarios(uuid) from public, anon, authenticated';
  execute 'revoke all on function public.zeladoria_obreiros(uuid) from public, anon';
  execute 'revoke all on function public.zeladoria_obreiro_pessoas(uuid,text) from public, anon';
  execute 'revoke all on function public.zeladoria_obreiro_definir(uuid,uuid,uuid,boolean) from public, anon';
  execute 'revoke all on function public.zeladoria_manutencao_registrar(uuid,uuid,uuid,text,text,text,text,uuid) from public, anon';
  execute 'grant execute on function public.zeladoria_obreiros(uuid), public.zeladoria_obreiro_pessoas(uuid,text),
    public.zeladoria_obreiro_definir(uuid,uuid,uuid,boolean), public.zeladoria_manutencao_registrar(uuid,uuid,uuid,text,text,text,text,uuid) to authenticated';
end $$;
