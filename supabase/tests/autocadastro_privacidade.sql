-- Executar dentro da transação de teste e sempre reverter ao final.
do $teste$
declare bahia uuid; rio uuid; admin_auth uuid:=gen_random_uuid(); admin_p uuid; admin_uid uuid; sessao uuid:=gen_random_uuid();
  visitante uuid:=gen_random_uuid(); menor uuid; adulto uuid; cadastro uuid; pedido uuid;
  sistema uuid; op uuid:=gen_random_uuid(); tentativa uuid:=gen_random_uuid();
  ficha jsonb:='{"nome":"Teste sintético Gênesis pessoa A","nascimento":"1990-01-01","whatsapp":"75912345678","instagram":"@teste","profissoes":["Médico","Professor"],"tipo_documento":"DNI","documento":"TESTGEN11"}';
  ficha_menor jsonb:=jsonb_build_object('nome','Teste sintético Gênesis menor','nascimento',(current_date-interval '8 years')::date);
begin
  select campus_id into strict bahia from public.campus where codigo='bahia';
  select campus_id into strict rio from public.campus where codigo='rio';
  assert (select count(*) from public.campus c where public.config_autocadastro(c.codigo,'pt') is not null)=4;
  assert has_function_privilege('anon','public.config_autocadastro(text,text)','execute');
  assert not has_function_privilege('anon','public.enviar_autocadastro(uuid,text,jsonb,uuid,uuid,text)','execute');
  assert not has_table_privilege('authenticated','genesis_private.autocadastros','select');

  insert into auth.users(id,email,email_confirmed_at)
    values(admin_auth,'genesis-test-admin-'||admin_auth||'@example.invalid',now()),
      (visitante,'genesis-test-visitor-'||visitante||'@example.invalid',now());
  insert into auth.sessions(id,user_id) values(sessao,admin_auth);
  insert into public.pessoas(nome) values('Teste sintético Gênesis operador') returning pessoa_id into admin_p;
  insert into genesis_private.usuarios(auth_user_id,pessoa_id,ativo) values(admin_auth,admin_p,true) returning usuario_id into admin_uid;
  insert into genesis_private.atribuicoes_acesso(usuario_id,campus_id,escopo,papel,concedido_por_usuario_id)
    values(admin_uid,bahia,'campus','admin_campus',admin_uid);
  perform set_config('request.jwt.claims',jsonb_build_object('sub',admin_auth,'role','authenticated','aal','aal1','session_id',sessao)::text,true);
  assert genesis_private.pessoas_admin(bahia);
  assert not genesis_private.pessoas_admin(rio);
  begin
    perform public.listar_autocadastros(rio);
    raise exception 'Falha no isolamento da fila';
  exception when insufficient_privilege then null; end;

  adulto:=public.cadastrar_ficha_pessoa(op,bahia,ficha,null);
  assert public.cadastrar_ficha_pessoa(op,bahia,ficha,null)=adulto;
  assert public.ficha_pessoa(adulto,bahia)->'profissoes'=ficha->'profissoes';
  assert public.ficha_pessoa(adulto,rio) is null;
  assert (select situacao_codigo='frequentador' from genesis_private.historico_situacao_eclesiastica where pessoa_id=adulto);
  begin
    perform public.cadastrar_ficha_pessoa(gen_random_uuid(),bahia,ficha,null);
    raise exception 'Falha no bloqueio de duplicidade';
  exception when unique_violation then null; end;
  begin
    perform public.cadastrar_ficha_pessoa(gen_random_uuid(),bahia,ficha_menor,null);
    raise exception 'Falha na exigência de responsável';
  exception when invalid_parameter_value then null; end;
  menor:=public.cadastrar_ficha_pessoa(gen_random_uuid(),bahia,ficha_menor,adulto);
  assert (select situacao_codigo='genesiano' from genesis_private.historico_situacao_eclesiastica where pessoa_id=menor);
  assert (select responsavel_pessoa_id=adulto from genesis_private.cadastro_pessoal where pessoa_id=menor);
  perform public.corrigir_nascimento_pessoa(gen_random_uuid(),adulto,bahia,1,'1990-01-02','Teste de correção');
  assert public.ficha_pessoa(adulto,bahia)->>'nascimento'='1990-01-02';

  perform set_config('request.jwt.claims',jsonb_build_object('sub',visitante,'role','authenticated')::text,true);
  begin
    perform public.enviar_autocadastro(tentativa,'bahia',ficha,gen_random_uuid(),null,'pt');
    raise exception 'Falha no bloqueio por termos não publicados';
  exception when invalid_parameter_value then null; end;
  insert into genesis_private.termos_lgpd(versao,idioma,conteudo,finalidade,publicado_em)
    values('teste-sistema-'||tentativa,'pt','Texto fictício para teste','sistema',statement_timestamp()) returning termo_id into sistema;
  ficha:=(ficha-'whatsapp'-'instagram')||jsonb_build_object(
    'nome','Teste sintético Gênesis pessoa B','documento','TESTGEN12',
    'email_contato','genesis-test-visitor-'||visitante||'@example.invalid',
    'escolaridade','Ensino superior','como_conheceu','Convite de amigo','batismo_declarado','Não');
  begin
    perform public.enviar_autocadastro(tentativa,'bahia',ficha-'escolaridade',sistema,null,'pt');
    raise exception 'Faltou validar escolaridade';
  exception when invalid_parameter_value then null; end;
  begin
    perform public.enviar_autocadastro(tentativa,'bahia',ficha-'como_conheceu',sistema,null,'pt');
    raise exception 'Faltou validar origem';
  exception when invalid_parameter_value then null; end;
  begin
    perform public.enviar_autocadastro(tentativa,'bahia',ficha-'batismo_declarado',sistema,null,'pt');
    raise exception 'Faltou validar batismo';
  exception when invalid_parameter_value then null; end;
  begin
    perform public.enviar_autocadastro(tentativa,'bahia',ficha||'{"email_contato":"outro@example.invalid"}',sistema,null,'pt');
    raise exception 'Faltou validar e-mail da conta';
  exception when invalid_parameter_value then null; end;
  pedido:=public.enviar_autocadastro(tentativa,'bahia',ficha,sistema,null,'pt');
  assert public.enviar_autocadastro(tentativa,'bahia',ficha,sistema,null,'pt')=pedido;
  assert jsonb_array_length(public.meus_autocadastros('bahia'))=1;
  assert jsonb_array_length(public.meus_autocadastros('rio'))=0;
  begin
    perform public.listar_autocadastros(bahia);
    raise exception 'Falha no bloqueio do visitante';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',admin_auth,'role','authenticated','aal','aal1','session_id',sessao)::text,true);
  assert (select count(*) from jsonb_array_elements(public.listar_autocadastros(bahia)) s where s->>'solicitacao_id'=pedido::text)=1;
  perform public.revisar_autocadastro(gen_random_uuid(),pedido,bahia,true);
  select pessoa_id into strict cadastro from genesis_private.autocadastros where solicitacao_id=pedido and estado='aprovado' and dados is null;
  assert (select count(*) from genesis_private.aceites_lgpd where pessoa_id=cadastro)=1;
  assert public.ficha_pessoa(cadastro,bahia)->>'como_conheceu'='Convite de amigo';
  assert (select count(*) from genesis_private.atribuicoes_acesso where usuario_id in
    (select usuario_id from genesis_private.usuarios where pessoa_id=cadastro))=0;
end $teste$;
select 'cadastro de adulto e menor, validação, duplicidade, correção, revisão, aceites, idempotência e isolamento: OK' resultado;
