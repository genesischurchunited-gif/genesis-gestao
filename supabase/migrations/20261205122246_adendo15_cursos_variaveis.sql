-- Correção (detectada por supabase/tests/adendo15_cursos.sql): variáveis declaradas não podem ser qualificadas pelo nome da função
-- (42P01). Renomeia as variáveis locais de curso_salvar, curso_aula_salvar e curso_atuacao_definir; comportamento e assinatura inalterados.
create or replace function public.curso_salvar(op uuid, campus uuid, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare id uuid:=nullif(dados->>'curso_id','')::uuid; atual genesis_private.cursos; componente uuid; cmd jsonb:=jsonb_build_array(campus,dados); previa uuid;
  nome_curso text:=btrim(coalesce(dados->>'titulo','')); texto text:=btrim(coalesce(dados->>'descricao',''));
begin
  if id is null then componente:=nullif(dados->>'componente_id','')::uuid;
  else select * into atual from genesis_private.cursos c where c.curso_id=id; componente:=atual.componente_id; end if;
  if componente is null or not genesis_private.curso_lider(campus,componente) then raise exception 'Curso indisponível' using errcode='42501'; end if;
  if char_length(nome_curso) not between 3 and 120 or char_length(texto)>2000 then raise exception 'Informe um título entre 3 e 120 caracteres' using errcode='22023'; end if;
  previa:=genesis_private.iniciar('curso_salvar',op,cmd);
  if previa is not null then return previa; end if;
  if atual.curso_id is null then
    insert into genesis_private.cursos(componente_id,titulo,descricao,permite_reposicao,criado_por)
      values(componente,nome_curso,texto,coalesce((dados->>'permite_reposicao')::boolean,false),genesis_private.ator()) returning curso_id into id;
    insert into genesis_private.curso_historico(curso_id,evento,depois,autor) values(id,'curso_criado',jsonb_build_object('titulo',nome_curso),genesis_private.ator());
  else
    if atual.versao<>coalesce((dados->>'versao')::int,-1) then raise exception 'O curso foi alterado por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
    update genesis_private.cursos c set titulo=nome_curso,descricao=texto,
      permite_reposicao=coalesce((dados->>'permite_reposicao')::boolean,c.permite_reposicao),ativo=coalesce((dados->>'ativo')::boolean,c.ativo),versao=c.versao+1
      where c.curso_id=id;
    insert into genesis_private.curso_historico(curso_id,evento,antes,depois,autor) values(id,'curso_alterado',
      jsonb_build_object('titulo',atual.titulo,'descricao',atual.descricao,'permite_reposicao',atual.permite_reposicao,'ativo',atual.ativo),
      jsonb_build_object('titulo',nome_curso,'descricao',texto,'permite_reposicao',coalesce((dados->>'permite_reposicao')::boolean,atual.permite_reposicao),'ativo',coalesce((dados->>'ativo')::boolean,atual.ativo)),
      genesis_private.ator());
  end if;
  perform genesis_private.auditar('curso_salvar',op,cmd,'curso',id,campus,null);
  return id;
exception when unique_violation then raise exception 'Já existe um curso com este título neste ministério' using errcode='23505';
end $$;

create or replace function public.curso_aula_salvar(op uuid, campus uuid, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare id uuid:=nullif(dados->>'aula_id','')::uuid; edicao uuid; e genesis_private.curso_edicoes; au genesis_private.curso_aulas; c genesis_private.cursos;
  cmd jsonb:=jsonb_build_array(campus,dados); previa uuid; tipo uuid; fuso_campus text; ini timestamp; fim timestamp; atividade uuid;
  vis text:=coalesce(nullif(dados->>'visibilidade',''),'campus'); nome_aula text:=btrim(coalesce(dados->>'titulo','')); posicao int; antes jsonb;
begin
  if id is not null then
    select * into au from genesis_private.curso_aulas a where a.aula_id=id for update;
    edicao:=au.edicao_id;
  else edicao:=nullif(dados->>'edicao_id','')::uuid; end if;
  select * into e from genesis_private.curso_edicoes k where k.edicao_id=edicao and k.campus_id=campus;
  if e.edicao_id is null or coalesce(genesis_private.curso_papel(edicao),'') not in ('lider','coordenacao') then raise exception 'Aula indisponível' using errcode='42501'; end if;
  if e.situacao in ('concluida','cancelada') or au.removida_em is not null then raise exception 'Turma ou aula encerrada' using errcode='22023'; end if;
  posicao:=coalesce(nullif(dados->>'ordem','')::int,au.ordem,(select coalesce(max(a.ordem),0)+1 from genesis_private.curso_aulas a where a.edicao_id=edicao));
  if char_length(nome_aula) not between 2 and 140 or posicao not between 1 and 200 or vis not in ('gestao','liderancas','campus')
    or char_length(coalesce(dados->>'local',''))>160 then
    raise exception 'Informe título, ordem, local e visibilidade válidos' using errcode='22023';
  end if;
  if (coalesce(dados->>'inicio','')='')<>(coalesce(dados->>'fim','')='') then raise exception 'Informe início e fim' using errcode='22023'; end if;
  previa:=genesis_private.iniciar('curso_aula_salvar',op,cmd);
  if previa is not null then return previa; end if;
  select * into strict c from genesis_private.cursos k where k.curso_id=e.curso_id;
  select k.fuso_iana into strict fuso_campus from public.campus k where k.campus_id=campus;
  if coalesce(dados->>'inicio','')<>'' then
    if dados->>'inicio' !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}$' or dados->>'fim' !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}$' then
      raise exception 'Data e horário inválidos' using errcode='22023';
    end if;
    ini:=(dados->>'inicio')::timestamp; fim:=(dados->>'fim')::timestamp;
    if (ini at time zone fuso_campus) at time zone fuso_campus<>ini or (fim at time zone fuso_campus) at time zone fuso_campus<>fim
      or fim<=ini or fim-ini>interval '12 hours' then
      raise exception 'Selecione um horário válido no fuso do campus' using errcode='22023';
    end if;
  end if;
  if id is not null and exists(select 1 from genesis_private.curso_presencas p where p.aula_id=id) then
    if ini is not null and ini is distinct from (select a.inicio_local from genesis_private.agenda_atividades a where a.atividade_id=au.atividade_id) then
      raise exception 'Aula com presenças registradas não pode mudar de data' using errcode='22023';
    end if;
  end if;
  if id is not null then
    if au.versao<>coalesce((dados->>'versao')::int,-1) then raise exception 'A aula foi alterada por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
    antes:=genesis_private.curso_aula_json(au);
  end if;
  atividade:=au.atividade_id;
  if ini is not null then
    if atividade is null then
      select t.tipo_id into tipo from genesis_private.agenda_tipos t where t.campus_id=campus and t.referencia='formacao' and t.ativo;
      if tipo is null then raise exception 'Tipo Formação inativo na Agenda deste campus' using errcode='22023'; end if;
      insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,fuso,frequencia,intervalo,estado,visibilidade,autor)
        values(campus,tipo,left(c.titulo||' · '||e.identificacao||' · '||nome_aula,140),left(btrim(coalesce(dados->>'local','')),1500),'presencial',ini,fim,fuso_campus,'unica',1,'confirmada',vis,genesis_private.ator())
        returning atividade_id into atividade;
      perform genesis_private.auditar('agenda_criar_atividade',op,cmd,'agenda_atividade',atividade,campus,null);
    else
      update genesis_private.agenda_atividades a set titulo=left(c.titulo||' · '||e.identificacao||' · '||nome_aula,140),descricao=left(btrim(coalesce(dados->>'local','')),1500),
        inicio_local=ini,fim_local=fim,visibilidade=vis,estado=case when a.estado='cancelada' then 'confirmada' else a.estado end
        where a.atividade_id=atividade;
    end if;
  end if;
  if id is null then
    insert into genesis_private.curso_aulas(edicao_id,ordem,titulo,local,atividade_id) values(edicao,posicao,nome_aula,btrim(coalesce(dados->>'local','')),atividade) returning aula_id into id;
  else
    update genesis_private.curso_aulas a set ordem=posicao,titulo=nome_aula,local=btrim(coalesce(dados->>'local','')),
      atividade_id=atividade,versao=a.versao+1 where a.aula_id=id;
  end if;
  select * into au from genesis_private.curso_aulas a where a.aula_id=id;
  insert into genesis_private.curso_historico(edicao_id,curso_id,evento,antes,depois,autor)
    values(edicao,e.curso_id,case when antes is null then 'aula_criada' else 'aula_alterada' end,antes,genesis_private.curso_aula_json(au),genesis_private.ator());
  perform genesis_private.auditar('curso_aula_salvar',op,cmd,'curso_aula',id,campus,null);
  return id;
