-- A16 Zeladoria · Z1 Estoque de consumo (DIR-DELIBERACOES-MENORES-ZELADORIA-ALERTAS-20261206 item 4; pacote ecc524a, A16 blob ab01769).
-- A16-01 (parcial): gestão integral = Líder Principal ou Liderança Compartilhada vigente do componente "zeladoria" no campus;
--   integrante com vínculo ativo só conta quando designado pela liderança; Master, Gestor, pastor responsável e pastor do eixo
--   Administração & Governança consultam (supervisão), sem gerir. Obreiro e Pastor Geral não têm identificação no banco:
--   dependência registrada para a Arquitetura, nenhum acesso concedido por rótulo.
-- A16-02: catálogo por campus, saldo não negativo, mínimo configurável, entradas/saídas/ajustes com histórico e alerta ao atingir
--   ou ficar abaixo do mínimo (deduplicado por episódio). A16-03: dia mensal configurável (1–31; em meses curtos vale o último dia),
--   competência no fuso do campus, pendência calculada até a conclusão, contagens e divergências preservadas.
-- A16-04: extrato de necessidade de compra devolvido na conclusão; o texto de WhatsApp é montado na tela para cópia manual.
-- Sem envio automático, sem compras, sem orçamento. Reversão: supabase/homologacao/reverter-zeladoria-z1.sql.

create table genesis_private.zeladoria_materiais (
  material_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  nome text not null check (char_length(btrim(nome)) between 2 and 120),
  descricao text check (descricao is null or char_length(descricao) <= 500),
  unidade text not null check (char_length(btrim(unidade)) between 1 and 30),
  saldo numeric(12,3) not null default 0 check (saldo >= 0),
  minimo numeric(12,3) not null default 0 check (minimo >= 0),
  ativo boolean not null default true,
  criado_em timestamptz not null default statement_timestamp(),
  criado_por uuid not null references genesis_private.usuarios(usuario_id)
);
create unique index zeladoria_materiais_nome_unico on genesis_private.zeladoria_materiais(campus_id, lower(btrim(nome))) where ativo;

create table genesis_private.zeladoria_conferencias (
  conferencia_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  competencia date not null check (extract(day from competencia) = 1),
  estado text not null default 'em_andamento' check (estado in ('em_andamento','concluida')),
  iniciada_por uuid not null references genesis_private.usuarios(usuario_id),
  iniciada_em timestamptz not null default statement_timestamp(),
  concluida_por uuid references genesis_private.usuarios(usuario_id),
  concluida_em timestamptz,
  unique (campus_id, competencia),
  check ((estado = 'concluida') = (concluida_em is not null))
);

create table genesis_private.zeladoria_conferencia_itens (
  conferencia_id uuid not null references genesis_private.zeladoria_conferencias(conferencia_id),
  material_id uuid not null references genesis_private.zeladoria_materiais(material_id),
  saldo_sistema numeric(12,3) not null,
  contagem numeric(12,3) check (contagem is null or contagem >= 0),
  contado_por uuid references genesis_private.usuarios(usuario_id),
  contado_em timestamptz,
  primary key (conferencia_id, material_id)
);

create table genesis_private.zeladoria_movimentos (
  movimento_id uuid primary key default gen_random_uuid(),
  material_id uuid not null references genesis_private.zeladoria_materiais(material_id),
  campus_id uuid not null references public.campus(campus_id),
  tipo text not null check (tipo in ('entrada','saida','ajuste','conferencia')),
  quantidade numeric(12,3) not null check (quantidade >= 0),
  saldo_anterior numeric(12,3) not null,
  saldo_posterior numeric(12,3) not null check (saldo_posterior >= 0),
  motivo text check (motivo is null or char_length(motivo) <= 500),
  conferencia_id uuid references genesis_private.zeladoria_conferencias(conferencia_id),
  autor uuid not null references genesis_private.usuarios(usuario_id),
  registrado_em timestamptz not null default statement_timestamp()
);
create index zeladoria_movimentos_material on genesis_private.zeladoria_movimentos(material_id, registrado_em desc);

create table genesis_private.zeladoria_conferencia_config (
  campus_id uuid primary key references public.campus(campus_id),
  dia smallint not null check (dia between 1 and 31),
  atualizado_por uuid not null references genesis_private.usuarios(usuario_id),
  atualizado_em timestamptz not null default statement_timestamp()
);

