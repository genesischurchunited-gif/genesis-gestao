-- A16 Zeladoria · Z3 Inventário semestral (DIR-DELIBERACOES-MENORES-ZELADORIA-ALERTAS-20261206 item 4; A16-06 e A16-07).
-- A16-06: competências de junho e dezembro; a vigente é a mais recente cujo mês já começou. Liderança inicia e encerra; integrante
--   designado para contagem auxilia (mesma designação do Z1). Itens = bem × local, com a fotografia das quantidades Bom/Regular/Ruim
--   no início; a contagem pode incluir local novo. Situações: não iniciado, em andamento, encerrado, atraso (competência sem
--   encerramento após o último dia do mês). Alertas deduplicados: chegada da competência, 10 e 20 dias em andamento, atraso (um por
--   semana enquanto durar) e encerramento. Sem agendador no banco: a avaliação ocorre na abertura da tela; o disparo agendado
--   será ligado pela Central de Alertas (item 5). Destinatários: liderança da Zeladoria, pastor responsável local e pastor do eixo
--   Administração. Pastor Geral, Gestor e Master: consulta (dependência de destinatário por papel).
-- A16-07: encerramento preserva competência, contagens, autor, data e comparação com o inventário anterior; diferenças de
--   quantidade, conservação e local ficam registradas; nenhum saldo é alterado e nenhuma baixa é automática (a liderança regulariza
--   com transferência ou baixa auditadas). Encerrado não é sobrescrito. PDF gerado na tela a partir destes dados.
-- Reversão: supabase/homologacao/reverter-zeladoria-z3.sql.

create table genesis_private.zeladoria_inventarios (
  inventario_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  competencia date not null check (extract(day from competencia) = 1 and extract(month from competencia) in (6, 12)),
  estado text not null default 'em_andamento' check (estado in ('em_andamento','encerrado')),
  iniciado_por uuid not null references genesis_private.usuarios(usuario_id),
  iniciado_em timestamptz not null default statement_timestamp(),
  encerrado_por uuid references genesis_private.usuarios(usuario_id),
  encerrado_em timestamptz,
  unique (campus_id, competencia)
);

create table genesis_private.zeladoria_inventario_itens (
  inventario_id uuid not null references genesis_private.zeladoria_inventarios(inventario_id),
  bem_id uuid not null references genesis_private.zeladoria_bens(bem_id),
  espaco_id uuid references genesis_private.igrejas_espacos(espaco_id),
  anterior_bom integer not null default 0 check (anterior_bom >= 0),
  anterior_regular integer not null default 0 check (anterior_regular >= 0),
  anterior_ruim integer not null default 0 check (anterior_ruim >= 0),
  contagem_bom integer check (contagem_bom >= 0),
  contagem_regular integer check (contagem_regular >= 0),
  contagem_ruim integer check (contagem_ruim >= 0),
  observacao text check (observacao is null or char_length(observacao) <= 500),
  contado_por uuid references genesis_private.usuarios(usuario_id),
  contado_em timestamptz,
  check ((contagem_bom is null) = (contagem_regular is null) and (contagem_bom is null) = (contagem_ruim is null)),
  unique nulls not distinct (inventario_id, bem_id, espaco_id)
);

create table genesis_private.zeladoria_inventario_alertas (
  campus_id uuid not null references public.campus(campus_id),
  competencia date not null,
  marco text not null,
  emitido_em timestamptz not null default statement_timestamp(),
  primary key (campus_id, competencia, marco)
);

do $$ declare t text; begin
  foreach t in array array['zeladoria_inventarios','zeladoria_inventario_itens','zeladoria_inventario_alertas'] loop
    execute format('alter table genesis_private.%I enable row level security', t);
    execute format('revoke all on genesis_private.%I from public, anon, authenticated', t);
  end loop;
end $$;

alter table genesis_private.alertas_internos drop constraint alertas_internos_tipo_check;
alter table genesis_private.alertas_internos add constraint alertas_internos_tipo_check
  check (tipo = any (array['contribuicao_alterada'::text, 'zeladoria_estoque_minimo'::text, 'zeladoria_baixa'::text, 'zeladoria_inventario'::text]));

