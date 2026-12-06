-- Adendo 15 · Etapa 05 · Trilha (A15-15), Gabinete Pastoral (A15-16) e requisitos para servir (A15-17).
-- Reutiliza o motor de Cursos (A15-12/13), o Termo do Genesiano (termos_lgpd finalidade 'genesiano' + aceites_lgpd),
-- a Agenda (tipo 'atendimento' + agenda_compromissos) e as regras de A01 §16-18 e A03 §31-33.

-- Currículo da Trilha: as três aulas obrigatórias, identificadas pela chave curricular das aulas do motor de Cursos.
create table genesis_private.trilha_curriculo (
  curso_id uuid not null references genesis_private.cursos(curso_id),
  numero smallint not null check (numero between 1 and 3),
  chave uuid not null,
  definido_por uuid not null references genesis_private.usuarios(usuario_id),
  definido_em timestamptz not null default statement_timestamp(),
  primary key (curso_id, numero),
  unique (curso_id, chave)
);

-- Pastores designados para o Gabinete Pastoral do campus.
create table genesis_private.gabinete_pastores (
  designacao_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  inicio_em timestamptz not null default statement_timestamp(),
  fim_em timestamptz check (fim_em is null or fim_em>=inicio_em),
  autor uuid not null references genesis_private.usuarios(usuario_id),
  encerrado_por uuid references genesis_private.usuarios(usuario_id)
);
create unique index gabinete_pastores_ativo on genesis_private.gabinete_pastores(campus_id,pessoa_id) where fim_em is null;

-- Pendência de Gabinete: aberta automaticamente ao completar as três aulas; uma por pessoa (ou contato ainda sem cadastro).
create table genesis_private.gabinete_atendimentos (
  atendimento_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  pessoa_id uuid references public.pessoas(pessoa_id),
  contato_id uuid references genesis_private.connect_contatos(contato_id),
  situacao text not null default 'aberto' check (situacao in ('aberto','agendado','realizado')),
  aberto_em timestamptz not null default statement_timestamp(),
  pastor_id uuid references public.pessoas(pessoa_id),
  atividade_id uuid unique references genesis_private.agenda_atividades(atividade_id),
  agendado_por uuid references genesis_private.usuarios(usuario_id),
  agendado_em timestamptz,
  realizado_em timestamptz,
  realizado_por uuid references genesis_private.usuarios(usuario_id),
  versao integer not null default 1,
  check ((pessoa_id is null) <> (contato_id is null)),
  check (situacao<>'agendado' or (pastor_id is not null and atividade_id is not null)),
  check (situacao<>'realizado' or (realizado_em is not null and realizado_por is not null and pastor_id is not null))
);
create unique index gabinete_atendimentos_pessoa on genesis_private.gabinete_atendimentos(pessoa_id) where pessoa_id is not null;
create unique index gabinete_atendimentos_contato on genesis_private.gabinete_atendimentos(contato_id) where contato_id is not null;

create table genesis_private.gabinete_historico (
  historico_id uuid primary key default gen_random_uuid(),
  atendimento_id uuid not null references genesis_private.gabinete_atendimentos(atendimento_id),
  evento text not null check (evento in ('aberto','agendado','reagendado','cancelado','realizado')),
  dados jsonb not null default '{}'::jsonb,
  autor uuid references genesis_private.usuarios(usuario_id),
  registrado_em timestamptz not null default statement_timestamp()
);

-- Parecer opcional e confidencial: só o pastor autor lê. A gestão da fila não dá acesso ao conteúdo.
create table genesis_private.gabinete_pareceres (
  atendimento_id uuid primary key references genesis_private.gabinete_atendimentos(atendimento_id),
  autor_pessoa_id uuid not null references public.pessoas(pessoa_id),
  texto text not null check (char_length(btrim(texto)) between 1 and 5000),
  registrado_em timestamptz not null default statement_timestamp()
);

-- Autorizações excepcionais de Trilha e Gabinete (A01 §17): justificativa, autorizador, 2FA, histórico, campus.
-- Não marcam requisito como cumprido; o Termo jamais é dispensado.
create table genesis_private.trilha_excecoes (
  excecao_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  tipo text not null check (tipo in ('trilha','gabinete')),
  justificativa text not null check (char_length(btrim(justificativa)) between 10 and 1000),
  concedida_por uuid not null references genesis_private.usuarios(usuario_id),
  concedida_em timestamptz not null default statement_timestamp(),
  revogada_em timestamptz,
  revogada_por uuid references genesis_private.usuarios(usuario_id),
  motivo_revogacao text check (motivo_revogacao is null or char_length(btrim(motivo_revogacao)) between 3 and 1000),
  check ((revogada_em is null) = (revogada_por is null))
);
create unique index trilha_excecoes_ativa on genesis_private.trilha_excecoes(campus_id,pessoa_id,tipo) where revogada_em is null;

alter table genesis_private.trilha_curriculo enable row level security;
alter table genesis_private.gabinete_pastores enable row level security;
alter table genesis_private.gabinete_atendimentos enable row level security;
alter table genesis_private.gabinete_historico enable row level security;
alter table genesis_private.gabinete_pareceres enable row level security;
alter table genesis_private.trilha_excecoes enable row level security;
revoke all on genesis_private.trilha_curriculo,genesis_private.gabinete_pastores,genesis_private.gabinete_atendimentos,
  genesis_private.gabinete_historico,genesis_private.gabinete_pareceres,genesis_private.trilha_excecoes from public,anon,authenticated;

-- Helpers privados.
create function genesis_private.trilha_componente() returns uuid
language sql stable security definer set search_path to '' as $$
  select c.componente_id from public.componentes_institucionais c where c.codigo='trilha'
$$;

create function genesis_private.trilha_lider(p_campus uuid) returns boolean
language sql stable security definer set search_path to '' as $$
  select coalesce(genesis_private.curso_lider(p_campus,genesis_private.trilha_componente()),false)
$$;

create function genesis_private.gabinete_pastor(p_campus uuid, p_pessoa uuid) returns boolean
language sql stable security definer set search_path to '' as $$
  select p_pessoa is not null and exists(select 1 from genesis_private.gabinete_pastores g
    where g.campus_id=p_campus and g.pessoa_id=p_pessoa and g.fim_em is null and g.inicio_em<=statement_timestamp())