-- Designação de integrante pela liderança (A16-01): contagem nesta etapa; entrega fica para Empréstimos.
create table genesis_private.zeladoria_designacoes (
  designacao_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  atividade text not null check (atividade in ('contagem','entrega')),
  inicio_em timestamptz not null default statement_timestamp(),
  fim_em timestamptz,
  autor uuid not null references genesis_private.usuarios(usuario_id),
  encerrado_por uuid references genesis_private.usuarios(usuario_id),
  check (fim_em is null or fim_em >= inicio_em)
);
create unique index zeladoria_designacoes_vigente on genesis_private.zeladoria_designacoes(campus_id, pessoa_id, atividade) where fim_em is null;

-- Central interna de alertas: novo tipo, sem alterar os existentes (a Central de Alertas, item 5, consolida depois).
alter table genesis_private.alertas_internos drop constraint alertas_internos_tipo_check;
alter table genesis_private.alertas_internos add constraint alertas_internos_tipo_check
  check (tipo = any (array['contribuicao_alterada'::text, 'zeladoria_estoque_minimo'::text]));

-- Episódio de estoque mínimo: um alerta por material até o saldo voltar acima do mínimo.
create table genesis_private.zeladoria_alerta_minimo (
  material_id uuid primary key references genesis_private.zeladoria_materiais(material_id),
  aberto_em timestamptz not null default statement_timestamp()
);

do $$ declare t text; begin
  foreach t in array array['zeladoria_materiais','zeladoria_conferencias','zeladoria_conferencia_itens','zeladoria_movimentos',
    'zeladoria_conferencia_config','zeladoria_designacoes','zeladoria_alerta_minimo'] loop
    execute format('alter table genesis_private.%I enable row level security', t);
    execute format('revoke all on genesis_private.%I from public, anon, authenticated', t);
  end loop;
end $$;

create function genesis_private.zeladoria_componente() returns uuid
language sql stable security definer set search_path = '' as $$
  select c.componente_id from public.componentes_institucionais c where c.codigo = 'zeladoria' and c.ativo
$$;

