-- A15-15 Trilha, A15-16 Gabinete Pastoral e A15-17 requisitos para servir (Etapa 05).
-- Currículo de três aulas, contagem em qualquer ordem e turma sem dupla contagem, equivalência curricular,
-- pendência automática de Gabinete, contato do Connect, painel, designação de pastores, Agenda, cancelamento,
-- Termo do Genesiano, parecer confidencial, autorizações excepcionais com 2FA e isolamento entre campi.
-- Dados fictícios; tudo dentro de transação com ROLLBACK.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; trilha uuid; fuso text; conta uuid; sessao uuid; pessoa uuid; usuario uuid; campus_alvo uuid;
  pessoas uuid[]:='{}'; usuarios uuid[]:='{}'; claims text[]:='{}'; contas uuid[]:='{}'; sessoes uuid[]:='{}'; aal2 text; aal2_lider text;
  curso uuid; t1 uuid; t2 uuid; t3 uuid; a1 uuid; a2 uuid; a3 uuid; b1 uuid; b2 uuid; b3 uuid; i_g1 uuid; i_g2 uuid; i_h1 uuid; i_k uuid; i_k2 uuid;
  k uuid; k2 uuid; k3 uuid; painel jsonb; ctx jsonb; minha jsonb; req jsonb; atend uuid; atend_h uuid; v integer; op uuid; termo uuid; exc uuid;
  futuro text; futuro_fim text; passado text; passado_fim text; ativ uuid; n integer; tabela text; funcao text;
