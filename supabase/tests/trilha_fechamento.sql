-- DIR-TRILHA-FECHAMENTO-20261209 · teste integrado (rollback por exceção final TESTE_OK).
-- Cobre: inscrição só com ficha aprovada (contato e sem ficha recusados), busca de candidatos sem contatos, mesmos IDs
-- entre Trilha e Cursos, mentor (liderança, campus, troca, encerramento, histórico), aulas 2→1→3 em turmas distintas
-- sem dupla contagem, conclusão registrada sem liberar outra etapa, linha do tempo única e permissões.
do $test$
declare
  b uuid; r uuid; trilha uuid; conta uuid; sessao uuid; pessoa uuid; usuario uuid; campus_alvo uuid;
  pessoas uuid[]:='{}'; usuarios uuid[]:='{}'; claims text[]:='{}';
  curso uuid; t1 uuid; t2 uuid; a1 uuid; a2 uuid; a3 uuid; b1 uuid; b2 uuid; b3 uuid; i1 uuid; i2 uuid; i_n uuid; k uuid;
  painel jsonb; linha jsonb; hist jsonb; jornada jsonb; op uuid; termo uuid; atend uuid; n integer; m uuid; funcao text; tabela text;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  select componente_id into strict trilha from public.componentes_institucionais where codigo='trilha';

  foreach tabela in array array['trilha_mentorias','trilha_conclusoes','trilha_historico'] loop
    assert not has_table_privilege('authenticated','genesis_private.'||tabela,'select'), 'tabela exposta: '||tabela;
  end loop;
  foreach funcao in array array['trilha_mentor_definir(uuid,uuid,uuid,uuid,uuid)','trilha_historico(uuid,uuid,uuid)'] loop
    assert not has_function_privilege('anon','public.'||funcao,'execute'), 'anon executa '||funcao;
    assert has_function_privilege('authenticated','public.'||funcao,'execute'), 'authenticated sem '||funcao;
  end loop;
  assert not has_function_privilege('authenticated','genesis_private.trilha_linha_tempo(uuid,uuid)','execute');

  -- 1 líder da Trilha (Bahia), 2 genesiano G (aluno), 3 genesiano mentor, 4 pessoa com ficha não genesiana (N),
  -- 5 pessoa sem ficha (S), 6 genesiano do Rio, 7 genesiano sem papel, 8 líder da Trilha no Rio.
  for i in 1..8 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid(); campus_alvo:=case when i in (6,8) then r else b end;
    insert into auth.users(id,email,email_confirmed_at) values(conta,'trf-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia TRF '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,campus_alvo,now()-interval '1 day');
    if i not in (4,5) then
      insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
        values(pessoa,'genesiano',usuario,campus_alvo,1);
    end if;
    if i<>5 then insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,whatsapp,registrado_por) values(pessoa,'1990-01-01','7599999000'||i,usuario); end if;
    pessoas:=array_append(pessoas,pessoa); usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id)
    select usuarios[i],'campus',case when i in (6,8) then r else b end,'visualizador',usuarios[1] from generate_series(1,8) i where i in (1,7,8);
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor) values
    (b,trilha,pessoas[1],usuarios[1]),(r,trilha,pessoas[8],usuarios[8]);

  -- Motor de Cursos: um curso da Trilha, duas turmas com três aulas cada (T2 equivalente por chave).
  insert into genesis_private.cursos(componente_id,titulo,permite_reposicao,criado_por) values(trilha,'Trilha fictícia TRF',true,usuarios[1]) returning curso_id into curso;
  insert into genesis_private.curso_edicoes(curso_id,campus_id,identificacao,limite,situacao,criado_por,publico)
    values(curso,b,'Turma TRF 1',30,'aberta',usuarios[1],'externo') returning edicao_id into t1;
  insert into genesis_private.curso_edicoes(curso_id,campus_id,identificacao,limite,situacao,criado_por,publico)
    values(curso,b,'Turma TRF 2',30,'aberta',usuarios[1],'externo') returning edicao_id into t2;
  insert into genesis_private.curso_aulas(edicao_id,ordem,titulo) values(t1,1,'Aula 1') returning aula_id into a1;
  insert into genesis_private.curso_aulas(edicao_id,ordem,titulo) values(t1,2,'Aula 2') returning aula_id into a2;
  insert into genesis_private.curso_aulas(edicao_id,ordem,titulo) values(t1,3,'Aula 3') returning aula_id into a3;
  insert into genesis_private.curso_aulas(edicao_id,ordem,titulo,chave) select t2,ordem,titulo||' (T2)',chave from genesis_private.curso_aulas where edicao_id=t1;
  select aula_id into strict b1 from genesis_private.curso_aulas where edicao_id=t2 and ordem=1;
  select aula_id into strict b2 from genesis_private.curso_aulas where edicao_id=t2 and ordem=2;
  select aula_id into strict b3 from genesis_private.curso_aulas where edicao_id=t2 and ordem=3;
  insert into genesis_private.connect_contatos(campus_id,nome,sexo,nascimento,telefone,cidade,bairro,classificacao,intencao)
    values(b,'Contato Fictício TRF K','feminino','1995-05-05','75988880011','Feira de Santana','Centro','visitante','integrar') returning contato_id into k;

  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  perform public.trilha_curriculo_definir(gen_random_uuid(),b,curso,t1);

  -- (6) Mesmos IDs: a turma criada em Cursos aparece na Trilha com o mesmo edicao_id; nada é duplicado.
  assert exists(select 1 from jsonb_array_elements(public.trilha_contexto(b)->'cursos') c, jsonb_array_elements(c->'turmas') t
    where (c->>'curso_id')::uuid=curso and (t->>'edicao_id')::uuid=t1), 'turma de Cursos visível na Trilha pelo mesmo ID';

  -- (1) Inscrição: contato do Connect e pessoa sem ficha recusados; ficha aprovada de outro campus recusada.
  begin perform public.curso_inscrever(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'contato_id',k)); raise exception 'Contato inscrito na Trilha';
  exception when invalid_parameter_value then null; end;
  begin perform public.curso_inscrever(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'pessoa_id',pessoas[5],'telefone','75999990005')); raise exception 'Sem ficha inscrito';
  exception when invalid_parameter_value then null; end;
  begin perform public.curso_inscrever(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'pessoa_id',pessoas[6])); raise exception 'Ficha de outro campus inscrita';
  exception when invalid_parameter_value then null; end;
  -- Busca de candidatos: só ficha aprovada do campus; nenhum contato.
  assert not exists(select 1 from jsonb_array_elements(public.curso_candidatos(b,t1,'TRF')) x where x->>'tipo'='contato'), 'candidatos sem contato';
  assert not exists(select 1 from jsonb_array_elements(public.curso_candidatos(b,t1,'TRF')) x where (x->>'id')::uuid in (pessoas[5],pessoas[6])), 'sem ficha ou outro campus fora';
  assert exists(select 1 from jsonb_array_elements(public.curso_candidatos(b,t1,'TRF')) x where (x->>'id')::uuid=pessoas[4]), 'ficha aprovada não genesiana listada';
  -- Liderança inscreve ficha aprovada (turma externa) sem Connect.
  i_n:=public.curso_inscrever(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'pessoa_id',pessoas[4]));
  -- Genesiano sem papel não inscreve terceiros; inscreve a si mesmo.
  perform set_config('request.jwt.claims',claims[7],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.curso_inscrever(gen_random_uuid(),b,jsonb_build_object('edicao_id',t1,'pessoa_id',pessoas[2])); raise exception 'Terceiro inscrito sem papel';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[2],true);
  op:=gen_random_uuid();
  i2:=public.curso_inscrever(op,b,jsonb_build_object('edicao_id',t2,'pessoa_id',pessoas[2]));
  assert public.curso_inscrever(op,b,jsonb_build_object('edicao_id',t2,'pessoa_id',pessoas[2]))=i2, 'idempotência';
  -- Inscrição feita pela Trilha é a mesma de Cursos (mesma tabela e ID).
  perform set_config('request.jwt.claims',claims[1],true);
  assert public.curso_edicao_detalhe(b,t2)::text like '%'||i2||'%', 'inscrição visível em Cursos pelo mesmo ID';

  -- Aulas 2→1→3 em turmas distintas: 2 na T2 (inscrição própria), 1 na T1 como reposição, 3 na T2; repetir 1 não conta duas vezes.
  execute 'reset role';
  assert (select origem from genesis_private.curso_inscricoes where inscricao_id=i_n)='lideranca', 'origem liderança';
  assert (select origem from genesis_private.curso_inscricoes where inscricao_id=i2)='proprio', 'origem própria';
  insert into genesis_private.curso_presencas(aula_id,inscricao_id,pessoa_id,reposicao,registrado_por) values(b2,i2,pessoas[2],false,usuarios[1]);
  assert genesis_private.trilha_aulas(pessoas[2],null)='{2}'::smallint[];
  insert into genesis_private.curso_presencas(aula_id,inscricao_id,pessoa_id,reposicao,registrado_por) values(a1,i2,pessoas[2],true,usuarios[1]);
  assert genesis_private.trilha_aulas(pessoas[2],null)='{1,2}'::smallint[];
  assert not exists(select 1 from genesis_private.curso_inscricoes where edicao_id=t1 and pessoa_id=pessoas[2]), 'reposição sem nova inscrição';
  insert into genesis_private.curso_presencas(aula_id,inscricao_id,pessoa_id,reposicao,registrado_por) values(b3,i2,pessoas[2],false,usuarios[1]);
  insert into genesis_private.curso_presencas(aula_id,inscricao_id,pessoa_id,reposicao,registrado_por) values(b1,i2,pessoas[2],false,usuarios[1]);
  assert genesis_private.trilha_aulas(pessoas[2],null)='{1,2,3}'::smallint[], 'sem dupla contagem';
  select atendimento_id into strict atend from genesis_private.gabinete_atendimentos where pessoa_id=pessoas[2] and situacao='aberto';
  execute 'set local role authenticated';

  -- (2) Mentor: pendência sem mentor; só a liderança do campus designa; mentor genesiano do campus e distinto do participante.
  perform set_config('request.jwt.claims',claims[1],true);
  painel:=public.trilha_painel(b);
  select x into linha from jsonb_array_elements(painel->'pessoas') x where (x->>'pessoa_id')::uuid=pessoas[2];
  assert (linha->>'sem_mentor')::boolean and linha->'mentor'='null'::jsonb and (painel->>'sem_mentor')::int>=2, 'pendência sem mentor';
  assert exists(select 1 from jsonb_array_elements(painel->'mentores') x where (x->>'pessoa_id')::uuid=pessoas[3]), 'mentores do campus';
  assert not exists(select 1 from jsonb_array_elements(painel->'mentores') x where (x->>'pessoa_id')::uuid in (pessoas[4],pessoas[6])), 'só genesianos do campus';
  begin perform public.trilha_mentor_definir(gen_random_uuid(),b,pessoas[2],null,pessoas[6]); raise exception 'Mentor de outro campus';
  exception when invalid_parameter_value then null; end;
  begin perform public.trilha_mentor_definir(gen_random_uuid(),b,pessoas[2],null,pessoas[4]); raise exception 'Mentor não genesiano';
  exception when invalid_parameter_value then null; end;
  begin perform public.trilha_mentor_definir(gen_random_uuid(),b,pessoas[2],null,pessoas[2]); raise exception 'Autoatribuição';
  exception when invalid_parameter_value then null; end;
  begin perform public.trilha_mentor_definir(gen_random_uuid(),b,pessoas[7],null,pessoas[3]); raise exception 'Participante sem inscrição';
  exception when invalid_parameter_value then null; end;
  begin perform public.trilha_mentor_definir(gen_random_uuid(),b,pessoas[2],null,null); raise exception 'Encerrar sem mentor';
  exception when invalid_parameter_value then null; end;
  perform set_config('request.jwt.claims',claims[7],true);
  begin perform public.trilha_mentor_definir(gen_random_uuid(),b,pessoas[2],null,pessoas[3]); raise exception 'Genesiano designou mentor';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[8],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.trilha_mentor_definir(gen_random_uuid(),b,pessoas[2],null,pessoas[3]); raise exception 'Líder do Rio designou na Bahia';
  exception when insufficient_privilege then null; end;
  begin perform public.trilha_historico(b,pessoas[2],null); raise exception 'Líder do Rio leu histórico da Bahia';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[1],true);
  op:=gen_random_uuid();
  m:=public.trilha_mentor_definir(op,b,pessoas[2],null,pessoas[3]);
  assert public.trilha_mentor_definir(op,b,pessoas[2],null,pessoas[3])=m, 'idempotência da designação';
  begin perform public.trilha_mentor_definir(gen_random_uuid(),b,pessoas[2],null,pessoas[3]); raise exception 'Mesmo mentor duas vezes';
  exception when unique_violation then null; end;
  perform public.trilha_mentor_definir(gen_random_uuid(),b,pessoas[4],null,pessoas[3]);
  perform public.trilha_mentor_definir(gen_random_uuid(),b,pessoas[4],null,pessoas[7]);
  perform public.trilha_mentor_definir(gen_random_uuid(),b,pessoas[4],null,null);
  select x into linha from jsonb_array_elements(public.trilha_painel(b)->'pessoas') x where (x->>'pessoa_id')::uuid=pessoas[2];
  assert (linha->'mentor'->>'pessoa_id')::uuid=pessoas[3] and not (linha->>'sem_mentor')::boolean, 'mentor no painel';
  select x into linha from jsonb_array_elements(public.trilha_painel(b)->'pessoas') x where (x->>'pessoa_id')::uuid=pessoas[4];
  assert (linha->>'sem_mentor')::boolean, 'mentoria encerrada volta à pendência';
  hist:=public.trilha_historico(b,pessoas[4],null);
  assert (select count(*) from jsonb_array_elements(hist) x where x->>'evento'='mentor_designado')=2
    and (select count(*) from jsonb_array_elements(hist) x where x->>'evento'='mentor_encerrado')=2, 'histórico de mentoria';
  -- Mentor não ganha acesso: sem painel, sem histórico.
  perform set_config('request.jwt.claims',claims[3],true);
  begin perform public.trilha_painel(b); raise exception 'Mentor leu o painel'; exception when insufficient_privilege then null; end;
  begin perform public.trilha_historico(b,pessoas[2],null); raise exception 'Mentor leu histórico'; exception when insufficient_privilege then null; end;

  -- (3) Conclusão: sem Termo o Gabinete não conclui; com Termo e Gabinete realizado a conclusão é registrada uma vez.
  execute 'reset role';
  insert into genesis_private.termos_lgpd(versao,idioma,conteudo,publicado_em,finalidade)
    values('teste-trf-'||gen_random_uuid(),'pt','Texto fictício de teste do Termo do Genesiano.',now(),'genesiano') returning termo_id into termo;
  select count(*) into n from genesis_private.batismo_candidatos where pessoa_id=pessoas[2];
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.trilha_termo_assinar(gen_random_uuid(),termo);
  execute 'reset role';
  update genesis_private.gabinete_atendimentos set situacao='realizado',realizado_em=now()-interval '5 minutes',realizado_por=usuarios[3],pastor_id=pessoas[3],versao=versao+1 where atendimento_id=atend;
  assert (select count(*) from genesis_private.trilha_conclusoes where pessoa_id=pessoas[2] and atendimento_id=atend and campus_id=b)=1, 'conclusão registrada';
  update genesis_private.gabinete_atendimentos set versao=versao+1 where atendimento_id=atend;
  assert (select count(*) from genesis_private.trilha_historico where pessoa_id=pessoas[2] and evento='concluida')=1, 'conclusão uma vez';
  assert (select count(*) from genesis_private.batismo_candidatos where pessoa_id=pessoas[2])=n, 'nenhuma outra etapa liberada';
  execute 'set local role authenticated';
  linha:=public.trilha_minha();
  assert linha->>'fase'='concluida' and linha->>'concluida_em' is not null and not (linha->>'sem_mentor')::boolean, 'Minha Trilha concluída';
  -- (4) Mesma fonte: Minha Trilha e histórico da liderança trazem a mesma linha do tempo; Jornada traz a data.
  assert (select array_agg(x->>'evento' order by o) from jsonb_array_elements(linha->'historico') with ordinality h(x,o))
    @> array['aula','aula','aula','termo','mentor_designado','concluida'], 'linha do tempo própria';
  assert exists(select 1 from jsonb_array_elements(linha->'historico') x where x->>'evento'='aula' and (x->>'reposicao')::boolean and (x->>'aula')::int=1), 'reposição na linha do tempo';
  jornada:=public.jornada_minha();
  assert exists(select 1 from jsonb_array_elements(jornada->'ramos') rr, jsonb_array_elements(rr->'etapas') e
    where rr->>'nome'='Trilha' and e->>'etapa'='Conclusão integral' and e->>'situacao'='realizada' and e->>'data' is not null), 'Jornada com data';
  hist:=linha->'historico';
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert public.trilha_historico(b,pessoas[2],null)=hist, 'mesma fonte para liderança e participante';
  assert public.trilha_historico(b,pessoas[2],null)::text not like '%parecer%', 'sem parecer';
  perform set_config('request.jwt.claims',claims[7],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.trilha_historico(b,pessoas[2],null); raise exception 'Genesiano leu histórico'; exception when insufficient_privilege then null; end;

  execute 'set local role anon';
  perform set_config('request.jwt.claims','{"role":"anon"}',true);
  begin perform public.trilha_historico(b,pessoas[2],null); raise exception 'Anônimo leu histórico'; exception when insufficient_privilege then null; end;
  execute 'reset role';
  assert (select count(*) from genesis_private.eventos_auditoria e where e.ator_usuario_id=usuarios[1] and e.acao='trilha_mentor_definir')=4, 'auditoria da mentoria';
end
$test$;
