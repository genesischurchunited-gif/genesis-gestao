-- A15-12, A15-13, A15-14 · Motor de Cursos: liderança ministerial, catálogo, turma sugerida, importação versionada,
-- aulas na Agenda, atuações (designação × efetiva), inscrição própria e pela coordenação, celular obrigatório,
-- público genesiano × externo, lotação, presença por aula sem dupla contagem, reposição e isolamento entre campi.
-- Dados fictícios; tudo dentro de transação com ROLLBACK.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; trilha uuid; batismo uuid; fuso text; conta uuid; sessao uuid; pessoa uuid; usuario uuid; campus_alvo uuid;
  pessoas uuid[]:='{}'; usuarios uuid[]:='{}'; claims text[]:='{}';
  ctx jsonb; det jsonb; meus jsonb; sug jsonb; cand jsonb; curso uuid; curso2 uuid; t1 uuid; t2 uuid; a1 uuid; a2 uuid; a3 uuid;
  i5 uuid; i6 uuid; i9 uuid; ic uuid; contato uuid; atuacao uuid; v integer; op uuid; n integer;
  passado text; passado_fim text; futuro text; futuro_fim text;
begin
  select campus_id,fuso_iana into strict b,fuso from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  -- Motor genérico de Cursos em ministério sem regra própria (a Trilha exige ficha aprovada: DIR-TRILHA-FECHAMENTO, teste trilha_fechamento).
  select componente_id into strict trilha from public.componentes_institucionais where codigo='escola';
  select componente_id into strict batismo from public.componentes_institucionais where codigo='batismo';
  passado:=to_char((now() at time zone fuso)-interval '2 hours','YYYY-MM-DD"T"HH24:MI');
  passado_fim:=to_char((now() at time zone fuso)-interval '1 hour','YYYY-MM-DD"T"HH24:MI');
  futuro:=to_char((now() at time zone fuso)+interval '3 days','YYYY-MM-DD"T"HH24:MI');
  futuro_fim:=to_char((now() at time zone fuso)+interval '3 days 2 hours','YYYY-MM-DD"T"HH24:MI');
  assert not has_table_privilege('authenticated','genesis_private.cursos','select');
  assert not has_table_privilege('authenticated','genesis_private.curso_inscricoes','select');
  assert not has_function_privilege('anon','public.curso_inscrever(uuid,uuid,jsonb)','execute');
  assert not has_function_privilege('anon','public.cursos_meus()','execute');
  assert not has_function_privilege('anon','public.curso_inscrever_proprio(uuid,uuid,uuid,text)','execute');
  assert not has_function_privilege('authenticated','genesis_private.curso_papel(uuid)','execute');

  -- 1 admin Bahia, 2 líder da Trilha, 3 coordenador, 4 professor/monitor, 5 e 6 genesianos, 7 admin Rio, 8 genesiano Rio, 9 adjunto.
  for i in 1..9 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid(); campus_alvo:=case when i in (7,8) then r else b end;
    insert into auth.users(id,email,email_confirmed_at) values(conta,'cur-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia CUR '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,campus_alvo,now()-interval '1 day');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,campus_alvo,1);
    pessoas:=array_append(pessoas,pessoa); usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id)
    select usuarios[i],'campus',case when i in (7,8) then r else b end,case when i in (1,7) then 'admin_campus' else 'visualizador' end,usuarios[1]
    from generate_series(1,9) i;
  insert into genesis_private.connect_contatos(campus_id,nome,sexo,nascimento,telefone,cidade,bairro,classificacao,intencao)
    values(b,'Contato Fictício CUR','feminino','1995-05-05','75988887777','Feira de Santana','Centro','visitante','integrar') returning contato_id into contato;
  execute 'set local role authenticated';

  -- Sem liderança ministerial: contexto vazio e curso recusado no servidor.
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert public.cursos_contexto(b)='{}'::jsonb, 'sem liderança não há contexto';
  begin perform public.curso_salvar(gen_random_uuid(),b,jsonb_build_object('componente_id',trilha,'titulo','Trilha fictícia'));
    raise exception 'Curso criado sem liderança'; exception when insufficient_privilege then null; end;

  -- Designação: admin de outro campus recusado; autodesignação recusada; admin do campus designa.
  perform set_config('request.jwt.claims',claims[7],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.ministerio_lideranca_definir(gen_random_uuid(),b,trilha,pessoas[2],true);
    raise exception 'Admin do Rio designou na Bahia'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.ministerio_lideranca_definir(gen_random_uuid(),b,trilha,pessoas[1],true);
    raise exception 'Autodesignação aceita'; exception when insufficient_privilege then null; end;
  begin perform public.ministerio_lideranca_definir(gen_random_uuid(),b,trilha,pessoas[8],true);
    raise exception 'Genesiano de outro campus designado'; exception when insufficient_privilege then null; end;
  perform public.ministerio_lideranca_definir(gen_random_uuid(),b,trilha,pessoas[2],true);
  ctx:=public.cursos_contexto(b);
  assert exists(select 1 from jsonb_array_elements(ctx->'componentes') x where (x->>'componente_id')::uuid=trilha
    and (x->>'designa')::boolean and x->'liderancas' @> jsonb_build_array(jsonb_build_object('pessoa_id',pessoas[2]))), 'designação visível';
  begin perform public.curso_salvar(gen_random_uuid(),b,jsonb_build_object('componente_id',trilha,'titulo','Curso do admin'));
    raise exception 'Admin sem liderança criou curso'; exception when insufficient_privilege then null; end;

  -- Líder cria curso (idempotente), não cria em ministério que não lidera; turma sugerida a partir da última persistida.
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.curso_salvar(gen_random_uuid(),b,jsonb_build_object('componente_id',batismo,'titulo','Batismo fictício'));
    raise exception 'Curso criado em ministério alheio'; exception when insufficient_privilege then null; end;
  op:=gen_random_uuid();
  curso:=public.curso_salvar(op,b,jsonb_build_object('componente_id',trilha,'titulo','Trilha fictícia','descricao','Três aulas','permite_reposicao',true));
  assert public.curso_salvar(op,b,jsonb_build_object('componente_id',trilha,'titulo','Trilha fictícia','descricao','Três aulas','permite_reposicao',true))=curso, 'idempotência';
  begin perform public.curso_salvar(gen_random_uuid(),b,jsonb_build_object('componente_id',trilha,'titulo','TRILHA FICTÍCIA '));
    raise exception 'Título duplicado aceito'; exception when unique_violation then null; end;
  curso2:=public.curso_salvar(gen_random_uuid(),b,jsonb_build_object('componente_id',trilha,'titulo','Curso sem reposição fictício'));
  sug:=public.curso_edicao_sugestao(b,curso);
  assert sug->>'numero'='1' and sug->>'identificacao'='Turma 1', 'primeira sugestão';
  t1:=public.curso_edicao_salvar(gen_random_uuid(),b,jsonb_build_object('curso_id',curso,'identificacao','Turma 1','numero',1,'limite',2));
  assert public.curso_edicao_sugestao(b,curso)->>'numero'='2', 'sugere o próximo número';
  begin perform public.curso_edicao_salvar(gen_random_uuid(),b,jsonb_build_object('curso_id',curso,'identificacao','turma 1','limite',5));
    raise exception 'Identificação duplicada aceita'; exception when unique_violation then null; end;

  -- Aulas na Agenda: passada, futura e sem data.
  a1:=public.curso_aula_salvar(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'titulo','Aula A','ordem',1,'inicio',passado,'fim',passado_fim,'local','Sala fictícia'));
  a2:=public.curso_aula_salvar(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'titulo','Aula B','ordem',2,'inicio',futuro,'fim',futuro_fim));
  a3:=public.curso_aula_salvar(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'titulo','Aula C','ordem',3));
  begin perform public.curso_aula_salvar(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'titulo','Aula D','inicio',futuro_fim,'fim',futuro));
    raise exception 'Horário invertido aceito'; exception when invalid_parameter_value then null; end;

  -- Atuações: coordenador e adjunto distintos; professor e monitor por aula; só genesianos do campus.
  perform public.curso_atuacao_definir(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'funcao','coordenador','pessoa_id',pessoas[3]));
  begin perform public.curso_atuacao_definir(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'funcao','adjunto','pessoa_id',pessoas[3]));
    raise exception 'Coordenador também adjunto'; exception when invalid_parameter_value then null; end;
  perform public.curso_atuacao_definir(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'funcao','adjunto','pessoa_id',pessoas[9]));
  begin perform public.curso_atuacao_definir(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'funcao','coordenador','pessoa_id',pessoas[6]));
    raise exception 'Segundo coordenador ativo'; exception when unique_violation then null; end;
  begin perform public.curso_atuacao_definir(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'funcao','coordenador','pessoa_id',pessoas[6],'aula_id',a1));
    raise exception 'Coordenador por aula'; exception when invalid_parameter_value then null; end;
  begin perform public.curso_atuacao_definir(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'funcao','professor','pessoa_id',pessoas[8],'aula_id',a1));
    raise exception 'Professor de outro campus'; exception when insufficient_privilege then null; end;

  -- Coordenador: designa professor/monitor, não designa adjunto; abre a turma com controle de versão.
  perform set_config('request.jwt.claims',claims[3],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.curso_atuacao_definir(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'funcao','adjunto','pessoa_id',pessoas[6]));
    raise exception 'Coordenador designou adjunto'; exception when insufficient_privilege then null; end;
  atuacao:=public.curso_atuacao_definir(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'funcao','professor','pessoa_id',pessoas[4],'aula_id',a1));
  perform public.curso_atuacao_definir(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'funcao','monitor','pessoa_id',pessoas[4],'aula_id',a1));
  perform public.curso_atuacao_definir(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'funcao','monitor','pessoa_id',pessoas[6],'aula_id',a2));
  begin perform public.curso_atuacao_definir(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'funcao','professor','pessoa_id',pessoas[4],'aula_id',a1));
    raise exception 'Atuação duplicada'; exception when unique_violation then null; end;
  det:=public.curso_edicao_detalhe(b,t1);
  assert det->>'papel'='coordenacao' and jsonb_array_length(det->'aulas')=3 and jsonb_array_length(det->'atuacoes')=5, 'detalhe da coordenação';
  assert (select count(*) from jsonb_array_elements(det->'aulas') x where x->>'inicio' is not null)=2, 'duas aulas agendadas';

  -- Turma planejada não aceita inscrição.
  perform set_config('request.jwt.claims',claims[5],true);
  begin perform public.curso_inscrever(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'pessoa_id',pessoas[5],'telefone','75999990000'));
    raise exception 'Inscrição em turma planejada'; exception when invalid_parameter_value then null; end;
  assert jsonb_array_length(public.cursos_meus()->'disponiveis')=0, 'planejada não aparece';

  perform set_config('request.jwt.claims',claims[3],true);
  v:=(det->'edicao'->>'versao')::int;
  perform public.curso_edicao_salvar(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'versao',v,'situacao','aberta'));
  begin perform public.curso_edicao_salvar(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'versao',v,'limite',3));
    raise exception 'Versão antiga aceita'; exception when serialization_failure then null; end;

  -- Inscrição própria: celular obrigatório, sem duplicidade, sem inscrever terceiros; vale no Modo Genesiano.
  perform set_config('request.jwt.claims',claims[5],true); perform public.alternar_modo_sessao(gen_random_uuid(),true);
  meus:=public.cursos_meus();
  assert meus->'disponiveis' @> jsonb_build_array(jsonb_build_object('edicao_id',t1)) and not (meus->>'tem_celular')::boolean, 'turma aberta visível';
  begin perform public.curso_inscrever(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'pessoa_id',pessoas[5]));
    raise exception 'Inscrição sem celular'; exception when invalid_parameter_value then null; end;
  begin perform public.curso_inscrever_proprio(gen_random_uuid(),b,t1,'  ');
    raise exception 'Inscrição própria sem celular'; exception when invalid_parameter_value then null; end;
  i5:=public.curso_inscrever_proprio(gen_random_uuid(),b,t1,'(75) 99999-0000');
  assert public.cursos_meus()->'inscricoes' @> jsonb_build_array(jsonb_build_object('inscricao_id',i5)), 'inscrição própria pela sessão';
  begin perform public.curso_inscrever_proprio(gen_random_uuid(),b,t1,'75999990000');
    raise exception 'Inscrição duplicada'; exception when unique_violation then null; end;
  begin perform public.curso_inscrever(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'pessoa_id',pessoas[6],'telefone','75999990001'));
    raise exception 'Genesiano inscreveu terceiro'; exception when insufficient_privilege then null; end;
  assert public.cursos_contexto(b)='{}'::jsonb, 'Modo Genesiano sem contexto de gestão';
  perform set_config('request.jwt.claims',claims[8],true);
  begin perform public.curso_inscrever(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'pessoa_id',pessoas[8],'telefone','21999990000'));
    raise exception 'Genesiano de outro campus inscrito'; exception when insufficient_privilege then null; end;
  assert public.curso_turma_por_codigo((select det->'edicao'->>'codigo')) is null, 'QR de outro campus não abre';

  -- Coordenação: busca autorizada (sem outro campus), inscrição, público exclusivo e lotação atômica.
  perform set_config('request.jwt.claims',claims[3],true);
  cand:=public.curso_candidatos(b,t1,'fictícia cur');
  assert cand @> jsonb_build_array(jsonb_build_object('id',pessoas[6])) and not cand @> jsonb_build_array(jsonb_build_object('id',pessoas[8]))
    and not cand @> jsonb_build_array(jsonb_build_object('id',contato)), 'busca restrita ao campus e ao público';
  assert public.curso_candidatos(b,t1,'fi')='[]'::jsonb, 'busca exige três caracteres';
  i6:=public.curso_inscrever(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'pessoa_id',pessoas[6],'telefone','75999991111'));
  begin perform public.curso_inscrever(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'contato_id',contato));
    raise exception 'Contato em turma de genesianos'; exception when invalid_parameter_value then null; end;
  begin perform public.curso_inscrever(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'pessoa_id',pessoas[9],'telefone','75999992222'));
    raise exception 'Lotação ultrapassada'; exception when invalid_parameter_value then null; end;
  det:=public.curso_edicao_detalhe(b,t1);
  assert det->'inscricoes' @> jsonb_build_array(jsonb_build_object('inscricao_id',i5,'origem','proprio','telefone','75999990000'))
    and det->'inscricoes' @> jsonb_build_array(jsonb_build_object('inscricao_id',i6,'origem','lideranca')), 'origem da inscrição registrada';
  begin perform public.curso_edicao_salvar(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'versao',(det->'edicao'->>'versao')::int,'limite',1));
    raise exception 'Limite abaixo das inscrições'; exception when invalid_parameter_value then null; end;

  -- Presença por aula: só após o início, só por quem atua na aula, sem dupla contagem.
  perform set_config('request.jwt.claims',claims[4],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  perform public.curso_presenca_registrar(gen_random_uuid(),b,a1,i5,true);
  begin perform public.curso_presenca_registrar(gen_random_uuid(),b,a2,i6,true);
    raise exception 'Professor registrou em aula alheia'; exception when insufficient_privilege then null; end;
  det:=public.curso_edicao_detalhe(b,t1);
  assert det->>'papel'='aula' and det->'inscricoes'->0->>'telefone' is null and det->'historico'='null'::jsonb, 'professor não vê telefone nem histórico';
  perform set_config('request.jwt.claims',claims[3],true);
  begin perform public.curso_presenca_registrar(gen_random_uuid(),b,a2,i6,true);
    raise exception 'Presença antes do início'; exception when invalid_parameter_value then null; end;
  begin perform public.curso_presenca_registrar(gen_random_uuid(),b,a1,i5,true);
    raise exception 'Dupla contagem'; exception when unique_violation then null; end;
  begin perform public.curso_aula_salvar(gen_random_uuid(),b,jsonb_build_object('aula_id',a1,'versao',1,'titulo','Aula A','ordem',1,'inicio',futuro,'fim',futuro_fim));
    raise exception 'Data de aula com presença alterada'; exception when invalid_parameter_value then null; end;

  -- Atuação efetiva separada da designação: após o início; não confirma a própria.
  perform public.curso_atuacao_efetivar(gen_random_uuid(),b,atuacao);
  begin perform public.curso_atuacao_efetivar(gen_random_uuid(),b,(select (x->>'atuacao_id')::uuid from jsonb_array_elements(det->'atuacoes') x
      where x->>'funcao'='monitor' and (x->>'pessoa_id')::uuid=pessoas[6]));
    raise exception 'Atuação futura confirmada'; exception when invalid_parameter_value then null; end;
  begin perform public.curso_atuacao_efetivar(gen_random_uuid(),b,(select (x->>'atuacao_id')::uuid from jsonb_array_elements(det->'atuacoes') x
      where x->>'funcao'='coordenador'));
    raise exception 'Autoconfirmação aceita'; exception when insufficient_privilege then null; end;

  -- Nova turma importando a estrutura (versionamento): mesmas chaves curriculares, sem datas; turma especial externa.
  perform set_config('request.jwt.claims',claims[2],true);
  t2:=public.curso_edicao_salvar(gen_random_uuid(),b,jsonb_build_object('curso_id',curso,'identificacao','Turma especial fictícia','importar_de',t1,'limite',5,'publico','externo'));
  det:=public.curso_edicao_detalhe(b,t2);
  assert jsonb_array_length(det->'aulas')=3 and (select count(*) from jsonb_array_elements(det->'aulas') x where x->>'inicio' is null)=3, 'estrutura importada sem datas';
  assert (select array_agg(x->>'chave' order by x->>'ordem') from jsonb_array_elements(det->'aulas') x)
    =(select array_agg(x->>'chave' order by x->>'ordem') from jsonb_array_elements(public.curso_edicao_detalhe(b,t1)->'aulas') x), 'chaves curriculares preservadas';
  assert jsonb_array_length(public.curso_edicao_detalhe(b,t1)->'aulas')=3, 'turma anterior intacta';
  perform public.curso_edicao_salvar(gen_random_uuid(),b,jsonb_build_object('edicao_id',t2,'versao',(det->'edicao'->>'versao')::int,'situacao','aberta'));
  i9:=public.curso_inscrever(gen_random_uuid(),b,jsonb_build_object('edicao_id',t2,'pessoa_id',pessoas[9],'telefone','75999992222'));
  assert public.curso_candidatos(b,t2,'contato fic') @> jsonb_build_array(jsonb_build_object('id',contato)), 'contato visível em turma externa';
  ic:=public.curso_inscrever(gen_random_uuid(),b,jsonb_build_object('edicao_id',t2,'contato_id',contato));
  begin perform public.curso_edicao_salvar(gen_random_uuid(),b,jsonb_build_object('curso_id',curso,'identificacao','Importação indevida','importar_de',
      public.curso_edicao_salvar(gen_random_uuid(),b,jsonb_build_object('curso_id',curso2,'identificacao','Outra','limite',3)),'limite',3));
    raise exception 'Importação entre cursos'; exception when invalid_parameter_value then null; end;

  -- Reposição: inscrição de outra turma do mesmo curso registra presença sem nova inscrição e sem limite da aula.
  perform set_config('request.jwt.claims',claims[3],true);
  assert public.curso_reposicao_candidatos(b,a1,'fictícia cur 9') @> jsonb_build_array(jsonb_build_object('inscricao_id',i9)), 'candidato à reposição';
  perform public.curso_presenca_registrar(gen_random_uuid(),b,a1,i9,true);
  perform public.curso_presenca_registrar(gen_random_uuid(),b,a1,ic,true);
  det:=public.curso_edicao_detalhe(b,t1);
  assert (select count(*) from jsonb_array_elements(det->'presencas') x where (x->>'reposicao')::boolean)=2
    and jsonb_array_length(det->'presencas')=3, 'reposições contadas acima da lotação da turma';
  perform public.curso_presenca_registrar(gen_random_uuid(),b,a1,ic,false);
  assert jsonb_array_length(public.curso_edicao_detalhe(b,t1)->'presencas')=2, 'presença retirada';

  -- Remoção de aula preserva histórico e cancela a atividade futura.
  det:=public.curso_edicao_detalhe(b,t1);
  perform public.curso_aula_remover(gen_random_uuid(),b,a2,(select (x->>'versao')::int from jsonb_array_elements(det->'aulas') x where (x->>'aula_id')::uuid=a2));
  det:=public.curso_edicao_detalhe(b,t1);
  assert exists(select 1 from jsonb_array_elements(det->'aulas') x where (x->>'aula_id')::uuid=a2 and (x->>'removida')::boolean and x->>'estado'='cancelada'), 'aula removida e cancelada';

  -- Histórico do genesiano e da atuação.
  perform set_config('request.jwt.claims',claims[5],true);
  meus:=public.cursos_meus();
  assert exists(select 1 from jsonb_array_elements(meus->'inscricoes') i, jsonb_array_elements(i->'aulas') a
    where (i->>'inscricao_id')::uuid=i5 and (a->>'aula_id')::uuid=a1 and (a->>'presente')::boolean), 'presença própria visível';
  assert (public.curso_turma_por_codigo((select det->'edicao'->>'codigo'))->>'inscrito')::boolean, 'QR da turma';
  perform set_config('request.jwt.claims',claims[4],true);
  meus:=public.cursos_meus();
  assert (select count(*) from jsonb_array_elements(meus->'atuacoes') x)=2
    and exists(select 1 from jsonb_array_elements(meus->'atuacoes') x where x->>'funcao'='professor' and (x->>'efetiva')::boolean)
    and exists(select 1 from jsonb_array_elements(meus->'atuacoes') x where x->>'funcao'='monitor' and not (x->>'efetiva')::boolean), 'histórico de atuação';

  -- CDX-01 (mesma classe): a inscrição de contato do Connect não tem pessoa; um genesiano sem papel na turma não a cancela.
  perform set_config('request.jwt.claims',claims[6],true);
  begin perform public.curso_inscricao_cancelar(gen_random_uuid(),b,ic); raise exception 'Genesiano cancelou inscrição de contato';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[7],true);
  begin perform public.curso_inscricao_cancelar(gen_random_uuid(),b,ic); raise exception 'Admin de outro campus cancelou inscrição';
  exception when insufficient_privilege then null; end;
  execute 'reset role';
  assert (select situacao from genesis_private.curso_inscricoes where inscricao_id=ic)='ativa', 'inscrição do contato intacta';
  execute 'set local role authenticated';

  -- Isolamento: admin do Rio não lê a turma; cancelamento pelo líder.
  perform set_config('request.jwt.claims',claims[7],true);
  assert public.curso_edicao_detalhe(b,t1)='{}'::jsonb and public.curso_edicao_detalhe(r,t1)='{}'::jsonb, 'outro campus sem leitura';
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.curso_inscricao_cancelar(gen_random_uuid(),b,i6);
  det:=public.curso_edicao_detalhe(b,t1);
  assert jsonb_array_length(det->'inscricoes')=1, 'inscrição cancelada';
  perform public.curso_edicao_salvar(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'versao',(det->'edicao'->>'versao')::int,'situacao','fechada'));

  execute 'reset role';
  select count(*) into n from genesis_private.agenda_atividades a join genesis_private.agenda_tipos t using(tipo_id)
    join genesis_private.curso_aulas au on au.atividade_id=a.atividade_id where au.edicao_id=t1 and t.referencia='formacao' and a.visibilidade='campus';
  assert n=2, 'aulas na Agenda com tipo Formação';
  assert exists(select 1 from genesis_private.curso_historico h where h.edicao_id=t1 and h.evento='aula_removida' and h.antes is not null), 'histórico com antes';
  assert (select count(*) from genesis_private.eventos_auditoria e where e.ator_usuario_id=any(usuarios) and e.acao like 'curso%')>=20, 'auditoria';
  assert not exists(select 1 from information_schema.columns where table_schema='genesis_private' and table_name='eventos_auditoria' and column_name in ('dados','comando')), 'auditoria só com hash';
end
$test$;
rollback;
select 'adendo15_cursos ok' as resultado;