$$;

-- Aulas da Trilha concluídas (1, 2, 3), em qualquer ordem e turma, sem dupla contagem; inclui presenças como contato
-- do Connect já vinculado ao cadastro (Caminho B: integração do histórico).
create function genesis_private.trilha_aulas(p_pessoa uuid, p_contato uuid) returns smallint[]
language sql stable security definer set search_path to '' as $$
  select coalesce(array_agg(distinct tc.numero order by tc.numero),'{}')::smallint[]
  from genesis_private.curso_presencas pr
  join genesis_private.curso_aulas au on au.aula_id=pr.aula_id
  join genesis_private.curso_edicoes e on e.edicao_id=au.edicao_id
  join genesis_private.trilha_curriculo tc on tc.curso_id=e.curso_id and tc.chave=au.chave
  where (p_pessoa is not null and (pr.pessoa_id=p_pessoa
      or pr.contato_id in (select c.contato_id from genesis_private.connect_contatos c where c.pessoa_id=p_pessoa)))
    or (p_contato is not null and pr.contato_id=p_contato)
$$;

create function genesis_private.trilha_termo(p_pessoa uuid) returns boolean
language sql stable security definer set search_path to '' as $$
  select p_pessoa is not null and exists(select 1 from genesis_private.aceites_lgpd a join genesis_private.termos_lgpd t using(termo_id)
    where a.pessoa_id=p_pessoa and t.finalidade='genesiano' and a.revogado_em is null)
$$;

create function genesis_private.trilha_excecao(p_pessoa uuid, p_campus uuid, p_tipo text) returns boolean
language sql stable security definer set search_path to '' as $$
  select p_pessoa is not null and exists(select 1 from genesis_private.trilha_excecoes x
    where x.pessoa_id=p_pessoa and x.campus_id=p_campus and x.tipo=p_tipo and x.revogada_em is null)
$$;

create function genesis_private.gabinete_do(p_pessoa uuid, p_contato uuid) returns genesis_private.gabinete_atendimentos
language sql stable security definer set search_path to '' as $$
  select g.* from genesis_private.gabinete_atendimentos g
  where (p_pessoa is not null and (g.pessoa_id=p_pessoa or g.contato_id in (select c.contato_id from genesis_private.connect_contatos c where c.pessoa_id=p_pessoa)))
     or (p_contato is not null and g.contato_id=p_contato)
  order by g.aberto_em limit 1
$$;

