-- DIR-BATISMO-FECHAMENTO-20261209 · A15-18 a A15-21 · teste integrado em homologação, dados fictícios, rollback por exceção.
-- Cobre: ficha aprovada (1), inscrição própria ou pela Secretaria (1), duas aprovações de pessoas distintas (3),
-- alertas ao líder da Escola do Batismo (4), fonte única da decisão (5), seleção manual depois da liberação (6).
set plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; comp uuid; fuso text; conta uuid; sessao uuid; pessoa uuid; usuario uuid; campus_alvo uuid;
  pessoas uuid[]:='{}'; usuarios uuid[]:='{}'; claims text[]:='{}';
  curso uuid; t1 uuid; a1 uuid; i5 uuid; cand5 uuid; cand9 uuid; cel uuid; v integer; painel jsonb; minha jsonb; n integer; linha jsonb;
begin
  select campus_id,fuso_iana into strict b,fuso from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  select componente_id into strict comp from public.componentes_institucionais where codigo='batismo';
  assert not has_function_privilege('anon','public.batismo_aprovar(uuid,uuid,uuid,integer,text)','execute');
  assert has_function_privilege('authenticated','public.batismo_aprovar(uuid,uuid,uuid,integer,text)','execute');
  assert not has_table_privilege('authenticated','genesis_private.batismo_aprovacoes','select');

  -- 1 admin Bahia, 2 líder do Batismo, 3 pastor, 4 Secretaria, 5 Genesiano G, 6 Genesiano com ficha pendente (sem Cadastro Único),
  -- 7 pastor do Rio, 8 líder do Batismo e pastor (dois papéis, conta uma vez), 9 Genesiano Q (aulas pendentes).
  for i in 1..9 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid(); campus_alvo:=case when i=7 then r else b end;
    insert into auth.users(id,email,email_confirmed_at) values(conta,'batf-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia BATF '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,campus_alvo,now()-interval '1 day');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,campus_alvo,1);
    if i<>6 then
      insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,registrado_por) values(pessoa,'1990-01-01',usuario);
    end if;
    pessoas:=array_append(pessoas,pessoa); usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id)
    select usuarios[i],'campus',case when i=7 then r else b end,case when i=1 then 'admin_campus' else 'visualizador' end,usuarios[1]
    from unnest(array[1,2,3,4,7,8]) i;
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor) values
    (b,comp,pessoas[2],usuarios[1]),(b,comp,pessoas[8],usuarios[1]);
  insert into genesis_private.pastoral_equipe(campus_id,pessoa_id,papel,autor) values
    (b,pessoas[3],'pastor',usuarios[1]),(r,pessoas[7],'pastor',usuarios[1]),(b,pessoas[8],'pastor',usuarios[1]);
  insert into genesis_private.ministerio_vinculos(campus_id,componente_id,pessoa_id,autor,concordancia_registrada,alinhamento_pastoral)
    select b,c.componente_id,pessoas[4],usuarios[1],true,true from public.componentes_institucionais c where c.codigo='secretaria';
  insert into genesis_private.cursos(componente_id,titulo,criado_por) values(comp,'Escola do Batismo fictícia BATF',usuarios[2]) returning curso_id into curso;
  insert into genesis_private.curso_edicoes(curso_id,campus_id,identificacao,limite,situacao,criado_por,publico)
    values(curso,b,'Turma BATF',30,'aberta',usuarios[2],'externo') returning edicao_id into t1;
  insert into genesis_private.curso_aulas(edicao_id,ordem,titulo) values(t1,1,'Aula única') returning aula_id into a1;

  execute 'set local role authenticated';
  -- Liderança define o currículo e cria a celebração antes de qualquer liberação (6: a celebração pode existir antes).
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  perform public.batismo_curriculo_definir(gen_random_uuid(),b,curso,t1);
  cel:=public.batismo_celebracao_salvar(gen_random_uuid(),b,jsonb_build_object('inicio',to_char((now() at time zone fuso)+interval '3 days','YYYY-MM-DD"T"HH24:MI'),
    'fim',to_char((now() at time zone fuso)+interval '3 days 2 hours','YYYY-MM-DD"T"HH24:MI'),'local','Templo Fictício','pastores',jsonb_build_array(pessoas[3]))));
  -- (1) Líder não inscreve; inscrição pela turma do Batismo exige o próprio Genesiano ou a Secretaria.
  begin perform public.curso_inscrever(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'pessoa_id',pessoas[5],'telefone','75999990005'));
    raise exception 'Líder inscreveu na turma do Batismo'; exception when insufficient_privilege then null; end;

  -- Genesiano G inscreve-se pela turma: a candidatura nasce com origem própria.
  perform set_config('request.jwt.claims',claims[5],true);
  i5:=public.curso_inscrever(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'pessoa_id',pessoas[5],'telefone','75999990005'));
  begin perform public.curso_inscrever(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'pessoa_id',pessoas[6],'telefone','75999990006'));
    raise exception 'Genesiano inscreveu terceiro'; exception when insufficient_privilege then null; end;
  -- Ficha pendente: nem a própria pessoa nem a Secretaria inscrevem.
  perform set_config('request.jwt.claims',claims[6],true);
  begin perform public.curso_inscrever(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'pessoa_id',pessoas[6],'telefone','75999990006'));
    raise exception 'Ficha pendente inscrita (própria)'; exception when invalid_parameter_value then null; end;
  perform set_config('request.jwt.claims',claims[4],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.curso_inscrever(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'pessoa_id',pessoas[6],'telefone','75999990006'));
    raise exception 'Ficha pendente inscrita (Secretaria, turma)'; exception when invalid_parameter_value then null; end;
  begin perform public.batismo_candidato_definir(gen_random_uuid(),b,jsonb_build_object('pessoa_id',pessoas[6],'curso_id',curso));
    raise exception 'Ficha pendente inscrita (Secretaria)'; exception when invalid_parameter_value then null; end;
  -- Secretaria inscreve Q (ficha aprovada).
  cand9:=public.batismo_candidato_definir(gen_random_uuid(),b,jsonb_build_object('pessoa_id',pessoas[9],'curso_id',curso));

  execute 'reset role';
  select k.candidato_id into strict cand5 from genesis_private.batismo_candidatos k where k.pessoa_id=pessoas[5] and k.situacao='ativo';
  assert exists(select 1 from genesis_private.batismo_historico h where h.candidato_id=cand5 and h.evento='interessado' and h.dados->>'origem'='proprio'), 'origem própria';
  assert exists(select 1 from genesis_private.batismo_historico h where h.candidato_id=cand9 and h.evento='interessado' and h.dados->>'origem'='secretaria'), 'origem Secretaria';
  assert (select origem from genesis_private.curso_inscricoes where inscricao_id=i5)='proprio';
  -- (4) Alerta único a cada líder (2 e 8) pela inscrição de G.
  assert (select count(*) from genesis_private.alertas_internos a where a.tipo='batismo' and a.dados->>'candidato'=cand5::text and a.dados->>'evento'='interessado'
    and a.pessoa_id in (pessoas[2],pessoas[8]))=2, 'alerta de inscrição aos dois líderes';
  select versao into v from genesis_private.batismo_candidatos where candidato_id=cand5;
  execute 'set local role authenticated';

  -- (3) Aprovação exige aulas concluídas.
  perform set_config('request.jwt.claims',claims[3],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.batismo_aprovar(gen_random_uuid(),b,cand5,v,'pastor'); raise exception 'Aprovado com aulas pendentes'; exception when invalid_parameter_value then null; end;
  execute 'reset role';
  insert into genesis_private.curso_presencas(aula_id,inscricao_id,pessoa_id,reposicao,registrado_por) values(a1,i5,pessoas[5],false,usuarios[2]);
  execute 'set local role authenticated';
  -- Papel não exercido e campus alheio são recusados.
  begin perform public.batismo_aprovar(gen_random_uuid(),b,cand5,v,'lider'); raise exception 'Pastor aprovou como líder'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[7],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert public.batismo_contexto(b)='{}'::jsonb, 'pastor do Rio sem contexto na Bahia';
  begin perform public.batismo_aprovar(gen_random_uuid(),b,cand5,v,'pastor'); raise exception 'Pastor do Rio aprovou na Bahia'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[4],true);
  begin perform public.batismo_aprovar(gen_random_uuid(),b,cand5,v,'pastor'); raise exception 'Secretaria aprovou como pastor'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[5],true);
  begin perform public.batismo_aprovar(gen_random_uuid(),b,cand5,v,'lider'); raise exception 'Candidato aprovou a si'; exception when insufficient_privilege then null; end;

  -- Aprovador sem liderança vê só quem concluiu as aulas, sem telefone; não seleciona.
  perform set_config('request.jwt.claims',claims[3],true);
  assert public.batismo_contexto(b)->>'papel'='aprovador' and public.batismo_contexto(b)->'aprovacao' ? 'pastor', 'contexto do aprovador';
  painel:=public.batismo_painel(b);
  assert exists(select 1 from jsonb_array_elements(painel->'pessoas') e where (e->>'candidato_id')::uuid=cand5 and e->>'fase'='apto'), 'aprovador vê G';
  assert not exists(select 1 from jsonb_array_elements(painel->'pessoas') e where (e->>'candidato_id')::uuid=cand9), 'aprovador não vê Q (aulas pendentes)';
  assert painel::text not like '%75999990005%', 'aprovador sem telefone';
  begin perform public.batismo_candidato_atualizar(gen_random_uuid(),b,cand5,v,'celebracao',jsonb_build_object('celebracao_id',cel));
    raise exception 'Aprovador selecionou'; exception when insufficient_privilege then null; end;

  -- A mesma pessoa conta uma vez, mesmo com dois papéis (líder e pastor).
  perform set_config('request.jwt.claims',claims[8],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert public.batismo_contexto(b)->'aprovacao' ? 'lider' and public.batismo_contexto(b)->'aprovacao' ? 'pastor', 'dois papéis';
  perform public.batismo_aprovar(gen_random_uuid(),b,cand5,v,'lider');
  begin perform public.batismo_aprovar(gen_random_uuid(),b,cand5,v+1,'pastor'); raise exception 'Mesma pessoa aprovou duas vezes'; exception when unique_violation then null; end;
  begin perform public.batismo_aprovar(gen_random_uuid(),b,cand5,v,'pastor'); raise exception 'Versão antiga aceita'; exception when serialization_failure then null; end;
  painel:=public.batismo_painel(b);
  select e into linha from jsonb_array_elements(painel->'pessoas') e where (e->>'candidato_id')::uuid=cand5;
  assert not (linha->>'liberado')::boolean and linha->>'fase'='apto' and jsonb_array_length(linha->'aprovacoes')=1, 'uma aprovação não libera: '||linha;
  -- (6) Seleção antes da liberação: recusada.
  begin perform public.batismo_candidato_atualizar(gen_random_uuid(),b,cand5,v+1,'celebracao',jsonb_build_object('celebracao_id',cel));
    raise exception 'Selecionado com uma aprovação'; exception when invalid_parameter_value then null; end;

  -- Segunda pessoa distinta (pastor 3) libera; terceira aprovação é recusada.
  perform set_config('request.jwt.claims',claims[3],true);
  perform public.batismo_aprovar(gen_random_uuid(),b,cand5,v+1,'pastor');
  perform set_config('request.jwt.claims',claims[4],true);
  begin perform public.batismo_aprovar(gen_random_uuid(),b,cand5,v+2,'secretaria'); raise exception 'Aprovação após liberação'; exception when invalid_parameter_value then null; end;

  -- (5) Fonte única: Escola e visão própria mostram as mesmas aprovações, datas e responsáveis.
  perform set_config('request.jwt.claims',claims[2],true);
  painel:=public.batismo_painel(b);
  select e into linha from jsonb_array_elements(painel->'pessoas') e where (e->>'candidato_id')::uuid=cand5;
  assert (linha->>'liberado')::boolean and linha->>'fase'='liberado' and linha->>'liberado_em' is not null
    and jsonb_array_length(linha->'aprovacoes')=2
    and exists(select 1 from jsonb_array_elements(linha->'aprovacoes') a where a->>'papel'='lider' and a->>'nome'='Pessoa fictícia BATF 8')
    and exists(select 1 from jsonb_array_elements(linha->'aprovacoes') a where a->>'papel'='pastor' and a->>'nome'='Pessoa fictícia BATF 3'), 'liberado na Escola: '||linha;
  assert (painel->>'completo')::boolean, 'líder vê o painel completo';
  -- Aprovação não é realização: nenhum registro de batismo foi criado.
  execute 'reset role';
  assert not exists(select 1 from genesis_private.batismos x where x.pessoa_id=pessoas[5]), 'aprovação não realiza batismo';
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[5],true);
  minha:=public.batismo_minha();
  assert (minha->>'liberado')::boolean and minha->>'fase'='liberado' and jsonb_array_length(minha->'aprovacoes')=2
    and minha->>'liberado_em'=linha->>'liberado_em', 'Meu batismo com a mesma decisão: '||minha;
  assert exists(select 1 from jsonb_array_elements(public.jornada_minha()->'ramos') rr, jsonb_array_elements(rr->'etapas') e
    where rr->>'nome'='Escola do Batismo' and e->>'etapa'='Liberação por duas aprovações' and e->>'situacao'='realizada'), 'Jornada com liberação';

  -- (6) Seleção manual pela liderança, depois da liberação.
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.batismo_candidato_atualizar(gen_random_uuid(),b,cand5,v+2,'celebracao',jsonb_build_object('celebracao_id',cel));
  assert exists(select 1 from jsonb_array_elements(public.batismo_painel(b)->'pessoas') e where (e->>'candidato_id')::uuid=cand5 and e->>'fase'='agendado'), 'agendado';
  assert exists(select 1 from jsonb_array_elements(public.batismo_historico(b,cand5)) h where h->>'evento'='aprovacao' and h->>'papel'='pastor')
    and exists(select 1 from jsonb_array_elements(public.batismo_historico(b,cand5)) h where h->>'evento'='liberado'), 'histórico da decisão';

  -- (4) Alertas: o líder 8 não recebe alerta da própria aprovação; recebe a do pastor e a liberação. Um alerta por líder e evento.
  execute 'reset role';
  assert not exists(select 1 from genesis_private.alertas_internos a join genesis_private.batismo_historico h on h.historico_id::text=a.dados->>'historico'
    where a.pessoa_id=pessoas[8] and h.autor=usuarios[8]), 'autor sem alerta da própria ação';
  assert (select count(*) from genesis_private.alertas_internos a where a.pessoa_id=pessoas[8] and a.dados->>'candidato'=cand5::text and a.dados->>'evento' in ('aprovacao','liberado'))=2, 'alertas do líder 8';
  assert (select count(*) from genesis_private.alertas_internos a where a.pessoa_id=pessoas[2] and a.dados->>'candidato'=cand5::text and a.dados->>'evento' in ('aprovacao','liberado'))=3, 'alertas do líder 2';
  assert not exists(select 1 from genesis_private.alertas_internos a where a.tipo='batismo' and a.pessoa_id=any(pessoas)
    group by a.pessoa_id,a.dados->>'historico' having count(*)>1), 'deduplicação';
  assert not exists(select 1 from genesis_private.alertas_internos a where a.tipo='batismo' and a.pessoa_id in (pessoas[3],pessoas[4],pessoas[5],pessoas[7])), 'só líderes recebem';
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[2],true);
  assert exists(select 1 from jsonb_array_elements(public.alertas_meus()) a where a->>'tipo'='batismo' and a->>'titulo' like 'Escola do Batismo · Liberado para batismo%'), 'Central de Alertas do líder';

  execute 'reset role';
  select count(*) into n from genesis_private.eventos_auditoria e where e.ator_usuario_id=any(usuarios) and e.acao='batismo_aprovar';
  assert n=2, 'auditoria das aprovações: '||n;
end
$test$;
