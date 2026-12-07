-- A16 Zeladoria · Z2 Patrimônio (DIR-DELIBERACOES-MENORES-ZELADORIA-ALERTAS-20261206 item 4; A16-05 e A16-08).
-- A16-05: bem por tipo e quantidade, código automático estável (PAT-000001), descrição, valor de aquisição facultativo, marca de
--   bem novo, saldos por localização (ambiente cadastrado em igrejas_espacos, ou templo quando sem ambiente) e conservação
--   (bom, regular, ruim). Entrada por aquisição ou doação pertence ao futuro Setor de Compras: nesta etapa só o cadastro
--   institucional de bens já existentes (origem "legado", proposta da engenharia prevista no A16-05), sem valor fictício.
-- A16-08: transferência interna informacional (local e/ou conservação), sem novo código nem aprovação; baixa definitiva direta pela
--   liderança, com justificativa, e ciência ao pastor responsável local e ao pastor do eixo Administração (campus ou United).
--   Gestor e Master consultam o registro permanente. Pastor Geral não tem identificação no banco (dependência). Sem baixa automática.
-- Reversão: supabase/homologacao/reverter-zeladoria-z2.sql.

create sequence genesis_private.zeladoria_bem_codigo_seq;

create table genesis_private.zeladoria_bens (
  bem_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  codigo text not null unique default 'PAT-' || lpad(nextval('genesis_private.zeladoria_bem_codigo_seq')::text, 6, '0'),
  descricao text not null check (char_length(btrim(descricao)) between 3 and 300),
  valor_aquisicao numeric(14,2) check (valor_aquisicao is null or valor_aquisicao >= 0),
  novo boolean not null default false,
  origem text not null default 'legado' check (origem in ('legado','aquisicao','doacao')),
  ativo boolean not null default true,
  criado_em timestamptz not null default statement_timestamp(),
  criado_por uuid not null references genesis_private.usuarios(usuario_id)
);
create unique index zeladoria_bens_descricao_unica on genesis_private.zeladoria_bens(campus_id, lower(btrim(descricao))) where ativo;

create table genesis_private.zeladoria_bens_saldos (
  bem_id uuid not null references genesis_private.zeladoria_bens(bem_id),
  espaco_id uuid references genesis_private.igrejas_espacos(espaco_id),
  estado text not null check (estado in ('bom','regular','ruim')),
  quantidade integer not null check (quantidade >= 0),
  unique nulls not distinct (bem_id, espaco_id, estado)
);

create table genesis_private.zeladoria_bens_movimentos (
  movimento_id uuid primary key default gen_random_uuid(),
  bem_id uuid not null references genesis_private.zeladoria_bens(bem_id),
  campus_id uuid not null references public.campus(campus_id),
  tipo text not null check (tipo in ('cadastro','transferencia','baixa')),
  quantidade integer not null check (quantidade > 0),
  espaco_origem uuid references genesis_private.igrejas_espacos(espaco_id),
  estado_origem text check (estado_origem in ('bom','regular','ruim')),
  espaco_destino uuid references genesis_private.igrejas_espacos(espaco_id),
  estado_destino text check (estado_destino in ('bom','regular','ruim')),
  justificativa text check (justificativa is null or char_length(justificativa) <= 500),
  autor uuid not null references genesis_private.usuarios(usuario_id),
  registrado_em timestamptz not null default clock_timestamp(),
  check (tipo <> 'baixa' or char_length(btrim(coalesce(justificativa, ''))) >= 3)
);
create index zeladoria_bens_movimentos_bem on genesis_private.zeladoria_bens_movimentos(bem_id, registrado_em desc);

do $$ declare t text; begin
  foreach t in array array['zeladoria_bens','zeladoria_bens_saldos','zeladoria_bens_movimentos'] loop
    execute format('alter table genesis_private.%I enable row level security', t);
    execute format('revoke all on genesis_private.%I from public, anon, authenticated', t);
  end loop;
end $$;
revoke all on sequence genesis_private.zeladoria_bem_codigo_seq from public, anon, authenticated;

alter table genesis_private.alertas_internos drop constraint alertas_internos_tipo_check;
alter table genesis_private.alertas_internos add constraint alertas_internos_tipo_check
  check (tipo = any (array['contribuicao_alterada'::text, 'zeladoria_estoque_minimo'::text, 'zeladoria_baixa'::text]));