-- Situação individual da Trilha (sem conteúdo pastoral).
create function genesis_private.trilha_situacao(p_pessoa uuid, p_contato uuid, p_campus uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare v_aulas smallint[]:=genesis_private.trilha_aulas(p_pessoa,p_contato); g genesis_private.gabinete_atendimentos;
  v_termo boolean:=genesis_private.trilha_termo(p_pessoa); v_fase text;
begin
  g:=genesis_private.gabinete_do(p_pessoa,p_contato);
  v_fase:=case
    when cardinality(v_aulas)=0 then 'nao_iniciou'
    when cardinality(v_aulas)=1 then 'uma'
    when cardinality(v_aulas)=2 then 'duas'
    when g.situacao='realizado' and v_termo then 'concluida'
    when g.situacao='agendado' then 'gabinete_agendado'
    else 'aguarda_gabinete' end;
  return jsonb_build_object('aulas',to_jsonb(v_aulas),'termo',v_termo,'fase',v_fase,
    'gabinete',case when g.atendimento_id is null then null else jsonb_build_object('id',g.atendimento_id,'situacao',g.situacao,
      'versao',g.versao,'pastor',(select x.nome from public.pessoas x where x.pessoa_id=g.pastor_id),'pastor_id',g.pastor_id,
      'inicio',(select a.inicio_local from genesis_private.agenda_atividades a where a.atividade_id=g.atividade_id),
      'realizado_em',g.realizado_em) end,
    'excecao_trilha',genesis_private.trilha_excecao(p_pessoa,p_campus,'trilha'),
    'dispensa_gabinete',genesis_private.trilha_excecao(p_pessoa,p_campus,'gabinete'),
    'concluida',v_fase='concluida');
end $$;

-- Abertura automática da pendência de Gabinete na presença que completa as três aulas.
create function genesis_private.trilha_presenca_gatilho() returns trigger
language plpgsql security definer set search_path to '' as $$
declare v_campus uuid; v_pessoa uuid; v_contato uuid; v_id uuid;
begin
  select e.campus_id into v_campus from genesis_private.curso_aulas au
    join genesis_private.curso_edicoes e on e.edicao_id=au.edicao_id
    join genesis_private.trilha_curriculo tc on tc.curso_id=e.curso_id and tc.chave=au.chave
    where au.aula_id=new.aula_id;
  if v_campus is null then return new; end if;
  v_pessoa:=coalesce(new.pessoa_id,(select c.pessoa_id from genesis_private.connect_contatos c where c.contato_id=new.contato_id));
  v_contato:=case when v_pessoa is null then new.contato_id end;
  if cardinality(genesis_private.trilha_aulas(v_pessoa,v_contato))=3
    and (genesis_private.gabinete_do(v_pessoa,v_contato)).atendimento_id is null then
    insert into genesis_private.gabinete_atendimentos(campus_id,pessoa_id,contato_id) values(v_campus,v_pessoa,v_contato) returning atendimento_id into v_id;
    insert into genesis_private.gabinete_historico(atendimento_id,evento,dados,autor) values(v_id,'aberto','{"automatico":true}',genesis_private.ator());
  end if;
  return new;
end $$;
create trigger trilha_presenca_gabinete after insert on genesis_private.curso_presencas
  for each row execute function genesis_private.trilha_presenca_gatilho();

-- Equivalência de currículo também abre pendências de quem já tem as três aulas.
create function genesis_private.trilha_reabrir_pendencias(p_curso uuid) returns void
language plpgsql security definer set search_path to '' as $$
declare r record; v_id uuid;
begin
  for r in
    select distinct e.campus_id, coalesce(pr.pessoa_id,c.pessoa_id) pessoa, case when coalesce(pr.pessoa_id,c.pessoa_id) is null then pr.contato_id end contato
    from genesis_private.curso_presencas pr join genesis_private.curso_aulas au on au.aula_id=pr.aula_id
    join genesis_private.curso_edicoes e on e.edicao_id=au.edicao_id and e.curso_id=p_curso
    left join genesis_private.connect_contatos c on c.contato_id=pr.contato_id
  loop
    if cardinality(genesis_private.trilha_aulas(r.pessoa,r.contato))=3 and (genesis_private.gabinete_do(r.pessoa,r.contato)).atendimento_id is null then
      insert into genesis_private.gabinete_atendimentos(campus_id,pessoa_id,contato_id) values(r.campus_id,r.pessoa,r.contato) returning atendimento_id into v_id;
      insert into genesis_private.gabinete_historico(atendimento_id,evento,dados,autor) values(v_id,'aberto','{"automatico":true,"equivalencia":true}',genesis_private.ator());
    end if;
  end loop;
end $$;

revoke all on function genesis_private.trilha_componente(),genesis_private.trilha_lider(uuid),genesis_private.gabinete_pastor(uuid,uuid),
  genesis_private.trilha_aulas(uuid,uuid),genesis_private.trilha_termo(uuid),genesis_private.trilha_excecao(uuid,uuid,text),
  genesis_private.gabinete_do(uuid,uuid),genesis_private.trilha_situacao(uuid,uuid,uuid),genesis_private.trilha_presenca_gatilho(),
  genesis_private.trilha_reabrir_pendencias(uuid) from public,anon,authenticated;

-- Contexto da Trilha no campus (gestão): papel, cursos da Trilha, currículo e pastores.
create function public.trilha_contexto(campus uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare v_pessoa uuid:=genesis_private.connect_pessoa(); v_lider boolean; v_pastor boolean; v_admin boolean;
begin
  if v_pessoa is null or campus is null or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) then return '{}'::jsonb; end if;
  v_lider:=genesis_private.trilha_lider(campus);
  v_pastor:=genesis_private.gabinete_pastor(campus,v_pessoa);
  v_admin:=coalesce(genesis_private.pessoas_admin(campus),false);
  if not (v_lider or v_pastor or v_admin) then return '{}'::jsonb; end if;
  return jsonb_build_object('papel',case when v_lider then 'lider' when v_pastor then 'pastor' else 'admin' end,
    'lider',v_lider,'pastor',v_pastor,'admin',v_admin,'pessoa',v_pessoa,
    'cursos',coalesce((select jsonb_agg(jsonb_build_object('curso_id',k.curso_id,'titulo',k.titulo,
        'curriculo',(select coalesce(jsonb_agg(jsonb_build_object('numero',tc.numero,'chave',tc.chave) order by tc.numero),'[]'::jsonb)
          from genesis_private.trilha_curriculo tc where tc.curso_id=k.curso_id),
        'turmas',(select coalesce(jsonb_agg(jsonb_build_object('edicao_id',e.edicao_id,'identificacao',e.identificacao,'situacao',e.situacao,
            'aulas',(select coalesce(jsonb_agg(jsonb_build_object('aula_id',au.aula_id,'ordem',au.ordem,'titulo',au.titulo,
                'numero',(select tc.numero from genesis_private.trilha_curriculo tc where tc.curso_id=k.curso_id and tc.chave=au.chave)) order by au.ordem),'[]'::jsonb)
              from genesis_private.curso_aulas au where au.edicao_id=e.edicao_id and au.removida_em is null)) order by e.criado_em desc),'[]'::jsonb)
          from genesis_private.curso_edicoes e where e.curso_id=k.curso_id and e.campus_id=campus)) order by k.titulo)
      from genesis_private.cursos k where k.componente_id=genesis_private.trilha_componente() and k.ativo),'[]'::jsonb),
    'pastores',coalesce((select jsonb_agg(jsonb_build_object('pessoa_id',g.pessoa_id,'nome',x.nome) order by x.nome)
      from genesis_private.gabinete_pastores g join public.pessoas x using(pessoa_id) where g.campus_id=campus and g.fim_em is null),'[]'::jsonb));
end $$;

-- Define o currículo a partir de uma turma com exatamente três aulas ativas (ordem = número). Uma vez só por curso.
create function public.trilha_curriculo_definir(op uuid, campus uuid, curso uuid, edicao uuid) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,curso,edicao); v_previa uuid; v_chaves uuid[];
begin
  if not genesis_private.trilha_lider(campus) or not exists(select 1 from genesis_private.cursos k where k.curso_id=curso
      and k.componente_id=genesis_private.trilha_componente()) then
    raise exception 'Currículo indisponível' using errcode='42501';
  end if;
  v_previa:=genesis_private.iniciar('trilha_curriculo_definir',op,cmd);
  if v_previa is not null then return v_previa; end if;
  if exists(select 1 from genesis_private.trilha_curriculo tc where tc.curso_id=curso) then
    raise exception 'Currículo já definido. Use a equivalência de aula para turmas montadas do zero.' using errcode='23505';
  end if;
  select array_agg(au.chave order by au.ordem) into v_chaves from genesis_private.curso_aulas au
    join genesis_private.curso_edicoes e on e.edicao_id=au.edicao_id
    where au.edicao_id=edicao and e.curso_id=curso and e.campus_id=campus and au.removida_em is null;
  if coalesce(cardinality(v_chaves),0)<>3 or cardinality(array(select distinct unnest(v_chaves)))<>3 then
    raise exception 'A turma de referência deve ter exatamente três aulas distintas' using errcode='22023';
  end if;
  insert into genesis_private.trilha_curriculo(curso_id,numero,chave,definido_por)
    select curso,n,v_chaves[n],genesis_private.ator() from generate_series(1,3) n;
  insert into genesis_private.curso_historico(edicao_id,curso_id,evento,antes,depois,autor)
    values(edicao,curso,'curriculo_trilha',null,to_jsonb(v_chaves),genesis_private.ator());
  perform genesis_private.trilha_reabrir_pendencias(curso);
  perform genesis_private.auditar('trilha_curriculo_definir',op,cmd,'curso',curso,campus,null);
  return curso;
