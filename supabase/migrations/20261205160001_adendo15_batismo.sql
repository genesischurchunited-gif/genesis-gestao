-- Adendo 15 · Etapa 06 · Escola do Batismo (A15-18, A15-19, A15-20).
-- Reutiliza o motor de Cursos (componente 'batismo'), a liderança ministerial, a Agenda (tipo 'celebracao' + agenda_compromissos),
-- a Equipe Pastoral (pastoral_equipe, papel 'pastor') e o registro reconhecido genesis_private.batismos.
-- Não altera a situação eclesiástica: o batismo não promove a membro.

-- Currículo versionado: conjunto de chaves curriculares obrigatórias, sem número fixo de aulas.
create table genesis_private.batismo_curriculos (
  curriculo_id uuid primary key default gen_random_uuid(),
  curso_id uuid not null references genesis_private.cursos(curso_id),
  versao integer not null check (versao>=1),
  chaves uuid[] not null check (cardinality(chaves) between 1 and 60),
  edicao_referencia uuid not null references genesis_private.curso_edicoes(edicao_id),
  definido_por uuid not null references genesis_private.usuarios(usuario_id),
  definido_em timestamptz not null default statement_timestamp(),
  unique (curso_id, versao)
);

-- Mapeamento explícito e auditado: a aula com chave_equivalente conta como a chave_exigida do currículo.
create table genesis_private.batismo_equivalencias (
  equivalencia_id uuid primary key default gen_random_uuid(),
  curriculo_id uuid not null references genesis_private.batismo_curriculos(curriculo_id),
  chave_exigida uuid not null,
  chave_equivalente uuid not null,
  autor uuid not null references genesis_private.usuarios(usuario_id),
  criado_em timestamptz not null default statement_timestamp(),
  check (chave_exigida<>chave_equivalente),
  unique (curriculo_id, chave_equivalente)
);

-- Situação informada (histórico; a última prevalece). Sem registro: "não informado", distinto de "não batizado".
create table genesis_private.batismo_declaracoes (
  declaracao_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  pessoa_id uuid references public.pessoas(pessoa_id),
  contato_id uuid references genesis_private.connect_contatos(contato_id),
  situacao text not null check (situacao in ('nao_batizado','batizado_anterior')),
  igreja text check (igreja is null or char_length(btrim(igreja)) between 2 and 160),
  data_batismo date,
  forma text check (forma is null or forma in ('imersao','aspersao')),
  batismo_id uuid references genesis_private.batismos(batismo_id),
  autor uuid not null references genesis_private.usuarios(usuario_id),
  registrado_em timestamptz not null default statement_timestamp(),
  check ((pessoa_id is null) <> (contato_id is null)),
  check (situacao<>'batizado_anterior' or (igreja is not null and data_batismo is not null and forma is not null))
);
create index batismo_declaracoes_pessoa on genesis_private.batismo_declaracoes(pessoa_id);
create index batismo_declaracoes_contato on genesis_private.batismo_declaracoes(contato_id);

create table genesis_private.batismo_celebracoes (
  celebracao_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  atividade_id uuid not null unique references genesis_private.agenda_atividades(atividade_id),
  local text not null default '' check (char_length(local)<=160),
  inicio_local timestamp not null,
  fim_local timestamp not null check (fim_local>inicio_local),
  situacao text not null default 'agendada' check (situacao in ('agendada','cancelada')),
  criado_por uuid not null references genesis_private.usuarios(usuario_id),
  criado_em timestamptz not null default statement_timestamp(),
  versao integer not null default 1
);

create table genesis_private.batismo_celebracao_pastores (
  celebracao_id uuid not null references genesis_private.batismo_celebracoes(celebracao_id),
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  primary key (celebracao_id, pessoa_id)
);

-- Candidatura: pessoa com vínculo no campus ou contato do Connect ainda sem Cadastro Único.
create table genesis_private.batismo_candidatos (
  candidato_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  pessoa_id uuid references public.pessoas(pessoa_id),
  contato_id uuid references genesis_private.connect_contatos(contato_id),
  curso_id uuid not null references genesis_private.cursos(curso_id),
  curriculo_id uuid references genesis_private.batismo_curriculos(curriculo_id),
  celebracao_id uuid references genesis_private.batismo_celebracoes(celebracao_id),
  situacao text not null default 'ativo' check (situacao in ('ativo','batizado','encerrado')),
  realizado_em date,
  realizado_local text,
  pastor_id uuid references public.pessoas(pessoa_id),
  confirmado_por uuid references genesis_private.usuarios(usuario_id),
  confirmado_em timestamptz,
  batismo_id uuid references genesis_private.batismos(batismo_id),
  motivo_encerramento text check (motivo_encerramento is null or char_length(btrim(motivo_encerramento)) between 3 and 500),
  versao integer not null default 1,
  criado_por uuid not null references genesis_private.usuarios(usuario_id),
  criado_em timestamptz not null default statement_timestamp(),
  check ((pessoa_id is null) <> (contato_id is null)),
  check (situacao<>'batizado' or (realizado_em is not null and pastor_id is not null and confirmado_por is not null and celebracao_id is not null)),
  check (situacao<>'encerrado' or motivo_encerramento is not null)
);
create unique index batismo_candidatos_pessoa on genesis_private.batismo_candidatos(pessoa_id) where pessoa_id is not null and situacao<>'encerrado';
create unique index batismo_candidatos_contato on genesis_private.batismo_candidatos(contato_id) where contato_id is not null and situacao<>'encerrado';

-- Menores: avaliação caso a caso (acesso restrito à liderança) e autorização eletrônica do responsável legal.
create table genesis_private.batismo_menores (
  candidato_id uuid primary key references genesis_private.batismo_candidatos(candidato_id),
  apto boolean,
  avaliacao text check (avaliacao is null or char_length(btrim(avaliacao)) between 3 and 3000),
  avaliado_por uuid references genesis_private.usuarios(usuario_id),
  avaliado_em timestamptz,
  autorizado_por_pessoa uuid references public.pessoas(pessoa_id),
  autorizado_em timestamptz,
  revogado_em timestamptz,
  check ((apto is null) = (avaliado_por is null)),
  check ((autorizado_por_pessoa is null) = (autorizado_em is null))
);

create table genesis_private.batismo_historico (
  historico_id uuid primary key default gen_random_uuid(),
  candidato_id uuid references genesis_private.batismo_candidatos(candidato_id),
  celebracao_id uuid references genesis_private.batismo_celebracoes(celebracao_id),
  evento text not null,
  dados jsonb not null default '{}'::jsonb,
  autor uuid references genesis_private.usuarios(usuario_id),
  registrado_em timestamptz not null default statement_timestamp()
);

alter table genesis_private.batismo_curriculos enable row level security;
alter table genesis_private.batismo_equivalencias enable row level security;
alter table genesis_private.batismo_declaracoes enable row level security;
alter table genesis_private.batismo_celebracoes enable row level security;
alter table genesis_private.batismo_celebracao_pastores enable row level security;
alter table genesis_private.batismo_candidatos enable row level security;
alter table genesis_private.batismo_menores enable row level security;
alter table genesis_private.batismo_historico enable row level security;
revoke all on genesis_private.batismo_curriculos,genesis_private.batismo_equivalencias,genesis_private.batismo_declaracoes,
  genesis_private.batismo_celebracoes,genesis_private.batismo_celebracao_pastores,genesis_private.batismo_candidatos,
  genesis_private.batismo_menores,genesis_private.batismo_historico from public,anon,authenticated;

