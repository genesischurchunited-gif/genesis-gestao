-- A15-18/A15-19: transporte do batismo ao Cadastro Único pelo caminho real do Connect (connect_acompanhar 'vinculacao').
-- Complementa adendo15_batismo.sql, que aciona o gatilho por UPDATE direto. Dados fictícios; transação com ROLLBACK.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; conta uuid; sessao uuid; pessoa uuid; usuario uuid; pessoas uuid[]:='{}'; usuarios uuid[]:='{}'; claims text[]:='{}';
  k uuid; v integer;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  -- 1 gestão United, 2 admin do campus e líder do Connect, 3 cadastro de destino (mesmo nome, nascimento e telefone do contato).
  for i in 1..3 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'batv-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values(case when i=3 then 'Contato Fictício BATV' else 'Pessoa fictícia BATV '||i end) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,b,now()-interval '1 day');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,b,1);
    insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,whatsapp,registrado_por) values(pessoa,'1993-03-03','75988860001',usuario);
    pessoas:=array_append(pessoas,pessoa); usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,papel,concedido_por_usuario_id) values(usuarios[1],'global','united_gestao',usuarios[1]);
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id) values(usuarios[2],'campus',b,'admin_campus',usuarios[1]);
  insert into genesis_private.connect_contatos(campus_id,nome,sexo,nascimento,telefone,cidade,bairro,classificacao,intencao)
    values(b,'Contato Fictício BATV','feminino','1993-03-03','75988860001','Feira de Santana','Centro','visitante','integrar') returning contato_id into k;
  -- Batismo anterior informado enquanto o contato não tinha cadastro (registro direto: a RPC já é coberta em adendo15_batismo.sql).
  insert into genesis_private.batismo_declaracoes(campus_id,contato_id,situacao,igreja,data_batismo,forma,autor)
    values(b,k,'batizado_anterior','Igreja Evangélica Fictícia BATV','2012-12-12','imersao',usuarios[2]);

  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  perform public.connect_equipe_definir(gen_random_uuid(),b,pessoas[2],'lider');
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  execute 'reset role'; select versao into strict v from genesis_private.connect_contatos where contato_id=k; execute 'set local role authenticated';
  perform public.connect_acompanhar(gen_random_uuid(),b,k,v,'vinculacao',jsonb_build_object('pessoa',pessoas[3]));
  execute 'reset role';
  assert (select pessoa_id=pessoas[3] from genesis_private.connect_contatos where contato_id=k), 'vínculo feito pelo Connect';
  assert exists(select 1 from genesis_private.batismos x where x.pessoa_id=pessoas[3] and x.igreja='Igreja Evangélica Fictícia BATV'
    and x.data_batismo='2012-12-12' and x.reconhecido_por_usuario_id=usuarios[2] and x.campus_contexto_id=b), 'batismo transportado';
  assert (select batismo_id is not null from genesis_private.batismo_declaracoes where contato_id=k), 'declaração ligada ao registro';
  assert genesis_private.batismo_situacao(pessoas[3],null)='batizado_anterior', 'situação pelo cadastro';
end
$test$;
select 'adendo15_batismo_vinculacao ok' as resultado;
rollback;