end $$;

-- Equivalência curricular explícita: a aula de uma turma montada do zero passa a contar como a aula 1, 2 ou 3.
create function public.trilha_aula_equivaler(op uuid, campus uuid, aula uuid, numero smallint) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,aula,numero); v_previa uuid; au genesis_private.curso_aulas; e genesis_private.curso_edicoes; v_chave uuid;
begin
  select * into au from genesis_private.curso_aulas a where a.aula_id=aula for update;
  select * into e from genesis_private.curso_edicoes k where k.edicao_id=au.edicao_id and k.campus_id=campus;
  if e.edicao_id is null or not genesis_private.trilha_lider(campus)
    or not exists(select 1 from genesis_private.cursos k where k.curso_id=e.curso_id and k.componente_id=genesis_private.trilha_componente()) then
    raise exception 'Aula indisponível' using errcode='42501';
  end if;
  v_previa:=genesis_private.iniciar('trilha_aula_equivaler',op,cmd);
  if v_previa is not null then return v_previa; end if;
  select tc.chave into v_chave from genesis_private.trilha_curriculo tc where tc.curso_id=e.curso_id and tc.numero=trilha_aula_equivaler.numero;
  if v_chave is null or au.removida_em is not null then raise exception 'Defina o currículo e escolha uma aula ativa' using errcode='22023'; end if;
  if exists(select 1 from genesis_private.curso_aulas x where x.edicao_id=au.edicao_id and x.aula_id<>au.aula_id and x.chave=v_chave and x.removida_em is null) then
    raise exception 'Outra aula desta turma já corresponde a este número' using errcode='23505';
  end if;
  update genesis_private.curso_aulas x set chave=v_chave,versao=x.versao+1 where x.aula_id=au.aula_id;
  insert into genesis_private.curso_historico(edicao_id,curso_id,evento,antes,depois,autor)
    values(e.edicao_id,e.curso_id,'aula_equivalencia',jsonb_build_object('aula',aula,'chave',au.chave),jsonb_build_object('aula',aula,'chave',v_chave,'numero',numero),genesis_private.ator());
  perform genesis_private.trilha_reabrir_pendencias(e.curso_id);
  perform genesis_private.auditar('trilha_aula_equivaler',op,cmd,'curso_aula',aula,campus,null);
  return aula;
end $$;

-- Painel da Trilha: inscritos nas turmas da Trilha, contatos encaminhados à Trilha e pendências de Gabinete do campus.
create function public.trilha_painel(campus uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare v_pessoa uuid:=genesis_private.connect_pessoa(); v_lista jsonb;
begin
  if v_pessoa is null or campus is null or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo)
    or not (genesis_private.trilha_lider(campus) or genesis_private.gabinete_pastor(campus,v_pessoa) or coalesce(genesis_private.pessoas_admin(campus),false)) then
    raise exception 'Trilha indisponível para este campus' using errcode='42501';
  end if;
  with alvo as (
    select coalesce(i.pessoa_id,c.pessoa_id) pessoa, case when coalesce(i.pessoa_id,c.pessoa_id) is null then i.contato_id end contato
    from genesis_private.curso_inscricoes i join genesis_private.curso_edicoes e on e.edicao_id=i.edicao_id
    join genesis_private.cursos k on k.curso_id=e.curso_id and k.componente_id=genesis_private.trilha_componente()
    left join genesis_private.connect_contatos c on c.contato_id=i.contato_id
    where e.campus_id=campus and i.situacao='ativa'
    union
    select c.pessoa_id, case when c.pessoa_id is null then c.contato_id end
    from genesis_private.connect_historico h join genesis_private.connect_contatos c on c.contato_id=h.contato_id
    where c.campus_id=campus and h.tipo='trilha'
    union
    select coalesce(g.pessoa_id,c.pessoa_id), case when coalesce(g.pessoa_id,c.pessoa_id) is null then g.contato_id end
    from genesis_private.gabinete_atendimentos g left join genesis_private.connect_contatos c on c.contato_id=g.contato_id
    where g.campus_id=campus
  ), linhas as (
    select a.pessoa, a.contato, coalesce(x.nome,c.nome) nome,
      coalesce((select i.telefone from genesis_private.curso_inscricoes i where (i.pessoa_id=a.pessoa or i.contato_id=a.contato) and i.telefone is not null order by i.criado_em desc limit 1),
        c.telefone,(select d.whatsapp from genesis_private.cadastro_pessoal d where d.pessoa_id=a.pessoa)) telefone,
      genesis_private.trilha_situacao(a.pessoa,a.contato,campus) s
    from alvo a left join public.pessoas x on x.pessoa_id=a.pessoa left join genesis_private.connect_contatos c on c.contato_id=a.contato
  )
  select coalesce(jsonb_agg(jsonb_build_object('pessoa_id',l.pessoa,'contato_id',l.contato,'nome',l.nome,'telefone',l.telefone,
      'cadastro',l.pessoa is not null)||l.s order by l.nome),'[]'::jsonb) into v_lista from linhas l;
  return jsonb_build_object('pessoas',v_lista,
    'resumo',(select coalesce(jsonb_object_agg(f,n),'{}'::jsonb) from (select x->>'fase' f,count(*) n from jsonb_array_elements(v_lista) x group by 1) q),
    'pastor_atual',genesis_private.gabinete_pastor(campus,v_pessoa),'pessoa',v_pessoa);
end $$;