-- Helpers privados.
create function genesis_private.batismo_componente() returns uuid
language sql stable security definer set search_path to '' as $$
  select c.componente_id from public.componentes_institucionais c where c.codigo='batismo'
$$;

create function genesis_private.batismo_lider(p_campus uuid) returns boolean
language sql stable security definer set search_path to '' as $$
  select coalesce(genesis_private.curso_lider(p_campus,genesis_private.batismo_componente()),false)
$$;

create function genesis_private.batismo_no_campus(p_pessoa uuid, p_campus uuid) returns boolean
language sql stable security definer set search_path to '' as $$
  select p_pessoa is not null and exists(select 1 from genesis_private.vinculos_pessoa_campus v join public.campus c using(campus_id)
    where c.ativo and v.pessoa_id=p_pessoa and v.campus_id=p_campus and v.fim_em is null and v.inicio_em<=statement_timestamp())
$$;

create function genesis_private.batismo_pastor(p_campus uuid, p_pessoa uuid) returns boolean
language sql stable security definer set search_path to '' as $$
  select p_pessoa is not null and exists(select 1 from genesis_private.pastoral_equipe e
    where e.campus_id=p_campus and e.pessoa_id=p_pessoa and e.papel='pastor' and e.fim_em is null and e.inicio_em<=statement_timestamp())
$$;

-- Idade (null quando a data de nascimento não está registrada).
create function genesis_private.batismo_idade(p_pessoa uuid, p_contato uuid) returns integer
language sql stable security definer set search_path to '' as $$
  select extract(year from age(current_date,coalesce(
    (select d.nascimento from genesis_private.cadastro_pessoal d where d.pessoa_id=coalesce(p_pessoa,(select c.pessoa_id from genesis_private.connect_contatos c where c.contato_id=p_contato))),
    (select c.nascimento from genesis_private.connect_contatos c where c.contato_id=p_contato))))::integer
$$;

-- Situação de batismo: batizado na Gênesis, batismo anterior, não batizado ou não informado.
create function genesis_private.batismo_situacao(p_pessoa uuid, p_contato uuid) returns text
language sql stable security definer set search_path to '' as $$
  with alvo as (select coalesce(p_pessoa,(select c.pessoa_id from genesis_private.connect_contatos c where c.contato_id=p_contato)) pessoa, p_contato contato)
  select case
    when exists(select 1 from genesis_private.batismo_candidatos k, alvo a where k.situacao='batizado'
      and ((a.pessoa is not null and (k.pessoa_id=a.pessoa or k.contato_id in (select c.contato_id from genesis_private.connect_contatos c where c.pessoa_id=a.pessoa)))
        or (a.contato is not null and k.contato_id=a.contato))) then 'batizado'
    else coalesce((select d.situacao from genesis_private.batismo_declaracoes d, alvo a
        where (a.pessoa is not null and (d.pessoa_id=a.pessoa or d.contato_id in (select c.contato_id from genesis_private.connect_contatos c where c.pessoa_id=a.pessoa)))
           or (a.contato is not null and d.contato_id=a.contato)
        order by d.registrado_em desc limit 1),
      case when exists(select 1 from genesis_private.batismos b, alvo a where b.pessoa_id=a.pessoa) then 'batizado_anterior' end,
      'nao_informado') end
$$;

-- Progresso no currículo aplicável: aulas obrigatórias concluídas em qualquer turma do curso, com equivalências explícitas.
create function genesis_private.batismo_progresso(p_candidato uuid) returns jsonb
language sql stable security definer set search_path to '' as $$
  with k as (select c.*, coalesce(c.pessoa_id,(select x.pessoa_id from genesis_private.connect_contatos x where x.contato_id=c.contato_id)) pessoa
      from genesis_private.batismo_candidatos c where c.candidato_id=p_candidato),
  exig as (select distinct unnest(cu.chaves) chave from genesis_private.batismo_curriculos cu join k on cu.curriculo_id=k.curriculo_id),
  feitas as (
    select distinct coalesce(eq.chave_exigida,au.chave) chave
    from k join genesis_private.curso_edicoes e on e.curso_id=k.curso_id
    join genesis_private.curso_aulas au on au.edicao_id=e.edicao_id
    join genesis_private.curso_presencas pr on pr.aula_id=au.aula_id
    left join genesis_private.batismo_equivalencias eq on eq.curriculo_id=k.curriculo_id and eq.chave_equivalente=au.chave
    where (k.pessoa is not null and (pr.pessoa_id=k.pessoa or pr.contato_id in (select x.contato_id from genesis_private.connect_contatos x where x.pessoa_id=k.pessoa)))
       or (k.contato_id is not null and pr.contato_id=k.contato_id))
  select jsonb_build_object(
    'curriculo',(select k.curriculo_id is not null from k),
    'curriculo_versao',(select cu.versao from genesis_private.batismo_curriculos cu join k on cu.curriculo_id=k.curriculo_id),
    'exigidas',(select count(*) from exig),
    'concluidas',(select count(*) from exig where chave in (select chave from feitas)),
    'pendentes',(select count(*) from exig where chave not in (select chave from feitas)),
    'completo',(select k.curriculo_id is not null from k) and (select count(*) from exig)>0 and not exists(select 1 from exig where chave not in (select chave from feitas)),
    'inscrito',exists(select 1 from genesis_private.curso_inscricoes i join genesis_private.curso_edicoes e on e.edicao_id=i.edicao_id, k
      where e.curso_id=k.curso_id and i.situacao='ativa'
        and ((k.pessoa is not null and (i.pessoa_id=k.pessoa or i.contato_id in (select x.contato_id from genesis_private.connect_contatos x where x.pessoa_id=k.pessoa)))
          or (k.contato_id is not null and i.contato_id=k.contato_id))),
    'presencas',exists(select 1 from feitas))
$$;

