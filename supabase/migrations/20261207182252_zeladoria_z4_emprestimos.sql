-- A16 Z4 · Empréstimos, termo de responsabilidade e devoluções (A16-09, A16-10, A16-11). DIR-DELIBERACOES-MENORES-ZELADORIA-ALERTAS-20261206 item 4.
-- A16-09: destino interno (ministério ou GC existente) ou externo (descrição do destinatário), sempre com Genesiano responsável do
--   Cadastro Único; finalidade, data, bens por local e conservação, previsão ou prazo indeterminado. Registra a entrega a liderança da
--   Zeladoria, o Master ou o integrante designado para "entrega". O saldo do patrimônio permanece (o bem continua da igreja), mas a
--   quantidade emprestada deixa de estar disponível para novo empréstimo, transferência ou baixa (bloqueio da linha do bem).
-- A16-10: termo imutável por versão, com o texto aprovado; só o próprio responsável aceita, em qualquer modo; contestação não é
--   aceite e encaminha à Zeladoria, que corrige o responsável com novo termo (o anterior fica no histórico).
-- A16-11: devolução total ou parcial com conferente, condição e observação; nunca acima do pendente; mudança de conservação gera
--   transferência informacional; encerra só com devolução total; sem baixa automática. Prazo vencido com saldo: alerta único ao
--   responsável e à liderança (avaliado ao abrir a tela; agendamento com a Central de Alertas). Mensagem cordial montada na tela.
-- Reversão: supabase/homologacao/reverter-zeladoria-z4.sql.

create sequence genesis_private.zeladoria_emprestimos_codigo_seq;

create table genesis_private.zeladoria_emprestimos (
  emprestimo_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  codigo text not null unique default 'EMP-' || lpad(nextval('genesis_private.zeladoria_emprestimos_codigo_seq')::text, 6, '0'),
  responsavel_pessoa_id uuid not null references public.pessoas(pessoa_id),
  destino_tipo text not null check (destino_tipo in ('ministerio','gc','externo')),
  componente_id uuid references public.componentes_institucionais(componente_id),
  gc_id uuid references genesis_private.gcs(gc_id),
  destinatario_externo text check (destinatario_externo is null or char_length(destinatario_externo) <= 200),
  finalidade text not null check (char_length(btrim(finalidade)) between 3 and 500),
  data_emprestimo date not null,
  previsao_devolucao date,
  estado text not null default 'aguardando_aceite' check (estado in ('aguardando_aceite','ativo','contestado','encerrado')),
  entregue_por uuid not null references genesis_private.usuarios(usuario_id),
  registrado_em timestamptz not null default now(),
  encerrado_em timestamptz,
  check ((destino_tipo = 'ministerio' and componente_id is not null and gc_id is null and destinatario_externo is null)
      or (destino_tipo = 'gc' and gc_id is not null and componente_id is null and destinatario_externo is null)
      or (destino_tipo = 'externo' and componente_id is null and gc_id is null and char_length(btrim(coalesce(destinatario_externo, ''))) >= 3)),
  check (previsao_devolucao is null or previsao_devolucao >= data_emprestimo)
);
create index on genesis_private.zeladoria_emprestimos(campus_id, estado);
create index on genesis_private.zeladoria_emprestimos(responsavel_pessoa_id);

create table genesis_private.zeladoria_emprestimo_itens (
  item_id uuid primary key default gen_random_uuid(),
  emprestimo_id uuid not null references genesis_private.zeladoria_emprestimos(emprestimo_id),
  bem_id uuid not null references genesis_private.zeladoria_bens(bem_id),
  espaco_id uuid references genesis_private.igrejas_espacos(espaco_id),
  estado text not null check (estado in ('bom','regular','ruim')),
  quantidade integer not null check (quantidade > 0),
  devolvido integer not null default 0,
  observacao text check (observacao is null or char_length(observacao) <= 300),
  check (devolvido between 0 and quantidade)
);
create index on genesis_private.zeladoria_emprestimo_itens(bem_id);

create table genesis_private.zeladoria_emprestimo_devolucoes (
  devolucao_id uuid primary key default gen_random_uuid(),
  item_id uuid not null references genesis_private.zeladoria_emprestimo_itens(item_id),
  quantidade integer not null check (quantidade > 0),
  estado text not null check (estado in ('bom','regular','ruim')),
  observacao text check (observacao is null or char_length(observacao) <= 300),
  conferente uuid not null references genesis_private.usuarios(usuario_id),
  registrado_em timestamptz not null default now()
);

create table genesis_private.zeladoria_emprestimo_termos (
  termo_id uuid primary key default gen_random_uuid(),
  emprestimo_id uuid not null references genesis_private.zeladoria_emprestimos(emprestimo_id),
  versao integer not null,
  responsavel_pessoa_id uuid not null references public.pessoas(pessoa_id),
  texto text not null,
  gerado_em timestamptz not null default now(),
  aceite_em timestamptz,
  aceite_usuario uuid references genesis_private.usuarios(usuario_id),
  contestado_em timestamptz,
  contestacao text check (contestacao is null or char_length(contestacao) <= 500),
  substituido_em timestamptz,
  substituicao_motivo text check (substituicao_motivo is null or char_length(substituicao_motivo) <= 500),
  unique (emprestimo_id, versao),
  check (aceite_em is null or contestado_em is null)
);
create index on genesis_private.zeladoria_emprestimo_termos(responsavel_pessoa_id) where aceite_em is null and contestado_em is null and substituido_em is null;

