-- Intercessão V01 (ARQ-TEATRO-INTERCESSAO-PACOTES-V01-20261209; DIR-ACEITE-VISUAL-TEATRO-INTERCESSAO-V01-20261209;
-- DIR-FECHAMENTO-ADORACAO-PRESENCA-20261207 §§2–6; SOL-ENG01-FILA-CONTINUA-20261209). Matriz I01–I19.
-- Entrada autenticada (Modo Genesiano e Gestão). Entrada pública FECHADA até a validação de privacidade: nenhuma função
-- é concedida a anon e a modalidade "externo com nome" não é aceita pela entrada autenticada (sem cadastro por terceiros).
-- Reaproveita: catálogo (componente intercessao), vínculo ministerial (intercessor ativo), liderança vigente do componente,
-- Escalas (escala_designacoes) e Agenda/Reservas existentes, auditoria e idempotência.
-- Privacidade: caixa sem identificação do autor; pedido anônimo não gera evento de auditoria ligado ao pedido nem guarda autor;
-- testemunho restrito à liderança e fora dos indicadores; Master/administração não ganham acesso ao conteúdo por competência.
-- Arquivamento automático em 15 dias calculado no servidor (sem agendador). Reversão: supabase/homologacao/reverter-intercessao-v01.sql.

create table genesis_private.intercessao_pedidos (
  pedido_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  tipo text not null check (tipo in ('pedido','gratidao')),
  categoria text check (categoria in ('familia_casamento','saude_fisica','saude_emocional','financas_trabalho','vida_espiritual',
    'conversao_salvacao','libertacao','luto','outros')),
  descricao text not null check (char_length(btrim(descricao)) between 3 and 2000),
  identificacao text not null check (identificacao in ('genesiano','externo','anonimo')),
  pessoa_id uuid references public.pessoas(pessoa_id),
  nome_externo text check (nome_externo is null or char_length(btrim(nome_externo)) between 2 and 120),
  origem text not null default 'autenticada' check (origem in ('autenticada','publica')),
  envio_op uuid not null unique,
  envio_hash bytea not null,
  ciclo integer not null default 1 check (ciclo>=1),
  ciclo_inicio timestamptz not null default statement_timestamp(),
  criado_em timestamptz not null default statement_timestamp(),
  check ((tipo='pedido')=(categoria is not null)),
  check ((identificacao='genesiano')=(pessoa_id is not null)),
  check ((identificacao='externo')=(nome_externo is not null))
);
create index intercessao_pedidos_campus on genesis_private.intercessao_pedidos(campus_id,tipo,criado_em);
create index intercessao_pedidos_pessoa on genesis_private.intercessao_pedidos(pessoa_id) where pessoa_id is not null;

create table genesis_private.intercessao_ciclos (
  pedido_id uuid not null references genesis_private.intercessao_pedidos(pedido_id),
  ciclo integer not null,
  inicio timestamptz not null,
  reativado_por uuid references genesis_private.usuarios(usuario_id),
  primary key (pedido_id,ciclo)
);

create table genesis_private.intercessao_registros (
  pedido_id uuid not null references genesis_private.intercessao_pedidos(pedido_id),
  ciclo integer not null,
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  registrado_em timestamptz not null default statement_timestamp(),
  primary key (pedido_id,ciclo,pessoa_id),
  foreign key (pedido_id,ciclo) references genesis_private.intercessao_ciclos(pedido_id,ciclo)
);
create index intercessao_registros_quando on genesis_private.intercessao_registros(registrado_em);

create table genesis_private.intercessao_encorajamentos (
  encorajamento_id uuid primary key default gen_random_uuid(),
  pedido_id uuid not null references genesis_private.intercessao_pedidos(pedido_id),
  autor uuid not null references genesis_private.usuarios(usuario_id),
  texto text not null check (char_length(btrim(texto)) between 3 and 1000),
  versiculo text check (versiculo is null or char_length(btrim(versiculo)) between 3 and 200),
  criado_em timestamptz not null default statement_timestamp(),
  lido_em timestamptz
);
create index intercessao_encorajamentos_pedido on genesis_private.intercessao_encorajamentos(pedido_id);