-- Competência vigente: dezembro a partir de 1º/12; junho a partir de 1º/6; antes de junho, dezembro do ano anterior.
create function genesis_private.zeladoria_inv_competencia(hoje date) returns date
language sql immutable set search_path = '' as $$
  select case when extract(month from hoje) = 12 then make_date(extract(year from hoje)::int, 12, 1)
              when extract(month from hoje) >= 6 then make_date(extract(year from hoje)::int, 6, 1)
              else make_date(extract(year from hoje)::int - 1, 12, 1) end
$$;

-- Destinatários de ciência da Zeladoria no campus.
create function genesis_private.zeladoria_destinatarios(campus uuid) returns setof uuid
language sql stable security definer set search_path = '' as $$
  select l.pessoa_id from genesis_private.ministerio_liderancas l
    where l.campus_id = campus and l.componente_id = genesis_private.zeladoria_componente()
      and coalesce(l.classe, 'principal') in ('principal','compartilhada') and l.fim_em is null and l.inicio_em <= statement_timestamp()
  union
  select r.pessoa_id from genesis_private.campus_responsaveis r
    where r.campus_id = campus and r.funcao = 'pastor_responsavel' and r.fim_em is null and r.inicio_em <= statement_timestamp()
  union
  select l.pessoa_id from genesis_private.liderancas_eixo l join public.eixos e using(eixo_id)
    left join genesis_private.vinculos_pessoa_campus v on v.vinculo_id = l.vinculo_local_id
    where e.codigo = 'administracao' and l.inicio_em <= statement_timestamp() and (l.fim_em is null or l.fim_em > statement_timestamp())
      and (l.vinculo_local_id is null or (v.campus_id = campus and v.fim_em is null))
$$;