-- Liderança da Zeladoria: Líder Principal ou Liderança Compartilhada vigente, Genesiano do campus, sessão válida no Modo Gestão.
create function genesis_private.zeladoria_gestor(campus uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select genesis_private.connect_pessoa() is not null and campus is not null and exists(
    select 1 from genesis_private.ministerio_liderancas l
    where l.campus_id = campus and l.componente_id = genesis_private.zeladoria_componente()
      and l.pessoa_id = genesis_private.connect_pessoa() and coalesce(l.classe, 'principal') in ('principal','compartilhada')
      and l.fim_em is null and l.inicio_em <= statement_timestamp()
      and genesis_private.gc_genesiano(l.pessoa_id, campus))
$$;

-- Integrante designado: vínculo ativo na Zeladoria do campus e designação vigente para a atividade.
create function genesis_private.zeladoria_designado(campus uuid, atividade text) returns boolean
language sql stable security definer set search_path = '' as $$
  select genesis_private.connect_pessoa() is not null and exists(
    select 1 from genesis_private.zeladoria_designacoes d
    join genesis_private.ministerio_vinculos v on v.pessoa_id = d.pessoa_id and v.campus_id = d.campus_id
      and v.componente_id = genesis_private.zeladoria_componente() and v.fim_em is null and v.inicio_em <= statement_timestamp()
    where d.campus_id = campus and d.pessoa_id = genesis_private.connect_pessoa() and d.atividade = zeladoria_designado.atividade
      and d.fim_em is null and genesis_private.gc_genesiano(d.pessoa_id, campus))
$$;

-- Supervisão (consulta, sem gestão): Master/Gestor do campus, pastor responsável local, pastor do eixo Administração & Governança
-- (do campus ou United).
create function genesis_private.zeladoria_supervisor(campus uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select genesis_private.connect_pessoa() is not null and campus is not null and (
    genesis_private.pessoas_admin(campus)
    or genesis_private.base_funcao(campus, 'pastor_responsavel')
    or exists(select 1 from genesis_private.liderancas_eixo l join public.eixos e using(eixo_id)
      left join genesis_private.vinculos_pessoa_campus v on v.vinculo_id = l.vinculo_local_id
      where e.codigo = 'administracao' and l.pessoa_id = genesis_private.connect_pessoa()
        and l.inicio_em <= statement_timestamp() and (l.fim_em is null or l.fim_em > statement_timestamp())
        and (l.vinculo_local_id is null or (v.campus_id = campus and v.fim_em is null))))
$$;

-- Competência corrente e dia efetivo da conferência no fuso do campus (meses curtos: último dia válido).
create function genesis_private.zeladoria_hoje(campus uuid) returns date
language sql stable security definer set search_path = '' as $$
  select (statement_timestamp() at time zone coalesce((select c.fuso_iana from public.campus c where c.campus_id = campus), 'America/Bahia'))::date
$$;

-- Alertas de estoque mínimo para a liderança vigente (deduplicados por episódio). Obreiros: dependência de identificação.
create function genesis_private.zeladoria_avaliar_minimo(material uuid) returns void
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

do $$ begin
  execute 'revoke all on function genesis_private.zeladoria_componente() from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_gestor(uuid) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_designado(uuid,text) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_supervisor(uuid) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_hoje(uuid) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_avaliar_minimo(uuid) from public, anon, authenticated';
end $$;

-- Contexto da página: perfil efetivo, materiais, configuração, conferência da competência, pendência e indicadores.
create function public.zeladoria_contexto(campus uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare gestor boolean := genesis_private.zeladoria_gestor(campus);
  contagem boolean := genesis_private.zeladoria_designado(campus, 'contagem');
  supervisor boolean := genesis_private.zeladoria_supervisor(campus);
  hoje date; comp date; dia smallint; dia_efetivo int; conf genesis_private.zeladoria_conferencias%rowtype;
begin
  if not (gestor or contagem or supervisor) then
    return jsonb_build_object('perfil', jsonb_build_object('gestor', false, 'contagem', false, 'supervisor', false));
  end if;
  hoje := genesis_private.zeladoria_hoje(campus);
  comp := date_trunc('month', hoje)::date;
  select x.dia into dia from genesis_private.zeladoria_conferencia_config x where x.campus_id = campus;
  dia_efetivo := case when dia is null then null else least(dia, extract(day from (comp + interval '1 month' - interval '1 day'))::int) end;
  select * into conf from genesis_private.zeladoria_conferencias x where x.campus_id = campus and x.competencia = comp;
  return jsonb_build_object(
    'perfil', jsonb_build_object('gestor', gestor, 'contagem', contagem, 'supervisor', supervisor),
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
          and d.atividade = 'contagem' and d.fim_em is null)) order by p.nome)
      from genesis_private.ministerio_vinculos v join public.pessoas p using(pessoa_id)
      where v.campus_id = campus and v.componente_id = genesis_private.zeladoria_componente() and v.fim_em is null), '[]'::jsonb) else null end
  );
end $$;

create function public.zeladoria_movimentos(campus uuid, material uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not (genesis_private.zeladoria_gestor(campus) or genesis_private.zeladoria_supervisor(campus)) then
    raise exception 'Sem acesso ao histórico do estoque deste campus.' using errcode = '42501';
  end if;
  return coalesce((select jsonb_agg(jsonb_build_object('tipo', x.tipo, 'quantidade', x.quantidade, 'saldo_anterior', x.saldo_anterior,
      'saldo_posterior', x.saldo_posterior, 'motivo', x.motivo, 'autor', p.nome, 'em', x.registrado_em) order by x.registrado_em desc)
    from (select * from genesis_private.zeladoria_movimentos m where m.campus_id = campus and m.material_id = material
      order by m.registrado_em desc limit 100) x
    join genesis_private.usuarios u on u.usuario_id = x.autor left join public.pessoas p on p.pessoa_id = u.pessoa_id), '[]'::jsonb);
end $$;

create function public.zeladoria_material_salvar(op uuid, campus uuid, material uuid, nome text, descricao text, unidade text, minimo numeric)
returns uuid language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, material, nome, descricao, unidade, minimo); m genesis_private.zeladoria_materiais%rowtype;
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria do campus cadastra materiais.' using errcode = '42501';
  end if;
  if minimo is null or minimo < 0 then raise exception 'Informe um mínimo igual ou maior que zero.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_material_salvar', op, cmd);
  if registro is not null then return registro; end if;
  begin
    if material is null then
      insert into genesis_private.zeladoria_materiais(campus_id, nome, descricao, unidade, minimo, criado_por)
        values (campus, btrim(nome), nullif(btrim(descricao), ''), btrim(unidade), minimo, genesis_private.ator()) returning material_id into registro;
    else
      update genesis_private.zeladoria_materiais x set nome = btrim(zeladoria_material_salvar.nome),
          descricao = nullif(btrim(zeladoria_material_salvar.descricao), ''), unidade = btrim(zeladoria_material_salvar.unidade),
          minimo = zeladoria_material_salvar.minimo
        where x.material_id = material and x.campus_id = campus and x.ativo returning x.material_id into registro;
      if registro is null then raise exception 'Material não encontrado neste campus.' using errcode = '22023'; end if;
    end if;
  exception when unique_violation then
    raise exception 'Já existe material ativo com este nome no campus.' using errcode = '23505';
  end;
  perform genesis_private.zeladoria_avaliar_minimo(registro);
  perform genesis_private.auditar('zeladoria_material_salvar', op, cmd, 'zeladoria_material', registro, campus, null);
  return registro;