-- Limite contra abuso da entrada (I18): contagem diária por usuário, sem ligação com o pedido; retida por 2 dias.
create table genesis_private.intercessao_envios_dia (
  usuario_id uuid not null references genesis_private.usuarios(usuario_id),
  dia date not null,
  quantidade integer not null check (quantidade between 1 and 10),
  primary key (usuario_id,dia)
);

alter table genesis_private.intercessao_pedidos enable row level security;
alter table genesis_private.intercessao_ciclos enable row level security;
alter table genesis_private.intercessao_registros enable row level security;
alter table genesis_private.intercessao_encorajamentos enable row level security;
alter table genesis_private.intercessao_envios_dia enable row level security;
revoke all on genesis_private.intercessao_pedidos, genesis_private.intercessao_ciclos, genesis_private.intercessao_registros,
  genesis_private.intercessao_encorajamentos, genesis_private.intercessao_envios_dia from public, anon, authenticated;

-- Componente do catálogo (fonte única).
create or replace function genesis_private.intercessao_componente()
 returns uuid language sql stable security definer set search_path to ''
as $function$ select c.componente_id from public.componentes_institucionais c where c.codigo='intercessao' and c.ativo $function$;

-- Intercessor ativo do campus: vínculo ministerial vigente ou liderança vigente do componente (qualquer modo de sessão).
create or replace function genesis_private.intercessao_intercessor(campus uuid, pessoa uuid)
 returns boolean language sql stable security definer set search_path to ''
as $function$
  select campus is not null and pessoa is not null and genesis_private.intercessao_componente() is not null
    and exists(select 1 from public.campus c where c.campus_id=campus and c.ativo)
    and (exists(select 1 from genesis_private.ministerio_vinculos v where v.campus_id=campus and v.pessoa_id=pessoa
           and v.componente_id=genesis_private.intercessao_componente() and v.inicio_em<=statement_timestamp()
           and (v.fim_em is null or v.fim_em>statement_timestamp()))
      or genesis_private.lideranca_componente_vigente(pessoa,campus,genesis_private.intercessao_componente()))
$function$;

-- Liderança competente: liderança vigente da Intercessão no campus, em Modo Gestão. Sem extensão a administração/Master.
create or replace function genesis_private.intercessao_lider(campus uuid)
 returns boolean language sql stable security definer set search_path to ''
as $function$
  select genesis_private.connect_pessoa() is not null and genesis_private.intercessao_componente() is not null
    and exists(select 1 from public.campus c where c.campus_id=campus and c.ativo)
    and coalesce(genesis_private.lideranca_componente_vigente(genesis_private.connect_pessoa(),campus,genesis_private.intercessao_componente()),false)
$function$;

create or replace function genesis_private.intercessao_arquivado(ciclo_inicio timestamptz)
 returns boolean language sql stable set search_path to ''
as $function$ select ciclo_inicio+interval '15 days'<=statement_timestamp() $function$;

create or replace function genesis_private.intercessao_categoria_nome(codigo text)
 returns text language sql immutable set search_path to ''
as $function$ select case codigo when 'familia_casamento' then 'Família/casamento' when 'saude_fisica' then 'Saúde física'
  when 'saude_emocional' then 'Saúde emocional' when 'financas_trabalho' then 'Finanças/trabalho' when 'vida_espiritual' then 'Vida espiritual'
  when 'conversao_salvacao' then 'Conversão/salvação' when 'libertacao' then 'Libertação' when 'luto' then 'Luto' when 'outros' then 'Outros' end $function$;