-- Emite o alerta de um marco uma única vez por campus e competência.
create function genesis_private.zeladoria_inv_alertar(campus uuid, comp date, marco text, titulo text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  insert into genesis_private.zeladoria_inventario_alertas(campus_id, competencia, marco) values (campus, comp, marco) on conflict do nothing;
  if found then
    insert into genesis_private.alertas_internos(campus_id, pessoa_id, tipo, titulo, dados)
    select campus, d, 'zeladoria_inventario', left(titulo, 160), jsonb_build_object('competencia', comp, 'marco', marco)
    from genesis_private.zeladoria_destinatarios(campus) d;
  end if;
end $$;

-- Situação da competência vigente e alertas devidos (idempotente).
create function genesis_private.zeladoria_inv_avaliar(campus uuid) returns text
language plpgsql security definer set search_path = '' as $$
declare hoje date := genesis_private.zeladoria_hoje(campus); comp date := genesis_private.zeladoria_inv_competencia(hoje);
  fim date := (comp + interval '1 month' - interval '1 day')::date; i genesis_private.zeladoria_inventarios%rowtype;
  rotulo text := to_char(comp, 'MM/YYYY'); dias int; situacao text;
begin
  select * into i from genesis_private.zeladoria_inventarios x where x.campus_id = campus and x.competencia = comp;
  situacao := case when i.estado = 'encerrado' then 'encerrado' when hoje > fim then 'atraso'
                   when i.inventario_id is null then 'nao_iniciado' else 'em_andamento' end;
  if situacao = 'nao_iniciado' then
    perform genesis_private.zeladoria_inv_alertar(campus, comp, 'inicio', 'Inventário semestral de ' || rotulo || ': competência iniciada.');
  elsif situacao = 'em_andamento' then
    dias := hoje - (i.iniciado_em at time zone coalesce((select c.fuso_iana from public.campus c where c.campus_id = campus), 'America/Bahia'))::date;
    if dias >= 10 then perform genesis_private.zeladoria_inv_alertar(campus, comp, 'dia10', 'Inventário de ' || rotulo || ': 10 dias em andamento.'); end if;
    if dias >= 20 then perform genesis_private.zeladoria_inv_alertar(campus, comp, 'dia20', 'Inventário de ' || rotulo || ': 20 dias em andamento.'); end if;
  elsif situacao = 'atraso' then
    perform genesis_private.zeladoria_inv_alertar(campus, comp, 'atraso-' || to_char(hoje, 'IYYY-IW'), 'Inventário de ' || rotulo || ' em atraso.');
  end if;
  return situacao;
end $$;

do $$ begin
  execute 'revoke all on function genesis_private.zeladoria_inv_competencia(date) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_destinatarios(uuid) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_inv_alertar(uuid,date,text,text) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_inv_avaliar(uuid) from public, anon, authenticated';
end $$;

-- Itens de um inventário com comparação ao inventário encerrado anterior do mesmo campus.
create function genesis_private.zeladoria_inv_itens(inv uuid) returns jsonb
language sql stable security definer set search_path = '' as $$
  with alvo as (select * from genesis_private.zeladoria_inventarios where inventario_id = inv),
  previo as (select p.inventario_id from genesis_private.zeladoria_inventarios p, alvo
    where p.campus_id = alvo.campus_id and p.estado = 'encerrado' and p.competencia < alvo.competencia order by p.competencia desc limit 1)
  select coalesce(jsonb_agg(jsonb_build_object('bem', i.bem_id, 'codigo', b.codigo, 'descricao', b.descricao,
      'valor_aquisicao', b.valor_aquisicao, 'espaco', i.espaco_id, 'local', coalesce(e.nome, 'Templo'),
      'anterior', jsonb_build_object('bom', i.anterior_bom, 'regular', i.anterior_regular, 'ruim', i.anterior_ruim),
      'contagem', case when i.contagem_bom is null then null else jsonb_build_object('bom', i.contagem_bom, 'regular', i.contagem_regular, 'ruim', i.contagem_ruim) end,
      'inventario_anterior', (select jsonb_build_object('bom', a.contagem_bom, 'regular', a.contagem_regular, 'ruim', a.contagem_ruim)
        from genesis_private.zeladoria_inventario_itens a, previo where a.inventario_id = previo.inventario_id and a.bem_id = i.bem_id
          and a.espaco_id is not distinct from i.espaco_id),
      'divergente', i.contagem_bom is not null and (i.contagem_bom, i.contagem_regular, i.contagem_ruim) is distinct from (i.anterior_bom, i.anterior_regular, i.anterior_ruim),
      'observacao', i.observacao) order by b.codigo, coalesce(e.nome, '')), '[]'::jsonb)
  from genesis_private.zeladoria_inventario_itens i join genesis_private.zeladoria_bens b using(bem_id)
  left join genesis_private.igrejas_espacos e on e.espaco_id = i.espaco_id
  where i.inventario_id = inv
$$;
revoke all on function genesis_private.zeladoria_inv_itens(uuid) from public, anon, authenticated;

create function public.zeladoria_inventario(campus uuid, inventario uuid default null) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare gestor boolean := genesis_private.zeladoria_gestor(campus);
  contagem boolean := genesis_private.zeladoria_designado(campus, 'contagem');
  supervisor boolean := genesis_private.zeladoria_supervisor(campus);
  comp date; situacao text; alvo genesis_private.zeladoria_inventarios%rowtype;
begin
  if not (gestor or contagem or supervisor) then
    return jsonb_build_object('perfil', jsonb_build_object('gestor', false, 'contagem', false, 'supervisor', false));
  end if;
  comp := genesis_private.zeladoria_inv_competencia(genesis_private.zeladoria_hoje(campus));
  situacao := genesis_private.zeladoria_inv_avaliar(campus);
  if inventario is null then
    select * into alvo from genesis_private.zeladoria_inventarios x where x.campus_id = campus and x.competencia = comp;
  else
    select * into alvo from genesis_private.zeladoria_inventarios x where x.campus_id = campus and x.inventario_id = inventario;
  end if;
  return jsonb_build_object(
    'perfil', jsonb_build_object('gestor', gestor, 'contagem', contagem, 'supervisor', supervisor),
    'campus', (select c.nome from public.campus c where c.campus_id = campus),
    'competencia', comp, 'situacao', situacao,
    'inventario', case when alvo.inventario_id is null then null else jsonb_build_object('id', alvo.inventario_id,
      'competencia', alvo.competencia, 'estado', alvo.estado, 'iniciado_em', alvo.iniciado_em, 'encerrado_em', alvo.encerrado_em,
      'iniciado_por', (select p.nome from genesis_private.usuarios u join public.pessoas p using(pessoa_id) where u.usuario_id = alvo.iniciado_por),
      'encerrado_por', (select p.nome from genesis_private.usuarios u join public.pessoas p using(pessoa_id) where u.usuario_id = alvo.encerrado_por),
      'itens', genesis_private.zeladoria_inv_itens(alvo.inventario_id)) end,
    'bens', case when alvo.estado = 'em_andamento' and (gestor or contagem) then coalesce((select jsonb_agg(jsonb_build_object('id', b.bem_id,
        'codigo', b.codigo, 'descricao', b.descricao) order by b.codigo) from genesis_private.zeladoria_bens b where b.campus_id = campus and b.ativo), '[]'::jsonb) end,
    'espacos', coalesce((select jsonb_agg(jsonb_build_object('id', e.espaco_id, 'nome', e.nome) order by e.nome)
      from genesis_private.igrejas_espacos e where e.campus_id = campus and e.ativo), '[]'::jsonb),
    'historico', case when gestor or supervisor then coalesce((select jsonb_agg(jsonb_build_object('id', x.inventario_id, 'competencia', x.competencia,
        'estado', x.estado, 'encerrado_em', x.encerrado_em,
        'divergencias', (select count(*) from genesis_private.zeladoria_inventario_itens i where i.inventario_id = x.inventario_id and i.contagem_bom is not null
          and (i.contagem_bom, i.contagem_regular, i.contagem_ruim) is distinct from (i.anterior_bom, i.anterior_regular, i.anterior_ruim)))
        order by x.competencia desc) from genesis_private.zeladoria_inventarios x where x.campus_id = campus), '[]'::jsonb) end
  );
end $$;

create function public.zeladoria_inventario_iniciar(op uuid, campus uuid) returns uuid
language plpgsql security definer set search_path = '' as $$
declare registro uuid; comp date; cmd jsonb;
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria inicia o inventário.' using errcode = '42501';
  end if;
  comp := genesis_private.zeladoria_inv_competencia(genesis_private.zeladoria_hoje(campus));
  cmd := jsonb_build_array(campus, comp);
  registro := genesis_private.iniciar('zeladoria_inventario_iniciar', op, cmd);
  if registro is not null then return registro; end if;
  perform pg_advisory_xact_lock(16052026, hashtext(campus::text || comp::text));
  if exists(select 1 from genesis_private.zeladoria_inventarios x where x.campus_id = campus and x.competencia = comp) then
    raise exception 'O inventário desta competência já foi iniciado.' using errcode = '22023';
  end if;
  insert into genesis_private.zeladoria_inventarios(campus_id, competencia, iniciado_por) values (campus, comp, genesis_private.ator())
    returning inventario_id into registro;
  insert into genesis_private.zeladoria_inventario_itens(inventario_id, bem_id, espaco_id, anterior_bom, anterior_regular, anterior_ruim)
  select registro, s.bem_id, s.espaco_id, coalesce(sum(s.quantidade) filter (where s.estado = 'bom'), 0),
    coalesce(sum(s.quantidade) filter (where s.estado = 'regular'), 0), coalesce(sum(s.quantidade) filter (where s.estado = 'ruim'), 0)
  from genesis_private.zeladoria_bens_saldos s join genesis_private.zeladoria_bens b using(bem_id)
  where b.campus_id = campus and b.ativo and s.quantidade > 0 group by s.bem_id, s.espaco_id;
  perform genesis_private.auditar('zeladoria_inventario_iniciar', op, cmd, 'zeladoria_inventario', registro, campus, null);
  return registro;
end $$;

-- Contagem de um bem num local (inclui local não previsto). Liderança ou integrante designado.
create function public.zeladoria_inventario_contar(op uuid, campus uuid, inventario uuid, bem uuid, espaco uuid,
  bom integer, regular integer, ruim integer, observacao text)
returns void language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, inventario, bem, espaco, bom, regular, ruim, observacao);
begin
  if not (genesis_private.zeladoria_gestor(campus) or genesis_private.zeladoria_designado(campus, 'contagem')) then
    raise exception 'Somente a liderança ou integrante designado registra a contagem do inventário.' using errcode = '42501';
  end if;
  if bom is null or regular is null or ruim is null or bom < 0 or regular < 0 or ruim < 0 then
    raise exception 'Informe as quantidades Bom, Regular e Ruim (zero quando não houver).' using errcode = '22023';
  end if;
  registro := genesis_private.iniciar('zeladoria_inventario_contar', op, cmd);
  if registro is not null then return; end if;
  if not exists(select 1 from genesis_private.zeladoria_inventarios x where x.inventario_id = inventario and x.campus_id = campus and x.estado = 'em_andamento') then
    raise exception 'Inventário encerrado ou inexistente: não é possível alterar.' using errcode = '22023';
  end if;
  if not exists(select 1 from genesis_private.zeladoria_bens b where b.bem_id = bem and b.campus_id = campus and b.ativo)
    or not genesis_private.zeladoria_espaco_valido(campus, espaco) then
    raise exception 'Bem ou local inválido para este campus.' using errcode = '22023';
  end if;
  insert into genesis_private.zeladoria_inventario_itens(inventario_id, bem_id, espaco_id, contagem_bom, contagem_regular, contagem_ruim, observacao, contado_por, contado_em)
    values (inventario, bem, espaco, bom, regular, ruim, nullif(btrim(observacao), ''), genesis_private.ator(), clock_timestamp())
  on conflict (inventario_id, bem_id, espaco_id) do update set contagem_bom = excluded.contagem_bom, contagem_regular = excluded.contagem_regular,
    contagem_ruim = excluded.contagem_ruim, observacao = excluded.observacao, contado_por = excluded.contado_por, contado_em = excluded.contado_em;
  perform genesis_private.auditar('zeladoria_inventario_contar', op, cmd, 'zeladoria_inventario', inventario, campus, null);
