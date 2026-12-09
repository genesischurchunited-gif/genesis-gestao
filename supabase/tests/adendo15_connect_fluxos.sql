begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; papel text; conta uuid; sessao uuid; pessoa uuid; usuario uuid; campus_alvo uuid;
  pessoas uuid[]:='{}'; usuarios uuid[]:='{}'; claims text[]:='{}';
  grupo uuid; encaminhamento uuid; contato uuid; operacao uuid:=gen_random_uuid(); dados jsonb; resultado jsonb;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  assert not has_function_privilege('anon','public.connect_acolher(uuid,uuid,jsonb)','execute');
  assert not has_table_privilege('authenticated','genesis_private.connect_contatos','select');
  for i in 1..5 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid(); campus_alvo:=case when i=5 then r else b end;
    insert into auth.users(id,email,email_confirmed_at) values(conta,'connect-teste-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia Connect '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,campus_alvo,now()-interval '1 day');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,campus_alvo,1);
    pessoas:=array_append(pessoas,pessoa); usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,papel,concedido_por_usuario_id)
    values(usuarios[1],'global','united_gestao',usuarios[1]);
  -- The existing mode authorization recognizes local institutional leadership.
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id)
    values(usuarios[2],'campus',b,'visualizador',usuarios[1]),(usuarios[3],'campus',b,'visualizador',usuarios[1]),
      (usuarios[4],'campus',b,'visualizador',usuarios[1]),(usuarios[5],'campus',r,'visualizador',usuarios[1]);

  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true);
  assert public.connect_contexto()='[]'::jsonb;
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin
    perform public.connect_equipe_definir(gen_random_uuid(),b,pessoas[1],'lider');
    raise exception 'Autonomeação permitida';
  exception when insufficient_privilege then null; end;
  perform public.connect_equipe_definir(gen_random_uuid(),b,pessoas[2],'lider');
  perform public.connect_equipe_definir(gen_random_uuid(),b,pessoas[3],'integrante');
  perform public.connect_equipe_definir(gen_random_uuid(),b,pessoas[4],'integrante');
  perform public.connect_equipe_definir(gen_random_uuid(),r,pessoas[5],'lider');
  assert jsonb_array_length(public.connect_painel(b)->'contatos')=0;

  perform set_config('request.jwt.claims',claims[2],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  dados:=jsonb_build_object('nome','Contato fictício de teste A15','sexo','feminino','nascimento','1997-01-03',
    'telefone','75999999999','cidade','Feira de Santana','bairro','Fictício','classificacao','visitante',
    'intencao','integrar','canal','recepcao','primeira_visita',true);
  assert public.connect_acolher(operacao,b,dados)=operacao;
  assert public.connect_acolher(operacao,b,dados)=operacao;
  perform public.connect_acolher(gen_random_uuid(),b,dados||jsonb_build_object('primeira_visita',false));
  resultado:=public.connect_painel(b)->'contatos';
  assert jsonb_array_length(resultado)=1;
  contato:=(resultado->0->>'contato_id')::uuid;
  assert jsonb_array_length(public.connect_detalhes(b,contato))=2;
  assert not (resultado->0 ? 'nascimento');
  perform public.connect_atribuir(gen_random_uuid(),b,array[contato],pessoas[3]);

  perform set_config('request.jwt.claims',claims[3],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  resultado:=public.connect_painel(b)->'contatos';
  assert jsonb_array_length(resultado)=1;
  perform public.connect_acompanhar(gen_random_uuid(),b,contato,(resultado->0->>'versao')::integer,'contato',
    jsonb_build_object('canal','ligacao','resultado','sem_resposta'));
  assert (public.connect_painel(b)->'contatos'->0->>'tentativa')::boolean;

  perform set_config('request.jwt.claims',claims[2],true);
  perform public.connect_atribuir(gen_random_uuid(),b,array[contato],pessoas[4]);

  perform set_config('request.jwt.claims',claims[3],true);
  assert jsonb_array_length(public.connect_painel(b)->'contatos')=0;
  begin
    perform public.connect_detalhes(b,contato);
    raise exception 'Histórico visível após redistribuição';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claims',claims[4],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  resultado:=public.connect_painel(b)->'contatos';
  assert jsonb_array_length(resultado)=1;
  perform public.connect_acompanhar(gen_random_uuid(),b,contato,(resultado->0->>'versao')::integer,'encerramento',
    jsonb_build_object('motivo','sem_retorno'));
  resultado:=public.connect_painel(b)->'contatos';
  assert resultado->0->>'motivo'='sem_retorno';
  perform public.connect_acompanhar(gen_random_uuid(),b,contato,(resultado->0->>'versao')::integer,'reabertura','{}');
  assert jsonb_array_length(public.connect_detalhes(b,contato))=7;
  assert public.connect_painel(b)->'contatos'->0->>'encerrado_em' is null;

  perform set_config('request.jwt.claims',claims[5],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin
    perform public.connect_detalhes(b,contato);
    raise exception 'Histórico visível em outro campus';
  exception when insufficient_privilege then null; end;
  execute 'reset role';

  insert into genesis_private.gcs(campus_id,nome,bairro,dia_semana,horario,ativo)
  values(b,'GC fictício A15','Centro',3,'19:00',true) returning gc_id into grupo;
  insert into genesis_private.gc_liderancas(gc_id,pessoa_id,inicio) values(grupo,pessoas[3],now()-interval '1 hour');
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[4],true);
  -- Outros GCs fictícios do Homologa podem existir no campus: confere a presença do GC do teste.
  assert exists(select 1 from jsonb_array_elements(public.connect_gc_opcoes(b,contato)->'grupos') g where g->>'id'=grupo::text);
  encaminhamento:=public.connect_gc_enviar(gen_random_uuid(),b,contato,grupo);
  assert public.connect_gc_enviar(gen_random_uuid(),b,contato,grupo)=encaminhamento;
  assert public.connect_gc_recebidos(b)='[]'::jsonb;
  perform set_config('request.jwt.claims',claims[5],true);
  assert public.connect_gc_recebidos(b)='[]'::jsonb;
  begin
    perform public.connect_gc_responder(gen_random_uuid(),b,encaminhamento,'recebido');
    raise exception 'Outro campus respondeu';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[3],true);
  assert jsonb_array_length(public.connect_gc_recebidos(b))=1;
  assert not (public.connect_gc_recebidos(b)->0 ? 'telefone');
  perform public.connect_gc_responder(gen_random_uuid(),b,encaminhamento,'recebido');
  perform public.connect_gc_responder(gen_random_uuid(),b,encaminhamento,'conectado');
  perform set_config('request.jwt.claims',claims[4],true);
  assert public.connect_gc_opcoes(b,contato)->'historico'->0->>'resultado'='conectado';
  execute 'reset role';

  -- Avança apenas a linha de tempo fictícia para exercitar os gatilhos sem espera real.
  update genesis_private.connect_contatos set iniciado_em=now()-interval '6 days' where contato_id=contato;
  update genesis_private.connect_historico h set registrado_em=now()-interval '6 days'
    where h.contato_id=contato and h.tipo in ('reabertura','contato');
  insert into genesis_private.connect_historico(contato_id,tipo,autor,registrado_em,dados)
  values(contato,'contato',usuarios[4],now()-interval '72 hours','{"resultado":"sem_resposta"}');
  insert into genesis_private.connect_historico(contato_id,tipo,autor,registrado_em,dados)
  values(contato,'contato',usuarios[4],now()-interval '71 hours','{"resultado":"sem_resposta"}');
  insert into genesis_private.connect_historico(contato_id,tipo,autor,registrado_em,dados)
  values(contato,'contato',usuarios[4],now()-interval '48 hours','{"resultado":"efetivo"}');
  insert into genesis_private.connect_historico(contato_id,tipo,autor,registrado_em,dados)
  values(contato,'contato',usuarios[4],now()-interval '35 hours','{"resultado":"sem_resposta"}');
  insert into genesis_private.connect_historico(contato_id,tipo,autor,registrado_em,dados)
  values(contato,'contato',usuarios[4],now()-interval '12 hours','{"resultado":"sem_resposta"}');
  assert (select c.encerrado_em is null from genesis_private.connect_contatos c where c.contato_id=contato);
  insert into genesis_private.connect_historico(contato_id,tipo,autor,registrado_em,dados)
  values(contato,'contato',usuarios[4],now()-interval '11 hours','{"resultado":"sem_resposta"}');
  insert into genesis_private.connect_historico(contato_id,tipo,autor,registrado_em,dados)
  values(contato,'contato',usuarios[4],now()+interval '13 hours','{"resultado":"sem_resposta"}');
  assert (select c.motivo='sem_retorno' from genesis_private.connect_contatos c where c.contato_id=contato);
  assert exists(select 1 from genesis_private.connect_historico h where h.contato_id=contato and h.dados->>'automatico'='true');
  assert (select count(*) from genesis_private.connect_historico h where h.contato_id=contato and h.tipo='atribuicao')=2;
  assert (select count(*) from genesis_private.connect_contatos c where c.contato_id=contato and c.pessoa_id is null)=1;
end
$test$;
select 'Connect: acolhimento idempotente, deduplicação, distribuição, histórico, reabertura, encaminhamento ao GC e três tentativas verificadas' as resultado;

rollback;
