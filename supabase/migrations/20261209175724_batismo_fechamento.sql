-- DIR-BATISMO-FECHAMENTO-20261209 · Etapa 06 · A15-18 a A15-21 (recortes A15-12/13).
-- (1) Inscrição só com ficha aprovada pela Secretaria (Cadastro Único definitivo + vínculo no campus), feita pelo próprio Genesiano
--     ou pela Secretaria autorizada. Candidaturas antigas permanecem (sem exclusão nem migração).
-- (3) Liberação por duas aprovações de pessoas distintas (Secretaria, pastor do campus, líder da Escola do Batismo).
-- (4) Alertas únicos (alertas_internos) ao líder da Escola do Batismo para cada movimentação registrada no histórico.
-- (5) Decisão com datas e responsáveis numa só fonte (batismo_aprovacoes/batismo_candidatos), lida pela Escola e pela visão própria.
-- (6) Seleção para a celebração só pela liderança, depois das aulas e da liberação; nunca automática.

-- Ficha aprovada: o Cadastro Único definitivo só existe após aprovação da Secretaria (autocadastro aprovado ou cadastro pela Secretaria).
create function genesis_private.batismo_ficha_aprovada(p_pessoa uuid, p_campus uuid) returns boolean
language sql stable security definer set search_path to '' as $$
  select p_pessoa is not null and exists(select 1 from genesis_private.cadastro_pessoal d where d.pessoa_id=p_pessoa)
    and genesis_private.batismo_no_campus(p_pessoa,p_campus)
$$;

-- Papéis de aprovação da pessoa da sessão no campus.
create function genesis_private.batismo_papeis_aprovacao(p_campus uuid) returns text[]
language sql stable security definer set search_path to '' as $$
  select array_remove(array[
    case when genesis_private.secretaria_do_campus(genesis_private.connect_pessoa(),p_campus) then 'secretaria' end,
    case when genesis_private.batismo_pastor(p_campus,genesis_private.connect_pessoa()) then 'pastor' end,
    case when genesis_private.batismo_lider(p_campus) then 'lider' end],null)
$$;

create table genesis_private.batismo_aprovacoes (
  candidato_id uuid not null references genesis_private.batismo_candidatos(candidato_id),
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  papel text not null check (papel in ('secretaria','pastor','lider')),
  aprovado_em timestamptz not null default statement_timestamp(),
  autor uuid not null references genesis_private.usuarios(usuario_id),
  primary key (candidato_id, pessoa_id)
);
alter table genesis_private.batismo_aprovacoes enable row level security;
revoke all on table genesis_private.batismo_aprovacoes from public, anon, authenticated;

create function genesis_private.batismo_liberado(p_candidato uuid) returns boolean
language sql stable security definer set search_path to '' as $$
  select count(distinct a.pessoa_id)>=2 from genesis_private.batismo_aprovacoes a where a.candidato_id=p_candidato
$$;

