-- A15-18 Escola do Batismo, A15-19 celebração e confirmação, A15-20 menores (Etapa 06).
-- Candidatura sem Trilha nem cadastro, "não informado" distinto de "não batizado", batismo anterior sem novo batismo,
-- currículo versionado com equivalência e reposição em outra turma, celebração na Agenda com pastores da Equipe Pastoral,
-- confirmação só após o início e com todas as aulas, proteção de menor (avaliação + responsável legal, revogação),
-- transporte ao Cadastro Único, conflito de versão, isolamento entre campi e anônimo, auditoria.
-- DIR-BATISMO-FECHAMENTO-20261209: inscrição pela Secretaria (pessoa 15) ou pelo próprio Genesiano; contato sem cadastro só como
-- candidatura antiga preservada; seleção para a celebração e realização exigem duas aprovações (pastor 3 e líder 2).
-- Dados fictícios; tudo dentro de transação com ROLLBACK.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; comp uuid; fuso text; conta uuid; sessao uuid; pessoa uuid; usuario uuid; campus_alvo uuid; nasc date;
  pessoas uuid[]:='{}'; usuarios uuid[]:='{}'; claims text[]:='{}';
  curso uuid; t1 uuid; t2 uuid; t3 uuid; a1 uuid; a2 uuid; a3 uuid; b1 uuid; b2 uuid; c2 uuid; ch2 uuid; ch3 uuid;
  i_g1 uuid; i_g2 uuid; i_g3 uuid; i_k uuid; i_m uuid;
  k uuid; ka uuid; cv1 uuid; cv2 uuid; cand_g uuid; cand_k uuid; cand_m uuid; cand_y uuid; cel uuid; cel2 uuid; ativ uuid;
  futuro text; futuro_fim text; v integer; op uuid; painel jsonb; ctx jsonb; minha jsonb; n integer; tabela text; funcao text; x jsonb; ok boolean;
