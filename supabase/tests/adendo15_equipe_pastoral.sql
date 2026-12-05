-- A15-06/08/10/11/22 · Equipe Pastoral, acolhimento por pastor, fila, Café na Agenda, Trilha e cuidado confidencial.
-- Dados fictícios; tudo dentro de transação com ROLLBACK.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; conta uuid; sessao uuid; pessoa uuid; usuario uuid; campus_alvo uuid;
  pessoas uuid[]:='{}'; usuarios uuid[]:='{}'; claims text[]:='{}'; contato uuid; outro uuid; cafe uuid; caso uuid; painel jsonb; v integer;
  sigilo text:='Motivo confidencial fictício '||gen_random_uuid();
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  assert not has_function_privilege('anon','public.pastoral_painel(uuid)','execute');
  assert not has_table_privilege('authenticated','genesis_private.pastoral_cuidados','select');

  -- 1 responsável, 2 pastor, 3 integrante do Connect, 4 presbítero de outro campus, 5 administrador do campus, 6 genesiano sem papel.
  for i in 1..6 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid(); campus_alvo:=case when i=4 then r else b end;
    insert into auth.users(id,email,email_confirmed_at) values(conta,'pastoral-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia Pastoral '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,campus_alvo,now()-interval '1 day');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,campus_alvo,1);
    pessoas:=array_append(pessoas,pessoa); usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id)
    values(usuarios[1],'campus',b,'visualizador',usuarios[5]),(usuarios[2],'campus',b,'visualizador',usuarios[5]),
      (usuarios[3],'campus',b,'visualizador',usuarios[5]),(usuarios[4],'campus',r,'visualizador',usuarios[5]),
      (usuarios[5],'campus',b,'admin_campus',usuarios[5]),(usuarios[6],'campus',b,'visualizador',usuarios[5]);
  insert into genesis_private.connect_equipe(campus_id,pessoa_id,papel,autor) values(b,pessoas[3],'integrante',usuarios[5]);
  insert into genesis_private.pastoral_equipe(campus_id,pessoa_id,papel,autor) values
    (b,pessoas[1],'responsavel',usuarios[5]),(b,pessoas[2],'pastor',usuarios[5]),(r,pessoas[4],'presbitero',usuarios[5]);

  execute 'set local role authenticated';
  -- Designação: só administrador do campus, nunca a si mesmo.
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.pastoral_designar(gen_random_uuid(),b,pessoas[6],'participante',true); raise exception 'Responsável designou';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[5],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.pastoral_designar(gen_random_uuid(),b,pessoas[5],'pastor',true); raise exception 'Autodesignação aceita';
  exception when insufficient_privilege then null; end;
  begin perform public.pastoral_designar(gen_random_uuid(),b,pessoas[4],'pastor',true); raise exception 'Pessoa de outro campus designada';
  exception when insufficient_privilege then null; end;
  perform public.pastoral_designar(gen_random_uuid(),b,pessoas[6],'participante',true);
  perform public.pastoral_designar(gen_random_uuid(),b,pessoas[6],'participante',false);
  execute 'reset role';
  assert not exists(select 1 from genesis_private.pastoral_equipe e where e.pessoa_id=pessoas[6] and e.fim_em is null);
  assert exists(select 1 from genesis_private.pastoral_equipe e where e.pessoa_id=pessoas[6] and e.fim_em is not null), 'histórico preservado';
  execute 'set local role authenticated';

  -- Genesiano sem papel não acolhe; pastor sem vínculo com o Connect acolhe na Sala Pastoral.
  perform set_config('request.jwt.claims',claims[6],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.connect_acolher(gen_random_uuid(),b,'{}'::jsonb); raise exception 'Sem papel acolheu';
  exception when insufficient_privilege then null; end;
  begin perform public.pastoral_painel(b); raise exception 'Sem papel abriu o painel';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert public.pastoral_contexto() @> to_jsonb(array[b]);
  perform public.connect_acolher(gen_random_uuid(),b,jsonb_build_object('nome','Convertido Fictício Pastoral','sexo','feminino','nascimento','1995-03-10',
    'telefone','(75) 97777-1111','cidade','Feira de Santana','bairro','Centro','classificacao','novo_convertido','intencao','integrar',
    'canal','sala_pastoral','primeira_visita',true));
  begin perform public.connect_painel(b); raise exception 'Pastor abriu o Connect';
  exception when insufficient_privilege then null; end;
  painel:=public.pastoral_painel(b);
  assert jsonb_array_length(painel->'fila')=0 and jsonb_array_length(painel->'cuidados')=0, 'pastor sem designação de responsável não vê a fila';

  -- Responsável vê a fila com quem acolheu e a origem.
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  painel:=public.pastoral_painel(b);
  select (x->>'contato_id')::uuid into strict contato from jsonb_array_elements(painel->'fila') x where x->>'nome'='Convertido Fictício Pastoral';
  assert (select x->>'acolhido_por'='Pessoa fictícia Pastoral 2' and x->>'origem'='sala_pastoral' from jsonb_array_elements(painel->'fila') x where (x->>'contato_id')::uuid=contato);
  execute 'reset role';
  assert (select h.dados->>'atuacao' from genesis_private.connect_historico h where h.contato_id=contato and h.tipo='acolhimento')='equipe_pastoral';
  update genesis_private.connect_contatos set responsavel=pessoas[3] where contato_id=contato;
  insert into genesis_private.connect_contatos(campus_id,nome,sexo,nascimento,telefone,cidade,bairro,classificacao,intencao)
    values(b,'Outro Contato Fictício','masculino','1990-01-01','75966665555','Feira de Santana','Centro','visitante','integrar') returning contato_id into outro;
  execute 'set local role authenticated';

  -- Café: atividade única na Agenda; convites; presença só após o início; histórico.
  begin perform public.pastoral_cafe_criar(gen_random_uuid(),b,'{"titulo":"Café","inicio":"x","fim":"y"}'); raise exception 'Data inválida aceita';
  exception when invalid_parameter_value then null; end;
  cafe:=public.pastoral_cafe_criar(gen_random_uuid(),b,jsonb_build_object('titulo','Café de Recepção fictício',
    'inicio',to_char(now() at time zone 'America/Bahia'+interval '2 days','YYYY-MM-DD"T"HH24:00'),
    'fim',to_char(now() at time zone 'America/Bahia'+interval '2 days 2 hours','YYYY-MM-DD"T"HH24:00')));
  execute 'reset role';
  assert (select a.frequencia='unica' and a.estado='confirmada' and a.visibilidade='gestao' from genesis_private.pastoral_cafes f
    join genesis_private.agenda_atividades a using(atividade_id) where f.cafe_id=cafe);
  execute 'set local role authenticated';
  assert public.pastoral_convidar(gen_random_uuid(),b,cafe,array[contato,outro,contato])=2;
  assert public.pastoral_convidar(gen_random_uuid(),b,cafe,array[contato])=0, 'convite duplicado ignorado';
  perform public.pastoral_convite(gen_random_uuid(),b,cafe,contato,'confirmado');
  begin perform public.pastoral_convite(gen_random_uuid(),b,cafe,contato,'presente'); raise exception 'Presença antes do início';
  exception when invalid_parameter_value then null; end;
  execute 'reset role';
  update genesis_private.agenda_atividades a set inicio_local=inicio_local-interval '3 days',fim_local=fim_local-interval '3 days'
    from genesis_private.pastoral_cafes f where f.atividade_id=a.atividade_id and f.cafe_id=cafe;
  execute 'set local role authenticated';
  perform public.pastoral_convite(gen_random_uuid(),b,cafe,contato,'presente');
  perform public.pastoral_convite(gen_random_uuid(),b,cafe,outro,'ausente');
  execute 'reset role';
  assert (select count(*) from genesis_private.connect_historico h where h.contato_id=contato and h.tipo='cafe')=3;
  execute 'set local role authenticated';
  painel:=public.pastoral_painel(b);
  assert (select x->>'cafe' from jsonb_array_elements(painel->'fila') x where (x->>'contato_id')::uuid=outro)='ausente', 'ausência registrada sem bloqueio';
  begin perform public.pastoral_convidar(gen_random_uuid(),b,cafe,array[outro]); raise exception 'Convite em café encerrado';
  exception when invalid_parameter_value then null; end;

  -- Trilha: encaminhamento único, independente do Café.
  perform public.pastoral_trilha(gen_random_uuid(),b,outro);
  begin perform public.pastoral_trilha(gen_random_uuid(),b,outro); raise exception 'Trilha duplicada';
  exception when invalid_parameter_value then null; end;

  -- Cuidado pastoral: integrante solicita só para seu contato; leitura restrita.
  perform set_config('request.jwt.claims',claims[3],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.pastoral_cuidado_solicitar(gen_random_uuid(),b,outro,sigilo); raise exception 'Integrante solicitou para contato alheio';
  exception when insufficient_privilege then null; end;
  caso:=public.pastoral_cuidado_solicitar(gen_random_uuid(),b,contato,sigilo);
  begin perform public.pastoral_painel(b); raise exception 'Integrante do Connect abriu a equipe pastoral';
  exception when insufficient_privilege then null; end;
  assert position(sigilo in public.connect_painel(b)::text)=0, 'sem conteúdo confidencial no painel do Connect';
  assert position(sigilo in public.connect_detalhes(b,contato)::text)=0, 'sem conteúdo confidencial no detalhe do Connect';

  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert jsonb_array_length(public.pastoral_painel(b)->'cuidados')=0, 'pastor não atribuído não lê';
  begin perform public.pastoral_cuidado_atualizar(gen_random_uuid(),b,caso,1,'nota','{"texto":"x"}'); raise exception 'Pastor não atribuído anotou';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claims',claims[5],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert jsonb_array_length(public.pastoral_painel(b)->'cuidados')=0, 'administrador do campus não lê cuidado';

  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  painel:=public.pastoral_painel(b);
  assert (select x->>'motivo' from jsonb_array_elements(painel->'cuidados') x where (x->>'caso_id')::uuid=caso)=sigilo;
  begin perform public.pastoral_cuidado_atualizar(gen_random_uuid(),b,caso,1,'atribuir',jsonb_build_object('pessoa',pessoas[6])); raise exception 'Atribuído a pessoa sem papel';
  exception when invalid_parameter_value then null; end;
  perform public.pastoral_cuidado_atualizar(gen_random_uuid(),b,caso,1,'atribuir',jsonb_build_object('pessoa',pessoas[2]));
  begin perform public.pastoral_cuidado_atualizar(gen_random_uuid(),b,caso,1,'nota','{"texto":"versão antiga"}'); raise exception 'Versão antiga aceita';
  exception when serialization_failure then null; end;

  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  painel:=public.pastoral_painel(b);
  select (x->>'versao')::int into strict v from jsonb_array_elements(painel->'cuidados') x where (x->>'caso_id')::uuid=caso;
  perform public.pastoral_cuidado_atualizar(gen_random_uuid(),b,caso,v,'nota','{"texto":"Atendimento fictício realizado."}');
  perform public.pastoral_cuidado_atualizar(gen_random_uuid(),b,caso,v+1,'encerrar','{}');
  perform public.pastoral_cuidado_atualizar(gen_random_uuid(),b,caso,v+2,'reabrir','{}');
  execute 'reset role';
  assert (select estado from genesis_private.pastoral_cuidados where caso_id=caso)='em_atendimento';
  execute 'set local role authenticated';

  perform set_config('request.jwt.claims',claims[4],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.pastoral_painel(b); raise exception 'Presbítero de outro campus abriu o painel';
  exception when insufficient_privilege then null; end;
  begin perform public.pastoral_cuidado_atualizar(gen_random_uuid(),b,caso,v+3,'nota','{"texto":"x"}'); raise exception 'Outro campus anotou';
  exception when insufficient_privilege then null; end;

  -- Auditoria guarda só hash do comando, nunca o texto confidencial.
  execute 'reset role';
  assert exists(select 1 from genesis_private.eventos_auditoria where acao='pastoral_cuidado_solicitar' and registro_id=caso);
  assert position(sigilo in (select coalesce(string_agg(to_jsonb(e)::text,''),'') from genesis_private.eventos_auditoria e where e.registro_id=caso))=0;

  -- Cancelamento do Café cancela a atividade da Agenda.
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  perform public.pastoral_cafe_cancelar(gen_random_uuid(),b,cafe);
  execute 'reset role';
  assert (select a.estado from genesis_private.pastoral_cafes f join genesis_private.agenda_atividades a using(atividade_id) where f.cafe_id=cafe)='cancelada';
  raise notice 'Etapa 03 · equipe pastoral, fila, Café, Trilha e cuidado confidencial: OK';
end $test$;
rollback;