end $$;

-- Encerramento: todas as linhas contadas; nada altera saldo; ciência com o número de divergências.
create function public.zeladoria_inventario_encerrar(op uuid, campus uuid, inventario uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, inventario); i genesis_private.zeladoria_inventarios%rowtype; n int;
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria encerra o inventário.' using errcode = '42501';
  end if;
  registro := genesis_private.iniciar('zeladoria_inventario_encerrar', op, cmd);
  if registro is null then
    select * into i from genesis_private.zeladoria_inventarios x where x.inventario_id = inventario and x.campus_id = campus for update;
    if i.inventario_id is null or i.estado <> 'em_andamento' then raise exception 'Inventário inexistente ou já encerrado.' using errcode = '22023'; end if;
    if exists(select 1 from genesis_private.zeladoria_inventario_itens x where x.inventario_id = inventario and x.contagem_bom is null) then
      raise exception 'Registre a contagem de todos os itens antes de encerrar.' using errcode = '22023';
    end if;
    update genesis_private.zeladoria_inventarios set estado = 'encerrado', encerrado_por = genesis_private.ator(), encerrado_em = statement_timestamp()
      where inventario_id = inventario;
    select count(*) into n from genesis_private.zeladoria_inventario_itens x where x.inventario_id = inventario
      and (x.contagem_bom, x.contagem_regular, x.contagem_ruim) is distinct from (x.anterior_bom, x.anterior_regular, x.anterior_ruim);
    perform genesis_private.zeladoria_inv_alertar(campus, i.competencia, 'encerrado', 'Inventário de ' || to_char(i.competencia, 'MM/YYYY')
      || ' encerrado' || case when n > 0 then ' com ' || n || ' divergência(s). Regularize por transferência ou baixa.' else ' sem divergências.' end);
    perform genesis_private.auditar('zeladoria_inventario_encerrar', op, cmd, 'zeladoria_inventario', inventario, campus, null);
  end if;
  return public.zeladoria_inventario(campus, inventario);
end $$;

do $$ declare f text; begin
  foreach f in array array['zeladoria_inventario(uuid,uuid)','zeladoria_inventario_iniciar(uuid,uuid)',
    'zeladoria_inventario_contar(uuid,uuid,uuid,uuid,uuid,integer,integer,integer,text)','zeladoria_inventario_encerrar(uuid,uuid,uuid)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