-- Designação de pastor do Gabinete: liderança da Trilha ou admin do campus. Sem autodesignação.
create function public.gabinete_pastor_definir(op uuid, campus uuid, pessoa uuid, ativo boolean) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,pessoa,ativo); v_previa uuid; v_id uuid; autorizado boolean;
begin
  autorizado:=campus is not null and pessoa is not null and ativo is not null
    and (genesis_private.trilha_lider(campus) or coalesce(genesis_private.pessoas_admin(campus),false))
    and pessoa is distinct from genesis_private.connect_pessoa();
  if autorizado is not true then raise exception 'Designação indisponível' using errcode='42501'; end if;
  v_previa:=genesis_private.iniciar('gabinete_pastor_definir',op,cmd);
  if v_previa is not null then return v_previa; end if;
  if ativo then
    if not genesis_private.gc_genesiano(pessoa,campus) then raise exception 'Escolha um genesiano deste campus' using errcode='42501'; end if;
    insert into genesis_private.gabinete_pastores(campus_id,pessoa_id,autor) values(campus,pessoa,genesis_private.ator()) returning designacao_id into v_id;
  else
    update genesis_private.gabinete_pastores g set fim_em=statement_timestamp(),encerrado_por=genesis_private.ator()
      where g.campus_id=campus and g.pessoa_id=pessoa and g.fim_em is null returning designacao_id into v_id;
    if v_id is null then raise exception 'Designação não encontrada' using errcode='22023'; end if;
  end if;
  perform genesis_private.auditar('gabinete_pastor_definir',op,cmd,'gabinete_pastor',v_id,campus,null);
  return v_id;
end $$;

-- Agendamento e reagendamento: liderança da Trilha para qualquer pastor designado; pastor designado só para si.
-- Agenda: atividade 'atendimento' com visibilidade de gestão e título sem o nome do atendido; compromisso pessoal do pastor.
create function public.gabinete_agendar(op uuid, campus uuid, atendimento uuid, versao integer, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,atendimento,versao,dados); v_previa uuid; g genesis_private.gabinete_atendimentos;
  v_pastor uuid:=nullif(dados->>'pastor_id','')::uuid; v_eu uuid:=genesis_private.connect_pessoa(); v_lider boolean; autorizado boolean;
  v_ini timestamp; v_fim timestamp; v_fuso text; v_tipo uuid; v_atividade uuid; v_usuario uuid; v_evento text;
begin
  select * into g from genesis_private.gabinete_atendimentos a where a.atendimento_id=atendimento and a.campus_id=campus for update;
  v_lider:=genesis_private.trilha_lider(campus);
  autorizado:=g.atendimento_id is not null and v_eu is not null
    and genesis_private.gabinete_pastor(campus,v_pastor)
    and (v_lider or (genesis_private.gabinete_pastor(campus,v_eu) and v_pastor=v_eu));
  if autorizado is not true then raise exception 'Agendamento indisponível' using errcode='42501'; end if;
  begin
    v_ini:=(dados->>'inicio')::timestamp; v_fim:=(dados->>'fim')::timestamp;
  exception when others then raise exception 'Informe início e fim válidos' using errcode='22023'; end;
  select c.fuso_iana into v_fuso from public.campus c where c.campus_id=campus;
  if v_ini is null or v_fim is null or v_fim<=v_ini or v_fim-v_ini>interval '8 hours' or v_ini<=(statement_timestamp() at time zone v_fuso)
    or char_length(coalesce(dados->>'local',''))>160 then
    raise exception 'Informe data futura, início antes do fim e local válidos' using errcode='22023';
  end if;
  v_previa:=genesis_private.iniciar('gabinete_agendar',op,cmd);
  if v_previa is not null then return v_previa; end if;
  if g.situacao='realizado' then raise exception 'Gabinete já realizado' using errcode='22023'; end if;
  if g.versao<>versao then raise exception 'Registro alterado por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
  v_evento:=case when g.situacao='agendado' then 'reagendado' else 'agendado' end;
  if g.atividade_id is null then
    select t.tipo_id into v_tipo from genesis_private.agenda_tipos t where t.campus_id=campus and t.referencia='atendimento' and t.ativo;
    if v_tipo is null then raise exception 'Tipo Atendimento inativo na Agenda deste campus' using errcode='22023'; end if;
    insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,fuso,frequencia,intervalo,estado,visibilidade,autor)
      values(campus,v_tipo,'Gabinete Pastoral',left(btrim(coalesce(dados->>'local','')),1500),'presencial',v_ini,v_fim,v_fuso,'unica',1,'confirmada','gestao',genesis_private.ator())
      returning atividade_id into v_atividade;
  else
    v_atividade:=g.atividade_id;
    update genesis_private.agenda_atividades a set inicio_local=v_ini,fim_local=v_fim,descricao=left(btrim(coalesce(dados->>'local','')),1500),estado='confirmada'
      where a.atividade_id=v_atividade;
    update genesis_private.agenda_compromissos k set ativo=false where k.atividade_id=v_atividade;
  end if;
  select u.usuario_id into v_usuario from genesis_private.usuarios u where u.pessoa_id=v_pastor and u.ativo limit 1;
  if v_usuario is not null then
    insert into genesis_private.agenda_compromissos(usuario_id,ocorrencia_id,atividade_id,data_original)
      values(v_usuario,md5('agenda:'||v_atividade||':'||v_ini::date)::uuid,v_atividade,v_ini::date)
      on conflict(usuario_id,ocorrencia_id) do update set ativo=true;
  end if;
  update genesis_private.gabinete_atendimentos a set situacao='agendado',pastor_id=v_pastor,atividade_id=v_atividade,
    agendado_por=genesis_private.ator(),agendado_em=statement_timestamp(),versao=a.versao+1 where a.atendimento_id=atendimento;
  insert into genesis_private.gabinete_historico(atendimento_id,evento,dados,autor)
    values(atendimento,v_evento,jsonb_build_object('pastor',v_pastor,'inicio',v_ini,'fim',v_fim),genesis_private.ator());
  perform genesis_private.auditar('gabinete_agendar',op,cmd,'gabinete_atendimento',atendimento,campus,null);
  return atendimento;
end $$;

-- Cancelamento do agendamento: a pendência volta a "aberto" (cancelar não equivale a concluir).
create function public.gabinete_cancelar(op uuid, campus uuid, atendimento uuid, versao integer, motivo text) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,atendimento,versao,motivo); v_previa uuid; g genesis_private.gabinete_atendimentos;
  v_eu uuid:=genesis_private.connect_pessoa(); autorizado boolean;