-- Linha do painel: fase, progresso, celebração e proteção de menor (sem o texto da avaliação).
create function genesis_private.batismo_linha(p_candidato uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare k genesis_private.batismo_candidatos; v_p jsonb; v_fase text; v_idade int; m genesis_private.batismo_menores; ce genesis_private.batismo_celebracoes;
begin
  select * into k from genesis_private.batismo_candidatos c where c.candidato_id=p_candidato;
  v_p:=genesis_private.batismo_progresso(p_candidato);
  v_idade:=genesis_private.batismo_idade(k.pessoa_id,k.contato_id);
  select * into m from genesis_private.batismo_menores x where x.candidato_id=p_candidato;
  select * into ce from genesis_private.batismo_celebracoes x where x.celebracao_id=k.celebracao_id;
  v_fase:=case when k.situacao='batizado' then 'batizado' when k.situacao='encerrado' then 'encerrado'
    when k.celebracao_id is not null then 'agendado' when (v_p->>'completo')::boolean then 'apto'
    when (v_p->>'inscrito')::boolean or (v_p->>'presencas')::boolean then 'preparacao' else 'interessado' end;
  return jsonb_build_object('candidato_id',k.candidato_id,'pessoa_id',k.pessoa_id,'contato_id',k.contato_id,'cadastro',k.pessoa_id is not null,
    'curso_id',k.curso_id,'fase',v_fase,'versao',k.versao,'progresso',v_p,'idade',v_idade,'menor',v_idade is not null and v_idade<18,
    'nascimento_registrado',v_idade is not null,
    'menor_apto',m.apto,'menor_autorizado',m.autorizado_por_pessoa is not null and m.revogado_em is null,
    'celebracao',case when ce.celebracao_id is null then null else jsonb_build_object('id',ce.celebracao_id,'inicio',ce.inicio_local,'local',ce.local,'situacao',ce.situacao) end,
    'realizado_em',k.realizado_em,'pastor',(select x.nome from public.pessoas x where x.pessoa_id=k.pastor_id));
end $$;

-- Transporte ao Cadastro Único: quando o contato ganha cadastro, o batismo realizado (ou anterior informado) vira registro reconhecido.
create function genesis_private.batismo_transportar() returns trigger
language plpgsql security definer set search_path to '' as $$
declare r record; v_id uuid;
begin
  if new.pessoa_id is null or old.pessoa_id is not distinct from new.pessoa_id then return new; end if;
  for r in select c.candidato_id, c.realizado_em, c.realizado_local, c.confirmado_por, c.campus_id from genesis_private.batismo_candidatos c
      where c.contato_id=new.contato_id and c.situacao='batizado' and c.batismo_id is null loop
    if not exists(select 1 from genesis_private.batismos b where b.pessoa_id=new.pessoa_id) then
      insert into genesis_private.batismos(pessoa_id,data_batismo,igreja,forma,reconhecido_por_usuario_id,campus_contexto_id)
        values(new.pessoa_id,r.realizado_em,'Gênesis Church · '||(select x.nome from public.campus x where x.campus_id=r.campus_id),'imersao',
          coalesce(genesis_private.ator(),r.confirmado_por),r.campus_id) returning batismo_id into v_id;
      update genesis_private.batismo_candidatos c set batismo_id=v_id where c.candidato_id=r.candidato_id;
      insert into genesis_private.batismo_historico(candidato_id,evento,dados,autor) values(r.candidato_id,'transportado','{"cadastro":true}',genesis_private.ator());
    end if;
  end loop;
  for r in select d.declaracao_id, d.igreja, d.data_batismo, d.forma, d.autor, d.campus_id from genesis_private.batismo_declaracoes d
      where d.contato_id=new.contato_id and d.situacao='batizado_anterior' and d.batismo_id is null order by d.registrado_em desc limit 1 loop
    if not exists(select 1 from genesis_private.batismos b where b.pessoa_id=new.pessoa_id) then
      insert into genesis_private.batismos(pessoa_id,data_batismo,igreja,forma,reconhecido_por_usuario_id,campus_contexto_id)
        values(new.pessoa_id,r.data_batismo,r.igreja,r.forma,coalesce(genesis_private.ator(),r.autor),r.campus_id) returning batismo_id into v_id;
      update genesis_private.batismo_declaracoes d set batismo_id=v_id where d.declaracao_id=r.declaracao_id;
    end if;
  end loop;
  return new;
end $$;
create trigger batismo_transporte_cadastro after update of pessoa_id on genesis_private.connect_contatos
  for each row execute function genesis_private.batismo_transportar();

revoke all on function genesis_private.batismo_componente(),genesis_private.batismo_lider(uuid),genesis_private.batismo_no_campus(uuid,uuid),
  genesis_private.batismo_pastor(uuid,uuid),genesis_private.batismo_idade(uuid,uuid),genesis_private.batismo_situacao(uuid,uuid),
  genesis_private.batismo_progresso(uuid),genesis_private.batismo_linha(uuid),genesis_private.batismo_transportar() from public,anon,authenticated;

-- Contexto (gestão): papel, cursos do Batismo com currículos, turmas e aulas, celebrações e pastores da Equipe Pastoral.
create function public.batismo_contexto(campus uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare v_pessoa uuid:=genesis_private.connect_pessoa(); v_lider boolean; v_admin boolean;
begin
  if v_pessoa is null or campus is null or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) then return '{}'::jsonb; end if;
  v_lider:=genesis_private.batismo_lider(campus);
  v_admin:=coalesce(genesis_private.pessoas_admin(campus),false);
  if not (v_lider or v_admin) then return '{}'::jsonb; end if;
  return jsonb_build_object('papel',case when v_lider then 'lider' else 'admin' end,'lider',v_lider,'admin',v_admin,'pessoa',v_pessoa,
    'cursos',coalesce((select jsonb_agg(jsonb_build_object('curso_id',k.curso_id,'titulo',k.titulo,
        'curriculos',(select coalesce(jsonb_agg(jsonb_build_object('curriculo_id',cu.curriculo_id,'versao',cu.versao,'aulas',cardinality(cu.chaves),'chaves',to_jsonb(cu.chaves),
            'definido_em',cu.definido_em) order by cu.versao desc),'[]'::jsonb) from genesis_private.batismo_curriculos cu where cu.curso_id=k.curso_id),
        'turmas',(select coalesce(jsonb_agg(jsonb_build_object('edicao_id',e.edicao_id,'identificacao',e.identificacao,'situacao',e.situacao,
            'aulas',(select coalesce(jsonb_agg(jsonb_build_object('aula_id',au.aula_id,'ordem',au.ordem,'titulo',au.titulo,'chave',au.chave) order by au.ordem),'[]'::jsonb)
              from genesis_private.curso_aulas au where au.edicao_id=e.edicao_id and au.removida_em is null)) order by e.criado_em desc),'[]'::jsonb)
          from genesis_private.curso_edicoes e where e.curso_id=k.curso_id and e.campus_id=campus)) order by k.titulo)
      from genesis_private.cursos k where k.componente_id=genesis_private.batismo_componente() and k.ativo),'[]'::jsonb),
    'celebracoes',coalesce((select jsonb_agg(jsonb_build_object('celebracao_id',ce.celebracao_id,'inicio',ce.inicio_local,'fim',ce.fim_local,'local',ce.local,
        'situacao',ce.situacao,'versao',ce.versao,'candidatos',(select count(*) from genesis_private.batismo_candidatos k where k.celebracao_id=ce.celebracao_id),
        'pastores',(select coalesce(jsonb_agg(jsonb_build_object('pessoa_id',p.pessoa_id,'nome',x.nome) order by x.nome),'[]'::jsonb)
          from genesis_private.batismo_celebracao_pastores p join public.pessoas x using(pessoa_id) where p.celebracao_id=ce.celebracao_id)) order by ce.inicio_local desc)
      from genesis_private.batismo_celebracoes ce where ce.campus_id=campus and (ce.situacao='agendada' or ce.inicio_local>=(statement_timestamp()-interval '90 days')::timestamp)),'[]'::jsonb),
    'pastores',coalesce((select jsonb_agg(distinct jsonb_build_object('pessoa_id',e.pessoa_id,'nome',x.nome))
      from genesis_private.pastoral_equipe e join public.pessoas x using(pessoa_id) where e.campus_id=campus and e.papel='pastor' and e.fim_em is null),'[]'::jsonb));
end $$;

-- Painel: candidaturas do campus e pessoas/contatos informados como não batizados, por fase.
create function public.batismo_painel(campus uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare v_pessoa uuid:=genesis_private.connect_pessoa(); v_lista jsonb;
begin
  if v_pessoa is null or campus is null or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo)
    or not (genesis_private.batismo_lider(campus) or coalesce(genesis_private.pessoas_admin(campus),false)) then
    raise exception 'Escola do Batismo indisponível para este campus' using errcode='42501';
  end if;
  with cand as (
    select genesis_private.batismo_linha(k.candidato_id) l, k.pessoa_id, k.contato_id from genesis_private.batismo_candidatos k
    where k.campus_id=campus and k.situacao<>'encerrado'
  ), decl as (
    select distinct on (coalesce(d.pessoa_id,d.contato_id)) d.pessoa_id, d.contato_id, d.situacao
    from genesis_private.batismo_declaracoes d where d.campus_id=campus order by coalesce(d.pessoa_id,d.contato_id), d.registrado_em desc
  ), linhas as (
    select c.l, c.pessoa_id, c.contato_id from cand c
    union all
    select jsonb_build_object('candidato_id',null,'pessoa_id',d.pessoa_id,'contato_id',d.contato_id,'cadastro',d.pessoa_id is not null,'fase','nao_batizado'),
      d.pessoa_id, d.contato_id
    from decl d where d.situacao='nao_batizado'
      and genesis_private.batismo_situacao(d.pessoa_id,d.contato_id)='nao_batizado'
      and not exists(select 1 from cand c where c.pessoa_id is not distinct from d.pessoa_id and c.contato_id is not distinct from d.contato_id)
  )
  select coalesce(jsonb_agg(l.l||jsonb_build_object('nome',coalesce(x.nome,cc.nome),
      'telefone',coalesce(cc.telefone,(select dp.whatsapp from genesis_private.cadastro_pessoal dp where dp.pessoa_id=l.pessoa_id)),
      'situacao_batismo',genesis_private.batismo_situacao(l.pessoa_id,l.contato_id)) order by coalesce(x.nome,cc.nome)),'[]'::jsonb) into v_lista
  from linhas l left join public.pessoas x on x.pessoa_id=l.pessoa_id left join genesis_private.connect_contatos cc on cc.contato_id=l.contato_id;
  return jsonb_build_object('pessoas',v_lista,
    'resumo',(select coalesce(jsonb_object_agg(f,n),'{}'::jsonb) from (select x->>'fase' f,count(*) n from jsonb_array_elements(v_lista) x group by 1) q),
    'lider',genesis_private.batismo_lider(campus));
end $$;

-- Currículo: nova versão a partir de uma turma do campus (todas as aulas ativas). Candidaturas existentes mantêm sua versão.
create function public.batismo_curriculo_definir(op uuid, campus uuid, curso uuid, edicao uuid) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,curso,edicao); v_previa uuid; v_chaves uuid[]; v_id uuid; v_versao int; autorizado boolean;
begin
  autorizado:=genesis_private.batismo_lider(campus) and exists(select 1 from genesis_private.cursos k where k.curso_id=curso
    and k.componente_id=genesis_private.batismo_componente() and k.ativo);
  if autorizado is not true then raise exception 'Currículo indisponível' using errcode='42501'; end if;
  v_previa:=genesis_private.iniciar('batismo_curriculo_definir',op,cmd);
  if v_previa is not null then return v_previa; end if;
  select array_agg(au.chave order by au.ordem) into v_chaves from genesis_private.curso_aulas au
    join genesis_private.curso_edicoes e on e.edicao_id=au.edicao_id
    where au.edicao_id=edicao and e.curso_id=curso and e.campus_id=campus and au.removida_em is null;
  if coalesce(cardinality(v_chaves),0)=0 or cardinality(array(select distinct unnest(v_chaves)))<>cardinality(v_chaves) then
    raise exception 'A turma de referência deve ter ao menos uma aula ativa' using errcode='22023';
  end if;
  select coalesce(max(cu.versao),0)+1 into v_versao from genesis_private.batismo_curriculos cu where cu.curso_id=curso;
  insert into genesis_private.batismo_curriculos(curso_id,versao,chaves,edicao_referencia,definido_por)
    values(curso,v_versao,v_chaves,edicao,genesis_private.ator()) returning curriculo_id into v_id;
  update genesis_private.batismo_candidatos k set curriculo_id=v_id,versao=k.versao+1
    where k.curso_id=curso and k.campus_id=campus and k.curriculo_id is null and k.situacao='ativo';
  insert into genesis_private.curso_historico(edicao_id,curso_id,evento,antes,depois,autor)
    values(edicao,curso,'curriculo_batismo',null,jsonb_build_object('versao',v_versao,'chaves',to_jsonb(v_chaves)),genesis_private.ator());
  perform genesis_private.auditar('batismo_curriculo_definir',op,cmd,'batismo_curriculo',v_id,campus,null);
  return v_id;