create table genesis_private.zeladoria_emprestimo_alertas (
  emprestimo_id uuid not null references genesis_private.zeladoria_emprestimos(emprestimo_id),
  marco text not null,
  registrado_em timestamptz not null default now(),
  primary key (emprestimo_id, marco)
);

alter table genesis_private.zeladoria_emprestimos enable row level security;
alter table genesis_private.zeladoria_emprestimo_itens enable row level security;
alter table genesis_private.zeladoria_emprestimo_devolucoes enable row level security;
alter table genesis_private.zeladoria_emprestimo_termos enable row level security;
alter table genesis_private.zeladoria_emprestimo_alertas enable row level security;
revoke all on genesis_private.zeladoria_emprestimos, genesis_private.zeladoria_emprestimo_itens, genesis_private.zeladoria_emprestimo_devolucoes,
  genesis_private.zeladoria_emprestimo_termos, genesis_private.zeladoria_emprestimo_alertas from public, anon, authenticated;
revoke all on sequence genesis_private.zeladoria_emprestimos_codigo_seq from public, anon, authenticated;

-- Termo imutável: texto, versão e responsável não mudam; aceite e contestação são definitivos; nada é apagado.
create function genesis_private.zeladoria_termo_imutavel() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'DELETE' then raise exception 'O termo é permanente.' using errcode = '42501'; end if;
  if new.texto is distinct from old.texto or new.versao is distinct from old.versao or new.emprestimo_id is distinct from old.emprestimo_id
    or new.responsavel_pessoa_id is distinct from old.responsavel_pessoa_id or new.gerado_em is distinct from old.gerado_em
    or (old.aceite_em is not null and (new.aceite_em, new.aceite_usuario) is distinct from (old.aceite_em, old.aceite_usuario))
    or (old.contestado_em is not null and (new.contestado_em, new.contestacao) is distinct from (old.contestado_em, old.contestacao))
    or (old.substituido_em is not null and new.substituido_em is distinct from old.substituido_em) then
    raise exception 'O termo é imutável.' using errcode = '42501';
  end if;
  return new;
end $$;
create trigger zeladoria_termo_imutavel before update or delete on genesis_private.zeladoria_emprestimo_termos
  for each row execute function genesis_private.zeladoria_termo_imutavel();

alter table genesis_private.alertas_internos drop constraint alertas_internos_tipo_check;
alter table genesis_private.alertas_internos add constraint alertas_internos_tipo_check
  check (tipo = any (array['contribuicao_alterada'::text, 'zeladoria_estoque_minimo'::text, 'zeladoria_baixa'::text, 'zeladoria_inventario'::text, 'zeladoria_emprestimo'::text]));

-- Quantidade emprestada e ainda não devolvida numa linha de saldo.
create function genesis_private.zeladoria_emprestado(bem uuid, espaco uuid, estado text) returns integer
language sql stable security definer set search_path = '' as $$
  select coalesce(sum(i.quantidade - i.devolvido), 0)::integer from genesis_private.zeladoria_emprestimo_itens i
  join genesis_private.zeladoria_emprestimos e using(emprestimo_id)
  where e.estado <> 'encerrado' and i.bem_id = bem and i.espaco_id is not distinct from espaco and i.estado = zeladoria_emprestado.estado
$$;

-- Retirada de saldo (transferência, baixa) respeita a quantidade emprestada.
create or replace function genesis_private.zeladoria_bem_retirar(bem uuid, espaco uuid, estado text, quantidade integer) returns void
language plpgsql security definer set search_path = '' as $$
declare atual integer;
begin
  select s.quantidade - genesis_private.zeladoria_emprestado(bem, espaco, zeladoria_bem_retirar.estado) into atual
    from genesis_private.zeladoria_bens_saldos s
    where s.bem_id = bem and s.espaco_id is not distinct from espaco and s.estado = zeladoria_bem_retirar.estado;
  if coalesce(atual, 0) < quantidade then
    raise exception 'Quantidade maior que a disponível neste local e conservação (%).', greatest(coalesce(atual, 0), 0) using errcode = '22023';
  end if;
  update genesis_private.zeladoria_bens_saldos s set quantidade = s.quantidade - zeladoria_bem_retirar.quantidade
    where s.bem_id = bem and s.espaco_id is not distinct from espaco and s.estado = zeladoria_bem_retirar.estado;
end $$;