begin
  select * into g from genesis_private.gabinete_atendimentos a where a.atendimento_id=atendimento and a.campus_id=campus for update;
  autorizado:=g.atendimento_id is not null and v_eu is not null
    and (genesis_private.trilha_lider(campus) or (genesis_private.gabinete_pastor(campus,v_eu) and coalesce(g.pastor_id=v_eu,false)));
  if autorizado is not true then raise exception 'Cancelamento indisponível' using errcode='42501'; end if;
  if char_length(btrim(coalesce(motivo,''))) not between 3 and 500 then raise exception 'Informe o motivo' using errcode='22023'; end if;
  v_previa:=genesis_private.iniciar('gabinete_cancelar',op,cmd);
  if v_previa is not null then return v_previa; end if;
  if g.situacao<>'agendado' then raise exception 'Não há agendamento ativo' using errcode='22023'; end if;
  if g.versao<>versao then raise exception 'Registro alterado por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
  update genesis_private.agenda_atividades a set estado='cancelada' where a.atividade_id=g.atividade_id;
  update genesis_private.agenda_compromissos k set ativo=false where k.atividade_id=g.atividade_id;
  update genesis_private.gabinete_atendimentos a set situacao='aberto',pastor_id=null,atividade_id=null,versao=a.versao+1 where a.atendimento_id=atendimento;
  insert into genesis_private.gabinete_historico(atendimento_id,evento,dados,autor)
    values(atendimento,'cancelado',jsonb_build_object('motivo',btrim(motivo),'atividade',g.atividade_id,'pastor',g.pastor_id),genesis_private.ator());
  perform genesis_private.auditar('gabinete_cancelar',op,cmd,'gabinete_atendimento',atendimento,campus,null);
  return atendimento;
end $$;

-- Realização: somente o pastor do agendamento; exige Termo do Genesiano aceito (regra anterior: Termo antes do Gabinete).
-- Parecer opcional e confidencial.
create function public.gabinete_realizar(op uuid, campus uuid, atendimento uuid, versao integer, parecer text) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,atendimento,versao,md5(coalesce(parecer,''))); v_previa uuid; g genesis_private.gabinete_atendimentos;
  v_eu uuid:=genesis_private.connect_pessoa(); v_pessoa uuid; autorizado boolean;
begin
  select * into g from genesis_private.gabinete_atendimentos a where a.atendimento_id=atendimento and a.campus_id=campus for update;
  autorizado:=g.atendimento_id is not null and v_eu is not null and coalesce(g.pastor_id=v_eu,false) and genesis_private.gabinete_pastor(campus,v_eu);
  if autorizado is not true then raise exception 'Registro indisponível' using errcode='42501'; end if;
  if parecer is not null and char_length(btrim(parecer)) not between 1 and 5000 then raise exception 'Parecer muito longo' using errcode='22023'; end if;
  v_previa:=genesis_private.iniciar('gabinete_realizar',op,cmd);
  if v_previa is not null then return v_previa; end if;
  if g.situacao<>'agendado' then raise exception 'O Gabinete precisa estar agendado' using errcode='22023'; end if;
  if g.versao<>versao then raise exception 'Registro alterado por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
  v_pessoa:=coalesce(g.pessoa_id,(select c.pessoa_id from genesis_private.connect_contatos c where c.contato_id=g.contato_id));
  if not genesis_private.trilha_termo(v_pessoa) then
    raise exception 'Termo do Genesiano pendente: ele é assinado ao final das aulas, antes do Gabinete' using errcode='22023';
  end if;
  update genesis_private.gabinete_atendimentos a set situacao='realizado',realizado_em=statement_timestamp(),realizado_por=genesis_private.ator(),versao=a.versao+1
    where a.atendimento_id=atendimento;
  update genesis_private.agenda_atividades a set estado='realizada' where a.atividade_id=g.atividade_id;
  if nullif(btrim(coalesce(parecer,'')),'') is not null then
    insert into genesis_private.gabinete_pareceres(atendimento_id,autor_pessoa_id,texto) values(atendimento,v_eu,btrim(parecer));
  end if;
  insert into genesis_private.gabinete_historico(atendimento_id,evento,dados,autor)
    values(atendimento,'realizado',jsonb_build_object('parecer',parecer is not null and btrim(parecer)<>''),genesis_private.ator());
  perform genesis_private.auditar('gabinete_realizar',op,cmd,'gabinete_atendimento',atendimento,campus,null);
  return atendimento;
end $$;

create function public.gabinete_parecer(campus uuid, atendimento uuid) returns jsonb
language sql stable security definer set search_path to '' as $$
  select jsonb_build_object('texto',p.texto,'registrado_em',p.registrado_em)
  from genesis_private.gabinete_pareceres p join genesis_private.gabinete_atendimentos g using(atendimento_id)
  where p.atendimento_id=atendimento and g.campus_id=campus and genesis_private.connect_pessoa() is not null
    and p.autor_pessoa_id=genesis_private.connect_pessoa()
$$;

create function public.gabinete_historico(campus uuid, atendimento uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare v_eu uuid:=genesis_private.connect_pessoa();
begin
  if v_eu is null or not exists(select 1 from genesis_private.gabinete_atendimentos g where g.atendimento_id=atendimento and g.campus_id=campus)
    or not (genesis_private.trilha_lider(campus) or genesis_private.gabinete_pastor(campus,v_eu)) then
    raise exception 'Histórico indisponível' using errcode='42501';
  end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('evento',h.evento,'registrado_em',h.registrado_em,
      'autor',(select x.nome from genesis_private.usuarios u join public.pessoas x using(pessoa_id) where u.usuario_id=h.autor),
      'pastor',(select x.nome from public.pessoas x where x.pessoa_id=(h.dados->>'pastor')::uuid),
      'inicio',h.dados->>'inicio','motivo',h.dados->>'motivo') order by h.registrado_em),'[]'::jsonb)
    from genesis_private.gabinete_historico h where h.atendimento_id=atendimento);
end $$;