end $$;

-- Equivalência explícita: uma aula (de turma do campus) passa a contar como aula obrigatória de uma versão do currículo.
create function public.batismo_equivalencia_definir(op uuid, campus uuid, curriculo uuid, chave_exigida uuid, aula uuid) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,curriculo,chave_exigida,aula); v_previa uuid; cu genesis_private.batismo_curriculos; au genesis_private.curso_aulas; v_id uuid; autorizado boolean;
begin
  select * into cu from genesis_private.batismo_curriculos x where x.curriculo_id=curriculo;
  select a.* into au from genesis_private.curso_aulas a join genesis_private.curso_edicoes e on e.edicao_id=a.edicao_id
    where a.aula_id=aula and e.campus_id=campus and e.curso_id=cu.curso_id;
  autorizado:=cu.curriculo_id is not null and au.aula_id is not null and genesis_private.batismo_lider(campus);
  if autorizado is not true then raise exception 'Equivalência indisponível' using errcode='42501'; end if;
  if not (chave_exigida=any(cu.chaves)) or au.removida_em is not null or au.chave=any(cu.chaves) then
    raise exception 'Escolha uma aula obrigatória do currículo e uma aula ativa fora dele' using errcode='22023';
  end if;
  v_previa:=genesis_private.iniciar('batismo_equivalencia_definir',op,cmd);
  if v_previa is not null then return v_previa; end if;
  if exists(select 1 from genesis_private.batismo_equivalencias q where q.curriculo_id=curriculo and q.chave_equivalente=au.chave) then
    raise exception 'Esta aula já tem equivalência nesta versão do currículo' using errcode='23505';
  end if;
  insert into genesis_private.batismo_equivalencias(curriculo_id,chave_exigida,chave_equivalente,autor)
    values(curriculo,chave_exigida,au.chave,genesis_private.ator()) returning equivalencia_id into v_id;
  insert into genesis_private.curso_historico(edicao_id,curso_id,evento,antes,depois,autor)
    values(au.edicao_id,cu.curso_id,'equivalencia_batismo',null,jsonb_build_object('curriculo',curriculo,'versao',cu.versao,'exigida',chave_exigida,'aula',aula,'chave',au.chave),genesis_private.ator());
  perform genesis_private.auditar('batismo_equivalencia_definir',op,cmd,'batismo_equivalencia',v_id,campus,null);
  return v_id;
end $$;

-- Situação informada: não batizado ou batismo anterior em igreja evangélica (sem impor novo batismo).
create function public.batismo_situacao_informar(op uuid, campus uuid, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,dados); v_previa uuid; v_pessoa uuid:=nullif(dados->>'pessoa_id','')::uuid; v_contato uuid:=nullif(dados->>'contato_id','')::uuid;
  v_sit text:=dados->>'situacao'; v_data date; v_igreja text:=nullif(btrim(coalesce(dados->>'igreja','')),''); v_forma text:=nullif(dados->>'forma','');
  v_batismo uuid; v_id uuid; autorizado boolean;