create function genesis_private.zeladoria_emp_pode_entregar(campus uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select genesis_private.zeladoria_gestor(campus) or genesis_private.zeladoria_designado(campus, 'entrega')
$$;

create function genesis_private.zeladoria_emp_lideranca(campus uuid) returns setof uuid
language sql stable security definer set search_path = '' as $$
  select l.pessoa_id from genesis_private.ministerio_liderancas l
  where l.campus_id = campus and l.componente_id = genesis_private.zeladoria_componente()
    and coalesce(l.classe, 'principal') in ('principal','compartilhada') and l.fim_em is null and l.inicio_em <= statement_timestamp()
$$;

create function genesis_private.zeladoria_emp_destino(e genesis_private.zeladoria_emprestimos) returns text
language sql stable security definer set search_path = '' as $$
  select case e.destino_tipo
    when 'ministerio' then (select c.nome from public.componentes_institucionais c where c.componente_id = e.componente_id)
    when 'gc' then 'GC ' || (select g.nome from genesis_private.gcs g where g.gc_id = e.gc_id)
    else 'Externo: ' || e.destinatario_externo end
$$;

-- Texto aprovado do termo (A16-10), gravado por versão.
create function genesis_private.zeladoria_emp_termo_texto(emprestimo uuid, responsavel uuid) returns text
language sql stable security definer set search_path = '' as $$
  select 'GÊNESIS CHURCH — TERMO DE RESPONSABILIDADE POR EMPRÉSTIMO DE BENS' || E'\n\n'
    || 'Eu, ' || (select p.nome from public.pessoas p where p.pessoa_id = responsavel)
    || ', declaro assumir a responsabilidade pelos bens da Gênesis Church relacionados abaixo, disponibilizados mediante empréstimo.' || E'\n\n'
    || 'Destino: ' || genesis_private.zeladoria_emp_destino(e) || ' · Finalidade: ' || e.finalidade
    || ' · Data do empréstimo: ' || to_char(e.data_emprestimo, 'DD/MM/YYYY')
    || ' · Previsão de devolução: ' || coalesce(to_char(e.previsao_devolucao, 'DD/MM/YYYY'), 'prazo indeterminado')
    || ' · Responsável pela entrega: ' || coalesce((select p.nome from genesis_private.usuarios u join public.pessoas p using(pessoa_id) where u.usuario_id = e.entregue_por), 'Zeladoria')
    || '.' || E'\n\n' || 'Relação dos bens:' || E'\n'
    || (select string_agg(b.codigo || ' | ' || b.descricao || ' | ' || i.quantidade || ' | '
          || case i.estado when 'bom' then 'Bom' when 'regular' then 'Regular' else 'Ruim' end || ' | ' || coalesce(nullif(btrim(i.observacao), ''), '—'),
          E'\n' order by b.codigo, i.estado)
        from genesis_private.zeladoria_emprestimo_itens i join genesis_private.zeladoria_bens b using(bem_id) where i.emprestimo_id = e.emprestimo_id)
    || E'\n\n' || 'Comprometo-me a zelar pela guarda, conservação e utilização adequada dos bens; providenciar sua devolução nas condições registradas neste termo, ressalvado o desgaste natural; comunicar à Zeladoria qualquer dano, perda ou extravio; assumir a responsabilidade por eventuais danos, perdas ou extravios decorrentes do empréstimo, observada a apuração das circunstâncias e as orientações da liderança responsável.'
    || E'\n\n' || 'Declaro estar ciente das condições dos bens recebidos e de acordo com as responsabilidades acima.'
  from genesis_private.zeladoria_emprestimos e where e.emprestimo_id = emprestimo
$$;

create function genesis_private.zeladoria_emp_alertar(e genesis_private.zeladoria_emprestimos, pessoas uuid[], titulo text, marco text) returns void
language sql security definer set search_path = '' as $$
  insert into genesis_private.alertas_internos(campus_id, pessoa_id, tipo, titulo, dados)
  select distinct e.campus_id, x, 'zeladoria_emprestimo', left(titulo, 160), jsonb_build_object('emprestimo', e.emprestimo_id, 'codigo', e.codigo, 'marco', marco)
  from unnest(pessoas) x where x is not null
$$;

-- Prazo vencido com saldo: um alerta por empréstimo ao responsável e à liderança. Prazo indeterminado não atrasa.
create function genesis_private.zeladoria_emp_avaliar(campus uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare e genesis_private.zeladoria_emprestimos%rowtype; hoje date := genesis_private.zeladoria_hoje(campus);
begin
  for e in select x.* from genesis_private.zeladoria_emprestimos x
    where x.campus_id = campus and x.estado <> 'encerrado' and x.previsao_devolucao < hoje
      and not exists(select 1 from genesis_private.zeladoria_emprestimo_alertas a where a.emprestimo_id = x.emprestimo_id and a.marco = 'atraso')
  loop
    insert into genesis_private.zeladoria_emprestimo_alertas(emprestimo_id, marco) values (e.emprestimo_id, 'atraso') on conflict do nothing;
    if found then
      perform genesis_private.zeladoria_emp_alertar(e, array_append(array(select genesis_private.zeladoria_emp_lideranca(campus)), e.responsavel_pessoa_id),
        'Empréstimo ' || e.codigo || ' com devolução prevista para ' || to_char(e.previsao_devolucao, 'DD/MM/YYYY'), 'atraso');
    end if;
  end loop;
end $$;

create function genesis_private.zeladoria_emp_json(e genesis_private.zeladoria_emprestimos) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object('id', e.emprestimo_id, 'codigo', e.codigo, 'estado', e.estado,
    'responsavel', jsonb_build_object('id', e.responsavel_pessoa_id, 'nome', (select p.nome from public.pessoas p where p.pessoa_id = e.responsavel_pessoa_id)),
    'destino_tipo', e.destino_tipo, 'destino', genesis_private.zeladoria_emp_destino(e), 'finalidade', e.finalidade,
    'data', e.data_emprestimo, 'previsao', e.previsao_devolucao,
    'atrasado', e.estado <> 'encerrado' and e.previsao_devolucao < genesis_private.zeladoria_hoje(e.campus_id),
    'entregue_por', (select p.nome from genesis_private.usuarios u join public.pessoas p using(pessoa_id) where u.usuario_id = e.entregue_por),
    'registrado_em', e.registrado_em, 'encerrado_em', e.encerrado_em,
    'itens', coalesce((select jsonb_agg(jsonb_build_object('id', i.item_id, 'bem', i.bem_id, 'codigo', b.codigo, 'descricao', b.descricao,
        'espaco', i.espaco_id, 'local', coalesce(s.nome, 'Templo'), 'estado', i.estado, 'quantidade', i.quantidade, 'devolvido', i.devolvido,
        'pendente', i.quantidade - i.devolvido, 'observacao', i.observacao,
        'devolucoes', coalesce((select jsonb_agg(jsonb_build_object('quantidade', d.quantidade, 'estado', d.estado, 'observacao', d.observacao,
            'conferente', (select p.nome from genesis_private.usuarios u join public.pessoas p using(pessoa_id) where u.usuario_id = d.conferente),
            'em', d.registrado_em) order by d.registrado_em)
          from genesis_private.zeladoria_emprestimo_devolucoes d where d.item_id = i.item_id), '[]'::jsonb))
        order by b.codigo, i.estado)
      from genesis_private.zeladoria_emprestimo_itens i join genesis_private.zeladoria_bens b using(bem_id)
      left join genesis_private.igrejas_espacos s on s.espaco_id = i.espaco_id where i.emprestimo_id = e.emprestimo_id), '[]'::jsonb),
    'termos', coalesce((select jsonb_agg(jsonb_build_object('id', t.termo_id, 'versao', t.versao, 'responsavel',
        (select p.nome from public.pessoas p where p.pessoa_id = t.responsavel_pessoa_id), 'gerado_em', t.gerado_em, 'aceite_em', t.aceite_em,
        'contestado_em', t.contestado_em, 'contestacao', t.contestacao, 'substituido_em', t.substituido_em, 'substituicao_motivo', t.substituicao_motivo,
        'texto', t.texto) order by t.versao)
      from genesis_private.zeladoria_emprestimo_termos t where t.emprestimo_id = e.emprestimo_id), '[]'::jsonb))
$$;

-- Painel de empréstimos: liderança, Master e integrante designado para entrega operam; supervisão consulta.
create function public.zeladoria_emprestimos(campus uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare gestor boolean := genesis_private.zeladoria_gestor(campus);
  entrega boolean := genesis_private.zeladoria_designado(campus, 'entrega');
  supervisor boolean := genesis_private.zeladoria_supervisor(campus);
begin
  if not (gestor or entrega or supervisor) then
    return jsonb_build_object('perfil', jsonb_build_object('gestor', false, 'entrega', false, 'supervisor', false));
  end if;
  perform genesis_private.zeladoria_emp_avaliar(campus);
  return jsonb_build_object(
    'perfil', jsonb_build_object('gestor', gestor, 'entrega', entrega, 'supervisor', supervisor),
    'hoje', genesis_private.zeladoria_hoje(campus),
    'emprestimos', coalesce((select jsonb_agg(genesis_private.zeladoria_emp_json(e) order by (e.estado = 'encerrado'), e.registrado_em desc)
      from genesis_private.zeladoria_emprestimos e where e.campus_id = campus
        and (e.estado <> 'encerrado' or e.encerrado_em > statement_timestamp() - interval '180 days')), '[]'::jsonb),
    'disponiveis', case when gestor or entrega then coalesce((select jsonb_agg(jsonb_build_object('bem', b.bem_id, 'codigo', b.codigo, 'descricao', b.descricao,
        'espaco', s.espaco_id, 'local', coalesce(x.nome, 'Templo'), 'estado', s.estado,
        'disponivel', s.quantidade - genesis_private.zeladoria_emprestado(b.bem_id, s.espaco_id, s.estado)) order by b.codigo, coalesce(x.nome, ''), s.estado)
      from genesis_private.zeladoria_bens b join genesis_private.zeladoria_bens_saldos s using(bem_id)
      left join genesis_private.igrejas_espacos x on x.espaco_id = s.espaco_id
      where b.campus_id = campus and b.ativo and s.quantidade - genesis_private.zeladoria_emprestado(b.bem_id, s.espaco_id, s.estado) > 0), '[]'::jsonb) end,
    'ministerios', case when gestor or entrega then coalesce((select jsonb_agg(jsonb_build_object('id', c.componente_id, 'nome', c.nome) order by c.nome)
      from public.componentes_institucionais c where c.ativo), '[]'::jsonb) end,
    'gcs', case when gestor or entrega then coalesce((select jsonb_agg(jsonb_build_object('id', g.gc_id, 'nome', g.nome) order by g.nome)
      from genesis_private.gcs g where g.campus_id = campus and g.ativo), '[]'::jsonb) end
  );
end $$;

-- Busca de Genesiano responsável no Cadastro Único do campus.
create function public.zeladoria_emp_pessoas(campus uuid, busca text) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
begin
  if not genesis_private.zeladoria_emp_pode_entregar(campus) then raise exception 'Operação indisponível' using errcode = '42501'; end if;
  if char_length(btrim(coalesce(busca, ''))) < 2 then return '[]'::jsonb; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('id', x.pessoa_id, 'nome', x.nome) order by x.nome) from (
    select p.pessoa_id, p.nome from public.pessoas p
    where p.nome ilike '%' || btrim(busca) || '%' and genesis_private.gc_genesiano(p.pessoa_id, campus)
    order by p.nome limit 20) x), '[]'::jsonb);