-- Visão própria (Genesiano): aulas, Termo e Gabinete, sem parecer.
create function public.trilha_minha() returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare v_pessoa uuid:=genesis_private.curso_pessoa(); v_campus uuid; v_s jsonb; t genesis_private.termos_lgpd;
begin
  if v_pessoa is null then return '{}'::jsonb; end if;
  select coalesce((select g.campus_id from genesis_private.gabinete_atendimentos g where g.pessoa_id=v_pessoa),
    (select v.campus_id from genesis_private.vinculos_pessoa_campus v where v.pessoa_id=v_pessoa order by v.inicio_em desc limit 1)) into v_campus;
  v_s:=genesis_private.trilha_situacao(v_pessoa,null,v_campus);
  select * into t from genesis_private.termos_lgpd x where x.finalidade='genesiano' and x.publicado_em is not null and x.publicado_em<=statement_timestamp()
    order by x.publicado_em desc limit 1;
  return v_s-'dispensa_gabinete'||jsonb_build_object('pode_assinar',not (v_s->>'termo')::boolean and t.termo_id is not null
      and (jsonb_array_length(v_s->'aulas')=3 or (v_s->>'excecao_trilha')::boolean),
    'termo_publicado',t.termo_id is not null,
    'termo_texto',case when t.termo_id is not null and not (v_s->>'termo')::boolean then jsonb_build_object('id',t.termo_id,'versao',t.versao,'conteudo',t.conteudo) end);
end $$;

-- Assinatura eletrônica do Termo do Genesiano pela própria pessoa, ao final das aulas ou antecipada com exceção de Trilha.
-- Menores (assinatura pelo responsável legal) continuam no fluxo de cadastro existente.
create function public.trilha_termo_assinar(op uuid, termo uuid) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(termo); v_previa uuid; v_pessoa uuid:=genesis_private.curso_pessoa(); v_s jsonb; v_id uuid; v_campus uuid;
begin
  if v_pessoa is null then raise exception 'Assinatura indisponível' using errcode='42501'; end if;
  if exists(select 1 from genesis_private.cadastro_pessoal d where d.pessoa_id=v_pessoa and d.nascimento>current_date-interval '18 years') then
    raise exception 'Para menores, o Termo é assinado pelo responsável legal' using errcode='42501';
  end if;
  v_previa:=genesis_private.iniciar('trilha_termo_assinar',op,cmd);
  if v_previa is not null then return v_previa; end if;
  if not exists(select 1 from genesis_private.termos_lgpd t where t.termo_id=termo and t.finalidade='genesiano' and t.publicado_em<=statement_timestamp()
      and t.publicado_em=(select max(x.publicado_em) from genesis_private.termos_lgpd x where x.finalidade='genesiano' and x.idioma=t.idioma and x.publicado_em<=statement_timestamp())) then
    raise exception 'Termo vigente não encontrado' using errcode='22023';
  end if;
  if genesis_private.trilha_termo(v_pessoa) then raise exception 'Termo já assinado' using errcode='23505'; end if;
  select v.campus_id into v_campus from genesis_private.vinculos_pessoa_campus v where v.pessoa_id=v_pessoa order by v.inicio_em desc limit 1;
  v_s:=genesis_private.trilha_situacao(v_pessoa,null,v_campus);
  if jsonb_array_length(v_s->'aulas')<3 and not (v_s->>'excecao_trilha')::boolean then
    raise exception 'O Termo é assinado ao final das três aulas' using errcode='22023';
  end if;
  insert into genesis_private.aceites_lgpd(pessoa_id,termo_id,aceito_por_pessoa_id,qualidade_aceitante,forma,aceito_em,registrado_em,registrado_por_usuario_id)
    values(v_pessoa,termo,v_pessoa,'propria_pessoa','digital',statement_timestamp(),statement_timestamp(),genesis_private.ator()) returning aceite_id into v_id;
  perform genesis_private.auditar('trilha_termo_assinar',op,cmd,'aceite_lgpd',v_id,v_campus,null);
  return v_id;
end $$;

-- Autorizações excepcionais (A01 §17): admin do campus ou gestão United, com 2FA recente e justificativa.
create function public.trilha_excecao_conceder(op uuid, campus uuid, pessoa uuid, tipo text, justificativa text) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,pessoa,tipo,justificativa); v_previa uuid; v_id uuid; autorizado boolean;
begin
  autorizado:=campus is not null and pessoa is not null
    and (coalesce(genesis_private.permite('gestao',campus),false) or coalesce(genesis_private.pessoas_admin(campus),false))
    and pessoa is distinct from genesis_private.connect_pessoa();
  if autorizado is not true then raise exception 'Autorização indisponível' using errcode='42501'; end if;
  perform genesis_private.exigir_totp_recente();
  if tipo not in ('trilha','gabinete') or char_length(btrim(coalesce(justificativa,''))) not between 10 and 1000 then
    raise exception 'Informe o tipo e uma justificativa de 10 a 1000 caracteres' using errcode='22023';
  end if;
  if not genesis_private.gc_genesiano(pessoa,campus) then raise exception 'Escolha um genesiano deste campus' using errcode='42501'; end if;
  v_previa:=genesis_private.iniciar('trilha_excecao_conceder',op,cmd);
  if v_previa is not null then return v_previa; end if;
  insert into genesis_private.trilha_excecoes(campus_id,pessoa_id,tipo,justificativa,concedida_por)
    values(campus,pessoa,tipo,btrim(justificativa),genesis_private.ator()) returning excecao_id into v_id;
  perform genesis_private.auditar('trilha_excecao_conceder',op,cmd,'trilha_excecao',v_id,campus,null);
  return v_id;
end $$;

create function public.trilha_excecao_revogar(op uuid, campus uuid, excecao uuid, motivo text) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,excecao,motivo); v_previa uuid; v_id uuid; autorizado boolean;
begin
  autorizado:=campus is not null and (coalesce(genesis_private.permite('gestao',campus),false) or coalesce(genesis_private.pessoas_admin(campus),false));
  if autorizado is not true then raise exception 'Autorização indisponível' using errcode='42501'; end if;
  perform genesis_private.exigir_totp_recente();
  if char_length(btrim(coalesce(motivo,''))) not between 3 and 1000 then raise exception 'Informe o motivo' using errcode='22023'; end if;
  v_previa:=genesis_private.iniciar('trilha_excecao_revogar',op,cmd);
  if v_previa is not null then return v_previa; end if;
  update genesis_private.trilha_excecoes x set revogada_em=statement_timestamp(),revogada_por=genesis_private.ator(),motivo_revogacao=btrim(motivo)
    where x.excecao_id=excecao and x.campus_id=campus and x.revogada_em is null returning excecao_id into v_id;
  if v_id is null then raise exception 'Autorização ativa não encontrada' using errcode='22023'; end if;
  perform genesis_private.auditar('trilha_excecao_revogar',op,cmd,'trilha_excecao',v_id,campus,null);
  return v_id;