begin
  select campus_id,fuso_iana into strict b,fuso from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  select componente_id into strict comp from public.componentes_institucionais where codigo='batismo';
  futuro:=to_char((now() at time zone fuso)+interval '3 days','YYYY-MM-DD"T"HH24:MI');
  futuro_fim:=to_char((now() at time zone fuso)+interval '3 days 2 hours','YYYY-MM-DD"T"HH24:MI');

  -- Superfície: tabelas sem acesso direto; anon não executa nenhuma RPC nova.
  foreach tabela in array array['batismo_curriculos','batismo_equivalencias','batismo_declaracoes','batismo_celebracoes',
      'batismo_celebracao_pastores','batismo_candidatos','batismo_menores','batismo_historico'] loop
    assert not has_table_privilege('authenticated','genesis_private.'||tabela,'select'), 'tabela exposta: '||tabela;
  end loop;
  foreach funcao in array array['batismo_contexto(uuid)','batismo_painel(uuid)','batismo_curriculo_definir(uuid,uuid,uuid,uuid)',
      'batismo_equivalencia_definir(uuid,uuid,uuid,uuid,uuid)','batismo_situacao_informar(uuid,uuid,jsonb)','batismo_candidato_definir(uuid,uuid,jsonb)',
      'batismo_candidato_atualizar(uuid,uuid,uuid,integer,text,jsonb)','batismo_celebracao_salvar(uuid,uuid,jsonb)',
      'batismo_celebracao_cancelar(uuid,uuid,uuid,integer,text)','batismo_confirmar(uuid,uuid,uuid,integer,uuid)',
      'batismo_menor_avaliar(uuid,uuid,uuid,boolean,text)','batismo_menor_detalhe(uuid,uuid)','batismo_minhas_autorizacoes()',
      'batismo_menor_autorizar(uuid,uuid,boolean)','batismo_historico(uuid,uuid)','batismo_minha()'] loop
    assert not has_function_privilege('anon','public.'||funcao,'execute'), 'anon executa '||funcao;
    assert has_function_privilege('authenticated','public.'||funcao,'execute'), 'authenticated sem '||funcao;
  end loop;
  assert not has_function_privilege('authenticated','genesis_private.batismo_progresso(uuid)','execute');

  -- 1 admin Bahia, 2 líder do Batismo, 3 e 4 pastores (Equipe Pastoral), 5 adulto G, 6 menor M, 7 responsável legal de M,
  -- 8 admin Rio, 9 líder do Batismo no Rio, 10 batizado em outra igreja, 11 não batizado sem candidatura,
  -- 12 e 13 cadastros que recebem contatos, 14 adulto Y (encerrado e recandidatado), 15 Secretaria da Bahia.
  for i in 1..15 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid(); campus_alvo:=case when i in (8,9) then r else b end;
    nasc:=case when i=6 then (current_date-interval '14 years')::date else '1990-01-01'::date end;
    insert into auth.users(id,email,email_confirmed_at) values(conta,'bat-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia BAT '||lpad(i::text,2,'0')) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    if i not in (12,13) then
      insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,campus_alvo,now()-interval '1 day');
      insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
        values(pessoa,'genesiano',usuario,campus_alvo,1);
    end if;
    insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,registrado_por) values(pessoa,nasc,usuario);
    pessoas:=array_append(pessoas,pessoa); usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  update genesis_private.cadastro_pessoal set responsavel_pessoa_id=pessoas[7] where pessoa_id=pessoas[6];
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id)
    select usuarios[i],'campus',case when i in (8,9) then r else b end,case when i in (1,8) then 'admin_campus' else 'visualizador' end,usuarios[1]
    from generate_series(1,15) i where i not in (12,13,14);
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor) values
    (b,comp,pessoas[2],usuarios[1]),(r,comp,pessoas[9],usuarios[8]);
  insert into genesis_private.pastoral_equipe(campus_id,pessoa_id,papel,autor) values
    (b,pessoas[3],'pastor',usuarios[1]),(b,pessoas[4],'pastor',usuarios[1]),(b,pessoas[5],'participante',usuarios[1]);
  insert into genesis_private.ministerio_vinculos(campus_id,componente_id,pessoa_id,autor,concordancia_registrada,alinhamento_pastoral)
    select b,c.componente_id,pessoas[15],usuarios[1],true,true from public.componentes_institucionais c where c.codigo='secretaria';

  -- Motor de Cursos: curso do Batismo; T1 (3 aulas, referência v1), T2 (2 aulas próprias, referência v2), T3 (reposição: aula com a chave da aula 2).
  insert into genesis_private.cursos(componente_id,titulo,criado_por) values(comp,'Escola do Batismo fictícia BAT',usuarios[2]) returning curso_id into curso;
  insert into genesis_private.curso_edicoes(curso_id,campus_id,identificacao,limite,situacao,criado_por,publico)
    values(curso,b,'Turma BAT 1',30,'aberta',usuarios[2],'externo') returning edicao_id into t1;
  insert into genesis_private.curso_edicoes(curso_id,campus_id,identificacao,limite,situacao,criado_por,publico)
    values(curso,b,'Turma BAT 2',30,'aberta',usuarios[2],'externo') returning edicao_id into t2;
  insert into genesis_private.curso_edicoes(curso_id,campus_id,identificacao,limite,situacao,criado_por,publico)
    values(curso,b,'Turma BAT 3 (reposição)',30,'aberta',usuarios[2],'externo') returning edicao_id into t3;
  insert into genesis_private.curso_aulas(edicao_id,ordem,titulo) values(t1,1,'Aula 1') returning aula_id into a1;
  insert into genesis_private.curso_aulas(edicao_id,ordem,titulo) values(t1,2,'Aula 2') returning aula_id,chave into a2,ch2;
  insert into genesis_private.curso_aulas(edicao_id,ordem,titulo) values(t1,3,'Aula 3') returning aula_id,chave into a3,ch3;
  insert into genesis_private.curso_aulas(edicao_id,ordem,titulo) values(t2,1,'Encontro A') returning aula_id into b1;
  insert into genesis_private.curso_aulas(edicao_id,ordem,titulo) values(t2,2,'Encontro B') returning aula_id into b2;
  insert into genesis_private.curso_aulas(edicao_id,ordem,titulo,chave) values(t3,1,'Aula 2 (reposição)',ch2) returning aula_id into c2;
  -- Contatos sem cadastro: K (adulto, candidato) e KA (batizado em outra igreja).
  insert into genesis_private.connect_contatos(campus_id,nome,sexo,nascimento,telefone,cidade,bairro,classificacao,intencao)
    values(b,'Contato Fictício BAT K','feminino','1995-05-05','75988870001','Feira de Santana','Centro','visitante','integrar') returning contato_id into k;
  insert into genesis_private.connect_contatos(campus_id,nome,sexo,nascimento,telefone,cidade,bairro,classificacao,intencao)
    values(b,'Contato Fictício BAT KA','masculino','1988-08-08','75988870002','Feira de Santana','Centro','visitante','integrar') returning contato_id into ka;
  insert into genesis_private.curso_inscricoes(edicao_id,pessoa_id,telefone,origem,criado_por) values(t1,pessoas[5],'75999970005','proprio',usuarios[5]) returning inscricao_id into i_g1;
  insert into genesis_private.curso_inscricoes(edicao_id,pessoa_id,telefone,origem,criado_por) values(t2,pessoas[5],'75999970005','proprio',usuarios[5]) returning inscricao_id into i_g2;
  insert into genesis_private.curso_inscricoes(edicao_id,pessoa_id,telefone,origem,criado_por) values(t3,pessoas[5],'75999970005','proprio',usuarios[5]) returning inscricao_id into i_g3;
  insert into genesis_private.curso_inscricoes(edicao_id,contato_id,telefone,origem,criado_por) values(t1,k,'75988870001','lideranca',usuarios[2]) returning inscricao_id into i_k;
  insert into genesis_private.curso_inscricoes(edicao_id,pessoa_id,telefone,origem,criado_por) values(t1,pessoas[6],'75999970006','lideranca',usuarios[2]) returning inscricao_id into i_m;

  execute 'set local role authenticated';

  -- Contexto: liderança do Batismo ou admin do campus.
  perform set_config('request.jwt.claims',claims[5],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert public.batismo_contexto(b)='{}'::jsonb, 'genesiano sem papel sem contexto';
  perform set_config('request.jwt.claims',claims[9],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert public.batismo_contexto(b)='{}'::jsonb, 'líder do Rio sem contexto na Bahia';
  assert public.batismo_contexto(r)->>'papel'='lider', 'líder do Rio no Rio';
  begin perform public.batismo_candidato_definir(gen_random_uuid(),b,jsonb_build_object('pessoa_id',pessoas[5],'curso_id',curso));
    raise exception 'Líder do Rio inscreveu na Bahia'; exception when insufficient_privilege then null; end;
  begin perform public.batismo_candidato_definir(gen_random_uuid(),r,jsonb_build_object('pessoa_id',pessoas[5],'curso_id',curso));
    raise exception 'Pessoa da Bahia inscrita no Rio'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert public.batismo_contexto(b)->>'papel'='admin', 'admin do campus: leitura';
  begin perform public.batismo_candidato_definir(gen_random_uuid(),b,jsonb_build_object('pessoa_id',pessoas[5],'curso_id',curso));
    raise exception 'Admin sem liderança inscreveu'; exception when insufficient_privilege then null; end;

  -- Candidatura antes do currículo; contato sem cadastro e sem Trilha; duplicidade; idempotência.
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.batismo_candidato_definir(gen_random_uuid(),b,jsonb_build_object('pessoa_id',pessoas[5],'curso_id',curso));
    raise exception 'Líder inscreveu sem ser Secretaria'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[15],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  op:=gen_random_uuid();
  cand_g:=public.batismo_candidato_definir(op,b,jsonb_build_object('pessoa_id',pessoas[5],'curso_id',curso));
  assert public.batismo_candidato_definir(op,b,jsonb_build_object('pessoa_id',pessoas[5],'curso_id',curso))=cand_g, 'idempotência';
  begin perform public.batismo_candidato_definir(gen_random_uuid(),b,jsonb_build_object('pessoa_id',pessoas[5],'curso_id',curso));
    raise exception 'Candidatura duplicada'; exception when unique_violation then null; end;
  begin perform public.batismo_candidato_definir(gen_random_uuid(),b,jsonb_build_object('contato_id',k,'curso_id',curso));
    raise exception 'Contato sem ficha aprovada inscrito'; exception when invalid_parameter_value then null; end;
  cand_m:=public.batismo_candidato_definir(gen_random_uuid(),b,jsonb_build_object('pessoa_id',pessoas[6],'curso_id',curso));
  -- Candidatura antiga de contato sem cadastro (anterior à decisão) é preservada.
  execute 'reset role';
  insert into genesis_private.batismo_candidatos(campus_id,contato_id,curso_id,criado_por) values(b,k,curso,usuarios[2]) returning candidato_id into cand_k;
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[2],true);
  painel:=public.batismo_painel(b);
  assert exists(select 1 from jsonb_array_elements(painel->'pessoas') e where (e->>'candidato_id')::uuid=cand_g
    and e->>'situacao_batismo'='nao_informado' and e->>'fase'='preparacao' and not (e->'progresso'->>'curriculo')::boolean), 'G inscrito, sem currículo, não informado';
  assert exists(select 1 from jsonb_array_elements(painel->'pessoas') e where (e->>'candidato_id')::uuid=cand_k
    and not (e->>'cadastro')::boolean and e->>'nome'='Contato Fictício BAT K'), 'contato sem cadastro no painel';

  -- Situação informada: "não batizado" aparece como fase própria; "não informado" é distinto.
  perform public.batismo_situacao_informar(gen_random_uuid(),b,jsonb_build_object('pessoa_id',pessoas[11],'situacao','nao_batizado'));
  painel:=public.batismo_painel(b);
  assert exists(select 1 from jsonb_array_elements(painel->'pessoas') e where (e->>'pessoa_id')::uuid=pessoas[11]
    and e->>'fase'='nao_batizado' and e->>'situacao_batismo'='nao_batizado'), 'não batizado no painel';
  assert (painel->'resumo'->>'nao_batizado')::int=1, 'resumo não batizado';
  -- Batismo anterior: registro reconhecido, sem novo batismo.
  begin perform public.batismo_situacao_informar(gen_random_uuid(),b,jsonb_build_object('pessoa_id',pessoas[10],'situacao','batizado_anterior','igreja','Igreja Fictícia'));
    raise exception 'Batismo anterior sem data e forma'; exception when invalid_parameter_value then null; end;
  begin perform public.batismo_situacao_informar(gen_random_uuid(),b,jsonb_build_object('pessoa_id',pessoas[10],'situacao','batizado_anterior',
      'igreja','Igreja Fictícia','data',(current_date+1)::text,'forma','imersao')); raise exception 'Data futura aceita'; exception when invalid_parameter_value then null; end;
  perform public.batismo_situacao_informar(gen_random_uuid(),b,jsonb_build_object('pessoa_id',pessoas[10],'situacao','batizado_anterior',
    'igreja','Igreja Evangélica Fictícia','data','2010-03-14','forma','aspersao'));
  perform set_config('request.jwt.claims',claims[15],true);
  begin perform public.batismo_candidato_definir(gen_random_uuid(),b,jsonb_build_object('pessoa_id',pessoas[10],'curso_id',curso));
    raise exception 'Novo batismo imposto'; exception when invalid_parameter_value then null; end;
  perform set_config('request.jwt.claims',claims[2],true);
  begin perform public.batismo_situacao_informar(gen_random_uuid(),b,jsonb_build_object('pessoa_id',pessoas[5],'situacao','batizado_anterior',
      'igreja','Igreja Fictícia','data','2010-01-01','forma','imersao')); raise exception 'Batismo anterior com candidatura ativa'; exception when invalid_parameter_value then null; end;
  perform public.batismo_situacao_informar(gen_random_uuid(),b,jsonb_build_object('contato_id',ka,'situacao','batizado_anterior',
    'igreja','Igreja Evangélica Fictícia 2','data','2015-07-19','forma','imersao'));
  execute 'reset role';
  assert exists(select 1 from genesis_private.batismos x where x.pessoa_id=pessoas[10] and x.forma='aspersao' and x.data_batismo='2010-03-14'), 'batismo anterior reconhecido';
  assert not exists(select 1 from genesis_private.batismos x where x.pessoa_id is null), 'contato sem cadastro não gera registro';
  execute 'set local role authenticated';

  -- Currículo v1 (T1, 3 aulas) atribuído às candidaturas sem versão; v2 (T2, 2 aulas) não muda quem já tem v1.
  begin perform public.batismo_curriculo_definir(gen_random_uuid(),r,curso,t1); raise exception 'Turma de outro campus'; exception when insufficient_privilege then null; end;
  cv1:=public.batismo_curriculo_definir(gen_random_uuid(),b,curso,t1);
  cv2:=public.batismo_curriculo_definir(gen_random_uuid(),b,curso,t2);
  ctx:=public.batismo_contexto(b);
  assert exists(select 1 from jsonb_array_elements(ctx->'cursos') c, jsonb_array_elements(c->'curriculos') q
    where (q->>'curriculo_id')::uuid=cv2 and (q->>'versao')::int=2 and (q->>'aulas')::int=2), 'v2 no contexto';
  execute 'reset role';
  assert (select count(*) from genesis_private.batismo_candidatos where candidato_id in (cand_g,cand_k,cand_m) and curriculo_id=cv1)=3, 'candidaturas mantêm v1';
  select versao into v from genesis_private.batismo_candidatos where candidato_id=cand_k;
  execute 'set local role authenticated';
  -- Mudança de versão auditada, com controle de versão.
  begin perform public.batismo_candidato_atualizar(gen_random_uuid(),b,cand_k,v-1,'curriculo',jsonb_build_object('curriculo_id',cv2));
    raise exception 'Versão antiga aceita'; exception when serialization_failure then null; end;
  perform public.batismo_candidato_atualizar(gen_random_uuid(),b,cand_k,v,'curriculo',jsonb_build_object('curriculo_id',cv2));
  execute 'reset role';
  select versao into v from genesis_private.batismo_candidatos where candidato_id=cand_k;
  execute 'set local role authenticated';
  perform public.batismo_candidato_atualizar(gen_random_uuid(),b,cand_k,v,'curriculo',jsonb_build_object('curriculo_id',cv1));

  -- Equivalência explícita: Encontro A (T2) vale como Aula 3 de v1.
  perform set_config('request.jwt.claims',claims[1],true);
  begin perform public.batismo_equivalencia_definir(gen_random_uuid(),b,cv1,ch3,b1); raise exception 'Admin definiu equivalência'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[2],true);
  begin perform public.batismo_equivalencia_definir(gen_random_uuid(),b,cv1,ch3,a1); raise exception 'Aula do próprio currículo como equivalente'; exception when invalid_parameter_value then null; end;
  perform public.batismo_equivalencia_definir(gen_random_uuid(),b,cv1,ch3,b1);
  begin perform public.batismo_equivalencia_definir(gen_random_uuid(),b,cv1,ch2,b1); raise exception 'Equivalência duplicada'; exception when unique_violation then null; end;

  -- Presenças: G faz Aula 1 (T1), Aula 2 em reposição na T3 e Encontro A (equivale à Aula 3). K faz só a Aula 1. M faz as três.
  execute 'reset role';
  insert into genesis_private.curso_presencas(aula_id,inscricao_id,pessoa_id,reposicao,registrado_por) values
    (a1,i_g1,pessoas[5],false,usuarios[2]),(c2,i_g3,pessoas[5],true,usuarios[2]),
    (a1,i_m,pessoas[6],false,usuarios[2]),(a2,i_m,pessoas[6],false,usuarios[2]),(a3,i_m,pessoas[6],false,usuarios[2]);
  insert into genesis_private.curso_presencas(aula_id,inscricao_id,contato_id,reposicao,registrado_por) values(a1,i_k,k,false,usuarios[2]);
  x:=genesis_private.batismo_progresso(cand_g);
  assert (x->>'concluidas')::int=2 and (x->>'pendentes')::int=1 and not (x->>'completo')::boolean, 'G antes da equivalente: '||x;
  insert into genesis_private.curso_presencas(aula_id,inscricao_id,pessoa_id,reposicao,registrado_por) values(b1,i_g2,pessoas[5],false,usuarios[2]);
  x:=genesis_private.batismo_progresso(cand_g);
  assert (x->>'concluidas')::int=3 and (x->>'completo')::boolean, 'G completo com reposição e equivalência: '||x;
  assert (genesis_private.batismo_progresso(cand_k)->>'pendentes')::int=2, 'K com pendências';
  execute 'set local role authenticated';
  painel:=public.batismo_painel(b);
  assert exists(select 1 from jsonb_array_elements(painel->'pessoas') e where (e->>'candidato_id')::uuid=cand_g and e->>'fase'='apto'), 'G apto';
  assert exists(select 1 from jsonb_array_elements(painel->'pessoas') e where (e->>'candidato_id')::uuid=cand_m
    and (e->>'menor')::boolean and e->>'fase'='apto' and e->'menor_apto'='null'::jsonb), 'M menor sem avaliação';

  -- Celebração: data futura, até 12 h, só pastores da Equipe Pastoral; Agenda tipo Celebração e compromisso dos pastores.
  begin perform public.batismo_celebracao_salvar(gen_random_uuid(),b,jsonb_build_object('inicio',futuro,'fim',futuro_fim,'local','Templo','pastores',jsonb_build_array(pessoas[5])));
    raise exception 'Participante como pastor'; exception when invalid_parameter_value then null; end;
  begin perform public.batismo_celebracao_salvar(gen_random_uuid(),b,jsonb_build_object('inicio',to_char((now() at time zone fuso)-interval '1 day','YYYY-MM-DD"T"HH24:MI'),
      'fim',to_char((now() at time zone fuso)-interval '23 hours','YYYY-MM-DD"T"HH24:MI'),'pastores',jsonb_build_array(pessoas[3]))); raise exception 'Data passada'; exception when invalid_parameter_value then null; end;
  perform set_config('request.jwt.claims',claims[9],true);
  begin perform public.batismo_celebracao_salvar(gen_random_uuid(),b,jsonb_build_object('inicio',futuro,'fim',futuro_fim,'pastores',jsonb_build_array(pessoas[3])));
    raise exception 'Líder do Rio agendou na Bahia'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[2],true);
  cel:=public.batismo_celebracao_salvar(gen_random_uuid(),b,jsonb_build_object('inicio',futuro,'fim',futuro_fim,'local','Templo Fictício','pastores',jsonb_build_array(pessoas[3],pessoas[4])));
  execute 'reset role';
  select atividade_id into strict ativ from genesis_private.batismo_celebracoes where celebracao_id=cel;
  assert exists(select 1 from genesis_private.agenda_atividades a join genesis_private.agenda_tipos t using(tipo_id)
    where a.atividade_id=ativ and t.referencia='celebracao' and a.titulo='Celebração de Batismo' and a.campus_id=b), 'atividade na Agenda';
  assert (select count(*) from genesis_private.agenda_compromissos where atividade_id=ativ and ativo and usuario_id in (usuarios[3],usuarios[4]))=2, 'compromissos dos pastores';
  execute 'set local role authenticated';
  -- Alteração com versão; troca de pastor desativa compromisso.
  begin perform public.batismo_celebracao_salvar(gen_random_uuid(),b,jsonb_build_object('celebracao_id',cel,'versao',0,'inicio',futuro,'fim',futuro_fim,'pastores',jsonb_build_array(pessoas[3])));
    raise exception 'Versão antiga da celebração'; exception when serialization_failure then null; end;
  perform public.batismo_celebracao_salvar(gen_random_uuid(),b,jsonb_build_object('celebracao_id',cel,'versao',1,'inicio',futuro,'fim',futuro_fim,'local','Templo Fictício','pastores',jsonb_build_array(pessoas[3])));
  perform public.batismo_celebracao_salvar(gen_random_uuid(),b,jsonb_build_object('celebracao_id',cel,'versao',2,'inicio',futuro,'fim',futuro_fim,'local','Templo Fictício','pastores',jsonb_build_array(pessoas[3],pessoas[4])));
  -- Segunda celebração cancelada com motivo: candidatos desassociados, atividade cancelada.
  cel2:=public.batismo_celebracao_salvar(gen_random_uuid(),b,jsonb_build_object('inicio',futuro,'fim',futuro_fim,'pastores',jsonb_build_array(pessoas[4])));

  -- Seleção para a celebração exige aulas concluídas e duas aprovações: K (aulas pendentes) é recusado.
  execute 'reset role'; select versao into v from genesis_private.batismo_candidatos where candidato_id=cand_k; execute 'set local role authenticated';
  begin perform public.batismo_candidato_atualizar(gen_random_uuid(),b,cand_k,v,'celebracao',jsonb_build_object('celebracao_id',cel2));
    raise exception 'K selecionado com aulas pendentes'; exception when invalid_parameter_value then null; end;
  begin perform public.batismo_celebracao_cancelar(gen_random_uuid(),b,cel2,1,'x'); raise exception 'Cancelamento sem motivo'; exception when invalid_parameter_value then null; end;
  perform public.batismo_celebracao_cancelar(gen_random_uuid(),b,cel2,1,'Chuva forte prevista');
  execute 'reset role';
  assert (select celebracao_id is null from genesis_private.batismo_candidatos where candidato_id=cand_k), 'K desassociado';
  assert (select estado from genesis_private.agenda_atividades a join genesis_private.batismo_celebracoes c using(atividade_id) where c.celebracao_id=cel2)='cancelada', 'atividade cancelada';
  select versao into v from genesis_private.batismo_candidatos where candidato_id=cand_k;
  execute 'set local role authenticated';
  begin perform public.batismo_candidato_atualizar(gen_random_uuid(),b,cand_k,v,'celebracao',jsonb_build_object('celebracao_id',cel2));
    raise exception 'Celebração cancelada associada'; exception when invalid_parameter_value then null; end;
  begin perform public.batismo_candidato_atualizar(gen_random_uuid(),b,cand_k,v,'celebracao',jsonb_build_object('celebracao_id',cel));
    raise exception 'K selecionado sem aulas e aprovações'; exception when invalid_parameter_value then null; end;
  -- G e M: aprovações do pastor 3 e do líder 2; só então a liderança seleciona.
  execute 'reset role'; select versao into v from genesis_private.batismo_candidatos where candidato_id=cand_g; execute 'set local role authenticated';
  begin perform public.batismo_candidato_atualizar(gen_random_uuid(),b,cand_g,v,'celebracao',jsonb_build_object('celebracao_id',cel));
    raise exception 'G selecionado sem aprovações'; exception when invalid_parameter_value then null; end;
  perform set_config('request.jwt.claims',claims[3],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  perform public.batismo_aprovar(gen_random_uuid(),b,cand_g,v,'pastor');
  execute 'reset role'; select versao into v from genesis_private.batismo_candidatos where candidato_id=cand_m; execute 'set local role authenticated';
  perform public.batismo_aprovar(gen_random_uuid(),b,cand_m,v,'pastor');
  perform set_config('request.jwt.claims',claims[2],true);
  execute 'reset role'; select versao into v from genesis_private.batismo_candidatos where candidato_id=cand_g; execute 'set local role authenticated';
  perform public.batismo_aprovar(gen_random_uuid(),b,cand_g,v,'lider');
  execute 'reset role'; select versao into v from genesis_private.batismo_candidatos where candidato_id=cand_m; execute 'set local role authenticated';
  perform public.batismo_aprovar(gen_random_uuid(),b,cand_m,v,'lider');
  execute 'reset role'; select versao into v from genesis_private.batismo_candidatos where candidato_id=cand_g; execute 'set local role authenticated';
  perform public.batismo_candidato_atualizar(gen_random_uuid(),b,cand_g,v,'celebracao',jsonb_build_object('celebracao_id',cel));
  execute 'reset role'; select versao into v from genesis_private.batismo_candidatos where candidato_id=cand_m; execute 'set local role authenticated';
  perform public.batismo_candidato_atualizar(gen_random_uuid(),b,cand_m,v,'celebracao',jsonb_build_object('celebracao_id',cel));
  painel:=public.batismo_painel(b);
  assert exists(select 1 from jsonb_array_elements(painel->'pessoas') e where (e->>'candidato_id')::uuid=cand_k and e->>'fase'='preparacao'), 'K em preparação';
  assert exists(select 1 from jsonb_array_elements(painel->'pessoas') e where (e->>'candidato_id')::uuid=cand_g and e->>'fase'='agendado'
    and (e->>'liberado')::boolean and jsonb_array_length(e->'aprovacoes')=2), 'G liberado e agendado';

  -- Confirmação antes do início da celebração: recusada.
  execute 'reset role'; select versao into v from genesis_private.batismo_candidatos where candidato_id=cand_g; execute 'set local role authenticated';
  begin perform public.batismo_confirmar(gen_random_uuid(),b,cand_g,v,pessoas[3]); raise exception 'Confirmado antes do início'; exception when invalid_parameter_value then null; end;
  -- A celebração começa (ajuste direto do horário, só no teste).
  execute 'reset role';
  update genesis_private.batismo_celebracoes set inicio_local=(now() at time zone fuso)-interval '1 hour',fim_local=(now() at time zone fuso)+interval '1 hour' where celebracao_id=cel;
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true);
  begin perform public.batismo_confirmar(gen_random_uuid(),b,cand_g,v,pessoas[3]); raise exception 'Admin confirmou'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[2],true);
  begin perform public.batismo_confirmar(gen_random_uuid(),b,cand_g,v,pessoas[2]); raise exception 'Pastor fora da celebração'; exception when invalid_parameter_value then null; end;
  begin perform public.batismo_confirmar(gen_random_uuid(),b,cand_g,v-1,pessoas[3]); raise exception 'Versão antiga confirmada'; exception when serialization_failure then null; end;
  execute 'reset role'; select versao into n from genesis_private.batismo_candidatos where candidato_id=cand_k; execute 'set local role authenticated';
  begin perform public.batismo_confirmar(gen_random_uuid(),b,cand_k,n,pessoas[3]); raise exception 'Confirmado com aulas pendentes'; exception when invalid_parameter_value then null; end;
  op:=gen_random_uuid();
  assert public.batismo_confirmar(op,b,cand_g,v,pessoas[3])=cand_g;
  assert public.batismo_confirmar(op,b,cand_g,v,pessoas[3])=cand_g, 'idempotência da confirmação';
  execute 'reset role';
  assert exists(select 1 from genesis_private.batismos x where x.pessoa_id=pessoas[5] and x.forma='imersao' and x.igreja like 'Gênesis Church · %' and x.campus_contexto_id=b), 'registro reconhecido de G';
  assert (select count(*) from genesis_private.historico_situacao_eclesiastica where pessoa_id=pessoas[5])=1, 'batismo não altera situação eclesiástica';
  assert (select situacao='batizado' and pastor_id=pessoas[3] and realizado_local='Templo Fictício' from genesis_private.batismo_candidatos where candidato_id=cand_g), 'G batizado';
  execute 'set local role authenticated';
  begin perform public.batismo_celebracao_cancelar(gen_random_uuid(),b,cel,3,'Tentativa indevida'); raise exception 'Celebração com batismo cancelada'; exception when invalid_parameter_value then null; end;
  begin perform public.batismo_situacao_informar(gen_random_uuid(),b,jsonb_build_object('pessoa_id',pessoas[5],'situacao','nao_batizado'));
    raise exception 'Situação sobre batismo confirmado'; exception when invalid_parameter_value then null; end;

  -- K conclui como contato (aulas 2 e 3), é confirmado sem cadastro e o registro é transportado quando ganha cadastro.
  execute 'reset role';
  insert into genesis_private.curso_presencas(aula_id,inscricao_id,contato_id,reposicao,registrado_por) values(a2,i_k,k,false,usuarios[2]),(a3,i_k,k,false,usuarios[2]);
  select versao into n from genesis_private.batismo_candidatos where candidato_id=cand_k;
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[4],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  perform public.batismo_aprovar(gen_random_uuid(),b,cand_k,n,'pastor');
  perform set_config('request.jwt.claims',claims[2],true);
  execute 'reset role'; select versao into n from genesis_private.batismo_candidatos where candidato_id=cand_k; execute 'set local role authenticated';
  perform public.batismo_aprovar(gen_random_uuid(),b,cand_k,n,'lider');
  execute 'reset role'; select versao into n from genesis_private.batismo_candidatos where candidato_id=cand_k; execute 'set local role authenticated';
  perform public.batismo_candidato_atualizar(gen_random_uuid(),b,cand_k,n,'celebracao',jsonb_build_object('celebracao_id',cel));
  execute 'reset role'; select versao into n from genesis_private.batismo_candidatos where candidato_id=cand_k; execute 'set local role authenticated';
  perform public.batismo_confirmar(gen_random_uuid(),b,cand_k,n,pessoas[4]);
  execute 'reset role';
  assert (select situacao='batizado' and batismo_id is null from genesis_private.batismo_candidatos where candidato_id=cand_k), 'K batizado sem cadastro';
  update genesis_private.connect_contatos set pessoa_id=pessoas[12] where contato_id=k;
  update genesis_private.connect_contatos set pessoa_id=pessoas[13] where contato_id=ka;
  assert exists(select 1 from genesis_private.batismos x join genesis_private.batismo_candidatos c on c.batismo_id=x.batismo_id
    where c.candidato_id=cand_k and x.pessoa_id=pessoas[12] and x.igreja like 'Gênesis Church · %'), 'transporte do batismo de K';
  assert exists(select 1 from genesis_private.batismos x where x.pessoa_id=pessoas[13] and x.igreja='Igreja Evangélica Fictícia 2' and x.data_batismo='2015-07-19'), 'transporte do batismo anterior de KA';
  assert exists(select 1 from genesis_private.batismo_historico where candidato_id=cand_k and evento='transportado'), 'histórico do transporte';
  execute 'set local role authenticated';

  -- Menor: avaliação favorável + autorização do responsável legal registrado; revogação bloqueia.
  execute 'reset role'; select versao into v from genesis_private.batismo_candidatos where candidato_id=cand_m; execute 'set local role authenticated';
  begin perform public.batismo_confirmar(gen_random_uuid(),b,cand_m,v,pessoas[3]); raise exception 'Menor sem avaliação'; exception when invalid_parameter_value then null; end;
  perform set_config('request.jwt.claims',claims[1],true);
  begin perform public.batismo_menor_avaliar(gen_random_uuid(),b,cand_m,true,'Compreende o significado'); raise exception 'Admin avaliou menor'; exception when insufficient_privilege then null; end;
  assert public.batismo_menor_detalhe(b,cand_m) is null, 'admin não lê avaliação';
  perform set_config('request.jwt.claims',claims[2],true);
  begin perform public.batismo_menor_avaliar(gen_random_uuid(),b,cand_g,true,'Adulto'); raise exception 'Avaliação de adulto'; exception when invalid_parameter_value then null; end;
  perform public.batismo_menor_avaliar(gen_random_uuid(),b,cand_m,true,'Avaliação fictícia: demonstra compreensão e maturidade');
  assert public.batismo_menor_detalhe(b,cand_m)->>'avaliacao' like 'Avaliação fictícia%', 'liderança lê avaliação';
  assert public.batismo_painel(b)::text not like '%Avaliação fictícia%', 'painel sem o texto da avaliação';
  begin perform public.batismo_confirmar(gen_random_uuid(),b,cand_m,v,pessoas[3]); raise exception 'Menor sem autorização'; exception when invalid_parameter_value then null; end;
  -- O próprio menor e outro adulto não autorizam; o responsável legal vê e autoriza.
  perform set_config('request.jwt.claims',claims[6],true);
  begin perform public.batismo_menor_autorizar(gen_random_uuid(),cand_m,true); raise exception 'Menor autorizou a si'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[5],true);
  begin perform public.batismo_menor_autorizar(gen_random_uuid(),cand_m,true); raise exception 'Terceiro autorizou'; exception when insufficient_privilege then null; end;
  assert public.batismo_minhas_autorizacoes()='[]'::jsonb, 'terceiro sem lista';
  perform set_config('request.jwt.claims',claims[7],true); perform public.alternar_modo_sessao(gen_random_uuid(),true);
  assert exists(select 1 from jsonb_array_elements(public.batismo_minhas_autorizacoes()) e where (e->>'candidato_id')::uuid=cand_m and not (e->>'autorizado')::boolean), 'responsável vê pendência';
  begin perform public.batismo_menor_autorizar(gen_random_uuid(),cand_m,false); raise exception 'Revogação sem autorização'; exception when invalid_parameter_value then null; end;
  perform public.batismo_menor_autorizar(gen_random_uuid(),cand_m,true);
  perform public.batismo_menor_autorizar(gen_random_uuid(),cand_m,false);
  perform set_config('request.jwt.claims',claims[2],true);
  begin perform public.batismo_confirmar(gen_random_uuid(),b,cand_m,v,pessoas[3]); raise exception 'Confirmado com autorização revogada'; exception when invalid_parameter_value then null; end;
  perform set_config('request.jwt.claims',claims[7],true);
  perform public.batismo_menor_autorizar(gen_random_uuid(),cand_m,true);
  assert exists(select 1 from jsonb_array_elements(public.batismo_minhas_autorizacoes()) e where (e->>'candidato_id')::uuid=cand_m and (e->>'autorizado')::boolean), 'autorização ativa';
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.batismo_confirmar(gen_random_uuid(),b,cand_m,v,pessoas[3]);
  execute 'reset role';
  assert exists(select 1 from genesis_private.batismos x where x.pessoa_id=pessoas[6]), 'registro de M';
  execute 'set local role authenticated';
  assert exists(select 1 from jsonb_array_elements(public.batismo_historico(b,cand_m)) h where h->>'evento'='menor_autorizacao_revogada')
    and exists(select 1 from jsonb_array_elements(public.batismo_historico(b,cand_g)) h where h->>'evento'='batizado' and h->>'pastor'='Pessoa fictícia BAT 03'), 'histórico';

  -- Encerramento com motivo e nova candidatura (inscrição pela Secretaria; encerramento pela liderança).
  perform set_config('request.jwt.claims',claims[15],true);
  cand_y:=public.batismo_candidato_definir(gen_random_uuid(),b,jsonb_build_object('pessoa_id',pessoas[14],'curso_id',curso));
  execute 'reset role'; select versao, curriculo_id=cv2 into strict v, ok from genesis_private.batismo_candidatos where candidato_id=cand_y; execute 'set local role authenticated';
  assert ok, 'nova candidatura recebe a versão vigente (v2)';
  perform set_config('request.jwt.claims',claims[2],true);
  begin perform public.batismo_candidato_atualizar(gen_random_uuid(),b,cand_y,v,'encerrar','{}'); raise exception 'Encerrado sem motivo'; exception when invalid_parameter_value then null; end;
  perform public.batismo_candidato_atualizar(gen_random_uuid(),b,cand_y,v,'encerrar',jsonb_build_object('motivo','Mudou de cidade'));
  perform set_config('request.jwt.claims',claims[15],true);
  assert public.batismo_candidato_definir(gen_random_uuid(),b,jsonb_build_object('pessoa_id',pessoas[14],'curso_id',curso))<>cand_y, 'nova candidatura após encerramento';
  perform set_config('request.jwt.claims',claims[2],true);

  -- Isolamento e modos.
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert jsonb_array_length(public.batismo_painel(b)->'pessoas')>=4, 'admin lê painel';
  perform set_config('request.jwt.claims',claims[8],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.batismo_painel(b); raise exception 'Admin do Rio leu a Bahia'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),true);
  begin perform public.batismo_painel(b); raise exception 'Painel no Modo Genesiano'; exception when insufficient_privilege then null; end;
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  perform set_config('request.jwt.claims',claims[9],true);
  begin perform public.batismo_historico(b,cand_g); raise exception 'Líder do Rio leu histórico'; exception when insufficient_privilege then null; end;
  assert public.batismo_menor_detalhe(b,cand_m) is null, 'líder do Rio sem avaliação';
  -- Visão própria (Modo Genesiano).
  perform set_config('request.jwt.claims',claims[5],true); perform public.alternar_modo_sessao(gen_random_uuid(),true);
  minha:=public.batismo_minha();
  assert minha->>'situacao'='batizado' and minha->>'fase'='batizado' and (minha->'progresso'->>'completo')::boolean, 'Meu batismo: '||minha;
  perform set_config('request.jwt.claims',claims[11],true);
  assert public.batismo_minha()->>'situacao'='nao_batizado' and public.batismo_minha()->>'fase' is null, 'Meu batismo sem candidatura';

  -- Anônimo não executa.
  execute 'set local role anon';
  perform set_config('request.jwt.claims','{"role":"anon"}',true);
  begin perform public.batismo_painel(b); raise exception 'Anônimo leu painel'; exception when insufficient_privilege then null; end;
  begin perform public.batismo_minha(); raise exception 'Anônimo leu Meu batismo'; exception when insufficient_privilege then null; end;

  execute 'reset role';
  assert exists(select 1 from genesis_private.curso_historico where curso_id=curso and evento='equivalencia_batismo'), 'histórico da equivalência';
  select count(*) into n from genesis_private.eventos_auditoria e where e.ator_usuario_id=any(usuarios)
    and e.acao like 'batismo_%';
  assert n>=25, 'auditoria: '||n;
end
$test$;
select 'adendo15_batismo ok' as resultado;
rollback;