end $$;

create function public.zeladoria_emprestimo_registrar(op uuid, campus uuid, responsavel uuid, destino_tipo text, componente uuid, gc uuid,
  destinatario text, finalidade text, data_emprestimo date, previsao date, itens jsonb)
returns uuid language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, responsavel, destino_tipo, componente, gc, destinatario, finalidade, data_emprestimo, previsao, itens);
  e genesis_private.zeladoria_emprestimos%rowtype; it jsonb; q integer; disp integer; dia date;
begin
  if not genesis_private.zeladoria_emp_pode_entregar(campus) then
    raise exception 'Somente a liderança da Zeladoria, o Master ou o integrante designado para entrega registra empréstimos.' using errcode = '42501';
  end if;
  if responsavel is null or not genesis_private.gc_genesiano(responsavel, campus) then
    raise exception 'O responsável deve ser um Genesiano do campus.' using errcode = '22023';
  end if;
  if coalesce(destino_tipo, '') not in ('ministerio','gc','externo') then raise exception 'Destino inválido.' using errcode = '22023'; end if;
  if destino_tipo = 'ministerio' and not exists(select 1 from public.componentes_institucionais c where c.componente_id = componente and c.ativo) then
    raise exception 'Selecione um ministério existente.' using errcode = '22023'; end if;
  if destino_tipo = 'gc' and not exists(select 1 from genesis_private.gcs g where g.gc_id = gc and g.campus_id = campus and g.ativo) then
    raise exception 'Selecione um GC existente do campus.' using errcode = '22023'; end if;
  if destino_tipo = 'externo' and char_length(btrim(coalesce(destinatario, ''))) < 3 then
    raise exception 'Descreva o destinatário externo.' using errcode = '22023'; end if;
  if char_length(btrim(coalesce(finalidade, ''))) < 3 then raise exception 'Informe a finalidade.' using errcode = '22023'; end if;
  dia := coalesce(data_emprestimo, genesis_private.zeladoria_hoje(campus));
  if previsao is not null and previsao < dia then raise exception 'A previsão de devolução não pode ser anterior ao empréstimo.' using errcode = '22023'; end if;
  if jsonb_typeof(itens) <> 'array' or jsonb_array_length(itens) = 0 then raise exception 'Informe ao menos um bem.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_emprestimo_registrar', op, cmd);
  if registro is not null then return registro; end if;
  -- Bloqueia as linhas dos bens em ordem fixa (sem duplo comprometimento do mesmo saldo).
  perform 1 from genesis_private.zeladoria_bens b
    where b.bem_id in (select (x->>'bem')::uuid from jsonb_array_elements(itens) x) order by b.bem_id for update;
  insert into genesis_private.zeladoria_emprestimos(campus_id, responsavel_pessoa_id, destino_tipo, componente_id, gc_id, destinatario_externo,
      finalidade, data_emprestimo, previsao_devolucao, entregue_por)
    values (campus, responsavel, destino_tipo, case when destino_tipo = 'ministerio' then componente end, case when destino_tipo = 'gc' then gc end,
      case when destino_tipo = 'externo' then btrim(destinatario) end, btrim(finalidade), dia, previsao, genesis_private.ator())
    returning * into e;
  for it in select * from jsonb_array_elements(itens) loop
    q := (it->>'quantidade')::integer;
    if q is null or q <= 0 or coalesce(it->>'estado', '') not in ('bom','regular','ruim')
      or not exists(select 1 from genesis_private.zeladoria_bens b where b.bem_id = (it->>'bem')::uuid and b.campus_id = campus and b.ativo) then
      raise exception 'Bem, quantidade ou conservação inválida.' using errcode = '22023';
    end if;
    insert into genesis_private.zeladoria_emprestimo_itens(emprestimo_id, bem_id, espaco_id, estado, quantidade, observacao)
      values (e.emprestimo_id, (it->>'bem')::uuid, nullif(it->>'espaco', '')::uuid, it->>'estado', q, nullif(btrim(coalesce(it->>'observacao', '')), ''));
    select s.quantidade - genesis_private.zeladoria_emprestado(s.bem_id, s.espaco_id, s.estado) into disp
      from genesis_private.zeladoria_bens_saldos s
      where s.bem_id = (it->>'bem')::uuid and s.espaco_id is not distinct from nullif(it->>'espaco', '')::uuid and s.estado = it->>'estado';
    if coalesce(disp, -1) < 0 then
      raise exception 'Quantidade maior que a disponível neste local e conservação.' using errcode = '22023';
    end if;
  end loop;
  insert into genesis_private.zeladoria_emprestimo_termos(emprestimo_id, versao, responsavel_pessoa_id, texto)
    values (e.emprestimo_id, 1, responsavel, genesis_private.zeladoria_emp_termo_texto(e.emprestimo_id, responsavel));
  perform genesis_private.zeladoria_emp_alertar(e, array[responsavel], 'Termo do empréstimo ' || e.codigo || ' aguarda o seu aceite', 'termo');
  perform genesis_private.auditar('zeladoria_emprestimo_registrar', op, cmd, 'zeladoria_emprestimo', e.emprestimo_id, campus, null);
  return e.emprestimo_id;