begin
  if v_contato is not null and v_pessoa is null then select c.pessoa_id into v_pessoa from genesis_private.connect_contatos c where c.contato_id=v_contato and c.campus_id=campus;
    if v_pessoa is not null then v_contato:=null; end if; end if;
  autorizado:=genesis_private.batismo_lider(campus) and ((v_pessoa is null) <> (v_contato is null))
    and (genesis_private.batismo_no_campus(v_pessoa,campus) or exists(select 1 from genesis_private.connect_contatos c where c.contato_id=v_contato and c.campus_id=campus));
  if autorizado is not true then raise exception 'Registro indisponível' using errcode='42501'; end if;
  begin v_data:=nullif(dados->>'data','')::date; exception when others then raise exception 'Data inválida' using errcode='22023'; end;
  if v_sit not in ('nao_batizado','batizado_anterior')
    or (v_sit='batizado_anterior' and (v_igreja is null or char_length(v_igreja) not between 2 and 160 or v_data is null or v_data>current_date or v_forma not in ('imersao','aspersao'))) then
    raise exception 'Informe a situação; para batismo anterior, igreja, data e forma' using errcode='22023';
  end if;
  v_previa:=genesis_private.iniciar('batismo_situacao_informar',op,cmd);
  if v_previa is not null then return v_previa; end if;
  if genesis_private.batismo_situacao(v_pessoa,v_contato)='batizado' then raise exception 'Batismo já confirmado pela Escola do Batismo' using errcode='22023'; end if;
  if v_sit='batizado_anterior' and exists(select 1 from genesis_private.batismo_candidatos k where k.situacao='ativo'
      and (k.pessoa_id is not distinct from v_pessoa and k.contato_id is not distinct from v_contato)) then
    raise exception 'Encerre a candidatura antes de registrar batismo anterior' using errcode='22023';
  end if;
  if v_sit='batizado_anterior' and v_pessoa is not null and not exists(select 1 from genesis_private.batismos b where b.pessoa_id=v_pessoa) then
    insert into genesis_private.batismos(pessoa_id,data_batismo,igreja,forma,reconhecido_por_usuario_id,campus_contexto_id)
      values(v_pessoa,v_data,v_igreja,v_forma,genesis_private.ator(),campus) returning batismo_id into v_batismo;
  end if;
  insert into genesis_private.batismo_declaracoes(campus_id,pessoa_id,contato_id,situacao,igreja,data_batismo,forma,batismo_id,autor)
    values(campus,v_pessoa,v_contato,v_sit,case when v_sit='batizado_anterior' then v_igreja end,case when v_sit='batizado_anterior' then v_data end,
      case when v_sit='batizado_anterior' then v_forma end,v_batismo,genesis_private.ator()) returning declaracao_id into v_id;
  perform genesis_private.auditar('batismo_situacao_informar',op,cmd,'batismo_declaracao',v_id,campus,null);
  return v_id;
end $$;

-- Candidatura: sem exigir Trilha nem Cadastro Único definitivo. Recusa quem já tem batismo registrado.
create function public.batismo_candidato_definir(op uuid, campus uuid, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,dados); v_previa uuid; v_pessoa uuid:=nullif(dados->>'pessoa_id','')::uuid; v_contato uuid:=nullif(dados->>'contato_id','')::uuid;
  v_curso uuid:=nullif(dados->>'curso_id','')::uuid; v_id uuid; v_curriculo uuid; autorizado boolean;
begin
  if v_contato is not null and v_pessoa is null then select c.pessoa_id into v_pessoa from genesis_private.connect_contatos c where c.contato_id=v_contato and c.campus_id=campus;
    if v_pessoa is not null then v_contato:=null; end if; end if;
  autorizado:=genesis_private.batismo_lider(campus) and ((v_pessoa is null) <> (v_contato is null))
    and (genesis_private.batismo_no_campus(v_pessoa,campus) or exists(select 1 from genesis_private.connect_contatos c where c.contato_id=v_contato and c.campus_id=campus))
    and exists(select 1 from genesis_private.cursos k where k.curso_id=v_curso and k.componente_id=genesis_private.batismo_componente() and k.ativo);
  if autorizado is not true then raise exception 'Candidatura indisponível' using errcode='42501'; end if;
  v_previa:=genesis_private.iniciar('batismo_candidato_definir',op,cmd);
  if v_previa is not null then return v_previa; end if;
  if genesis_private.batismo_situacao(v_pessoa,v_contato) in ('batizado','batizado_anterior') then
    raise exception 'Há batismo registrado para esta pessoa; não se impõe novo batismo' using errcode='22023';
  end if;
  if exists(select 1 from genesis_private.batismo_candidatos k where k.situacao<>'encerrado'
      and ((v_pessoa is not null and k.pessoa_id=v_pessoa) or (v_contato is not null and k.contato_id=v_contato))) then
    raise exception 'Candidatura já existente' using errcode='23505';
  end if;
  select cu.curriculo_id into v_curriculo from genesis_private.batismo_curriculos cu where cu.curso_id=v_curso order by cu.versao desc limit 1;
  insert into genesis_private.batismo_candidatos(campus_id,pessoa_id,contato_id,curso_id,curriculo_id,criado_por)
    values(campus,v_pessoa,v_contato,v_curso,v_curriculo,genesis_private.ator()) returning candidato_id into v_id;
  insert into genesis_private.batismo_historico(candidato_id,evento,dados,autor) values(v_id,'interessado',jsonb_build_object('curriculo',v_curriculo),genesis_private.ator());
  perform genesis_private.auditar('batismo_candidato_definir',op,cmd,'batismo_candidato',v_id,campus,null);
  return v_id;
end $$;

-- Ações sobre a candidatura: mudar versão do currículo (auditado), associar/desassociar celebração ou encerrar.
create function public.batismo_candidato_atualizar(op uuid, campus uuid, candidato uuid, versao integer, acao text, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,candidato,versao,acao,dados); v_previa uuid; k genesis_private.batismo_candidatos; v_alvo uuid; autorizado boolean;
begin
  select * into k from genesis_private.batismo_candidatos c where c.candidato_id=candidato and c.campus_id=campus for update;
  autorizado:=k.candidato_id is not null and genesis_private.batismo_lider(campus) and acao in ('curriculo','celebracao','encerrar');
  if autorizado is not true then raise exception 'Candidatura indisponível' using errcode='42501'; end if;
  v_previa:=genesis_private.iniciar('batismo_candidato_atualizar',op,cmd);
  if v_previa is not null then return v_previa; end if;
  if k.situacao<>'ativo' then raise exception 'Candidatura não está ativa' using errcode='22023'; end if;
  if k.versao<>versao then raise exception 'Registro alterado por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
  if acao='curriculo' then
    v_alvo:=nullif(dados->>'curriculo_id','')::uuid;
    if not exists(select 1 from genesis_private.batismo_curriculos cu where cu.curriculo_id=v_alvo and cu.curso_id=k.curso_id) then
      raise exception 'Versão de currículo de outro curso' using errcode='22023'; end if;
    update genesis_private.batismo_candidatos c set curriculo_id=v_alvo,versao=c.versao+1 where c.candidato_id=candidato;
  elsif acao='celebracao' then
    v_alvo:=nullif(dados->>'celebracao_id','')::uuid;
    if v_alvo is not null and not exists(select 1 from genesis_private.batismo_celebracoes ce where ce.celebracao_id=v_alvo and ce.campus_id=campus and ce.situacao='agendada') then
      raise exception 'Celebração indisponível' using errcode='22023'; end if;
    update genesis_private.batismo_candidatos c set celebracao_id=v_alvo,versao=c.versao+1 where c.candidato_id=candidato;
  else
    if char_length(btrim(coalesce(dados->>'motivo',''))) not between 3 and 500 then raise exception 'Informe o motivo' using errcode='22023'; end if;
    update genesis_private.batismo_candidatos c set situacao='encerrado',motivo_encerramento=btrim(dados->>'motivo'),celebracao_id=null,versao=c.versao+1 where c.candidato_id=candidato;
  end if;
  insert into genesis_private.batismo_historico(candidato_id,evento,dados,autor)
    values(candidato,acao,jsonb_build_object('antes',case acao when 'curriculo' then k.curriculo_id when 'celebracao' then k.celebracao_id end,'depois',v_alvo),genesis_private.ator());
  perform genesis_private.auditar('batismo_candidato_atualizar',op,cmd,'batismo_candidato',candidato,campus,null);
  return candidato;