end $$;

create function public.zeladoria_material_desativar(op uuid, campus uuid, material uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, material); m genesis_private.zeladoria_materiais%rowtype;
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria do campus desativa materiais.' using errcode = '42501';
  end if;
  registro := genesis_private.iniciar('zeladoria_material_desativar', op, cmd);
  if registro is not null then return; end if;
  select * into m from genesis_private.zeladoria_materiais where material_id = material and campus_id = campus and ativo for update;
  if m.material_id is null then raise exception 'Material não encontrado neste campus.' using errcode = '22023'; end if;
  if m.saldo > 0 then raise exception 'Zere o saldo com uma saída ou ajuste antes de desativar.' using errcode = '22023'; end if;
  update genesis_private.zeladoria_materiais set ativo = false where material_id = material;
  delete from genesis_private.zeladoria_alerta_minimo where material_id = material;
  perform genesis_private.auditar('zeladoria_material_desativar', op, cmd, 'zeladoria_material', material, campus, null);
end $$;

-- Entrada soma, saída subtrai (sem saldo negativo), ajuste define o novo saldo com motivo obrigatório. Bloqueio da linha evita
-- perda de atualização concorrente.
create function public.zeladoria_movimentar(op uuid, campus uuid, material uuid, tipo text, quantidade numeric, motivo text)
returns numeric language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, material, tipo, quantidade, motivo); m genesis_private.zeladoria_materiais%rowtype; novo numeric;
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria do campus altera o estoque.' using errcode = '42501';
  end if;
  if tipo not in ('entrada','saida','ajuste') then raise exception 'Movimento inválido.' using errcode = '22023'; end if;
  if quantidade is null or quantidade < 0 or (tipo <> 'ajuste' and quantidade = 0) then
    raise exception 'Informe uma quantidade válida.' using errcode = '22023';
  end if;
  if tipo = 'ajuste' and char_length(coalesce(btrim(motivo), '')) < 3 then
    raise exception 'O ajuste exige motivo.' using errcode = '22023';
  end if;
  registro := genesis_private.iniciar('zeladoria_movimentar', op, cmd);
  if registro is not null then return (select x.saldo from genesis_private.zeladoria_materiais x where x.material_id = material); end if;
  select * into m from genesis_private.zeladoria_materiais x where x.material_id = material and x.campus_id = campus and x.ativo for update;
  if m.material_id is null then raise exception 'Material não encontrado neste campus.' using errcode = '22023'; end if;
  novo := case tipo when 'entrada' then m.saldo + quantidade when 'saida' then m.saldo - quantidade else quantidade end;
  if novo < 0 then raise exception 'Saída maior que o saldo disponível (% %).', trim_scale(m.saldo), m.unidade using errcode = '22023'; end if;
  update genesis_private.zeladoria_materiais set saldo = novo where material_id = m.material_id;
  insert into genesis_private.zeladoria_movimentos(material_id, campus_id, tipo, quantidade, saldo_anterior, saldo_posterior, motivo, autor)
    values (m.material_id, campus, tipo, quantidade, m.saldo, novo, nullif(btrim(motivo), ''), genesis_private.ator()) returning movimento_id into registro;
  perform genesis_private.zeladoria_avaliar_minimo(m.material_id);
  perform genesis_private.auditar('zeladoria_movimentar', op, cmd, 'zeladoria_movimento', registro, campus, null);
  return novo;
end $$;