-- Contexto da tela: campi para envio, campus de vínculo, caixas e lideranças liberadas, encorajamentos não lidos.
create or replace function public.intercessao_contexto()
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare v_pessoa uuid:=genesis_private.curso_pessoa();
begin
  if v_pessoa is null then raise exception 'Sessão indisponível' using errcode='42501'; end if;
  return jsonb_build_object(
    'campi',coalesce((select jsonb_agg(jsonb_build_object('campus_id',c.campus_id,'nome',c.nome) order by c.nome) from public.campus c where c.ativo),'[]'::jsonb),
    'campus_vinculo',(select v.campus_id from genesis_private.vinculos_pessoa_campus v join public.campus c on c.campus_id=v.campus_id and c.ativo
      where v.pessoa_id=v_pessoa and v.inicio_em<=statement_timestamp() and (v.fim_em is null or v.fim_em>statement_timestamp())
      order by v.inicio_em desc limit 1),
    'caixa',coalesce((select jsonb_agg(c.campus_id order by c.nome) from public.campus c where c.ativo and genesis_private.intercessao_intercessor(c.campus_id,v_pessoa)),'[]'::jsonb),
    'lideranca',coalesce((select jsonb_agg(c.campus_id order by c.nome) from public.campus c where c.ativo and genesis_private.intercessao_lider(c.campus_id)),'[]'::jsonb),
    'encorajamentos_novos',(select count(*) from genesis_private.intercessao_encorajamentos e join genesis_private.intercessao_pedidos p using(pedido_id)
      where p.pessoa_id=v_pessoa and e.lido_em is null));
end $function$;

-- Envio (I01–I06, I18). Identificação: 'genesiano' (o próprio titular) ou 'anonimo'. Nenhum nome de terceiro é aceito.
-- Idempotência pela operação no próprio pedido; o anônimo não registra autor nem evento ligado ao pedido.
create or replace function public.intercessao_enviar(op uuid, campus uuid, dados jsonb)
 returns jsonb language plpgsql security definer set search_path to ''
as $function$
declare v_pessoa uuid:=genesis_private.curso_pessoa(); v_usuario uuid:=genesis_private.ator();
  v_tipo text:=dados->>'tipo'; v_ident text:=dados->>'identificacao'; v_cat text:=nullif(dados->>'categoria','');
  v_desc text:=btrim(coalesce(dados->>'descricao','')); v_hash bytea; v_ant genesis_private.intercessao_pedidos%rowtype; v_id uuid;
  v_fuso text; v_dia date; v_qtd int;
begin
  if v_pessoa is null or v_usuario is null or op is null then raise exception 'Sessão indisponível' using errcode='42501'; end if;
  select c.fuso_iana into v_fuso from public.campus c where c.campus_id=campus and c.ativo;
  if v_fuso is null then raise exception 'Escolha um campus ativo' using errcode='22023'; end if;
  if dados ? 'nome' or dados ? 'nome_externo' or dados ? 'pessoa_id' then
    raise exception 'O pedido é enviado só em nome próprio ou de forma anônima' using errcode='22023';
  end if;
  if v_tipo is null or v_tipo not in ('pedido','gratidao') then raise exception 'Escolha Pedido de oração ou Gratidão/testemunho' using errcode='22023'; end if;
  if v_ident is null or v_ident not in ('genesiano','anonimo') then raise exception 'Escolha identificado ou anônimo' using errcode='22023'; end if;
  if v_tipo='pedido' and (v_cat is null or genesis_private.intercessao_categoria_nome(v_cat) is null) then
    raise exception 'Escolha a categoria do pedido' using errcode='22023';
  end if;
  if v_tipo='gratidao' then v_cat:=null; end if;
  if char_length(v_desc) not between 3 and 2000 then raise exception 'Escreva o relato com 3 a 2000 caracteres' using errcode='22023'; end if;
  v_hash:=sha256(convert_to(jsonb_build_array(campus,v_tipo,v_ident,v_cat,v_desc,case when v_ident='genesiano' then v_pessoa end)::text,'UTF8'));
  perform pg_advisory_xact_lock(19472026,hashtext('intercessao_enviar'));
  select * into v_ant from genesis_private.intercessao_pedidos p where p.envio_op=op;
  if found then
    if v_ant.envio_hash<>v_hash then raise exception 'Operação reutilizada com parâmetros diferentes' using errcode='22023'; end if;
    return jsonb_build_object('enviado',true,'tipo',v_ant.tipo);
  end if;
  v_dia:=(statement_timestamp() at time zone v_fuso)::date;
  delete from genesis_private.intercessao_envios_dia e where e.dia<v_dia-1;
  insert into genesis_private.intercessao_envios_dia as e(usuario_id,dia,quantidade) values(v_usuario,v_dia,1)
    on conflict(usuario_id,dia) do update set quantidade=e.quantidade+1 where e.quantidade<10 returning quantidade into v_qtd;
  if v_qtd is null then raise exception 'Limite diário de envios atingido. Tente novamente amanhã.' using errcode='22023'; end if;
  insert into genesis_private.intercessao_pedidos(campus_id,tipo,categoria,descricao,identificacao,pessoa_id,envio_op,envio_hash)
    values(campus,v_tipo,v_cat,v_desc,v_ident,case when v_ident='genesiano' then v_pessoa end,op,v_hash) returning pedido_id into v_id;
  insert into genesis_private.intercessao_ciclos(pedido_id,ciclo,inicio) values(v_id,1,statement_timestamp());
  if v_ident='genesiano' then
    perform genesis_private.auditar('intercessao_enviar',op,jsonb_build_array(v_hash),'intercessao_pedido',v_id,campus,null);
  end if;
  return jsonb_build_object('enviado',true,'tipo',v_tipo);
