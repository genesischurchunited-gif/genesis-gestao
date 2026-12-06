-- A15-21 · Jornada: versão de referência com ramos, alerta de revisão, editor com tipo e componentes,
-- histórico individual somente da própria pessoa. Dados fictícios; transação com ROLLBACK.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; fuso text; hoje date; conta uuid; sessao uuid; pessoa uuid; usuario uuid; pessoas uuid[]:='{}'; usuarios uuid[]:='{}'; claims text[]:='{}';
  k uuid; tipo uuid; ativ uuid; cafe uuid; grupo uuid; mapa jsonb; j jsonb; proc jsonb; ed jsonb; ok boolean; conteudo jsonb;
  etapa jsonb;
begin
  select campus_id,fuso_iana into strict b,fuso from public.campus where codigo='bahia';
  hoje:=(statement_timestamp() at time zone fuso)::date;
  assert not has_function_privilege('anon','public.jornada_minha()','execute'), 'anon sem jornada';
  -- 1 gestão United; 2 genesiano com Connect, Café, GC e batismo anterior; 3 genesiano sem registros.
  for i in 1..3 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'jor-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia JOR '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,b,now()-interval '30 days');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,b,1);
    if i<3 then insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,whatsapp,registrado_por) values(pessoa,'1990-01-01','7598887'||lpad(i::text,4,'0'),usuario); end if;
    pessoas:=array_append(pessoas,pessoa); usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,papel,concedido_por_usuario_id) values(usuarios[1],'global','united_gestao',usuarios[1]);
  insert into genesis_private.connect_contatos(campus_id,nome,sexo,nascimento,telefone,cidade,bairro,classificacao,intencao,pessoa_id)
    values(b,'Pessoa fictícia JOR 2','feminino','1990-01-01','75988870002','Feira de Santana','Centro','visitante','integrar',pessoas[2]) returning contato_id into k;
  insert into genesis_private.agenda_tipos(campus_id,nome) values(b,'Tipo fictício JOR') returning tipo_id into tipo;
  insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,fuso,frequencia,estado,visibilidade,autor)
    values(b,tipo,'Café fictício JOR','','presencial',hoje+time '09:00',hoje+time '10:00',fuso,'unica','realizada','gestao',usuarios[1]) returning atividade_id into ativ;
  insert into genesis_private.pastoral_cafes(campus_id,atividade_id,autor) values(b,ativ,usuarios[1]) returning cafe_id into cafe;
  insert into genesis_private.pastoral_convites(cafe_id,contato_id,estado,atualizado_por) values(cafe,k,'presente',usuarios[1]);
  insert into genesis_private.gcs(campus_id,nome,bairro,dia_semana,horario,ativo) values(b,'GC fictício JOR','Centro',3,'19:00',true) returning gc_id into grupo;
  insert into genesis_private.gc_participacoes(gc_id,pessoa_id,principal,concordancia,registrada_por) values(grupo,pessoas[2],true,'Concordância fictícia',usuarios[1]);
  insert into genesis_private.batismo_declaracoes(campus_id,contato_id,situacao,igreja,data_batismo,forma,autor)
    values(b,k,'batizado_anterior','Igreja Fictícia JOR','2010-10-10','imersao',usuarios[1]);

  -- Versão de referência e alerta de revisão.
  assert exists(select 1 from genesis_private.impactos_processos where regra_codigo='jornada-acolhimento' and alteracao like 'A15-21:%' and situacao='necessita_revisao'), 'alerta de revisão';
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  mapa:=public.mapa_institucional(b);
  select x into proc from jsonb_array_elements(mapa->'processos') x where x->>'codigo'='jornada-acolhimento';
  assert (proc->>'versao')::int>=2 and (proc->>'revisao_pendente')::boolean, 'mapa com versão nova e revisão pendente';
  assert (select array_agg(c->>'tipo' order by n) from jsonb_array_elements(proc->'conteudo'->'caminhos') with ordinality t(c,n))
    =array['principal','alternativo','paralelo','facultativo','paralelo','paralelo','paralelo','complementar','complementar','complementar'], 'ramos tipados';
  assert proc->'conteudo'->'caminhos'->3->>'nome'='Café' and proc->'conteudo'->'caminhos'->4->'etapas'->>0='Três aulas, em qualquer ordem', 'texto do A15-21';
  assert jsonb_array_length(proc->'conteudo'->'orientacoes')=9, 'orientações anteriores preservadas';
  assert mapa::text not like '%Pessoa fictícia JOR%', 'processo institucional sem dados individuais';

  -- Editor: aceita tipo e componentes válidos; recusa inválidos; conteúdo sem tipo continua válido.
  ed:=public.edicao_processo_institucional((proc->>'processo_id')::uuid);
  conteudo:=proc->'conteudo';
  ok:=false; begin perform public.salvar_processo_institucional(gen_random_uuid(),(proc->>'processo_id')::uuid,(proc->>'versao')::int,(proc->>'edicao')::int,
    jsonb_set(conteudo,'{caminhos,0,tipo}','"chefe"'),'salvar'); exception when invalid_parameter_value then ok:=true; end; assert ok, 'tipo inválido';
  ok:=false; begin perform public.salvar_processo_institucional(gen_random_uuid(),(proc->>'processo_id')::uuid,(proc->>'versao')::int,(proc->>'edicao')::int,
    jsonb_set(conteudo,'{caminhos,0,componentes}','["inexistente"]'),'salvar'); exception when invalid_parameter_value then ok:=true; end; assert ok, 'componente inválido';
  ok:=false; begin perform public.salvar_processo_institucional(gen_random_uuid(),(proc->>'processo_id')::uuid,(proc->>'versao')::int,(proc->>'edicao')::int,
    jsonb_set(conteudo,'{caminhos,0,extra}','1'),'salvar'); exception when invalid_parameter_value then ok:=true; end; assert ok, 'chave desconhecida';
  perform public.salvar_processo_institucional(gen_random_uuid(),(proc->>'processo_id')::uuid,(proc->>'versao')::int,(proc->>'edicao')::int,conteudo,'salvar');
  perform public.salvar_processo_institucional(gen_random_uuid(),(proc->>'processo_id')::uuid,(proc->>'versao')::int+1,1,
    jsonb_build_object('descricao','Sem tipo','caminhos',jsonb_build_array(jsonb_build_object('nome','Único','etapas',jsonb_build_array('Etapa'))),'orientacoes','[]'::jsonb),'salvar');
  -- Genesiano não edita.
  perform set_config('request.jwt.claims',claims[2],true);
  ok:=false; begin perform public.salvar_processo_institucional(gen_random_uuid(),(proc->>'processo_id')::uuid,(proc->>'versao')::int+1,2,conteudo,'salvar');
  exception when insufficient_privilege then ok:=true; end; assert ok, 'genesiano sem edição';

  -- Histórico individual: somente a própria pessoa; funciona no Modo Genesiano.
  j:=public.jornada_minha();
  assert jsonb_array_length(j->'ramos')=5, 'cinco ramos individuais';
  assert j#>>'{ramos,0,etapas,0,situacao}'='realizada', 'Connect realizado';
  assert j#>>'{ramos,1,etapas,0,situacao}'='realizada', 'Café realizado';
  assert j#>>'{ramos,2,etapas,0,situacao}'='nao_iniciada' and j#>>'{ramos,2,etapas,0,detalhe}'='0 de 3', 'Trilha não iniciada';
  assert j#>>'{ramos,2,etapas,1,situacao}'='realizada', 'Cadastro Único realizado';
  assert j#>>'{ramos,2,etapas,4,situacao}'='pendente', 'conclusão pendente';
  assert j#>>'{ramos,3,etapas,0,etapa}'='Batismo anterior reconhecido' and j#>>'{ramos,3,etapas,0,situacao}'='realizada', 'batismo anterior';
  assert j#>>'{ramos,4,etapas,0,situacao}'='realizada', 'GC realizado';
  assert j::text not like '%Sala Pastoral%' and j::text not like '%dispensa_gabinete%', 'sem dado pastoral confidencial';
  perform set_config('request.jwt.claims',claims[3],true);
  j:=public.jornada_minha();
  assert j#>>'{ramos,0,etapas,0,situacao}'='nao_aplicavel' and j#>>'{ramos,1,etapas,0,situacao}'='facultativa'
    and j#>>'{ramos,2,etapas,1,situacao}'='pendente' and j#>>'{ramos,3,etapas,0,situacao}'='nao_iniciada'
    and j#>>'{ramos,4,etapas,0,situacao}'='nao_iniciada', 'pessoa sem registros';
  assert j::text not like '%JOR 2%', 'não vê dados de outra pessoa';
  for etapa in select e from jsonb_array_elements(j->'ramos') r, jsonb_array_elements(r->'etapas') e loop
    assert etapa->>'situacao' in ('realizada','em_andamento','pendente','nao_iniciada','facultativa','nao_aplicavel','dispensada'), 'situação conhecida';
  end loop;
  perform set_config('request.jwt.claims','{}',true);
  assert public.jornada_minha()='{}'::jsonb, 'sem sessão não há jornada';
  execute 'reset role';
end
$test$;
select 'adendo15_jornada ok' as resultado;
rollback;