create function public.zeladoria_conferencia_configurar(op uuid, campus uuid, dia integer)
returns void language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, dia);
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria define o dia da conferência.' using errcode = '42501';
  end if;
  if dia is null or dia not between 1 and 31 then raise exception 'Informe um dia entre 1 e 31.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_conferencia_configurar', op, cmd);
  if registro is not null then return; end if;
  insert into genesis_private.zeladoria_conferencia_config(campus_id, dia, atualizado_por) values (campus, dia, genesis_private.ator())
    on conflict (campus_id) do update set dia = excluded.dia, atualizado_por = excluded.atualizado_por, atualizado_em = statement_timestamp();
  perform genesis_private.auditar('zeladoria_conferencia_configurar', op, cmd, 'zeladoria_conferencia_config', null, campus, null);
end $$;

create function public.zeladoria_conferencia_iniciar(op uuid, campus uuid)
returns uuid language plpgsql security definer set search_path = '' as $$
declare registro uuid; comp date; cmd jsonb;
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria inicia a conferência.' using errcode = '42501';
  end if;
  comp := date_trunc('month', genesis_private.zeladoria_hoje(campus))::date;
  cmd := jsonb_build_array(campus, comp);
  registro := genesis_private.iniciar('zeladoria_conferencia_iniciar', op, cmd);
  if registro is not null then
    return (select x.conferencia_id from genesis_private.zeladoria_conferencias x where x.campus_id = campus and x.competencia = comp);
  end if;
  perform pg_advisory_xact_lock(16042026, hashtext(campus::text || comp::text));
  if exists(select 1 from genesis_private.zeladoria_conferencias x where x.campus_id = campus and x.competencia = comp) then
    raise exception 'A conferência desta competência já foi iniciada.' using errcode = '22023';
  end if;
  if not exists(select 1 from genesis_private.zeladoria_materiais m where m.campus_id = campus and m.ativo) then
    raise exception 'Cadastre ao menos um material antes de conferir.' using errcode = '22023';
  end if;
  insert into genesis_private.zeladoria_conferencias(campus_id, competencia, iniciada_por) values (campus, comp, genesis_private.ator())
    returning conferencia_id into registro;
  insert into genesis_private.zeladoria_conferencia_itens(conferencia_id, material_id, saldo_sistema)
    select registro, m.material_id, m.saldo from genesis_private.zeladoria_materiais m where m.campus_id = campus and m.ativo;
  perform genesis_private.auditar('zeladoria_conferencia_iniciar', op, cmd, 'zeladoria_conferencia', registro, campus, null);
  return registro;
end $$;

create function public.zeladoria_conferencia_contar(op uuid, campus uuid, conferencia uuid, material uuid, contagem numeric)
returns void language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, conferencia, material, contagem);
begin
  if not (genesis_private.zeladoria_gestor(campus) or genesis_private.zeladoria_designado(campus, 'contagem')) then
    raise exception 'Somente a liderança ou integrante designado para contagem registra a conferência.' using errcode = '42501';
  end if;
  if contagem is null or contagem < 0 then raise exception 'Informe uma contagem igual ou maior que zero.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_conferencia_contar', op, cmd);
  if registro is not null then return; end if;
  update genesis_private.zeladoria_conferencia_itens i set contagem = zeladoria_conferencia_contar.contagem,
      contado_por = genesis_private.ator(), contado_em = statement_timestamp()
    from genesis_private.zeladoria_conferencias c
    where c.conferencia_id = i.conferencia_id and c.conferencia_id = conferencia and c.campus_id = campus and c.estado = 'em_andamento'
      and i.material_id = material;
  if not found then raise exception 'Conferência encerrada ou item inexistente.' using errcode = '22023'; end if;
  perform genesis_private.auditar('zeladoria_conferencia_contar', op, cmd, 'zeladoria_conferencia', conferencia, campus, null);
end $$;