end $$;

-- A15-17 · Requisitos para servir, apresentados separadamente (atendido / pendente / dispensado / alerta).
-- Elegibilidade não é nomeação: nada é vinculado a ministério nem aberto em escalas.
create function public.servir_requisitos(campus uuid, pessoa uuid, componente uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare v_eu uuid:=genesis_private.connect_pessoa(); v_s jsonb; v_nasc date; v_idade int; v_min int; v_sit text; v_trilha text; v_gab text; autorizado boolean;
begin
  autorizado:=v_eu is not null and campus is not null and pessoa is not null
    and (coalesce(genesis_private.pessoas_admin(campus),false)
      or exists(select 1 from genesis_private.ministerio_liderancas l where l.campus_id=campus and l.pessoa_id=v_eu and l.fim_em is null))
    and genesis_private.gc_genesiano(pessoa,campus);
  if autorizado is not true then raise exception 'Requisitos indisponíveis' using errcode='42501'; end if;
  v_s:=genesis_private.trilha_situacao(pessoa,null,campus);
  select d.nascimento into v_nasc from genesis_private.cadastro_pessoal d where d.pessoa_id=pessoa;
  v_idade:=extract(year from age(current_date,v_nasc))::int;
  select c.idade_minima_servico into v_min from public.componentes_institucionais c where c.componente_id=componente;
  select h.situacao_codigo into v_sit from genesis_private.historico_situacao_eclesiastica h where h.pessoa_id=pessoa order by h.sequencia desc limit 1;
  v_trilha:=case when jsonb_array_length(v_s->'aulas')=3 then 'atendido' when (v_s->>'excecao_trilha')::boolean then 'dispensado' else 'pendente' end;
  v_gab:=case when v_s#>>'{gabinete,situacao}'='realizado' then 'atendido' when (v_s->>'dispensa_gabinete')::boolean then 'dispensado' else 'pendente' end;
  return jsonb_build_object('requisitos',jsonb_build_array(
    jsonb_build_object('codigo','situacao','rotulo','Cadastro e situação eclesiástica','estado',case when v_sit is null then 'pendente' else 'atendido' end,'detalhe',v_sit),
    jsonb_build_object('codigo','batismo','rotulo','Batismo em igreja evangélica','estado',case when exists(select 1 from genesis_private.batismos b where b.pessoa_id=pessoa) then 'atendido' else 'pendente' end),
    jsonb_build_object('codigo','termo','rotulo','Termo do Genesiano','estado',case when (v_s->>'termo')::boolean then 'atendido' else 'pendente' end),
    jsonb_build_object('codigo','trilha','rotulo','Trilha (três aulas)','estado',v_trilha,'detalhe',v_s->'aulas'),
    jsonb_build_object('codigo','gabinete','rotulo','Gabinete Pastoral','estado',v_gab,'aviso',case when v_gab='dispensado' then 'Gabinete dispensado por autorização excepcional; permanece pendente até a realização' end),
    jsonb_build_object('codigo','idade','rotulo','Idade mínima do ministério','estado',case when v_nasc is null then 'pendente' when v_min is null then 'nao_aplicavel'
      when v_idade>=v_min then 'atendido' else 'pendente' end,'detalhe',jsonb_build_object('idade',v_idade,'minima',v_min)),
    jsonb_build_object('codigo','menor','rotulo','Autorização do responsável legal','estado',case when v_nasc is null then 'pendente' when v_idade>=18 then 'nao_aplicavel' else 'pendente' end),
    jsonb_build_object('codigo','gc','rotulo','Vínculo com GC (alerta, não impede)','estado',
      case when exists(select 1 from genesis_private.gc_participacoes p where p.pessoa_id=pessoa and p.encerrada_em is null) then 'atendido' else 'alerta' end)
  ),'trilha_concluida',(v_s->>'concluida')::boolean,'observacao','Elegibilidade não é nomeação: nenhum vínculo ou escala é criado.');
end $$;

revoke all on function public.trilha_contexto(uuid),public.trilha_curriculo_definir(uuid,uuid,uuid,uuid),public.trilha_aula_equivaler(uuid,uuid,uuid,smallint),
  public.trilha_painel(uuid),public.gabinete_pastor_definir(uuid,uuid,uuid,boolean),public.gabinete_agendar(uuid,uuid,uuid,integer,jsonb),
  public.gabinete_cancelar(uuid,uuid,uuid,integer,text),public.gabinete_realizar(uuid,uuid,uuid,integer,text),public.gabinete_parecer(uuid,uuid),
  public.gabinete_historico(uuid,uuid),public.trilha_minha(),public.trilha_termo_assinar(uuid,uuid),
  public.trilha_excecao_conceder(uuid,uuid,uuid,text,text),public.trilha_excecao_revogar(uuid,uuid,uuid,text),
  public.servir_requisitos(uuid,uuid,uuid) from public,anon;
grant execute on function public.trilha_contexto(uuid),public.trilha_curriculo_definir(uuid,uuid,uuid,uuid),public.trilha_aula_equivaler(uuid,uuid,uuid,smallint),
  public.trilha_painel(uuid),public.gabinete_pastor_definir(uuid,uuid,uuid,boolean),public.gabinete_agendar(uuid,uuid,uuid,integer,jsonb),
  public.gabinete_cancelar(uuid,uuid,uuid,integer,text),public.gabinete_realizar(uuid,uuid,uuid,integer,text),public.gabinete_parecer(uuid,uuid),
  public.gabinete_historico(uuid,uuid),public.trilha_minha(),public.trilha_termo_assinar(uuid,uuid),
  public.trilha_excecao_conceder(uuid,uuid,uuid,text,text),public.trilha_excecao_revogar(uuid,uuid,uuid,text),
  public.servir_requisitos(uuid,uuid,uuid) to authenticated;