end $$;

-- Celebração na Agenda (tipo Celebração) com pastores da Equipe Pastoral; compromisso no calendário de cada pastor.
create function public.batismo_celebracao_salvar(op uuid, campus uuid, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,dados); v_previa uuid; v_id uuid:=nullif(dados->>'celebracao_id','')::uuid; ce genesis_private.batismo_celebracoes;
  v_ini timestamp; v_fim timestamp; v_fuso text; v_tipo uuid; v_atividade uuid; v_pastores uuid[]; v_local text:=left(btrim(coalesce(dados->>'local','')),160); autorizado boolean;
begin
  if v_id is not null then select * into ce from genesis_private.batismo_celebracoes x where x.celebracao_id=v_id and x.campus_id=campus for update; end if;
  autorizado:=genesis_private.batismo_lider(campus) and (v_id is null or ce.celebracao_id is not null);
  if autorizado is not true then raise exception 'Celebração indisponível' using errcode='42501'; end if;
  begin
    v_ini:=(dados->>'inicio')::timestamp; v_fim:=(dados->>'fim')::timestamp;
    select coalesce(array_agg(distinct x::uuid),'{}') into v_pastores from jsonb_array_elements_text(coalesce(dados->'pastores','[]'::jsonb)) x;
  exception when others then raise exception 'Informe início, fim e pastores válidos' using errcode='22023'; end;
  select c.fuso_iana into v_fuso from public.campus c where c.campus_id=campus;
  if v_ini is null or v_fim is null or v_fim<=v_ini or v_fim-v_ini>interval '12 hours' or v_ini<=(statement_timestamp() at time zone v_fuso) then
    raise exception 'Informe data futura e início antes do fim' using errcode='22023';
  end if;
  if cardinality(v_pastores)=0 or exists(select 1 from unnest(v_pastores) p where not genesis_private.batismo_pastor(campus,p)) then
    raise exception 'Escolha pastores da Equipe Pastoral deste campus' using errcode='22023';
  end if;
  v_previa:=genesis_private.iniciar('batismo_celebracao_salvar',op,cmd);
  if v_previa is not null then return v_previa; end if;
  if v_id is null then
    select t.tipo_id into v_tipo from genesis_private.agenda_tipos t where t.campus_id=campus and t.referencia='celebracao' and t.ativo;
    if v_tipo is null then raise exception 'Tipo Celebração inativo na Agenda deste campus' using errcode='22023'; end if;
    insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,fuso,frequencia,intervalo,estado,visibilidade,autor)
      values(campus,v_tipo,'Celebração de Batismo',v_local,'presencial',v_ini,v_fim,v_fuso,'unica',1,'confirmada','campus',genesis_private.ator())
      returning atividade_id into v_atividade;
    insert into genesis_private.batismo_celebracoes(campus_id,atividade_id,local,inicio_local,fim_local,criado_por)
      values(campus,v_atividade,v_local,v_ini,v_fim,genesis_private.ator()) returning celebracao_id into v_id;
  else
    if ce.situacao<>'agendada' then raise exception 'Celebração cancelada' using errcode='22023'; end if;
    if ce.versao<>coalesce(nullif(dados->>'versao','')::int,-1) then raise exception 'Registro alterado por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
    if exists(select 1 from genesis_private.batismo_candidatos k where k.celebracao_id=v_id and k.situacao='batizado') then
      raise exception 'Celebração com batismos confirmados não pode ser alterada' using errcode='22023'; end if;
    v_atividade:=ce.atividade_id;
    update genesis_private.agenda_atividades a set inicio_local=v_ini,fim_local=v_fim,descricao=v_local where a.atividade_id=v_atividade;
    update genesis_private.batismo_celebracoes x set inicio_local=v_ini,fim_local=v_fim,local=v_local,versao=x.versao+1 where x.celebracao_id=v_id;
    delete from genesis_private.batismo_celebracao_pastores p where p.celebracao_id=v_id;
    update genesis_private.agenda_compromissos k set ativo=false where k.atividade_id=v_atividade;
  end if;
  insert into genesis_private.batismo_celebracao_pastores(celebracao_id,pessoa_id) select v_id,p from unnest(v_pastores) p;
  insert into genesis_private.agenda_compromissos(usuario_id,ocorrencia_id,atividade_id,data_original)
    select u.usuario_id,md5('agenda:'||v_atividade||':'||v_ini::date)::uuid,v_atividade,v_ini::date
    from genesis_private.usuarios u where u.pessoa_id=any(v_pastores) and u.ativo
    on conflict(usuario_id,ocorrencia_id) do update set ativo=true;
  insert into genesis_private.batismo_historico(celebracao_id,evento,dados,autor)
    values(v_id,case when ce.celebracao_id is null then 'celebracao_criada' else 'celebracao_alterada' end,
      jsonb_build_object('inicio',v_ini,'fim',v_fim,'pastores',to_jsonb(v_pastores)),genesis_private.ator());
  perform genesis_private.auditar('batismo_celebracao_salvar',op,cmd,'batismo_celebracao',v_id,campus,null);
  return v_id;
end $$;

create function public.batismo_celebracao_cancelar(op uuid, campus uuid, celebracao uuid, versao integer, motivo text) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,celebracao,versao,motivo); v_previa uuid; ce genesis_private.batismo_celebracoes; autorizado boolean;
begin
  select * into ce from genesis_private.batismo_celebracoes x where x.celebracao_id=celebracao and x.campus_id=campus for update;
  autorizado:=ce.celebracao_id is not null and genesis_private.batismo_lider(campus);
  if autorizado is not true then raise exception 'Celebração indisponível' using errcode='42501'; end if;
  if char_length(btrim(coalesce(motivo,''))) not between 3 and 500 then raise exception 'Informe o motivo' using errcode='22023'; end if;
  v_previa:=genesis_private.iniciar('batismo_celebracao_cancelar',op,cmd);
  if v_previa is not null then return v_previa; end if;
  if ce.situacao<>'agendada' then raise exception 'Celebração já cancelada' using errcode='22023'; end if;
  if ce.versao<>versao then raise exception 'Registro alterado por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
  if exists(select 1 from genesis_private.batismo_candidatos k where k.celebracao_id=celebracao and k.situacao='batizado') then
    raise exception 'Celebração com batismos confirmados não pode ser cancelada' using errcode='22023'; end if;
  update genesis_private.batismo_candidatos k set celebracao_id=null,versao=k.versao+1 where k.celebracao_id=celebracao;
  update genesis_private.batismo_celebracoes x set situacao='cancelada',versao=x.versao+1 where x.celebracao_id=celebracao;
  update genesis_private.agenda_atividades a set estado='cancelada' where a.atividade_id=ce.atividade_id;
  update genesis_private.agenda_compromissos k set ativo=false where k.atividade_id=ce.atividade_id;
  insert into genesis_private.batismo_historico(celebracao_id,evento,dados,autor) values(celebracao,'celebracao_cancelada',jsonb_build_object('motivo',btrim(motivo)),genesis_private.ator());
  perform genesis_private.auditar('batismo_celebracao_cancelar',op,cmd,'batismo_celebracao',celebracao,campus,null);
  return celebracao;