-- Ambiente do campus (ativo) ou templo (nulo).
create function genesis_private.zeladoria_espaco_valido(campus uuid, espaco uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select espaco is null or exists(select 1 from genesis_private.igrejas_espacos e where e.espaco_id = espaco and e.campus_id = campus and e.ativo)
$$;

-- Retira quantidade de um saldo (sem negativo). Chamada só com o bem bloqueado.
create function genesis_private.zeladoria_bem_retirar(bem uuid, espaco uuid, estado text, quantidade integer) returns void
language plpgsql security definer set search_path = '' as $$
declare atual integer;
begin
  select s.quantidade into atual from genesis_private.zeladoria_bens_saldos s
    where s.bem_id = bem and s.espaco_id is not distinct from espaco and s.estado = zeladoria_bem_retirar.estado;
  if coalesce(atual, 0) < quantidade then
    raise exception 'Quantidade maior que a disponível neste local e conservação (%).', coalesce(atual, 0) using errcode = '22023';
  end if;
  update genesis_private.zeladoria_bens_saldos s set quantidade = s.quantidade - zeladoria_bem_retirar.quantidade
    where s.bem_id = bem and s.espaco_id is not distinct from espaco and s.estado = zeladoria_bem_retirar.estado;
end $$;

create function genesis_private.zeladoria_bem_somar(bem uuid, espaco uuid, estado text, quantidade integer) returns void
language sql security definer set search_path = '' as $$
  insert into genesis_private.zeladoria_bens_saldos(bem_id, espaco_id, estado, quantidade) values (bem, espaco, estado, quantidade)
  on conflict (bem_id, espaco_id, estado) do update set quantidade = genesis_private.zeladoria_bens_saldos.quantidade + excluded.quantidade
$$;

do $$ begin
  execute 'revoke all on function genesis_private.zeladoria_espaco_valido(uuid,uuid) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_bem_retirar(uuid,uuid,text,integer) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_bem_somar(uuid,uuid,text,integer) from public, anon, authenticated';
end $$;

-- Visão de patrimônio: liderança (gestão) e supervisão (consulta).
create function public.zeladoria_patrimonio(campus uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare gestor boolean := genesis_private.zeladoria_gestor(campus);
  supervisor boolean := genesis_private.zeladoria_supervisor(campus);
begin
  if not (gestor or supervisor) then
    return jsonb_build_object('perfil', jsonb_build_object('gestor', false, 'supervisor', false));
  end if;
  return jsonb_build_object(
    'perfil', jsonb_build_object('gestor', gestor, 'supervisor', supervisor),
    'espacos', coalesce((select jsonb_agg(jsonb_build_object('id', e.espaco_id, 'nome', e.nome) order by e.nome)
      from genesis_private.igrejas_espacos e where e.campus_id = campus and e.ativo), '[]'::jsonb),
    'bens', coalesce((select jsonb_agg(jsonb_build_object('id', b.bem_id, 'codigo', b.codigo, 'descricao', b.descricao,
        'valor_aquisicao', b.valor_aquisicao, 'novo', b.novo, 'origem', b.origem,
        'total', (select coalesce(sum(s.quantidade), 0) from genesis_private.zeladoria_bens_saldos s where s.bem_id = b.bem_id),
        'saldos', coalesce((select jsonb_agg(jsonb_build_object('espaco', s.espaco_id, 'local', coalesce(e.nome, 'Templo'),
            'estado', s.estado, 'quantidade', s.quantidade) order by coalesce(e.nome, ''), s.estado)
          from genesis_private.zeladoria_bens_saldos s left join genesis_private.igrejas_espacos e using(espaco_id)
          where s.bem_id = b.bem_id and s.quantidade > 0), '[]'::jsonb)) order by b.codigo)
      from genesis_private.zeladoria_bens b where b.campus_id = campus and b.ativo), '[]'::jsonb),
    'baixas', coalesce((select jsonb_agg(jsonb_build_object('codigo', x.codigo, 'descricao', x.descricao, 'quantidade', x.quantidade,
        'local', x.local, 'estado', x.estado_origem, 'justificativa', x.justificativa, 'autor', x.autor, 'em', x.registrado_em)
        order by x.registrado_em desc)
      from (select b.codigo, b.descricao, m.quantidade, coalesce(e.nome, 'Templo') as local, m.estado_origem, m.justificativa,
          p.nome as autor, m.registrado_em
        from genesis_private.zeladoria_bens_movimentos m join genesis_private.zeladoria_bens b using(bem_id)
        left join genesis_private.igrejas_espacos e on e.espaco_id = m.espaco_origem
        join genesis_private.usuarios u on u.usuario_id = m.autor left join public.pessoas p on p.pessoa_id = u.pessoa_id
        where m.campus_id = campus and m.tipo = 'baixa' order by m.registrado_em desc limit 50) x), '[]'::jsonb)
  );
end $$;

create function public.zeladoria_bem_historico(campus uuid, bem uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not (genesis_private.zeladoria_gestor(campus) or genesis_private.zeladoria_supervisor(campus)) then
    raise exception 'Sem acesso ao patrimônio deste campus.' using errcode = '42501';
  end if;
  return coalesce((select jsonb_agg(jsonb_build_object('tipo', m.tipo, 'quantidade', m.quantidade,
      'origem', case when m.estado_origem is null then null else coalesce(eo.nome, 'Templo') || ' · ' || m.estado_origem end,
      'destino', case when m.estado_destino is null then null else coalesce(ed.nome, 'Templo') || ' · ' || m.estado_destino end,
      'justificativa', m.justificativa, 'autor', p.nome, 'em', m.registrado_em) order by m.registrado_em desc)
    from genesis_private.zeladoria_bens_movimentos m
    left join genesis_private.igrejas_espacos eo on eo.espaco_id = m.espaco_origem
    left join genesis_private.igrejas_espacos ed on ed.espaco_id = m.espaco_destino
    join genesis_private.usuarios u on u.usuario_id = m.autor left join public.pessoas p on p.pessoa_id = u.pessoa_id
    where m.campus_id = campus and m.bem_id = bem), '[]'::jsonb);
end $$;

-- Cadastro institucional de bem existente (origem legado) com quantidades iniciais por local e conservação; edição só dos dados.
create function public.zeladoria_bem_salvar(op uuid, campus uuid, bem uuid, descricao text, valor numeric, novo boolean, saldos jsonb)
returns uuid language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, bem, descricao, valor, novo, saldos); s jsonb; q integer; total integer := 0;
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria do campus cadastra bens.' using errcode = '42501';
  end if;
  if valor is not null and valor < 0 then raise exception 'Valor de aquisição inválido.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_bem_salvar', op, cmd);
  if registro is not null then return registro; end if;
  begin
    if bem is null then
      if jsonb_typeof(saldos) <> 'array' or jsonb_array_length(saldos) = 0 then
        raise exception 'Informe ao menos uma quantidade por local e conservação.' using errcode = '22023';
      end if;
      insert into genesis_private.zeladoria_bens(campus_id, descricao, valor_aquisicao, novo, criado_por)
        values (campus, btrim(descricao), valor, coalesce(novo, false), genesis_private.ator()) returning bem_id into registro;
      for s in select * from jsonb_array_elements(saldos) loop
        q := (s->>'quantidade')::integer;
        if q is null or q < 0 or coalesce(s->>'estado', '') not in ('bom','regular','ruim')
          or not genesis_private.zeladoria_espaco_valido(campus, nullif(s->>'espaco', '')::uuid) then
          raise exception 'Quantidade, conservação ou local inválido.' using errcode = '22023';
        end if;
        if q > 0 then
          perform genesis_private.zeladoria_bem_somar(registro, nullif(s->>'espaco', '')::uuid, s->>'estado', q);
          insert into genesis_private.zeladoria_bens_movimentos(bem_id, campus_id, tipo, quantidade, espaco_destino, estado_destino, autor)
            values (registro, campus, 'cadastro', q, nullif(s->>'espaco', '')::uuid, s->>'estado', genesis_private.ator());
          total := total + q;
        end if;
      end loop;
      if total = 0 then raise exception 'Informe ao menos uma quantidade maior que zero.' using errcode = '22023'; end if;
    else
      update genesis_private.zeladoria_bens b set descricao = btrim(zeladoria_bem_salvar.descricao), valor_aquisicao = valor,
          novo = coalesce(zeladoria_bem_salvar.novo, b.novo)
        where b.bem_id = bem and b.campus_id = campus and b.ativo returning b.bem_id into registro;
      if registro is null then raise exception 'Bem não encontrado neste campus.' using errcode = '22023'; end if;
    end if;
  exception when unique_violation then
    raise exception 'Já existe bem ativo com esta descrição no campus. Ajuste a descrição para distinguir o modelo.' using errcode = '23505';
  end;
  perform genesis_private.auditar('zeladoria_bem_salvar', op, cmd, 'zeladoria_bem', registro, campus, null);
  return registro;
end $$;

-- Transferência interna informacional: muda local e/ou conservação, mantém o código.
create function public.zeladoria_bem_transferir(op uuid, campus uuid, bem uuid, quantidade integer,
  espaco_origem uuid, estado_origem text, espaco_destino uuid, estado_destino text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, bem, quantidade, espaco_origem, estado_origem, espaco_destino, estado_destino);
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria do campus transfere bens.' using errcode = '42501';
  end if;
  if quantidade is null or quantidade <= 0 then raise exception 'Informe uma quantidade válida.' using errcode = '22023'; end if;
  if coalesce(estado_origem, '') not in ('bom','regular','ruim') or coalesce(estado_destino, '') not in ('bom','regular','ruim')
    or not genesis_private.zeladoria_espaco_valido(campus, espaco_destino) then
    raise exception 'Local ou conservação inválido.' using errcode = '22023';
  end if;
  if espaco_origem is not distinct from espaco_destino and estado_origem = estado_destino then
    raise exception 'Origem e destino são iguais.' using errcode = '22023';
  end if;
  registro := genesis_private.iniciar('zeladoria_bem_transferir', op, cmd);
  if registro is not null then return registro; end if;
  perform 1 from genesis_private.zeladoria_bens b where b.bem_id = bem and b.campus_id = campus and b.ativo for update;
  if not found then raise exception 'Bem não encontrado neste campus.' using errcode = '22023'; end if;
  perform genesis_private.zeladoria_bem_retirar(bem, espaco_origem, estado_origem, quantidade);
  perform genesis_private.zeladoria_bem_somar(bem, espaco_destino, estado_destino, quantidade);
  insert into genesis_private.zeladoria_bens_movimentos(bem_id, campus_id, tipo, quantidade, espaco_origem, estado_origem, espaco_destino, estado_destino, autor)
    values (bem, campus, 'transferencia', quantidade, espaco_origem, estado_origem, espaco_destino, estado_destino, genesis_private.ator())
    returning movimento_id into registro;
  perform genesis_private.auditar('zeladoria_bem_transferir', op, cmd, 'zeladoria_bem_movimento', registro, campus, null);
  return registro;
end $$;

-- Baixa definitiva: direta pela liderança, justificativa obrigatória, ciência por alerta interno. Sem aprovação prévia.
create function public.zeladoria_bem_baixar(op uuid, campus uuid, bem uuid, quantidade integer, espaco uuid, estado text, justificativa text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, bem, quantidade, espaco, estado, justificativa); b genesis_private.zeladoria_bens%rowtype;
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria do campus registra baixas.' using errcode = '42501';
  end if;
  if quantidade is null or quantidade <= 0 then raise exception 'Informe uma quantidade válida.' using errcode = '22023'; end if;
  if char_length(coalesce(btrim(justificativa), '')) < 3 then raise exception 'A baixa exige justificativa.' using errcode = '22023'; end if;
  if coalesce(estado, '') not in ('bom','regular','ruim') then raise exception 'Conservação inválida.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_bem_baixar', op, cmd);
  if registro is not null then return registro; end if;
  select * into b from genesis_private.zeladoria_bens x where x.bem_id = bem and x.campus_id = campus and x.ativo for update;
  if b.bem_id is null then raise exception 'Bem não encontrado neste campus.' using errcode = '22023'; end if;
  perform genesis_private.zeladoria_bem_retirar(bem, espaco, estado, quantidade);
  insert into genesis_private.zeladoria_bens_movimentos(bem_id, campus_id, tipo, quantidade, espaco_origem, estado_origem, justificativa, autor)
    values (bem, campus, 'baixa', quantidade, espaco, estado, btrim(justificativa), genesis_private.ator()) returning movimento_id into registro;
  insert into genesis_private.alertas_internos(campus_id, pessoa_id, tipo, titulo, dados)
  select distinct campus, x.pessoa_id, 'zeladoria_baixa', left('Baixa de patrimônio: ' || b.codigo || ' · ' || b.descricao || ' (' || quantidade || ')', 160),
    jsonb_build_object('bem', b.bem_id, 'movimento', registro, 'quantidade', quantidade)
  from (select r.pessoa_id from genesis_private.campus_responsaveis r
          where r.campus_id = campus and r.funcao = 'pastor_responsavel' and r.fim_em is null and r.inicio_em <= statement_timestamp()
        union
        select l.pessoa_id from genesis_private.liderancas_eixo l join public.eixos e using(eixo_id)
          left join genesis_private.vinculos_pessoa_campus v on v.vinculo_id = l.vinculo_local_id
          where e.codigo = 'administracao' and l.inicio_em <= statement_timestamp() and (l.fim_em is null or l.fim_em > statement_timestamp())
            and (l.vinculo_local_id is null or (v.campus_id = campus and v.fim_em is null))) x;
  perform genesis_private.auditar('zeladoria_bem_baixar', op, cmd, 'zeladoria_bem_movimento', registro, campus, null);
  return registro;
end $$;

do $$ declare f text; begin
  foreach f in array array['zeladoria_patrimonio(uuid)','zeladoria_bem_historico(uuid,uuid)',
    'zeladoria_bem_salvar(uuid,uuid,uuid,text,numeric,boolean,jsonb)',
    'zeladoria_bem_transferir(uuid,uuid,uuid,integer,uuid,text,uuid,text)',
    'zeladoria_bem_baixar(uuid,uuid,uuid,integer,uuid,text,text)'] loop
    execute format('revoke all on function public.%s from public, anon', f);
    execute format('grant execute on function public.%s to authenticated', f);
  end loop;
end $$;