end $$;

-- Devolução total ou parcial por item, com conferente autorizado.
create function public.zeladoria_emprestimo_devolver(op uuid, campus uuid, item uuid, quantidade integer, estado text, observacao text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, item, quantidade, estado, observacao);
  i genesis_private.zeladoria_emprestimo_itens%rowtype; e genesis_private.zeladoria_emprestimos%rowtype;
begin
  if not genesis_private.zeladoria_emp_pode_entregar(campus) then
    raise exception 'Somente a liderança da Zeladoria, o Master ou o integrante designado confere devoluções.' using errcode = '42501';
  end if;
  if quantidade is null or quantidade <= 0 then raise exception 'Informe uma quantidade válida.' using errcode = '22023'; end if;
  if coalesce(estado, '') not in ('bom','regular','ruim') then raise exception 'Conservação inválida.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_emprestimo_devolver', op, cmd);
  if registro is not null then return registro; end if;
  select x.* into i from genesis_private.zeladoria_emprestimo_itens x where x.item_id = item;
  select x.* into e from genesis_private.zeladoria_emprestimos x where x.emprestimo_id = i.emprestimo_id and x.campus_id = campus;
  if e.emprestimo_id is null or e.estado = 'encerrado' then raise exception 'Empréstimo não encontrado ou encerrado.' using errcode = '22023'; end if;
  perform 1 from genesis_private.zeladoria_bens b where b.bem_id = i.bem_id for update;
  select x.* into i from genesis_private.zeladoria_emprestimo_itens x where x.item_id = item for update;
  if quantidade > i.quantidade - i.devolvido then
    raise exception 'Quantidade maior que a pendente (%).', i.quantidade - i.devolvido using errcode = '22023';
  end if;
  update genesis_private.zeladoria_emprestimo_itens set devolvido = devolvido + quantidade where item_id = item;
  insert into genesis_private.zeladoria_emprestimo_devolucoes(item_id, quantidade, estado, observacao, conferente)
    values (item, quantidade, estado, nullif(btrim(coalesce(observacao, '')), ''), genesis_private.ator()) returning devolucao_id into registro;
  -- Conservação diferente na volta: transferência informacional no patrimônio (mesmo local, sem baixa).
  if estado <> i.estado then
    perform genesis_private.zeladoria_bem_retirar(i.bem_id, i.espaco_id, i.estado, quantidade);
    perform genesis_private.zeladoria_bem_somar(i.bem_id, i.espaco_id, estado, quantidade);
    insert into genesis_private.zeladoria_bens_movimentos(bem_id, campus_id, tipo, quantidade, espaco_origem, estado_origem, espaco_destino, estado_destino, justificativa, autor)
      values (i.bem_id, campus, 'transferencia', quantidade, i.espaco_id, i.estado, i.espaco_id, estado,
        left('Devolução do empréstimo ' || e.codigo || coalesce(': ' || nullif(btrim(coalesce(observacao, '')), ''), ''), 500), genesis_private.ator());
  end if;
  if not exists(select 1 from genesis_private.zeladoria_emprestimo_itens x where x.emprestimo_id = e.emprestimo_id and x.devolvido < x.quantidade) then
    update genesis_private.zeladoria_emprestimos set estado = 'encerrado', encerrado_em = now() where emprestimo_id = e.emprestimo_id;
  end if;
  perform genesis_private.auditar('zeladoria_emprestimo_devolver', op, cmd, 'zeladoria_emprestimo_devolucao', registro, campus, null);
  return registro;