-- Conclusão: a divergência (contagem − saldo do sistema no início) é aplicada ao saldo atual, preservando movimentos feitos durante
-- a contagem. Devolve o extrato de necessidade de compra (saldo no mínimo ou abaixo).
create function public.zeladoria_conferencia_concluir(op uuid, campus uuid, conferencia uuid)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, conferencia); c genesis_private.zeladoria_conferencias%rowtype; i record; novo numeric;
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria conclui a conferência.' using errcode = '42501';
  end if;
  registro := genesis_private.iniciar('zeladoria_conferencia_concluir', op, cmd);
  if registro is null then
    select * into c from genesis_private.zeladoria_conferencias x where x.conferencia_id = conferencia and x.campus_id = campus for update;
    if c.conferencia_id is null or c.estado <> 'em_andamento' then raise exception 'Conferência inexistente ou já concluída.' using errcode = '22023'; end if;
    if exists(select 1 from genesis_private.zeladoria_conferencia_itens x where x.conferencia_id = conferencia and x.contagem is null) then
      raise exception 'Registre a contagem de todos os materiais antes de concluir.' using errcode = '22023';
    end if;
    for i in select x.*, m.saldo from genesis_private.zeladoria_conferencia_itens x
        join genesis_private.zeladoria_materiais m using(material_id) where x.conferencia_id = conferencia and x.contagem <> x.saldo_sistema
        order by x.material_id for update of m loop
      novo := i.saldo + (i.contagem - i.saldo_sistema);
      if novo < 0 then raise exception 'A divergência deixaria saldo negativo; registre os movimentos pendentes antes de concluir.' using errcode = '22023'; end if;
      update genesis_private.zeladoria_materiais set saldo = novo where material_id = i.material_id;
      insert into genesis_private.zeladoria_movimentos(material_id, campus_id, tipo, quantidade, saldo_anterior, saldo_posterior, motivo, conferencia_id, autor)
        values (i.material_id, campus, 'conferencia', abs(i.contagem - i.saldo_sistema), i.saldo, novo, 'Divergência da conferência mensal', conferencia, genesis_private.ator());
      perform genesis_private.zeladoria_avaliar_minimo(i.material_id);
    end loop;
    update genesis_private.zeladoria_conferencias set estado = 'concluida', concluida_por = genesis_private.ator(), concluida_em = statement_timestamp()
      where conferencia_id = conferencia;
    perform genesis_private.auditar('zeladoria_conferencia_concluir', op, cmd, 'zeladoria_conferencia', conferencia, campus, null);
  end if;
  return jsonb_build_object('campus', (select x.nome from public.campus x where x.campus_id = campus),
    'competencia', (select x.competencia from genesis_private.zeladoria_conferencias x where x.conferencia_id = conferencia),
    'necessidade', coalesce((select jsonb_agg(jsonb_build_object('nome', m.nome, 'unidade', m.unidade, 'saldo', m.saldo, 'minimo', m.minimo,
        'faltam', greatest(m.minimo - m.saldo, 0)) order by lower(m.nome))
      from genesis_private.zeladoria_materiais m where m.campus_id = campus and m.ativo and m.saldo <= m.minimo), '[]'::jsonb));
end $$;

create function public.zeladoria_designar(op uuid, campus uuid, pessoa uuid, atividade text, ativo boolean)
returns void language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, pessoa, atividade, ativo);
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria designa integrantes.' using errcode = '42501';
  end if;
  if atividade not in ('contagem') then raise exception 'Atividade não disponível nesta etapa.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_designar', op, cmd);
  if registro is not null then return; end if;
  if ativo then
    if not exists(select 1 from genesis_private.ministerio_vinculos v where v.pessoa_id = pessoa and v.campus_id = campus
        and v.componente_id = genesis_private.zeladoria_componente() and v.fim_em is null) then
      raise exception 'A pessoa precisa ser integrante da Zeladoria neste campus.' using errcode = '22023';
    end if;
    insert into genesis_private.zeladoria_designacoes(campus_id, pessoa_id, atividade, autor)
      values (campus, pessoa, atividade, genesis_private.ator()) on conflict do nothing returning designacao_id into registro;
  else
    update genesis_private.zeladoria_designacoes d set fim_em = clock_timestamp(), encerrado_por = genesis_private.ator()
      where d.campus_id = campus and d.pessoa_id = pessoa and d.atividade = zeladoria_designar.atividade and d.fim_em is null
      returning d.designacao_id into registro;
  end if;
  perform genesis_private.auditar('zeladoria_designar', op, cmd, 'zeladoria_designacao', registro, campus, null);
end $$;

do $$ declare f text; begin
  foreach f in array array['zeladoria_contexto(uuid)','zeladoria_movimentos(uuid,uuid)',
    'zeladoria_material_salvar(uuid,uuid,uuid,text,text,text,numeric)','zeladoria_material_desativar(uuid,uuid,uuid)',
    'zeladoria_movimentar(uuid,uuid,uuid,text,numeric,text)','zeladoria_conferencia_configurar(uuid,uuid,integer)',
    'zeladoria_conferencia_iniciar(uuid,uuid)','zeladoria_conferencia_contar(uuid,uuid,uuid,uuid,numeric)',
    'zeladoria_conferencia_concluir(uuid,uuid,uuid)','zeladoria_designar(uuid,uuid,uuid,text,boolean)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