end $function$;

-- Caixa (I07): pedidos ativos do campus pendentes para o intercessor no ciclo vigente, sem identificação do autor.
create or replace function public.intercessao_caixa(campus uuid)
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare v_pessoa uuid:=genesis_private.curso_pessoa();
begin
  if not coalesce(genesis_private.intercessao_intercessor(campus,v_pessoa),false) then raise exception 'Caixa indisponível' using errcode='42501'; end if;
  return jsonb_build_object(
    'pendentes',coalesce((select jsonb_agg(jsonb_build_object('pedido_id',p.pedido_id,'categoria',genesis_private.intercessao_categoria_nome(p.categoria),
        'descricao',p.descricao,'ciclo',p.ciclo,'recebido_em',p.ciclo_inicio,'vence_em',p.ciclo_inicio+interval '15 days') order by p.ciclo_inicio)
      from genesis_private.intercessao_pedidos p
      where p.campus_id=campus and p.tipo='pedido' and not genesis_private.intercessao_arquivado(p.ciclo_inicio)
        and not exists(select 1 from genesis_private.intercessao_registros r where r.pedido_id=p.pedido_id and r.ciclo=p.ciclo and r.pessoa_id=v_pessoa)),'[]'::jsonb),
    'registrados_hoje',(select count(*) from genesis_private.intercessao_registros r join genesis_private.intercessao_pedidos p using(pedido_id)
      join public.campus c on c.campus_id=p.campus_id
      where p.campus_id=campus and r.pessoa_id=v_pessoa and (r.registrado_em at time zone c.fuso_iana)::date=(statement_timestamp() at time zone c.fuso_iana)::date));
end $function$;

-- Registro individual (I08, I09): autoria e hora; só retira da pendência de quem registrou; repetição não duplica.
create or replace function public.intercessao_registrar(op uuid, pedido uuid)
 returns jsonb language plpgsql security definer set search_path to ''