end $$;

-- Correção auditada do responsável (ex.: atribuição contestada): novo termo; o anterior permanece no histórico.
create function public.zeladoria_emprestimo_corrigir(op uuid, campus uuid, emprestimo uuid, responsavel uuid, motivo text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, emprestimo, responsavel, motivo);
  e genesis_private.zeladoria_emprestimos%rowtype; t genesis_private.zeladoria_emprestimo_termos%rowtype;
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria ou o Master corrige o responsável.' using errcode = '42501';
  end if;
  if char_length(btrim(coalesce(motivo, ''))) < 3 then raise exception 'Informe o motivo da correção.' using errcode = '22023'; end if;
  if responsavel is null or not genesis_private.gc_genesiano(responsavel, campus) then
    raise exception 'O responsável deve ser um Genesiano do campus.' using errcode = '22023';
  end if;
  registro := genesis_private.iniciar('zeladoria_emprestimo_corrigir', op, cmd);
  if registro is not null then return registro; end if;
  select x.* into e from genesis_private.zeladoria_emprestimos x where x.emprestimo_id = emprestimo and x.campus_id = campus for update;
  if e.emprestimo_id is null or e.estado = 'encerrado' then raise exception 'Empréstimo não encontrado ou encerrado.' using errcode = '22023'; end if;
  select x.* into t from genesis_private.zeladoria_emprestimo_termos x where x.emprestimo_id = emprestimo and x.substituido_em is null order by x.versao desc limit 1;
  if t.aceite_em is not null then raise exception 'O termo já foi aceito; o responsável não pode ser trocado.' using errcode = '22023'; end if;
  if t.responsavel_pessoa_id = responsavel then raise exception 'Informe outro responsável.' using errcode = '22023'; end if;
  update genesis_private.zeladoria_emprestimo_termos set substituido_em = now(), substituicao_motivo = btrim(motivo) where termo_id = t.termo_id;
  update genesis_private.zeladoria_emprestimos set responsavel_pessoa_id = responsavel, estado = 'aguardando_aceite' where emprestimo_id = emprestimo
    returning * into e;
  insert into genesis_private.zeladoria_emprestimo_termos(emprestimo_id, versao, responsavel_pessoa_id, texto)
    values (emprestimo, t.versao + 1, responsavel, genesis_private.zeladoria_emp_termo_texto(emprestimo, responsavel)) returning termo_id into registro;
  perform genesis_private.zeladoria_emp_alertar(e, array[responsavel], 'Termo do empréstimo ' || e.codigo || ' aguarda o seu aceite', 'termo');
  perform genesis_private.auditar('zeladoria_emprestimo_corrigir', op, cmd, 'zeladoria_emprestimo_termo', registro, campus, null);
  return registro;