end $$;

create or replace function public.curso_atuacao_definir(op uuid, campus uuid, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare e genesis_private.curso_edicoes; papel text; tipo_atuacao text:=dados->>'funcao'; pessoa uuid:=nullif(dados->>'pessoa_id','')::uuid;
  aula uuid:=nullif(dados->>'aula_id','')::uuid; ativo boolean:=coalesce((dados->>'ativo')::boolean,true); id uuid; cmd jsonb:=jsonb_build_array(campus,dados); previa uuid;
begin
  select * into e from genesis_private.curso_edicoes k where k.edicao_id=nullif(dados->>'edicao_id','')::uuid and k.campus_id=campus for update;
  papel:=genesis_private.curso_papel(e.edicao_id);
  if e.edicao_id is null or coalesce(papel,'') not in ('lider','coordenacao')
    or (tipo_atuacao in ('coordenador','adjunto') and papel<>'lider') then raise exception 'Atuação indisponível' using errcode='42501'; end if;
  if tipo_atuacao is null or tipo_atuacao not in ('coordenador','adjunto','professor','monitor') or pessoa is null
    or ((tipo_atuacao in ('coordenador','adjunto'))<>(aula is null))
    or (aula is not null and not exists(select 1 from genesis_private.curso_aulas a where a.aula_id=aula and a.edicao_id=e.edicao_id and a.removida_em is null)) then
    raise exception 'Escolha uma atuação válida' using errcode='22023';
  end if;
  if e.situacao='cancelada' then raise exception 'Turma cancelada' using errcode='22023'; end if;
  previa:=genesis_private.iniciar('curso_atuacao_definir',op,cmd);
  if previa is not null then return previa; end if;
  if ativo then
    if not genesis_private.gc_genesiano(pessoa,campus) then raise exception 'A pessoa precisa ser genesiana com vínculo ativo neste campus' using errcode='42501'; end if;
    if tipo_atuacao in ('coordenador','adjunto') and exists(select 1 from genesis_private.curso_atuacoes t where t.edicao_id=e.edicao_id and t.aula_id is null
      and t.removido_em is null and t.pessoa_id=pessoa) then
      raise exception 'Coordenador e coordenador adjunto devem ser pessoas distintas' using errcode='22023';
    end if;
    insert into genesis_private.curso_atuacoes(edicao_id,aula_id,pessoa_id,funcao,designado_por)
      values(e.edicao_id,aula,pessoa,tipo_atuacao,genesis_private.ator()) returning atuacao_id into id;
  else
    update genesis_private.curso_atuacoes t set removido_em=statement_timestamp(),removido_por=genesis_private.ator()
      where t.edicao_id=e.edicao_id and t.pessoa_id=pessoa and t.funcao=tipo_atuacao and t.aula_id is not distinct from aula and t.removido_em is null
      returning atuacao_id into id;
    if id is null then raise exception 'Atuação ativa não encontrada' using errcode='22023'; end if;
  end if;
  insert into genesis_private.curso_historico(edicao_id,curso_id,evento,depois,autor) values(e.edicao_id,e.curso_id,
    case when ativo then 'atuacao_designada' else 'atuacao_removida' end,jsonb_build_object('pessoa_id',pessoa,'funcao',tipo_atuacao,'aula_id',aula),genesis_private.ator());
  perform genesis_private.auditar('curso_atuacao_definir',op,cmd,'curso_atuacao',id,campus,null);
  return id;
exception when unique_violation then raise exception 'Atuação já designada' using errcode='23505';
end $$;