as $function$
declare v_pessoa uuid:=genesis_private.curso_pessoa(); v_p genesis_private.intercessao_pedidos%rowtype; v_quando timestamptz; cmd jsonb:=jsonb_build_array(pedido);
begin
  select * into v_p from genesis_private.intercessao_pedidos p where p.pedido_id=pedido for share;
  if v_p.pedido_id is null or v_p.tipo<>'pedido' or not coalesce(genesis_private.intercessao_intercessor(v_p.campus_id,v_pessoa),false) then
    raise exception 'Pedido indisponível' using errcode='42501';
  end if;
  if genesis_private.intercessao_arquivado(v_p.ciclo_inicio) then raise exception 'Pedido arquivado. A liderança pode reativá-lo.' using errcode='22023'; end if;
  if genesis_private.iniciar('intercessao_registrar',op,cmd) is null then
    insert into genesis_private.intercessao_registros(pedido_id,ciclo,pessoa_id) values(pedido,v_p.ciclo,v_pessoa) on conflict do nothing;
    perform genesis_private.auditar('intercessao_registrar',op,cmd,'intercessao_pedido',pedido,v_p.campus_id,null);
  end if;
  select r.registrado_em into v_quando from genesis_private.intercessao_registros r where r.pedido_id=pedido and r.ciclo=v_p.ciclo and r.pessoa_id=v_pessoa;
  return jsonb_build_object('pedido_id',pedido,'ciclo',v_p.ciclo,'registrado_em',v_quando);
end $function$;

-- Painel da liderança (I05, I10, I12, I17): indicadores por período/categoria, participação sem ranking (ordem alfabética),
-- testemunhos (fora dos indicadores), histórico de pedidos e ciclos, escalas futuras do ministério.
create or replace function public.intercessao_painel(campus uuid, de date, ate date)
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare v_comp uuid:=genesis_private.intercessao_componente(); v_fuso text; v_hoje date;
begin
  if not coalesce(genesis_private.intercessao_lider(campus),false) then raise exception 'Intercessão indisponível' using errcode='42501'; end if;
  if de is null or ate is null or ate<de or ate-de>366 then raise exception 'Escolha um período de até um ano' using errcode='22023'; end if;
  select c.fuso_iana into strict v_fuso from public.campus c where c.campus_id=campus;
  v_hoje:=(statement_timestamp() at time zone v_fuso)::date;
  return (with ped as (
      select p.*, exists(select 1 from genesis_private.intercessao_registros r where r.pedido_id=p.pedido_id) com_registro
      from genesis_private.intercessao_pedidos p
      where p.campus_id=campus and p.tipo='pedido' and (p.criado_em at time zone v_fuso)::date between de and ate)
    select jsonb_build_object('periodo',jsonb_build_object('de',de,'ate',ate),
      'indicadores',jsonb_build_object('recebidos',(select count(*) from ped),'com_registro',(select count(*) from ped where com_registro),
        'sem_registro',(select count(*) from ped where not com_registro),
        'percentual',(select case when count(*)=0 then 0 else round(100.0*count(*) filter (where com_registro)/count(*)) end from ped)),
      'categorias',coalesce((select jsonb_agg(jsonb_build_object('categoria',genesis_private.intercessao_categoria_nome(x.categoria),'recebidos',x.n,'com_registro',x.c) order by genesis_private.intercessao_categoria_nome(x.categoria))
        from (select categoria,count(*) n,count(*) filter (where com_registro) c from ped group by categoria) x),'[]'::jsonb),
      'participacao',coalesce((select jsonb_agg(jsonb_build_object('nome',pe.nome,'registros',x.n) order by pe.nome)
        from (select r.pessoa_id,count(*) n from genesis_private.intercessao_registros r join genesis_private.intercessao_pedidos p using(pedido_id)
          where p.campus_id=campus and (r.registrado_em at time zone v_fuso)::date between de and ate group by r.pessoa_id) x
        join public.pessoas pe on pe.pessoa_id=x.pessoa_id),'[]'::jsonb),
      'pedidos',coalesce((select jsonb_agg(jsonb_build_object('pedido_id',p.pedido_id,'categoria',genesis_private.intercessao_categoria_nome(p.categoria),
          'descricao',p.descricao,'identificado',p.identificacao='genesiano','ciclo',p.ciclo,'ciclo_inicio',p.ciclo_inicio,
          'vence_em',p.ciclo_inicio+interval '15 days','arquivado',genesis_private.intercessao_arquivado(p.ciclo_inicio),'criado_em',p.criado_em,
          'registros_ciclo',(select count(*) from genesis_private.intercessao_registros r where r.pedido_id=p.pedido_id and r.ciclo=p.ciclo),
          'registros_total',(select count(*) from genesis_private.intercessao_registros r where r.pedido_id=p.pedido_id),
          'encorajamentos',(select count(*) from genesis_private.intercessao_encorajamentos e where e.pedido_id=p.pedido_id)) order by p.criado_em desc)
        from ped p),'[]'::jsonb),
      'testemunhos',coalesce((select jsonb_agg(jsonb_build_object('pedido_id',t.pedido_id,'descricao',t.descricao,'identificado',t.identificacao='genesiano',
          'criado_em',t.criado_em) order by t.criado_em desc)
        from genesis_private.intercessao_pedidos t where t.campus_id=campus and t.tipo='gratidao'
          and (t.criado_em at time zone v_fuso)::date between de and ate),'[]'::jsonb),
      'escalas',coalesce((select jsonb_agg(jsonb_build_object('titulo',d.titulo,'dia',d.dia,'inicio_local',d.inicio_local,'pessoa',pe.nome,
          'publicada',d.publicada_em is not null) order by d.inicio_local,pe.nome)
        from genesis_private.escala_designacoes d join public.pessoas pe on pe.pessoa_id=d.pessoa_id
        where d.campus_id=campus and d.componente_id=v_comp and d.removida_em is null and d.dia between v_hoje and v_hoje+30),'[]'::jsonb)));