end $$;

-- Área pessoal (qualquer modo): termos pendentes e empréstimos sob a própria responsabilidade.
create function public.zeladoria_meus_emprestimos() returns jsonb
language plpgsql security definer set search_path = '' as $$
declare eu uuid := genesis_private.curso_pessoa();
begin
  if eu is null then return jsonb_build_object('pendentes', '[]'::jsonb, 'emprestimos', '[]'::jsonb); end if;
  return jsonb_build_object(
    'pendentes', coalesce((select jsonb_agg(jsonb_build_object('termo', t.termo_id, 'versao', t.versao, 'codigo', e.codigo,
        'campus', (select c.nome from public.campus c where c.campus_id = e.campus_id), 'texto', t.texto, 'gerado_em', t.gerado_em) order by t.gerado_em)
      from genesis_private.zeladoria_emprestimo_termos t join genesis_private.zeladoria_emprestimos e using(emprestimo_id)
      where t.responsavel_pessoa_id = eu and t.aceite_em is null and t.contestado_em is null and t.substituido_em is null and e.estado <> 'encerrado'), '[]'::jsonb),
    'emprestimos', coalesce((select jsonb_agg(jsonb_build_object('codigo', e.codigo, 'estado', e.estado, 'destino', genesis_private.zeladoria_emp_destino(e),
        'finalidade', e.finalidade, 'data', e.data_emprestimo, 'previsao', e.previsao_devolucao,
        'itens', (select jsonb_agg(jsonb_build_object('codigo', b.codigo, 'descricao', b.descricao, 'pendente', i.quantidade - i.devolvido, 'quantidade', i.quantidade) order by b.codigo)
          from genesis_private.zeladoria_emprestimo_itens i join genesis_private.zeladoria_bens b using(bem_id) where i.emprestimo_id = e.emprestimo_id),
        'aceite_em', (select t.aceite_em from genesis_private.zeladoria_emprestimo_termos t where t.emprestimo_id = e.emprestimo_id and t.responsavel_pessoa_id = eu and t.aceite_em is not null limit 1))
        order by e.registrado_em desc)
      from genesis_private.zeladoria_emprestimos e where e.responsavel_pessoa_id = eu and e.estado <> 'encerrado'), '[]'::jsonb));
end $$;

-- Aceite eletrônico: somente o próprio responsável.
create function public.zeladoria_termo_aceitar(op uuid, termo uuid) returns uuid
language plpgsql security definer set search_path = '' as $$
declare eu uuid := genesis_private.curso_pessoa(); t genesis_private.zeladoria_emprestimo_termos%rowtype; registro uuid; cmd jsonb := jsonb_build_array(termo);
begin
  if eu is null then raise exception 'Operação indisponível' using errcode = '42501'; end if;
  registro := genesis_private.iniciar('zeladoria_termo_aceitar', op, cmd);
  if registro is not null then return registro; end if;
  select x.* into t from genesis_private.zeladoria_emprestimo_termos x where x.termo_id = termo for update;
  if t.termo_id is null or t.responsavel_pessoa_id <> eu then raise exception 'Somente o próprio responsável aceita o termo.' using errcode = '42501'; end if;
  if t.aceite_em is not null or t.contestado_em is not null or t.substituido_em is not null then
    raise exception 'Este termo não está pendente.' using errcode = '22023'; end if;
  update genesis_private.zeladoria_emprestimo_termos set aceite_em = now(), aceite_usuario = genesis_private.ator() where termo_id = termo;
  update genesis_private.zeladoria_emprestimos set estado = 'ativo' where emprestimo_id = t.emprestimo_id and estado <> 'encerrado';
  perform genesis_private.auditar('zeladoria_termo_aceitar', op, cmd, 'zeladoria_emprestimo_termo', termo,
    (select e.campus_id from genesis_private.zeladoria_emprestimos e where e.emprestimo_id = t.emprestimo_id), null);
  return termo;