-- Linha: acrescenta aprovações, liberação e a fase "liberado"; agendado exige liberação.
create or replace function genesis_private.batismo_linha(p_candidato uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare k genesis_private.batismo_candidatos; v_p jsonb; v_fase text; v_idade int; m genesis_private.batismo_menores; ce genesis_private.batismo_celebracoes;
  v_lib boolean; v_aprov jsonb;
begin
  select * into k from genesis_private.batismo_candidatos c where c.candidato_id=p_candidato;
  v_p:=genesis_private.batismo_progresso(p_candidato);
  v_idade:=genesis_private.batismo_idade(k.pessoa_id,k.contato_id);
  v_lib:=genesis_private.batismo_liberado(p_candidato);
  select coalesce(jsonb_agg(jsonb_build_object('pessoa_id',a.pessoa_id,'nome',x.nome,'papel',a.papel,'em',a.aprovado_em) order by a.aprovado_em),'[]'::jsonb)
    into v_aprov from genesis_private.batismo_aprovacoes a join public.pessoas x using(pessoa_id) where a.candidato_id=p_candidato;
  select * into m from genesis_private.batismo_menores x where x.candidato_id=p_candidato;
  select * into ce from genesis_private.batismo_celebracoes x where x.celebracao_id=k.celebracao_id;
  v_fase:=case when k.situacao='batizado' then 'batizado' when k.situacao='encerrado' then 'encerrado'
    when k.celebracao_id is not null then 'agendado' when (v_p->>'completo')::boolean and v_lib then 'liberado'
    when (v_p->>'completo')::boolean then 'apto'
    when (v_p->>'inscrito')::boolean or (v_p->>'presencas')::boolean then 'preparacao' else 'interessado' end;
  return jsonb_build_object('candidato_id',k.candidato_id,'pessoa_id',k.pessoa_id,'contato_id',k.contato_id,'cadastro',k.pessoa_id is not null,
    'curso_id',k.curso_id,'fase',v_fase,'versao',k.versao,'progresso',v_p,'idade',v_idade,'menor',v_idade is not null and v_idade<18,
    'nascimento_registrado',v_idade is not null,
    'menor_apto',m.apto,'menor_autorizado',m.autorizado_por_pessoa is not null and m.revogado_em is null,
    'celebracao',case when ce.celebracao_id is null then null else jsonb_build_object('id',ce.celebracao_id,'inicio',ce.inicio_local,'local',ce.local,'situacao',ce.situacao) end,
    'aprovacoes',v_aprov,'liberado',v_lib,
    'liberado_em',case when v_lib then (select max(q.aprovado_em) from (select a.aprovado_em from genesis_private.batismo_aprovacoes a
      where a.candidato_id=p_candidato order by a.aprovado_em limit 2) q) end,
    'realizado_em',k.realizado_em,'pastor',(select x.nome from public.pessoas x where x.pessoa_id=k.pastor_id),
    'confirmado_em',k.confirmado_em,
    'confirmado_por',(select x.nome from genesis_private.usuarios u join public.pessoas x using(pessoa_id) where u.usuario_id=k.confirmado_por));
end $$;

-- Contexto: aprovadores (Secretaria e pastor do campus) também acessam a Escola, só no recorte de aprovação.
create or replace function public.batismo_contexto(campus uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare v_pessoa uuid:=genesis_private.connect_pessoa(); v_lider boolean; v_admin boolean; v_papeis text[];
begin
  if v_pessoa is null or campus is null or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) then return '{}'::jsonb; end if;
  v_lider:=genesis_private.batismo_lider(campus);
  v_admin:=coalesce(genesis_private.pessoas_admin(campus),false);
  v_papeis:=genesis_private.batismo_papeis_aprovacao(campus);
  if not (v_lider or v_admin or cardinality(v_papeis)>0) then return '{}'::jsonb; end if;
  return jsonb_build_object('papel',case when v_lider then 'lider' when v_admin then 'admin' else 'aprovador' end,'lider',v_lider,'admin',v_admin,'pessoa',v_pessoa,
    'secretaria','secretaria'=any(v_papeis),'aprovacao',to_jsonb(v_papeis),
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

-- Painel: liderança e administração veem tudo; aprovador que não seja liderança/admin vê só candidaturas com aulas concluídas, sem telefone.
create or replace function public.batismo_painel(campus uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare v_pessoa uuid:=genesis_private.connect_pessoa(); v_lista jsonb; v_total boolean;
begin
  if v_pessoa is null or campus is null or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) then
    raise exception 'Escola do Batismo indisponível para este campus' using errcode='42501';
  end if;
  v_total:=genesis_private.batismo_lider(campus) or coalesce(genesis_private.pessoas_admin(campus),false);
  if not v_total and cardinality(genesis_private.batismo_papeis_aprovacao(campus))=0 then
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
    where v_total or (c.l->'progresso'->>'completo')::boolean
    union all
    select jsonb_build_object('candidato_id',null,'pessoa_id',d.pessoa_id,'contato_id',d.contato_id,'cadastro',d.pessoa_id is not null,'fase','nao_batizado'),
      d.pessoa_id, d.contato_id
    from decl d where v_total and d.situacao='nao_batizado'
      and genesis_private.batismo_situacao(d.pessoa_id,d.contato_id)='nao_batizado'
      and not exists(select 1 from cand c where c.pessoa_id is not distinct from d.pessoa_id and c.contato_id is not distinct from d.contato_id)
  )
  select coalesce(jsonb_agg(l.l||jsonb_build_object('nome',coalesce(x.nome,cc.nome),
      'telefone',case when v_total then coalesce(cc.telefone,(select dp.whatsapp from genesis_private.cadastro_pessoal dp where dp.pessoa_id=l.pessoa_id)) end,
      'ficha_aprovada',genesis_private.batismo_ficha_aprovada(l.pessoa_id,campus),
      'situacao_batismo',genesis_private.batismo_situacao(l.pessoa_id,l.contato_id)) order by coalesce(x.nome,cc.nome)),'[]'::jsonb) into v_lista
  from linhas l left join public.pessoas x on x.pessoa_id=l.pessoa_id left join genesis_private.connect_contatos cc on cc.contato_id=l.contato_id;
  return jsonb_build_object('pessoas',v_lista,
    'resumo',(select coalesce(jsonb_object_agg(f,n),'{}'::jsonb) from (select x->>'fase' f,count(*) n from jsonb_array_elements(v_lista) x group by 1) q),
    'lider',genesis_private.batismo_lider(campus),'completo',v_total);
end $$;

-- (1) Candidatura: pessoa com ficha aprovada; pelo próprio Genesiano ou pela Secretaria do campus. Contato sem cadastro não entra mais.
create or replace function public.batismo_candidato_definir(op uuid, campus uuid, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,dados); v_previa uuid; v_pessoa uuid:=nullif(dados->>'pessoa_id','')::uuid; v_eu uuid:=genesis_private.connect_pessoa();
  v_curso uuid:=nullif(dados->>'curso_id','')::uuid; v_id uuid; v_curriculo uuid; v_origem text; autorizado boolean;
begin
  if nullif(dados->>'contato_id','') is not null then
    raise exception 'A inscrição exige ficha aprovada pela Secretaria (Cadastro Único)' using errcode='22023';
  end if;
  v_origem:=case when v_eu is not null and v_pessoa=v_eu and genesis_private.gc_genesiano(v_eu,campus) then 'proprio'
    when genesis_private.secretaria_do_campus(v_eu,campus) then 'secretaria' end;
  autorizado:=v_origem is not null and v_pessoa is not null
    and exists(select 1 from genesis_private.cursos k where k.curso_id=v_curso and k.componente_id=genesis_private.batismo_componente() and k.ativo);
  if autorizado is not true then raise exception 'Inscrição indisponível' using errcode='42501'; end if;
  if not genesis_private.batismo_ficha_aprovada(v_pessoa,campus) then
    raise exception 'A inscrição exige ficha aprovada pela Secretaria neste campus' using errcode='22023';
  end if;
  v_previa:=genesis_private.iniciar('batismo_candidato_definir',op,cmd);
  if v_previa is not null then return v_previa; end if;
  if genesis_private.batismo_situacao(v_pessoa,null) in ('batizado','batizado_anterior') then
    raise exception 'Há batismo registrado para esta pessoa; não se impõe novo batismo' using errcode='22023';
  end if;
  if exists(select 1 from genesis_private.batismo_candidatos k where k.situacao<>'encerrado'
      and (k.pessoa_id=v_pessoa or k.contato_id in (select c.contato_id from genesis_private.connect_contatos c where c.pessoa_id=v_pessoa))) then
    raise exception 'Candidatura já existente' using errcode='23505';
  end if;
  select cu.curriculo_id into v_curriculo from genesis_private.batismo_curriculos cu where cu.curso_id=v_curso order by cu.versao desc limit 1;
  insert into genesis_private.batismo_candidatos(campus_id,pessoa_id,curso_id,curriculo_id,criado_por)
    values(campus,v_pessoa,v_curso,v_curriculo,genesis_private.ator()) returning candidato_id into v_id;
  insert into genesis_private.batismo_historico(candidato_id,evento,dados,autor)
    values(v_id,'interessado',jsonb_build_object('curriculo',v_curriculo,'origem',v_origem),genesis_private.ator());
  perform genesis_private.auditar('batismo_candidato_definir',op,cmd,'batismo_candidato',v_id,campus,null);
  return v_id;
end $$;

-- (1) Inscrição em turma de curso do Batismo: mesma regra (ficha aprovada; próprio Genesiano ou Secretaria); cria a candidatura se faltar.
alter table genesis_private.curso_inscricoes drop constraint curso_inscricoes_origem_check;
alter table genesis_private.curso_inscricoes add constraint curso_inscricoes_origem_check check (origem in ('proprio','lideranca','secretaria'));

create or replace function public.curso_inscrever(op uuid, campus uuid, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare e genesis_private.curso_edicoes; eu uuid:=genesis_private.curso_pessoa(); papel text; pessoa uuid:=nullif(dados->>'pessoa_id','')::uuid;
  contato uuid:=nullif(dados->>'contato_id','')::uuid; fone text:=regexp_replace(coalesce(dados->>'telefone',''),'[^0-9]','','g');
  origem text; id uuid; cmd jsonb:=jsonb_build_array(campus,dados); previa uuid; ativos int; genesiano boolean; batismo boolean; v_curriculo uuid; v_cand uuid;
begin
  if eu is null or num_nonnulls(pessoa,contato)<>1 then raise exception 'Inscrição indisponível' using errcode='42501'; end if;
  -- Bloqueio da turma: vagas e situação são validadas atomicamente.
  select * into e from genesis_private.curso_edicoes k where k.edicao_id=nullif(dados->>'edicao_id','')::uuid and k.campus_id=campus for update;
  if e.edicao_id is null then raise exception 'Inscrição indisponível' using errcode='42501'; end if;
  batismo:=exists(select 1 from genesis_private.cursos k where k.curso_id=e.curso_id and k.componente_id=genesis_private.batismo_componente());
  papel:=genesis_private.curso_papel(e.edicao_id);
  if batismo then
    -- DIR-BATISMO-FECHAMENTO (1): só pessoa com ficha aprovada, pelo próprio Genesiano ou pela Secretaria do campus.
    if contato is not null then raise exception 'A inscrição na Escola do Batismo exige ficha aprovada pela Secretaria' using errcode='22023'; end if;
    if pessoa=eu and genesis_private.gc_genesiano(eu,campus) then origem:='proprio';
    elsif genesis_private.secretaria_do_campus(eu,campus) then origem:='secretaria';
    else raise exception 'Inscrição indisponível' using errcode='42501'; end if;
    if not genesis_private.batismo_ficha_aprovada(pessoa,campus) then
      raise exception 'A inscrição exige ficha aprovada pela Secretaria neste campus' using errcode='22023';
    end if;
    if genesis_private.batismo_situacao(pessoa,null) in ('batizado','batizado_anterior') then
      raise exception 'Há batismo registrado para esta pessoa; não se impõe novo batismo' using errcode='22023';
    end if;
  elsif pessoa=eu and contato is null then origem:='proprio';
  elsif coalesce(papel,'') in ('lider','coordenacao') then origem:='lideranca';
  else raise exception 'Inscrição indisponível' using errcode='42501'; end if;
  if contato is not null then
    select c.pessoa_id into pessoa from genesis_private.connect_contatos c where c.contato_id=contato and c.campus_id=campus and c.encerrado_em is null;
    if not found then raise exception 'Contato não encontrado neste campus' using errcode='22023'; end if;
    if pessoa is not null then contato:=null; end if;
  end if;
  genesiano:=pessoa is not null and genesis_private.gc_genesiano(pessoa,campus);
  if origem='proprio' and not genesiano then raise exception 'A inscrição própria exige vínculo genesiano ativo neste campus' using errcode='42501'; end if;
  if not genesiano and e.publico<>'externo' then raise exception 'Esta turma é exclusiva para genesianos' using errcode='22023'; end if;
  if fone='' and pessoa is not null then
    select regexp_replace(coalesce(cp.whatsapp,''),'[^0-9]','','g') into fone from genesis_private.cadastro_pessoal cp where cp.pessoa_id=pessoa;
  elsif fone='' then
    select c.telefone into fone from genesis_private.connect_contatos c where c.contato_id=contato;
  end if;
  if coalesce(fone,'') !~ '^[0-9]{8,15}$' then raise exception 'Informe um celular válido para a inscrição' using errcode='22023'; end if;
  previa:=genesis_private.iniciar('curso_inscrever',op,cmd);
  if previa is not null then return previa; end if;
  if e.situacao<>'aberta' or (e.inscricao_inicio is not null and statement_timestamp()<e.inscricao_inicio)
    or (e.inscricao_fim is not null and statement_timestamp()>e.inscricao_fim) then
    raise exception 'Inscrições fechadas para esta turma' using errcode='22023';
  end if;
  select count(*) into ativos from genesis_private.curso_inscricoes i where i.edicao_id=e.edicao_id and i.situacao='ativa';
  if ativos>=e.limite then raise exception 'Turma lotada' using errcode='22023'; end if;
  insert into genesis_private.curso_inscricoes(edicao_id,pessoa_id,contato_id,telefone,origem,criado_por)
    values(e.edicao_id,pessoa,contato,fone,origem,genesis_private.ator()) returning inscricao_id into id;
  if batismo and not exists(select 1 from genesis_private.batismo_candidatos k where k.situacao<>'encerrado'
      and (k.pessoa_id=pessoa or k.contato_id in (select c.contato_id from genesis_private.connect_contatos c where c.pessoa_id=pessoa))) then
    select cu.curriculo_id into v_curriculo from genesis_private.batismo_curriculos cu where cu.curso_id=e.curso_id order by cu.versao desc limit 1;
    insert into genesis_private.batismo_candidatos(campus_id,pessoa_id,curso_id,curriculo_id,criado_por)
      values(campus,pessoa,e.curso_id,v_curriculo,genesis_private.ator()) returning candidato_id into v_cand;
    insert into genesis_private.batismo_historico(candidato_id,evento,dados,autor)
      values(v_cand,'interessado',jsonb_build_object('curriculo',v_curriculo,'origem',origem,'turma',e.edicao_id),genesis_private.ator());
  end if;
  perform genesis_private.auditar('curso_inscrever',op,cmd,'curso_inscricao',id,campus,null);
  return id;
exception when unique_violation then raise exception 'Inscrição já registrada nesta turma' using errcode='23505';
end $$;

-- (3) Aprovação para batismo: aulas concluídas; uma por pessoa; papel exercido pela pessoa no campus. Duas pessoas distintas liberam.
create function public.batismo_aprovar(op uuid, campus uuid, candidato uuid, versao integer, papel text) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,candidato,versao,papel); v_previa uuid; k genesis_private.batismo_candidatos; v_eu uuid:=genesis_private.connect_pessoa(); autorizado boolean;
begin
  select * into k from genesis_private.batismo_candidatos c where c.candidato_id=candidato and c.campus_id=campus for update;
  autorizado:=k.candidato_id is not null and v_eu is not null and papel=any(genesis_private.batismo_papeis_aprovacao(campus));
  if autorizado is not true then raise exception 'Aprovação indisponível' using errcode='42501'; end if;
  v_previa:=genesis_private.iniciar('batismo_aprovar',op,cmd);
  if v_previa is not null then return v_previa; end if;
  if k.situacao<>'ativo' then raise exception 'Candidatura não está ativa' using errcode='22023'; end if;
  if k.versao<>versao then raise exception 'Registro alterado por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
  if not (genesis_private.batismo_progresso(candidato)->>'completo')::boolean then
    raise exception 'Há aulas obrigatórias pendentes no currículo aplicável' using errcode='22023';
  end if;
  if exists(select 1 from genesis_private.batismo_aprovacoes a where a.candidato_id=candidato and a.pessoa_id=v_eu) then
    raise exception 'Você já aprovou esta candidatura; a mesma pessoa conta uma vez' using errcode='23505';
  end if;
  if genesis_private.batismo_liberado(candidato) then raise exception 'Candidatura já liberada' using errcode='22023'; end if;
  insert into genesis_private.batismo_aprovacoes(candidato_id,pessoa_id,papel,autor) values(candidato,v_eu,papel,genesis_private.ator());
  update genesis_private.batismo_candidatos c set versao=c.versao+1 where c.candidato_id=candidato;
  insert into genesis_private.batismo_historico(candidato_id,evento,dados,autor)
    values(candidato,'aprovacao',jsonb_build_object('papel',papel,'pessoa',v_eu),genesis_private.ator());
  if genesis_private.batismo_liberado(candidato) then
    insert into genesis_private.batismo_historico(candidato_id,evento,dados,autor)
      values(candidato,'liberado',jsonb_build_object('aprovadores',(select jsonb_agg(jsonb_build_object('pessoa',a.pessoa_id,'papel',a.papel,'em',a.aprovado_em) order by a.aprovado_em)
        from genesis_private.batismo_aprovacoes a where a.candidato_id=candidato)),genesis_private.ator());
  end if;
  perform genesis_private.auditar('batismo_aprovar',op,cmd,'batismo_candidato',candidato,campus,null);
  return candidato;
end $$;

-- (6) Seleção para a celebração: só liderança, após aulas e liberação. Desassociar continua possível.
create or replace function public.batismo_candidato_atualizar(op uuid, campus uuid, candidato uuid, versao integer, acao text, dados jsonb) returns uuid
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
    if v_alvo is not null and not ((genesis_private.batismo_progresso(candidato)->>'completo')::boolean and genesis_private.batismo_liberado(candidato)) then
      raise exception 'A seleção para a celebração exige aulas concluídas e duas aprovações' using errcode='22023'; end if;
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

-- Realização: além das regras vigentes, exige liberação (aprovação não equivale à realização).
create or replace function public.batismo_confirmar(op uuid, campus uuid, candidato uuid, versao integer, pastor uuid) returns uuid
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
  if not genesis_private.batismo_liberado(candidato) then
    raise exception 'A liberação exige duas aprovações de pessoas distintas' using errcode='22023';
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

-- (5) Histórico com papel da aprovação; visão própria com aprovações, liberação e realização (mesma fonte da Escola).
create or replace function public.batismo_historico(campus uuid, candidato uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
begin
  if not genesis_private.batismo_lider(campus) or not exists(select 1 from genesis_private.batismo_candidatos k where k.candidato_id=candidato and k.campus_id=campus) then
    raise exception 'Histórico indisponível' using errcode='42501';
  end if;
  return (select coalesce(jsonb_agg(jsonb_build_object('evento',h.evento,'registrado_em',h.registrado_em,
      'autor',(select x.nome from genesis_private.usuarios u join public.pessoas x using(pessoa_id) where u.usuario_id=h.autor),
      'pastor',(select x.nome from public.pessoas x where x.pessoa_id=(h.dados->>'pastor')::uuid),'data',h.dados->>'data','apto',h.dados->'apto',
      'papel',h.dados->>'papel','origem',h.dados->>'origem') order by h.registrado_em),'[]'::jsonb)
    from genesis_private.batismo_historico h where h.candidato_id=candidato);
end $$;

create or replace function public.batismo_minha() returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare v_pessoa uuid:=genesis_private.curso_pessoa(); v_k uuid; v_l jsonb;
begin
  if v_pessoa is null then return '{}'::jsonb; end if;
  select k.candidato_id into v_k from genesis_private.batismo_candidatos k where k.situacao<>'encerrado'
    and (k.pessoa_id=v_pessoa or k.contato_id in (select c.contato_id from genesis_private.connect_contatos c where c.pessoa_id=v_pessoa))
    order by k.criado_em desc limit 1;
  if v_k is not null then v_l:=genesis_private.batismo_linha(v_k); end if;
  return jsonb_build_object('situacao',genesis_private.batismo_situacao(v_pessoa,null),
    'fase',v_l->>'fase','progresso',v_l->'progresso','celebracao',v_l->'celebracao','realizado_em',v_l->'realizado_em',
    'aprovacoes',(select coalesce(jsonb_agg(jsonb_build_object('nome',a->>'nome','papel',a->>'papel','em',a->>'em')),'[]'::jsonb) from jsonb_array_elements(coalesce(v_l->'aprovacoes','[]'::jsonb)) a),
    'liberado',coalesce((v_l->>'liberado')::boolean,false),'liberado_em',v_l->'liberado_em','pastor',v_l->'pastor');
end $$;

-- (4) Central de Alertas única: cada movimentação do histórico gera um alerta ao(s) líder(es) da Escola do Batismo do campus.
-- Sem texto de avaliação de menor; o autor não recebe alerta da própria ação; um alerta por líder e evento (chave = historico_id).
alter table genesis_private.alertas_internos drop constraint alertas_internos_tipo_check;
alter table genesis_private.alertas_internos add constraint alertas_internos_tipo_check check (tipo in ('contribuicao_alterada','zeladoria_estoque_minimo',
  'zeladoria_baixa','zeladoria_inventario','zeladoria_emprestimo','zeladoria_manutencao','zeladoria_ambiente','zeladoria_limpeza_ausencias','batismo'));

create function genesis_private.batismo_alertar() returns trigger
language plpgsql security definer set search_path to '' as $$
declare v_campus uuid; v_nome text; v_autor uuid; v_rotulo text;
begin
  select coalesce(k.campus_id,ce.campus_id), coalesce(x.nome,cc.nome) into v_campus, v_nome
  from (select 1) s
  left join genesis_private.batismo_candidatos k on k.candidato_id=new.candidato_id
  left join public.pessoas x on x.pessoa_id=k.pessoa_id
  left join genesis_private.connect_contatos cc on cc.contato_id=k.contato_id
  left join genesis_private.batismo_celebracoes ce on ce.celebracao_id=new.celebracao_id;
  if v_campus is null then return null; end if;
  select u.pessoa_id into v_autor from genesis_private.usuarios u where u.usuario_id=new.autor;
  v_rotulo:=case new.evento when 'interessado' then 'Nova inscrição' when 'aprovacao' then 'Aprovação registrada' when 'liberado' then 'Liberado para batismo'
    when 'celebracao' then 'Seleção para celebração alterada' when 'curriculo' then 'Versão do currículo alterada' when 'encerrar' then 'Candidatura encerrada'
    when 'batizado' then 'Batismo realizado' when 'menor_avaliado' then 'Avaliação de menor registrada' when 'menor_autorizado' then 'Autorização do responsável'
    when 'menor_autorizacao_revogada' then 'Autorização do responsável revogada' when 'celebracao_cancelada' then 'Celebração cancelada'
    when 'transportado' then 'Registro levado ao Cadastro Único' else 'Movimentação' end;
  insert into genesis_private.alertas_internos(campus_id,pessoa_id,tipo,titulo,dados)
  select distinct v_campus, l.pessoa_id, 'batismo', left('Escola do Batismo · '||v_rotulo||coalesce(' · '||v_nome,''),160),
    jsonb_build_object('historico',new.historico_id,'evento',new.evento,'candidato',new.candidato_id,'celebracao',new.celebracao_id)
  from genesis_private.ministerio_liderancas l
  where l.campus_id=v_campus and l.componente_id=genesis_private.batismo_componente() and l.fim_em is null and l.inicio_em<=statement_timestamp()
    and genesis_private.gc_genesiano(l.pessoa_id,v_campus) and l.pessoa_id is distinct from v_autor
    and not exists(select 1 from genesis_private.alertas_internos a where a.pessoa_id=l.pessoa_id and a.tipo='batismo' and a.dados->>'historico'=new.historico_id::text);
  return null;
end $$;
create trigger batismo_historico_alerta after insert on genesis_private.batismo_historico
  for each row execute function genesis_private.batismo_alertar();

revoke all on function genesis_private.batismo_ficha_aprovada(uuid,uuid),genesis_private.batismo_papeis_aprovacao(uuid),
  genesis_private.batismo_liberado(uuid),genesis_private.batismo_alertar() from public,anon,authenticated;
revoke all on function public.batismo_aprovar(uuid,uuid,uuid,integer,text) from public,anon;
grant execute on function public.batismo_aprovar(uuid,uuid,uuid,integer,text) to authenticated;