end $function$;

-- Reativação (I11): só liderança, só pedido arquivado; novo ciclo de 15 dias; histórico preservado.
create or replace function public.intercessao_reativar(op uuid, pedido uuid)
 returns jsonb language plpgsql security definer set search_path to ''
as $function$
declare v_p genesis_private.intercessao_pedidos%rowtype; v_ret uuid; cmd jsonb:=jsonb_build_array(pedido);
begin
  select * into v_p from genesis_private.intercessao_pedidos p where p.pedido_id=pedido;
  if v_p.pedido_id is null or v_p.tipo<>'pedido' or not coalesce(genesis_private.intercessao_lider(v_p.campus_id),false) then
    raise exception 'Pedido indisponível' using errcode='42501';
  end if;
  v_ret:=genesis_private.iniciar('intercessao_reativar',op,cmd);
  if v_ret is null then
    select * into v_p from genesis_private.intercessao_pedidos p where p.pedido_id=pedido for update;
    if not genesis_private.intercessao_arquivado(v_p.ciclo_inicio) then raise exception 'O pedido ainda está ativo' using errcode='22023'; end if;
    update genesis_private.intercessao_pedidos p set ciclo=p.ciclo+1,ciclo_inicio=statement_timestamp() where p.pedido_id=pedido;
    insert into genesis_private.intercessao_ciclos(pedido_id,ciclo,inicio,reativado_por) values(pedido,v_p.ciclo+1,statement_timestamp(),genesis_private.ator());
    perform genesis_private.auditar('intercessao_reativar',op,cmd,'intercessao_pedido',pedido,v_p.campus_id,null);
  end if;
  select * into v_p from genesis_private.intercessao_pedidos p where p.pedido_id=pedido;
  return jsonb_build_object('pedido_id',pedido,'ciclo',v_p.ciclo,'vence_em',v_p.ciclo_inicio+interval '15 days');
end $function$;

-- Extrato para WhatsApp (I13): só liderança; texto redigido pela liderança, sem nome, e-mail, telefone ou documento;
-- aviso literal; nenhum envio externo (a cópia é manual no aparelho).
create or replace function public.intercessao_extrato(op uuid, pedido uuid, texto text)
 returns jsonb language plpgsql security definer set search_path to ''