end $$;

-- Contestação: não é aceite; libera a navegação e encaminha à liderança da Zeladoria para apuração.
create function public.zeladoria_termo_contestar(op uuid, termo uuid, motivo text) returns uuid
language plpgsql security definer set search_path = '' as $$
declare eu uuid := genesis_private.curso_pessoa(); t genesis_private.zeladoria_emprestimo_termos%rowtype; e genesis_private.zeladoria_emprestimos%rowtype;
  registro uuid; cmd jsonb := jsonb_build_array(termo, motivo);
begin
  if eu is null then raise exception 'Operação indisponível' using errcode = '42501'; end if;
  if char_length(btrim(coalesce(motivo, ''))) < 3 then raise exception 'Descreva o motivo da contestação.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_termo_contestar', op, cmd);
  if registro is not null then return registro; end if;
  select x.* into t from genesis_private.zeladoria_emprestimo_termos x where x.termo_id = termo for update;
  if t.termo_id is null or t.responsavel_pessoa_id <> eu then raise exception 'Somente o próprio responsável contesta o termo.' using errcode = '42501'; end if;
  if t.aceite_em is not null or t.contestado_em is not null or t.substituido_em is not null then
    raise exception 'Este termo não está pendente.' using errcode = '22023'; end if;
  update genesis_private.zeladoria_emprestimo_termos set contestado_em = now(), contestacao = btrim(motivo) where termo_id = termo;
  update genesis_private.zeladoria_emprestimos set estado = 'contestado' where emprestimo_id = t.emprestimo_id and estado <> 'encerrado' returning * into e;
  if e.emprestimo_id is not null then
    perform genesis_private.zeladoria_emp_alertar(e, array(select genesis_private.zeladoria_emp_lideranca(e.campus_id)),
      'Termo do empréstimo ' || e.codigo || ' contestado pelo responsável', 'contestacao-' || t.versao);
  end if;
  perform genesis_private.auditar('zeladoria_termo_contestar', op, cmd, 'zeladoria_emprestimo_termo', termo, e.campus_id, null);
  return termo;
end $$;

do $$ begin
  execute 'revoke all on function genesis_private.zeladoria_termo_imutavel() from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_emprestado(uuid,uuid,text) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_bem_retirar(uuid,uuid,text,integer) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_emp_pode_entregar(uuid) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_emp_lideranca(uuid) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_emp_destino(genesis_private.zeladoria_emprestimos) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_emp_termo_texto(uuid,uuid) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_emp_alertar(genesis_private.zeladoria_emprestimos,uuid[],text,text) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_emp_avaliar(uuid) from public, anon, authenticated';
  execute 'revoke all on function genesis_private.zeladoria_emp_json(genesis_private.zeladoria_emprestimos) from public, anon, authenticated';
  execute 'revoke all on function public.zeladoria_emprestimos(uuid) from public, anon';
  execute 'revoke all on function public.zeladoria_emp_pessoas(uuid,text) from public, anon';
  execute 'revoke all on function public.zeladoria_emprestimo_registrar(uuid,uuid,uuid,text,uuid,uuid,text,text,date,date,jsonb) from public, anon';
  execute 'revoke all on function public.zeladoria_emprestimo_devolver(uuid,uuid,uuid,integer,text,text) from public, anon';
  execute 'revoke all on function public.zeladoria_emprestimo_corrigir(uuid,uuid,uuid,uuid,text) from public, anon';
  execute 'revoke all on function public.zeladoria_meus_emprestimos() from public, anon';
  execute 'revoke all on function public.zeladoria_termo_aceitar(uuid,uuid) from public, anon';
  execute 'revoke all on function public.zeladoria_termo_contestar(uuid,uuid,text) from public, anon';
  execute 'grant execute on function public.zeladoria_emprestimos(uuid), public.zeladoria_emp_pessoas(uuid,text),
    public.zeladoria_emprestimo_registrar(uuid,uuid,uuid,text,uuid,uuid,text,text,date,date,jsonb),
    public.zeladoria_emprestimo_devolver(uuid,uuid,uuid,integer,text,text), public.zeladoria_emprestimo_corrigir(uuid,uuid,uuid,uuid,text),
    public.zeladoria_meus_emprestimos(), public.zeladoria_termo_aceitar(uuid,uuid), public.zeladoria_termo_contestar(uuid,uuid,text) to authenticated';
end $$;