end $$;

-- Confirmação individual pela liderança da Escola do Batismo, sem aprovação pastoral extra.
-- Servidor valida: celebração iniciada, pastor da celebração, todas as aulas do currículo aplicável e proteção de menor.
create function public.batismo_confirmar(op uuid, campus uuid, candidato uuid, versao integer, pastor uuid) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,candidato,versao,pastor); v_previa uuid; k genesis_private.batismo_candidatos; ce genesis_private.batismo_celebracoes;
  m genesis_private.batismo_menores; v_idade int; v_fuso text; v_batismo uuid; v_resp uuid; autorizado boolean;
begin
  select * into k from genesis_private.batismo_candidatos c where c.candidato_id=candidato and c.campus_id=campus for update;
  autorizado:=k.candidato_id is not null and genesis_private.batismo_lider(campus);
  if autorizado is not true then raise exception 'Confirmação indisponível' using errcode='42501'; end if;
  v_previa:=genesis_private.iniciar('batismo_confirmar',op,cmd);
  if v_previa is not null then return v_previa; end if;
  if k.situacao<>'ativo' then raise exception 'Candidatura não está ativa' using errcode='22023'; end if;
  if k.versao<>versao then raise exception 'Registro alterado por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
  select * into ce from genesis_private.batismo_celebracoes x where x.celebracao_id=k.celebracao_id;
  select c.fuso_iana into v_fuso from public.campus c where c.campus_id=campus;
  if ce.celebracao_id is null or ce.situacao<>'agendada' or ce.inicio_local>(statement_timestamp() at time zone v_fuso) then
    raise exception 'A confirmação ocorre a partir do início da celebração agendada' using errcode='22023';
  end if;
  if not exists(select 1 from genesis_private.batismo_celebracao_pastores p where p.celebracao_id=ce.celebracao_id and p.pessoa_id=pastor) then
    raise exception 'Informe o pastor que realizou, entre os pastores da celebração' using errcode='22023';
  end if;
  if not (genesis_private.batismo_progresso(candidato)->>'completo')::boolean then
    raise exception 'Há aulas obrigatórias pendentes no currículo aplicável' using errcode='22023';
  end if;
  v_idade:=genesis_private.batismo_idade(k.pessoa_id,k.contato_id);
  if v_idade is null then raise exception 'Data de nascimento não registrada: verificação de menor indisponível' using errcode='22023'; end if;
  if v_idade<18 then
    if k.pessoa_id is null then raise exception 'Menor sem cadastro: o responsável legal precisa estar registrado' using errcode='22023'; end if;
    select d.responsavel_pessoa_id into v_resp from genesis_private.cadastro_pessoal d where d.pessoa_id=k.pessoa_id;
    select * into m from genesis_private.batismo_menores x where x.candidato_id=candidato;
    if m.apto is not true or m.autorizado_por_pessoa is null or m.revogado_em is not null or m.autorizado_por_pessoa is distinct from v_resp then
      raise exception 'Menor: avaliação favorável e autorização eletrônica do responsável legal são obrigatórias' using errcode='22023';
    end if;
  end if;
  if k.pessoa_id is not null and not exists(select 1 from genesis_private.batismos b where b.pessoa_id=k.pessoa_id) then
    insert into genesis_private.batismos(pessoa_id,data_batismo,igreja,forma,reconhecido_por_usuario_id,campus_contexto_id)
      values(k.pessoa_id,ce.inicio_local::date,'Gênesis Church · '||(select x.nome from public.campus x where x.campus_id=campus),'imersao',genesis_private.ator(),campus)
      returning batismo_id into v_batismo;
  end if;
  update genesis_private.batismo_candidatos c set situacao='batizado',realizado_em=ce.inicio_local::date,realizado_local=ce.local,pastor_id=pastor,
    confirmado_por=genesis_private.ator(),confirmado_em=statement_timestamp(),batismo_id=v_batismo,versao=c.versao+1 where c.candidato_id=candidato;
  insert into genesis_private.batismo_historico(candidato_id,celebracao_id,evento,dados,autor)
    values(candidato,ce.celebracao_id,'batizado',jsonb_build_object('pastor',pastor,'data',ce.inicio_local::date,'local',ce.local,'cadastro',k.pessoa_id is not null),genesis_private.ator());
  perform genesis_private.auditar('batismo_confirmar',op,cmd,'batismo_candidato',candidato,campus,null);
  return candidato;
end $$;

-- Menores: avaliação de compreensão e maturidade (texto restrito à liderança).
create function public.batismo_menor_avaliar(op uuid, campus uuid, candidato uuid, apto boolean, avaliacao text) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,candidato,apto,md5(coalesce(avaliacao,''))); v_previa uuid; k genesis_private.batismo_candidatos; v_idade int; autorizado boolean;
begin
  select * into k from genesis_private.batismo_candidatos c where c.candidato_id=candidato and c.campus_id=campus;
  autorizado:=k.candidato_id is not null and genesis_private.batismo_lider(campus) and apto is not null;
  if autorizado is not true then raise exception 'Avaliação indisponível' using errcode='42501'; end if;
  v_idade:=genesis_private.batismo_idade(k.pessoa_id,k.contato_id);
  if k.situacao<>'ativo' or v_idade is null or v_idade>=18 or char_length(btrim(coalesce(avaliacao,''))) not between 3 and 3000 then
    raise exception 'Avaliação aplicável a candidato menor ativo, com registro de 3 a 3000 caracteres' using errcode='22023';
  end if;
  v_previa:=genesis_private.iniciar('batismo_menor_avaliar',op,cmd);
  if v_previa is not null then return v_previa; end if;
  insert into genesis_private.batismo_menores(candidato_id,apto,avaliacao,avaliado_por,avaliado_em)
    values(candidato,apto,btrim(avaliacao),genesis_private.ator(),statement_timestamp())
    on conflict(candidato_id) do update set apto=excluded.apto,avaliacao=excluded.avaliacao,avaliado_por=excluded.avaliado_por,avaliado_em=excluded.avaliado_em;
  insert into genesis_private.batismo_historico(candidato_id,evento,dados,autor) values(candidato,'menor_avaliado',jsonb_build_object('apto',apto),genesis_private.ator());
  perform genesis_private.auditar('batismo_menor_avaliar',op,cmd,'batismo_candidato',candidato,campus,null);
  return candidato;
end $$;