as $function$
declare v_p genesis_private.intercessao_pedidos%rowtype; v_t text:=btrim(coalesce(texto,'')); v_norm text; v_parte text;
  cmd jsonb:=jsonb_build_array(pedido,btrim(coalesce(texto,'')));
  aviso constant text:='Informação exclusiva do Ministério de Intercessão da Genesis Church, divulgada por sua liderança a grupos ou pessoas específicas. Favor não compartilhar.';
begin
  select * into v_p from genesis_private.intercessao_pedidos p where p.pedido_id=pedido;
  if v_p.pedido_id is null or v_p.tipo<>'pedido' or not coalesce(genesis_private.intercessao_lider(v_p.campus_id),false) then
    raise exception 'Pedido indisponível' using errcode='42501';
  end if;
  if char_length(v_t) not between 10 and 600 then raise exception 'Redija o extrato com 10 a 600 caracteres' using errcode='22023'; end if;
  if v_t ~ '@' or v_t ~ '[0-9][0-9 .()/-]{6,}[0-9]' or v_t ~* 'https?://|www\.' then
    raise exception 'Retire e-mail, telefone, documento ou link do extrato' using errcode='22023';
  end if;
  v_norm:=lower(translate(v_t,'ÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇáàâãäéèêëíìîïóòôõöúùûüç','AAAAAEEEEIIIIOOOOOUUUUCaaaaaeeeeiiiiooooouuuuc'));
  if v_p.pessoa_id is not null then
    for v_parte in select x from regexp_split_to_table((select pe.nome from public.pessoas pe where pe.pessoa_id=v_p.pessoa_id),'\s+') x where char_length(x)>=3 loop
      if v_norm ~ ('(^|[^a-z])'||lower(translate(v_parte,'ÁÀÂÃÄÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÇáàâãäéèêëíìîïóòôõöúùûüç','AAAAAEEEEIIIIOOOOOUUUUCaaaaaeeeeiiiiooooouuuuc'))||'([^a-z]|$)')
         and lower(v_parte) not in ('dos','das','de','da','do','e') then
        raise exception 'O extrato contém o nome de quem pediu. Retire qualquer identificação.' using errcode='22023';
      end if;
    end loop;
  end if;
  if genesis_private.iniciar('intercessao_extrato',op,cmd) is null then
    perform genesis_private.auditar('intercessao_extrato',op,cmd,'intercessao_pedido',pedido,v_p.campus_id,null);
  end if;
  return jsonb_build_object('texto','Pedido de oração · '||genesis_private.intercessao_categoria_nome(v_p.categoria)||E'\n\n'||v_t||E'\n\n'||aviso);
end $function$;

-- Encorajamento (I15): só liderança, só para pedido identificado; notificação interna unidirecional (sem resposta).
create or replace function public.intercessao_encorajar(op uuid, pedido uuid, texto text, versiculo text)
 returns uuid language plpgsql security definer set search_path to ''
as $function$
declare v_p genesis_private.intercessao_pedidos%rowtype; v_id uuid; v_ret uuid; v_t text:=btrim(coalesce(texto,'')); v_v text:=nullif(btrim(versiculo),'');
  cmd jsonb:=jsonb_build_array(pedido,btrim(coalesce(texto,'')),nullif(btrim(versiculo),''));
begin
  select * into v_p from genesis_private.intercessao_pedidos p where p.pedido_id=pedido;
  if v_p.pedido_id is null or v_p.tipo<>'pedido' or not coalesce(genesis_private.intercessao_lider(v_p.campus_id),false) then
    raise exception 'Pedido indisponível' using errcode='42501';
  end if;
  if v_p.identificacao<>'genesiano' then raise exception 'Pedido anônimo não recebe acompanhamento' using errcode='22023'; end if;
  if char_length(v_t) not between 3 and 1000 then raise exception 'Escreva o encorajamento com 3 a 1000 caracteres' using errcode='22023'; end if;
  if v_v is not null and char_length(v_v) not between 3 and 200 then raise exception 'Versículo com 3 a 200 caracteres' using errcode='22023'; end if;
  v_ret:=genesis_private.iniciar('intercessao_encorajar',op,cmd);
  if v_ret is not null then return v_ret; end if;
  insert into genesis_private.intercessao_encorajamentos(pedido_id,autor,texto,versiculo) values(pedido,genesis_private.ator(),v_t,v_v) returning encorajamento_id into v_id;
  perform genesis_private.auditar('intercessao_encorajar',op,cmd,'intercessao_encorajamento',v_id,v_p.campus_id,null);
  return v_id;