begin
  select campus_id,fuso_iana into strict b,fuso from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  select componente_id into strict trilha from public.componentes_institucionais where codigo='trilha';
  futuro:=to_char((now() at time zone fuso)+interval '3 days','YYYY-MM-DD"T"HH24:MI');
  futuro_fim:=to_char((now() at time zone fuso)+interval '3 days 1 hour','YYYY-MM-DD"T"HH24:MI');
  passado:=to_char((now() at time zone fuso)-interval '2 hours','YYYY-MM-DD"T"HH24:MI');
  passado_fim:=to_char((now() at time zone fuso)-interval '1 hour','YYYY-MM-DD"T"HH24:MI');

  -- Superfície: tabelas sem acesso direto; anon não executa nenhuma RPC nova.
  foreach tabela in array array['trilha_curriculo','gabinete_pastores','gabinete_atendimentos','gabinete_historico','gabinete_pareceres','trilha_excecoes'] loop
    assert not has_table_privilege('authenticated','genesis_private.'||tabela,'select'), 'tabela exposta: '||tabela;
  end loop;
  foreach funcao in array array['trilha_contexto(uuid)','trilha_curriculo_definir(uuid,uuid,uuid,uuid)','trilha_aula_equivaler(uuid,uuid,uuid,smallint)',
      'trilha_painel(uuid)','gabinete_pastor_definir(uuid,uuid,uuid,boolean)','gabinete_agendar(uuid,uuid,uuid,integer,jsonb)',
      'gabinete_cancelar(uuid,uuid,uuid,integer,text)','gabinete_realizar(uuid,uuid,uuid,integer,text)','gabinete_parecer(uuid,uuid)',
      'gabinete_historico(uuid,uuid)','trilha_minha()','trilha_termo_assinar(uuid,uuid)','trilha_excecao_conceder(uuid,uuid,uuid,text,text)',
      'trilha_excecao_revogar(uuid,uuid,uuid,text)','servir_requisitos(uuid,uuid,uuid)'] loop
    assert not has_function_privilege('anon','public.'||funcao,'execute'), 'anon executa '||funcao;
    assert has_function_privilege('authenticated','public.'||funcao,'execute'), 'authenticated sem '||funcao;
  end loop;
  assert not has_function_privilege('authenticated','genesis_private.trilha_situacao(uuid,uuid,uuid)','execute');

  -- 1 admin Bahia, 2 líder da Trilha, 3 e 4 futuros pastores, 5 genesiano G (aluno), 6 genesiano H (aluno),
  -- 7 admin Rio, 8 líder da Trilha no Rio, 9 genesiano sem papel.
  for i in 1..9 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid(); campus_alvo:=case when i in (7,8) then r else b end;
    insert into auth.users(id,email,email_confirmed_at) values(conta,'tri-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia TRI '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,campus_alvo,now()-interval '1 day');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,campus_alvo,1);
    insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,registrado_por) values(pessoa,'1990-01-01',usuario);
    pessoas:=array_append(pessoas,pessoa); usuarios:=array_append(usuarios,usuario); contas:=array_append(contas,conta); sessoes:=array_append(sessoes,sessao);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  aal2:=jsonb_build_object('sub',contas[1],'role','authenticated','aal','aal2','session_id',sessoes[1],
    'amr',jsonb_build_array(jsonb_build_object('method','totp','timestamp',extract(epoch from now())::bigint-60)))::text;
  aal2_lider:=jsonb_build_object('sub',contas[2],'role','authenticated','aal','aal2','session_id',sessoes[2],
    'amr',jsonb_build_array(jsonb_build_object('method','totp','timestamp',extract(epoch from now())::bigint-60)))::text;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id)
    select usuarios[i],'campus',case when i in (7,8) then r else b end,case when i in (1,7) then 'admin_campus' else 'visualizador' end,usuarios[1]
    from generate_series(1,9) i;
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor) values
    (b,trilha,pessoas[2],usuarios[1]),(r,trilha,pessoas[8],usuarios[7]);

  -- Motor de Cursos (já testado em adendo15_cursos): curso da Trilha, turma de referência T1 (3 aulas),
  -- turma montada do zero T2 (3 aulas com chaves próprias) e turma incompleta T3 (2 aulas).
  insert into genesis_private.cursos(componente_id,titulo,criado_por) values(trilha,'Trilha fictícia TRI',usuarios[2]) returning curso_id into curso;
  insert into genesis_private.curso_edicoes(curso_id,campus_id,identificacao,limite,situacao,criado_por,publico)
    values(curso,b,'Turma TRI 1',30,'aberta',usuarios[2],'genesianos') returning edicao_id into t1;
  insert into genesis_private.curso_edicoes(curso_id,campus_id,identificacao,limite,situacao,criado_por,publico)
    values(curso,b,'Turma TRI 2 (do zero)',30,'aberta',usuarios[2],'externo') returning edicao_id into t2;
  insert into genesis_private.curso_edicoes(curso_id,campus_id,identificacao,limite,situacao,criado_por,publico)
    values(curso,b,'Turma TRI 3 (incompleta)',30,'planejada',usuarios[2],'genesianos') returning edicao_id into t3;
  insert into genesis_private.curso_aulas(edicao_id,ordem,titulo) values(t1,1,'Aula 1') returning aula_id into a1;
  insert into genesis_private.curso_aulas(edicao_id,ordem,titulo) values(t1,2,'Aula 2') returning aula_id into a2;
  insert into genesis_private.curso_aulas(edicao_id,ordem,titulo) values(t1,3,'Aula 3') returning aula_id into a3;
  insert into genesis_private.curso_aulas(edicao_id,ordem,titulo) values(t2,1,'Encontro A') returning aula_id into b1;
  insert into genesis_private.curso_aulas(edicao_id,ordem,titulo) values(t2,2,'Encontro B') returning aula_id into b2;
  insert into genesis_private.curso_aulas(edicao_id,ordem,titulo) values(t2,3,'Encontro C') returning aula_id into b3;
  insert into genesis_private.curso_aulas(edicao_id,ordem,titulo) values(t3,1,'Só 1'),(t3,2,'Só 2');
  -- Contatos: K (sem cadastro), K2 (já vinculado a H) e K3 (encaminhado à Trilha pelo Connect, sem aula).
  insert into genesis_private.connect_contatos(campus_id,nome,sexo,nascimento,telefone,cidade,bairro,classificacao,intencao)
    values(b,'Contato Fictício TRI K','feminino','1995-05-05','75988880001','Feira de Santana','Centro','visitante','integrar') returning contato_id into k;
  insert into genesis_private.connect_contatos(campus_id,nome,sexo,nascimento,telefone,cidade,bairro,classificacao,intencao,pessoa_id)
    values(b,'Contato Fictício TRI K2','masculino','1992-02-02','75988880002','Feira de Santana','Centro','visitante','integrar',pessoas[6]) returning contato_id into k2;
  insert into genesis_private.connect_contatos(campus_id,nome,sexo,nascimento,telefone,cidade,bairro,classificacao,intencao)
    values(b,'Contato Fictício TRI K3','feminino','1999-09-09','75988880003','Feira de Santana','Centro','novo_convertido','integrar') returning contato_id into k3;
  insert into genesis_private.connect_historico(contato_id,tipo,autor,dados) values(k3,'trilha',usuarios[2],'{}');
  insert into genesis_private.curso_inscricoes(edicao_id,pessoa_id,telefone,origem,criado_por) values(t1,pessoas[5],'75999990005','proprio',usuarios[5]) returning inscricao_id into i_g1;
  insert into genesis_private.curso_inscricoes(edicao_id,pessoa_id,telefone,origem,criado_por) values(t2,pessoas[5],'75999990005','proprio',usuarios[5]) returning inscricao_id into i_g2;
  insert into genesis_private.curso_inscricoes(edicao_id,pessoa_id,telefone,origem,criado_por) values(t1,pessoas[6],'75999990006','proprio',usuarios[6]) returning inscricao_id into i_h1;
  insert into genesis_private.curso_inscricoes(edicao_id,contato_id,telefone,origem,criado_por) values(t2,k,'75988880001','lideranca',usuarios[2]) returning inscricao_id into i_k;
  insert into genesis_private.curso_inscricoes(edicao_id,contato_id,telefone,origem,criado_por) values(t2,k2,'75988880002','lideranca',usuarios[2]) returning inscricao_id into i_k2;

  execute 'set local role authenticated';

  -- Contexto: só liderança da Trilha, pastor designado ou admin do campus.
  perform set_config('request.jwt.claims',claims[9],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert public.trilha_contexto(b)='{}'::jsonb, 'genesiano sem papel sem contexto';
  perform set_config('request.jwt.claims',claims[8],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert public.trilha_contexto(b)='{}'::jsonb, 'líder do Rio sem contexto na Bahia';
  assert public.trilha_contexto(r)->>'papel'='lider', 'líder do Rio no Rio';

  -- Currículo: só a liderança da Trilha do campus; turma de referência com exatamente três aulas; definido uma vez.
  begin perform public.trilha_curriculo_definir(gen_random_uuid(),b,curso,t1); raise exception 'Líder do Rio definiu currículo na Bahia';
  exception when insufficient_privilege then null; end;
  begin perform public.trilha_curriculo_definir(gen_random_uuid(),r,curso,t1); raise exception 'Turma de outro campus usada como referência';
  exception when invalid_parameter_value then null; end;
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.trilha_curriculo_definir(gen_random_uuid(),b,curso,t1); raise exception 'Admin sem liderança definiu currículo';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.trilha_curriculo_definir(gen_random_uuid(),b,curso,t3); raise exception 'Turma com duas aulas aceita';
  exception when invalid_parameter_value then null; end;
  op:=gen_random_uuid();
  assert public.trilha_curriculo_definir(op,b,curso,t1)=curso;
  assert public.trilha_curriculo_definir(op,b,curso,t1)=curso, 'idempotência';
  begin perform public.trilha_curriculo_definir(gen_random_uuid(),b,curso,t2); raise exception 'Currículo redefinido';
  exception when unique_violation then null; end;
  ctx:=public.trilha_contexto(b);
  assert ctx->>'papel'='lider' and exists(select 1 from jsonb_array_elements(ctx->'cursos') x
    where (x->>'curso_id')::uuid=curso and jsonb_array_length(x->'curriculo')=3), 'currículo no contexto';

  -- Presenças: a2 (aula 2) antes da 1; aula do zero ainda sem equivalência não conta.
  execute 'reset role';
  insert into genesis_private.curso_presencas(aula_id,inscricao_id,pessoa_id,reposicao,registrado_por) values
    (a2,i_g1,pessoas[5],false,usuarios[2]),(b1,i_g2,pessoas[5],false,usuarios[2]);
  assert genesis_private.trilha_aulas(pessoas[5],null)='{2}'::smallint[], 'aula sem equivalência não conta';
  execute 'set local role authenticated';

  -- Equivalência: liderança; um número por turma; abre pendências de quem completa.
  perform set_config('request.jwt.claims',claims[1],true);
  begin perform public.trilha_aula_equivaler(gen_random_uuid(),b,b1,1::smallint); raise exception 'Admin equivaleu aula';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.trilha_aula_equivaler(gen_random_uuid(),b,b1,1::smallint);
  perform public.trilha_aula_equivaler(gen_random_uuid(),b,b2,2::smallint);
  begin perform public.trilha_aula_equivaler(gen_random_uuid(),b,b3,2::smallint); raise exception 'Dois encontros com o mesmo número';
  exception when unique_violation then null; end;
  begin perform public.trilha_aula_equivaler(gen_random_uuid(),b,b3,4::smallint); raise exception 'Número fora do currículo';
  exception when invalid_parameter_value then null; end;
  perform public.trilha_aula_equivaler(gen_random_uuid(),b,b3,3::smallint);
  execute 'reset role';
  assert genesis_private.trilha_aulas(pessoas[5],null)='{1,2}'::smallint[], 'equivalência passa a contar';
  assert not exists(select 1 from genesis_private.gabinete_atendimentos where pessoa_id=pessoas[5]), 'duas aulas não abrem Gabinete';

  -- Terceira aula (em outra turma) abre a pendência automaticamente; aula repetida não conta duas vezes.
  insert into genesis_private.curso_presencas(aula_id,inscricao_id,pessoa_id,reposicao,registrado_por) values(a3,i_g1,pessoas[5],false,usuarios[2]);
  assert genesis_private.trilha_aulas(pessoas[5],null)='{1,2,3}'::smallint[];
  select atendimento_id into strict atend from genesis_private.gabinete_atendimentos where pessoa_id=pessoas[5] and situacao='aberto' and campus_id=b;
  assert exists(select 1 from genesis_private.gabinete_historico where atendimento_id=atend and evento='aberto' and (dados->>'automatico')::boolean);
  insert into genesis_private.curso_presencas(aula_id,inscricao_id,pessoa_id,reposicao,registrado_por) values(a1,i_g1,pessoas[5],false,usuarios[2]);
  assert cardinality(genesis_private.trilha_aulas(pessoas[5],null))=3, 'sem dupla contagem';
  assert (select count(*) from genesis_private.gabinete_atendimentos where pessoa_id=pessoas[5])=1, 'uma pendência por pessoa';

  -- Contato sem cadastro (K) e contato vinculado a H (K2 + presença direta de H): histórico integrado.
  insert into genesis_private.curso_presencas(aula_id,inscricao_id,contato_id,reposicao,registrado_por) values
    (b1,i_k,k,false,usuarios[2]),(b2,i_k,k,false,usuarios[2]),(b3,i_k,k,false,usuarios[2]);
  assert exists(select 1 from genesis_private.gabinete_atendimentos where contato_id=k and pessoa_id is null), 'pendência do contato';
  insert into genesis_private.curso_presencas(aula_id,inscricao_id,pessoa_id,reposicao,registrado_por) values(a1,i_h1,pessoas[6],false,usuarios[2]);
  insert into genesis_private.curso_presencas(aula_id,inscricao_id,contato_id,reposicao,registrado_por) values
    (b2,i_k2,k2,false,usuarios[2]),(b3,i_k2,k2,false,usuarios[2]);
  select atendimento_id into strict atend_h from genesis_private.gabinete_atendimentos where pessoa_id=pessoas[6];
  assert not exists(select 1 from genesis_private.gabinete_atendimentos where contato_id=k2), 'contato vinculado usa o cadastro';
  execute 'set local role authenticated';

  -- Painel: liderança vê inscritos, contatos e pendências; resumo por fase. Outros perfis recusados.
  painel:=public.trilha_painel(b);
  assert exists(select 1 from jsonb_array_elements(painel->'pessoas') x where (x->>'pessoa_id')::uuid=pessoas[5] and x->>'fase'='aguarda_gabinete'
    and x->>'telefone'='75999990005' and not (x->>'termo')::boolean), 'G aguarda Gabinete';
  assert exists(select 1 from jsonb_array_elements(painel->'pessoas') x where (x->>'pessoa_id')::uuid=pessoas[6] and x->>'fase'='aguarda_gabinete'), 'H aguarda Gabinete';
  assert exists(select 1 from jsonb_array_elements(painel->'pessoas') x where (x->>'contato_id')::uuid=k and x->>'fase'='aguarda_gabinete'
    and not (x->>'cadastro')::boolean), 'contato K aguarda Gabinete';
  assert exists(select 1 from jsonb_array_elements(painel->'pessoas') x where (x->>'contato_id')::uuid=k3 and x->>'fase'='nao_iniciou'), 'K3 encaminhado';
  assert not exists(select 1 from jsonb_array_elements(painel->'pessoas') x where (x->>'contato_id')::uuid=k2), 'K2 aparece pelo cadastro de H';
  assert (painel->'resumo'->>'aguarda_gabinete')::int>=3;
  assert not exists(select 1 from jsonb_array_elements(painel->'pessoas') x where x ? 'parecer'), 'painel sem parecer';
  perform set_config('request.jwt.claims',claims[9],true);
  begin perform public.trilha_painel(b); raise exception 'Genesiano sem papel leu o painel'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[7],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.trilha_painel(b); raise exception 'Admin do Rio leu a Bahia'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),true);
  begin perform public.trilha_painel(b); raise exception 'Painel no Modo Genesiano'; exception when insufficient_privilege then null; end;
  perform public.alternar_modo_sessao(gen_random_uuid(),false);

  -- Designação de pastores: liderança ou admin; sem autodesignação; só genesiano do campus.
  perform set_config('request.jwt.claims',claims[9],true);
  begin perform public.gabinete_pastor_definir(gen_random_uuid(),b,pessoas[3],true); raise exception 'Genesiano designou pastor';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[7],true);
  begin perform public.gabinete_pastor_definir(gen_random_uuid(),b,pessoas[3],true); raise exception 'Admin do Rio designou na Bahia';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[2],true);
  begin perform public.gabinete_pastor_definir(gen_random_uuid(),b,pessoas[2],true); raise exception 'Autodesignação aceita';
  exception when insufficient_privilege then null; end;
  begin perform public.gabinete_pastor_definir(gen_random_uuid(),b,pessoas[8],true); raise exception 'Pessoa do Rio designada';
  exception when insufficient_privilege then null; end;
  perform public.gabinete_pastor_definir(gen_random_uuid(),b,pessoas[3],true);
  perform set_config('request.jwt.claims',claims[1],true);
  perform public.gabinete_pastor_definir(gen_random_uuid(),b,pessoas[4],true);
  begin perform public.gabinete_pastor_definir(gen_random_uuid(),b,pessoas[4],true); raise exception 'Designação duplicada';
  exception when unique_violation then null; end;
  perform set_config('request.jwt.claims',claims[3],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert public.trilha_contexto(b)->>'papel'='pastor', 'pastor designado tem contexto';

  -- Agendamento: pastor só para si; data futura; Agenda com tipo Atendimento, visibilidade de gestão, sem o nome do atendido.
  begin perform public.gabinete_agendar(gen_random_uuid(),b,atend,1,jsonb_build_object('pastor_id',pessoas[4],'inicio',futuro,'fim',futuro_fim));
    raise exception 'Pastor agendou para outro pastor'; exception when insufficient_privilege then null; end;
  begin perform public.gabinete_agendar(gen_random_uuid(),b,atend,1,jsonb_build_object('pastor_id',pessoas[3],'inicio',passado,'fim',passado_fim));
    raise exception 'Data passada aceita'; exception when invalid_parameter_value then null; end;
  begin perform public.gabinete_agendar(gen_random_uuid(),b,atend,1,jsonb_build_object('pastor_id',pessoas[9],'inicio',futuro,'fim',futuro_fim));
    raise exception 'Pastor não designado'; exception when insufficient_privilege then null; end;
  perform public.gabinete_agendar(gen_random_uuid(),b,atend,1,jsonb_build_object('pastor_id',pessoas[3],'inicio',futuro,'fim',futuro_fim,'local','Sala fictícia'));
  begin perform public.gabinete_agendar(gen_random_uuid(),b,atend,1,jsonb_build_object('pastor_id',pessoas[3],'inicio',futuro,'fim',futuro_fim));
    raise exception 'Versão antiga aceita'; exception when serialization_failure then null; end;
  perform set_config('request.jwt.claims',claims[9],true);
  begin perform public.gabinete_agendar(gen_random_uuid(),b,atend,2,jsonb_build_object('pastor_id',pessoas[3],'inicio',futuro,'fim',futuro_fim));
    raise exception 'Genesiano agendou'; exception when insufficient_privilege then null; end;
  execute 'reset role';
  select atividade_id into strict ativ from genesis_private.gabinete_atendimentos where atendimento_id=atend and situacao='agendado' and pastor_id=pessoas[3];
  assert exists(select 1 from genesis_private.agenda_atividades a join genesis_private.agenda_tipos t using(tipo_id)
    where a.atividade_id=ativ and t.referencia='atendimento' and a.visibilidade='gestao' and a.titulo='Gabinete Pastoral' and a.estado='confirmada'), 'atividade na Agenda';
  assert exists(select 1 from genesis_private.agenda_compromissos where atividade_id=ativ and usuario_id=usuarios[3] and ativo), 'compromisso do pastor';
  execute 'set local role authenticated';

  -- Reagendamento pela liderança para outro pastor; compromisso transferido.
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.gabinete_agendar(gen_random_uuid(),b,atend,2,jsonb_build_object('pastor_id',pessoas[4],'inicio',futuro,'fim',futuro_fim));
  execute 'reset role';
  assert exists(select 1 from genesis_private.agenda_compromissos where atividade_id=ativ and usuario_id=usuarios[4] and ativo);
  assert not exists(select 1 from genesis_private.agenda_compromissos where atividade_id=ativ and usuario_id=usuarios[3] and ativo), 'compromisso anterior inativo';
  execute 'set local role authenticated';

  -- Cancelamento: o pastor anterior não cancela; a liderança cancela; a pendência volta a aberto.
  perform set_config('request.jwt.claims',claims[3],true);
  begin perform public.gabinete_cancelar(gen_random_uuid(),b,atend,3,'Motivo fictício'); raise exception 'Pastor não designado cancelou';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[2],true);
  begin perform public.gabinete_cancelar(gen_random_uuid(),b,atend,3,''); raise exception 'Cancelamento sem motivo';
  exception when invalid_parameter_value then null; end;
  perform public.gabinete_cancelar(gen_random_uuid(),b,atend,3,'Motivo fictício');
  execute 'reset role';
  assert (select situacao from genesis_private.gabinete_atendimentos where atendimento_id=atend)='aberto', 'cancelar não conclui';
  assert (select estado from genesis_private.agenda_atividades where atividade_id=ativ)='cancelada';
  execute 'set local role authenticated';
  perform public.gabinete_agendar(gen_random_uuid(),b,atend,4,jsonb_build_object('pastor_id',pessoas[3],'inicio',futuro,'fim',futuro_fim));

  -- Realização: só o pastor do agendamento; exige o Termo do Genesiano.
  perform set_config('request.jwt.claims',claims[4],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.gabinete_realizar(gen_random_uuid(),b,atend,5,null); raise exception 'Outro pastor realizou';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[2],true);
  begin perform public.gabinete_realizar(gen_random_uuid(),b,atend,5,null); raise exception 'Liderança realizou';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[3],true);
  begin perform public.gabinete_realizar(gen_random_uuid(),b,atend,5,null); raise exception 'Realizado sem Termo';
  exception when invalid_parameter_value then null; end;

  -- Termo: sem texto publicado, não há assinatura; com termo fictício publicado, assina ao final das três aulas.
  perform set_config('request.jwt.claims',claims[5],true); perform public.alternar_modo_sessao(gen_random_uuid(),true);
  minha:=public.trilha_minha();
  assert minha->>'fase'='gabinete_agendado' and not (minha->>'pode_assinar')::boolean and not (minha->>'termo_publicado')::boolean
    and not minha ? 'dispensa_gabinete', 'visão própria sem termo publicado';
  execute 'reset role';
  insert into genesis_private.termos_lgpd(versao,idioma,conteudo,publicado_em,finalidade)
    values('teste-tri-'||gen_random_uuid(),'pt','Texto fictício de teste do Termo do Genesiano.',now(),'genesiano') returning termo_id into termo;
  update genesis_private.cadastro_pessoal set nascimento=current_date-interval '15 years' where pessoa_id=pessoas[6];
  execute 'set local role authenticated';
  minha:=public.trilha_minha();
  assert (minha->>'pode_assinar')::boolean and (minha->'termo_texto'->>'id')::uuid=termo, 'pode assinar';
  begin perform public.trilha_termo_assinar(gen_random_uuid(),gen_random_uuid()); raise exception 'Termo inexistente aceito';
  exception when invalid_parameter_value then null; end;
  op:=gen_random_uuid();
  perform public.trilha_termo_assinar(op,termo);
  begin perform public.trilha_termo_assinar(gen_random_uuid(),termo); raise exception 'Assinatura duplicada';
  exception when unique_violation then null; end;
  assert (public.trilha_minha()->>'termo')::boolean and public.trilha_minha()->'termo_texto'='null'::jsonb, 'assinado';
  perform set_config('request.jwt.claims',claims[6],true);
  begin perform public.trilha_termo_assinar(gen_random_uuid(),termo); raise exception 'Menor assinou';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[9],true);
  begin perform public.trilha_termo_assinar(gen_random_uuid(),termo); raise exception 'Assinou sem as aulas';
  exception when invalid_parameter_value then null; end;

  -- Realização com parecer confidencial: só o autor lê.
  perform set_config('request.jwt.claims',claims[3],true);
  perform public.gabinete_realizar(gen_random_uuid(),b,atend,5,'Parecer fictício de teste');
  begin perform public.gabinete_realizar(gen_random_uuid(),b,atend,6,null); raise exception 'Realizado duas vezes';
  exception when invalid_parameter_value then null; end;
  assert public.gabinete_parecer(b,atend)->>'texto'='Parecer fictício de teste', 'autor lê o parecer';
  perform set_config('request.jwt.claims',claims[2],true);
  assert public.gabinete_parecer(b,atend) is null, 'liderança não lê o parecer';
  assert (select array_agg(h->>'evento' order by o) from jsonb_array_elements(public.gabinete_historico(b,atend)) with ordinality x(h,o))
    @> array['aberto','agendado','reagendado','cancelado','realizado'], 'histórico completo';
  assert not exists(select 1 from jsonb_array_elements(public.gabinete_historico(b,atend)) x where x::text like '%Parecer fictício%'), 'histórico sem parecer';
  perform set_config('request.jwt.claims',claims[4],true);
  assert public.gabinete_parecer(b,atend) is null, 'outro pastor não lê o parecer';
  perform set_config('request.jwt.claims',claims[9],true);
  begin perform public.gabinete_historico(b,atend); raise exception 'Genesiano leu histórico'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[5],true);
  minha:=public.trilha_minha();
  assert minha->>'fase'='concluida' and (minha->>'concluida')::boolean and minha::text not like '%Parecer fictício%', 'Trilha concluída';
  assert minha->>'concluida_em' is not null and exists(select 1 from jsonb_array_elements(minha->'historico') x where x->>'evento'='concluida'), 'conclusão registrada';
  assert public.gabinete_parecer(b,atend) is null, 'atendido não lê o parecer';

  -- Autorizações excepcionais: admin com 2FA recente; sem autoconcessão; liderança sem gestão recusada.
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.trilha_excecao_conceder(gen_random_uuid(),b,pessoas[9],'trilha','Justificativa fictícia longa'); raise exception 'Exceção sem 2FA';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',aal2_lider,true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.trilha_excecao_conceder(gen_random_uuid(),b,pessoas[9],'trilha','Justificativa fictícia longa'); raise exception 'Liderança concedeu exceção';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',aal2,true);
  begin perform public.trilha_excecao_conceder(gen_random_uuid(),b,pessoas[1],'trilha','Justificativa fictícia longa'); raise exception 'Autoconcessão';
  exception when insufficient_privilege then null; end;
  begin perform public.trilha_excecao_conceder(gen_random_uuid(),b,pessoas[9],'trilha','curta'); raise exception 'Justificativa curta';
  exception when invalid_parameter_value then null; end;
  begin perform public.trilha_excecao_conceder(gen_random_uuid(),b,pessoas[8],'trilha','Justificativa fictícia longa'); raise exception 'Pessoa de outro campus';
  exception when insufficient_privilege then null; end;
  exc:=public.trilha_excecao_conceder(gen_random_uuid(),b,pessoas[9],'trilha','Justificativa fictícia longa');
  perform public.trilha_excecao_conceder(gen_random_uuid(),b,pessoas[6],'gabinete','Dispensa fictícia de Gabinete');
  perform set_config('request.jwt.claims',claims[9],true); perform public.alternar_modo_sessao(gen_random_uuid(),true);
  assert (public.trilha_minha()->>'pode_assinar')::boolean and (public.trilha_minha()->>'excecao_trilha')::boolean, 'exceção permite assinar antes';
  perform set_config('request.jwt.claims',claims[1],true);
  begin perform public.trilha_excecao_revogar(gen_random_uuid(),b,exc,'Motivo fictício'); raise exception 'Revogação sem 2FA';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',aal2,true);
  perform public.trilha_excecao_revogar(gen_random_uuid(),b,exc,'Motivo fictício');
  begin perform public.trilha_excecao_revogar(gen_random_uuid(),b,exc,'Motivo fictício'); raise exception 'Revogada duas vezes';
  exception when invalid_parameter_value then null; end;
  perform set_config('request.jwt.claims',claims[9],true);
  assert not (public.trilha_minha()->>'pode_assinar')::boolean, 'revogada não permite assinar';

  -- Requisitos para servir: checklist separado; dispensa de Gabinete com aviso; elegibilidade não é nomeação.
  perform set_config('request.jwt.claims',claims[1],true);
  req:=public.servir_requisitos(b,pessoas[5],trilha);
  assert exists(select 1 from jsonb_array_elements(req->'requisitos') x where x->>'codigo'='trilha' and x->>'estado'='atendido')
    and exists(select 1 from jsonb_array_elements(req->'requisitos') x where x->>'codigo'='gabinete' and x->>'estado'='atendido')
    and exists(select 1 from jsonb_array_elements(req->'requisitos') x where x->>'codigo'='termo' and x->>'estado'='atendido')
    and exists(select 1 from jsonb_array_elements(req->'requisitos') x where x->>'codigo'='batismo' and x->>'estado'='pendente')
    and exists(select 1 from jsonb_array_elements(req->'requisitos') x where x->>'codigo'='gc' and x->>'estado'='alerta')
    and exists(select 1 from jsonb_array_elements(req->'requisitos') x where x->>'codigo'='idade' and x->>'estado'='atendido')
    and (req->>'trilha_concluida')::boolean, 'requisitos de G';
  req:=public.servir_requisitos(b,pessoas[6],trilha);
  assert exists(select 1 from jsonb_array_elements(req->'requisitos') x where x->>'codigo'='gabinete' and x->>'estado'='dispensado' and x->>'aviso' is not null)
    and exists(select 1 from jsonb_array_elements(req->'requisitos') x where x->>'codigo'='termo' and x->>'estado'='pendente')
    and exists(select 1 from jsonb_array_elements(req->'requisitos') x where x->>'codigo'='idade' and x->>'estado'='pendente')
    and exists(select 1 from jsonb_array_elements(req->'requisitos') x where x->>'codigo'='menor' and x->>'estado'='pendente')
    and not (req->>'trilha_concluida')::boolean, 'requisitos de H (menor, Gabinete dispensado, Termo jamais dispensado)';
  perform set_config('request.jwt.claims',claims[2],true);
  assert jsonb_array_length(public.servir_requisitos(b,pessoas[5],trilha)->'requisitos')=8, 'líder ministerial consulta';
  begin perform public.servir_requisitos(b,pessoas[8],trilha); raise exception 'Pessoa de outro campus'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[9],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.servir_requisitos(b,pessoas[5],trilha); raise exception 'Genesiano sem liderança consultou'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[7],true);
  begin perform public.servir_requisitos(b,pessoas[5],trilha); raise exception 'Admin do Rio consultou a Bahia'; exception when insufficient_privilege then null; end;

  -- Anônimo não executa.
  execute 'set local role anon';
  perform set_config('request.jwt.claims','{"role":"anon"}',true);
  begin perform public.trilha_painel(b); raise exception 'Anônimo leu painel'; exception when insufficient_privilege then null; end;

  execute 'reset role';
  assert not exists(select 1 from genesis_private.gabinete_atendimentos g where g.atendimento_id in (atend,atend_h) and g.campus_id<>b), 'campus da pendência';
  assert exists(select 1 from genesis_private.curso_historico where curso_id=curso and evento='aula_equivalencia'), 'histórico da equivalência';
  select count(*) into n from genesis_private.eventos_auditoria e where e.ator_usuario_id=any(usuarios)
    and e.acao in ('trilha_curriculo_definir','trilha_aula_equivaler','gabinete_pastor_definir','gabinete_agendar','gabinete_cancelar',
      'gabinete_realizar','trilha_termo_assinar','trilha_excecao_conceder','trilha_excecao_revogar');
  assert n>=14, 'auditoria: '||n;
end
$test$;
select 'adendo15_trilha_gabinete ok' as resultado;
rollback;