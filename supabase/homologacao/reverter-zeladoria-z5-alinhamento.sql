-- Reversão do alinhamento Z5 e do Obreiro (migração 20261207203715). Somente Homologa; dados fictícios.
-- Restaura as definições da rc.47 e remove o Obreiro. Encerra antes as atribuições de Obreiro (histórico removido com a função).
begin;
-- Origem: 20261207134321_zeladoria_z1_estoque.sql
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
      select distinct m.campus_id, l.pessoa_id, 'zeladoria_estoque_minimo',
        left('Estoque no mínimo: ' || m.nome || ' (' || trim_scale(m.saldo)::text || ' ' || m.unidade || ')', 160),
        jsonb_build_object('material', m.material_id, 'saldo', m.saldo, 'minimo', m.minimo)
      from genesis_private.ministerio_liderancas l
      where l.campus_id = m.campus_id and l.componente_id = genesis_private.zeladoria_componente()
        and coalesce(l.classe, 'principal') in ('principal','compartilhada') and l.fim_em is null and l.inicio_em <= statement_timestamp();
    end if;
  else
    delete from genesis_private.zeladoria_alerta_minimo where material_id = m.material_id;
  end if;
end $$;
-- Origem: 20261207200536_zeladoria_z5_manutencao.sql
create or replace function genesis_private.zeladoria_man_avaliar(campus uuid) returns void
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
-- Origem: 20261207200536_zeladoria_z5_manutencao.sql
create or replace function genesis_private.zeladoria_man_json(m genesis_private.zeladoria_manutencoes) returns jsonb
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
-- Origem: 20261207200536_zeladoria_z5_manutencao.sql
create or replace function public.zeladoria_manutencoes(campus uuid) returns jsonb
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
-- Origem: 20261207200536_zeladoria_z5_manutencao.sql
drop function public.zeladoria_manutencao_registrar(uuid,uuid,uuid,text,text,text,text,uuid);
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
-- Origem: 20261207200536_zeladoria_z5_manutencao.sql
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
  if final and m.solicitante_pessoa_id is not null and m.solicitante_pessoa_id is distinct from genesis_private.connect_pessoa() then
    perform genesis_private.zeladoria_man_alertar(m, array[m.solicitante_pessoa_id],
      'Manutenção ' || m.codigo || case when estado = 'concluida' then ' concluída: ' else ' cancelada: ' end || obs, estado);
  end if;
  perform genesis_private.auditar('zeladoria_manutencao_atualizar', op, cmd, 'zeladoria_manutencao', m.manutencao_id, campus, null);
  return m.manutencao_id;
end $$;
-- Origem: 20261207200536_zeladoria_z5_manutencao.sql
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
revoke all on function public.zeladoria_manutencao_registrar(uuid,uuid,uuid,text,text,text,text) from public, anon;
grant execute on function public.zeladoria_manutencao_registrar(uuid,uuid,uuid,text,text,text,text) to authenticated;
drop function public.zeladoria_obreiro_definir(uuid,uuid,uuid,boolean);
drop function public.zeladoria_obreiro_pessoas(uuid,text);
drop function public.zeladoria_obreiros(uuid);
drop function genesis_private.zeladoria_man_destinatarios(uuid);
drop function genesis_private.zeladoria_obreiros_do_campus(uuid);
drop function genesis_private.zeladoria_obreiro_designador(uuid);
drop function genesis_private.zeladoria_obreiro(uuid);
alter table genesis_private.zeladoria_manutencoes drop column manutencao_anterior_id;
delete from genesis_private.campus_responsaveis where funcao = 'obreiro';
alter table genesis_private.campus_responsaveis drop constraint campus_responsaveis_funcao_check;
alter table genesis_private.campus_responsaveis add constraint campus_responsaveis_funcao_check check (funcao in ('pastor_responsavel','tesouraria'));
delete from supabase_migrations.schema_migrations where version = '20261207203715';
commit;