end $function$;

-- Área pessoal (I14, I15): só os próprios pedidos identificados; datas e horas dos registros, sem nomes; encorajamentos.
create or replace function public.intercessao_meus_pedidos()
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare v_pessoa uuid:=genesis_private.curso_pessoa();
begin
  if v_pessoa is null then raise exception 'Sessão indisponível' using errcode='42501'; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('pedido_id',p.pedido_id,'tipo',p.tipo,'categoria',genesis_private.intercessao_categoria_nome(p.categoria),
      'descricao',p.descricao,'campus',c.nome,'criado_em',p.criado_em,'ciclo',p.ciclo,'arquivado',genesis_private.intercessao_arquivado(p.ciclo_inicio),
      'registros',coalesce((select jsonb_agg(r.registrado_em order by r.registrado_em) from genesis_private.intercessao_registros r where r.pedido_id=p.pedido_id),'[]'::jsonb),
      'encorajamentos',coalesce((select jsonb_agg(jsonb_build_object('texto',e.texto,'versiculo',e.versiculo,'criado_em',e.criado_em,'novo',e.lido_em is null) order by e.criado_em)
        from genesis_private.intercessao_encorajamentos e where e.pedido_id=p.pedido_id),'[]'::jsonb)) order by p.criado_em desc)
    from genesis_private.intercessao_pedidos p join public.campus c on c.campus_id=p.campus_id
    where p.pessoa_id=v_pessoa and p.identificacao='genesiano'),'[]'::jsonb);
end $function$;

create or replace function public.intercessao_marcar_lidos()
 returns integer language plpgsql security definer set search_path to ''
as $function$
declare v_pessoa uuid:=genesis_private.curso_pessoa(); n int;
begin
  if v_pessoa is null then raise exception 'Sessão indisponível' using errcode='42501'; end if;
  update genesis_private.intercessao_encorajamentos e set lido_em=statement_timestamp()
    from genesis_private.intercessao_pedidos p where p.pedido_id=e.pedido_id and p.pessoa_id=v_pessoa and e.lido_em is null;
  get diagnostics n=row_count;
  return n;
end $function$;

revoke all on function genesis_private.intercessao_componente(), genesis_private.intercessao_intercessor(uuid,uuid),
  genesis_private.intercessao_lider(uuid), genesis_private.intercessao_arquivado(timestamptz),
  genesis_private.intercessao_categoria_nome(text) from public, anon, authenticated;
revoke all on function public.intercessao_contexto(), public.intercessao_enviar(uuid,uuid,jsonb), public.intercessao_caixa(uuid),
  public.intercessao_registrar(uuid,uuid), public.intercessao_painel(uuid,date,date), public.intercessao_reativar(uuid,uuid),
  public.intercessao_extrato(uuid,uuid,text), public.intercessao_encorajar(uuid,uuid,text,text), public.intercessao_meus_pedidos(),
  public.intercessao_marcar_lidos() from public, anon;
grant execute on function public.intercessao_contexto(), public.intercessao_enviar(uuid,uuid,jsonb), public.intercessao_caixa(uuid),
  public.intercessao_registrar(uuid,uuid), public.intercessao_painel(uuid,date,date), public.intercessao_reativar(uuid,uuid),
  public.intercessao_extrato(uuid,uuid,text), public.intercessao_encorajar(uuid,uuid,text,text), public.intercessao_meus_pedidos(),
  public.intercessao_marcar_lidos() to authenticated;
