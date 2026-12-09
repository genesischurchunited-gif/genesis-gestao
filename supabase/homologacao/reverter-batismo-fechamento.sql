-- Reversão de DIR-BATISMO-FECHAMENTO-20261209 (migração 20261209190000_batismo_fechamento).
-- Restaura as funções da Etapa 06 (rc.9) e de Cursos, remove aprovações, alertas por gatilho e helpers novos.
-- Aprovações gravadas são descartadas com a tabela: exporte-as antes, se for preciso preservar a evidência.
-- Inscrições com origem 'secretaria' passam a 'lideranca' antes de restaurar a restrição antiga.
begin;
drop trigger if exists batismo_historico_alerta on genesis_private.batismo_historico;
drop function if exists genesis_private.batismo_alertar();
drop function if exists public.batismo_aprovar(uuid,uuid,uuid,integer,text);
create or replace function genesis_private.batismo_linha(p_candidato uuid) returns jsonb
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
create or replace function public.batismo_contexto(campus uuid) returns jsonb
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
create or replace function public.batismo_painel(campus uuid) returns jsonb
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
create or replace function public.batismo_candidato_definir(op uuid, campus uuid, dados jsonb) returns uuid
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
create or replace function public.batismo_historico(campus uuid, candidato uuid) returns jsonb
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
    'fase',v_l->>'fase','progresso',v_l->'progresso','celebracao',v_l->'celebracao','realizado_em',v_l->'realizado_em');
end $$;
create or replace function public.curso_inscrever(op uuid, campus uuid, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare e genesis_private.curso_edicoes; eu uuid:=genesis_private.curso_pessoa(); papel text; pessoa uuid:=nullif(dados->>'pessoa_id','')::uuid;
  contato uuid:=nullif(dados->>'contato_id','')::uuid; fone text:=regexp_replace(coalesce(dados->>'telefone',''),'[^0-9]','','g');
  origem text; id uuid; cmd jsonb:=jsonb_build_array(campus,dados); previa uuid; ativos int; genesiano boolean;
begin
  if eu is null or num_nonnulls(pessoa,contato)<>1 then raise exception 'Inscrição indisponível' using errcode='42501'; end if;
  -- Bloqueio da turma: vagas e situação são validadas atomicamente.
  select * into e from genesis_private.curso_edicoes k where k.edicao_id=nullif(dados->>'edicao_id','')::uuid and k.campus_id=campus for update;
  if e.edicao_id is null then raise exception 'Inscrição indisponível' using errcode='42501'; end if;
  papel:=genesis_private.curso_papel(e.edicao_id);
  if pessoa=eu and contato is null then origem:='proprio';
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
  perform genesis_private.auditar('curso_inscrever',op,cmd,'curso_inscricao',id,campus,null);
  return id;
exception when unique_violation then raise exception 'Inscrição já registrada nesta turma' using errcode='23505';
end $$;
drop function if exists genesis_private.batismo_liberado(uuid);
drop table if exists genesis_private.batismo_aprovacoes;
drop function if exists genesis_private.batismo_papeis_aprovacao(uuid);
drop function if exists genesis_private.batismo_ficha_aprovada(uuid,uuid);
update genesis_private.curso_inscricoes set origem='lideranca' where origem='secretaria';
alter table genesis_private.curso_inscricoes drop constraint curso_inscricoes_origem_check;
alter table genesis_private.curso_inscricoes add constraint curso_inscricoes_origem_check check (origem in ('proprio','lideranca'));
delete from genesis_private.alertas_internos where tipo='batismo';
alter table genesis_private.alertas_internos drop constraint alertas_internos_tipo_check;
alter table genesis_private.alertas_internos add constraint alertas_internos_tipo_check check (tipo in ('contribuicao_alterada','zeladoria_estoque_minimo',
  'zeladoria_baixa','zeladoria_inventario','zeladoria_emprestimo','zeladoria_manutencao','zeladoria_ambiente','zeladoria_limpeza_ausencias'));
commit;