create function public.batismo_menor_detalhe(campus uuid, candidato uuid) returns jsonb
language sql stable security definer set search_path to '' as $$
  select jsonb_build_object('apto',m.apto,'avaliacao',m.avaliacao,'avaliado_em',m.avaliado_em,
    'autorizado',m.autorizado_por_pessoa is not null and m.revogado_em is null,'autorizado_em',m.autorizado_em,'revogado_em',m.revogado_em,
    'responsavel',(select x.nome from public.pessoas x where x.pessoa_id=m.autorizado_por_pessoa))
  from genesis_private.batismo_menores m join genesis_private.batismo_candidatos k using(candidato_id)
  where m.candidato_id=candidato and k.campus_id=campus and genesis_private.batismo_lider(campus)
$$;

-- Responsável legal registrado no cadastro do menor: vê e autoriza (ou revoga) eletronicamente.
create function public.batismo_minhas_autorizacoes() returns jsonb
language sql stable security definer set search_path to '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('candidato_id',k.candidato_id,'nome',x.nome,'campus',c.nome,
      'celebracao',(select ce.inicio_local from genesis_private.batismo_celebracoes ce where ce.celebracao_id=k.celebracao_id),
      'autorizado',m.autorizado_por_pessoa is not null and m.revogado_em is null) order by x.nome),'[]'::jsonb)
  from genesis_private.batismo_candidatos k join genesis_private.cadastro_pessoal d on d.pessoa_id=k.pessoa_id
  join public.pessoas x on x.pessoa_id=k.pessoa_id join public.campus c on c.campus_id=k.campus_id
  left join genesis_private.batismo_menores m on m.candidato_id=k.candidato_id
  where genesis_private.curso_pessoa() is not null and d.responsavel_pessoa_id=genesis_private.curso_pessoa()
    and k.situacao='ativo' and d.nascimento>current_date-interval '18 years'
$$;

create function public.batismo_menor_autorizar(op uuid, candidato uuid, autorizar boolean) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(candidato,autorizar); v_previa uuid; v_eu uuid:=genesis_private.curso_pessoa(); k genesis_private.batismo_candidatos; autorizado boolean;
begin
  select * into k from genesis_private.batismo_candidatos c where c.candidato_id=candidato;
  autorizado:=k.candidato_id is not null and v_eu is not null and autorizar is not null
    and exists(select 1 from genesis_private.cadastro_pessoal d where d.pessoa_id=k.pessoa_id and d.responsavel_pessoa_id=v_eu and d.nascimento>current_date-interval '18 years');
  if autorizado is not true then raise exception 'Autorização indisponível' using errcode='42501'; end if;
  v_previa:=genesis_private.iniciar('batismo_menor_autorizar',op,cmd);
  if v_previa is not null then return v_previa; end if;
  if k.situacao<>'ativo' then raise exception 'Candidatura não está ativa' using errcode='22023'; end if;
  if autorizar then
    insert into genesis_private.batismo_menores(candidato_id,autorizado_por_pessoa,autorizado_em) values(candidato,v_eu,statement_timestamp())
      on conflict(candidato_id) do update set autorizado_por_pessoa=excluded.autorizado_por_pessoa,autorizado_em=excluded.autorizado_em,revogado_em=null;
  else
    update genesis_private.batismo_menores m set revogado_em=statement_timestamp() where m.candidato_id=candidato and m.autorizado_por_pessoa is not null and m.revogado_em is null;
    if not found then raise exception 'Não há autorização ativa' using errcode='22023'; end if;
  end if;
  insert into genesis_private.batismo_historico(candidato_id,evento,dados,autor)
    values(candidato,case when autorizar then 'menor_autorizado' else 'menor_autorizacao_revogada' end,'{}',genesis_private.ator());
  perform genesis_private.auditar('batismo_menor_autorizar',op,cmd,'batismo_candidato',candidato,k.campus_id,null);
  return candidato;
end $$;

create function public.batismo_historico(campus uuid, candidato uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
begin
  if not genesis_private.batismo_lider(campus) or not exists(select 1 from genesis_private.batismo_candidatos k where k.candidato_id=candidato and k.campus_id=campus) then
    raise exception 'Histórico indisponível' using errcode='42501';
  end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('evento',h.evento,'registrado_em',h.registrado_em,
      'autor',(select x.nome from genesis_private.usuarios u join public.pessoas x using(pessoa_id) where u.usuario_id=h.autor),
      'pastor',(select x.nome from public.pessoas x where x.pessoa_id=(h.dados->>'pastor')::uuid),'data',h.dados->>'data','apto',h.dados->'apto') order by h.registrado_em),'[]'::jsonb)
    from genesis_private.batismo_historico h where h.candidato_id=candidato);
end $$;

-- Visão própria: situação de batismo, preparação e celebração (sem avaliação de menor).
create function public.batismo_minha() returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare v_pessoa uuid:=genesis_private.curso_pessoa(); v_k uuid; v_l jsonb;
begin
  if v_pessoa is null then return '{}'::jsonb; end if;
  select k.candidato_id into v_k from genesis_private.batismo_candidatos k where k.situacao<>'encerrado'
    and (k.pessoa_id=v_pessoa or k.contato_id in (select c.contato_id from genesis_private.connect_contatos c where c.pessoa_id=v_pessoa))
    order by k.criado_em desc limit 1;
  if v_k is not null then v_l:=genesis_private.batismo_linha(v_k); end if;
  return jsonb_build_object('situacao',genesis_private.batismo_situacao(v_pessoa,null),
    'fase',v_l->>'fase','progresso',v_l->'progresso','celebracao',v_l->'celebracao','realizado_em',v_l->'realizado_em');
end $$;

revoke all on function public.batismo_contexto(uuid),public.batismo_painel(uuid),public.batismo_curriculo_definir(uuid,uuid,uuid,uuid),
  public.batismo_equivalencia_definir(uuid,uuid,uuid,uuid,uuid),public.batismo_situacao_informar(uuid,uuid,jsonb),
  public.batismo_candidato_definir(uuid,uuid,jsonb),public.batismo_candidato_atualizar(uuid,uuid,uuid,integer,text,jsonb),
  public.batismo_celebracao_salvar(uuid,uuid,jsonb),public.batismo_celebracao_cancelar(uuid,uuid,uuid,integer,text),
  public.batismo_confirmar(uuid,uuid,uuid,integer,uuid),public.batismo_menor_avaliar(uuid,uuid,uuid,boolean,text),
  public.batismo_menor_detalhe(uuid,uuid),public.batismo_minhas_autorizacoes(),public.batismo_menor_autorizar(uuid,uuid,boolean),
  public.batismo_historico(uuid,uuid),public.batismo_minha() from public,anon;
grant execute on function public.batismo_contexto(uuid),public.batismo_painel(uuid),public.batismo_curriculo_definir(uuid,uuid,uuid,uuid),
  public.batismo_equivalencia_definir(uuid,uuid,uuid,uuid,uuid),public.batismo_situacao_informar(uuid,uuid,jsonb),
  public.batismo_candidato_definir(uuid,uuid,jsonb),public.batismo_candidato_atualizar(uuid,uuid,uuid,integer,text,jsonb),
  public.batismo_celebracao_salvar(uuid,uuid,jsonb),public.batismo_celebracao_cancelar(uuid,uuid,uuid,integer,text),
  public.batismo_confirmar(uuid,uuid,uuid,integer,uuid),public.batismo_menor_avaliar(uuid,uuid,uuid,boolean,text),
  public.batismo_menor_detalhe(uuid,uuid),public.batismo_minhas_autorizacoes(),public.batismo_menor_autorizar(uuid,uuid,boolean),
  public.batismo_historico(uuid,uuid),public.batismo_minha() to authenticated;