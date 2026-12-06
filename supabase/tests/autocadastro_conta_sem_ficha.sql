begin;
-- Aprovação de autocadastro: conta sem ficha reaproveitada; conta com ficha recusada; conta nova criada; idempotência; competência.
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; termo uuid; us uuid[]:='{}'; auths uuid[]:='{}'; claims text[]; conta uuid; sessao uuid; usuario uuid; x uuid;
  s1 uuid; s2 uuid; s3 uuid; op1 uuid:=gen_random_uuid(); e text; pid uuid; antiga uuid;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select termo_id into termo from genesis_private.termos_lgpd order by 1 limit 1;
  for k in 1..4 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'acf-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    auths:=array_append(auths,conta);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  -- 1: gestão (aprova). 2: conta de Gestão SEM ficha (solicitante). 3: conta COM ficha (duplicidade real). 4: sem conta interna (novo).
  insert into genesis_private.usuarios(auth_user_id,ativo) values(auths[1],true) returning usuario_id into usuario; us:=array_append(us,usuario);
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id) values(us[1],'global',null,'united_gestao',us[1]);
  insert into genesis_private.usuarios(auth_user_id,ativo) values(auths[2],true) returning usuario_id into usuario; us:=array_append(us,usuario);
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id) values(us[2],'campus',b,'operador',us[1]);
  insert into public.pessoas(nome) values('Pessoa fictícia ACF antiga') returning pessoa_id into antiga;
  insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(auths[3],true,antiga) returning usuario_id into usuario; us:=array_append(us,usuario);
  insert into genesis_private.autocadastros(autor_auth_id,campus_id,operacao_id,dados,termo_sistema)
    values(auths[2],b,gen_random_uuid(),jsonb_build_object('nome','Pessoa fictícia ACF dois','nascimento','1990-01-01'),termo) returning solicitacao_id into s1;
  insert into genesis_private.autocadastros(autor_auth_id,campus_id,operacao_id,dados,termo_sistema)
    values(auths[3],b,gen_random_uuid(),jsonb_build_object('nome','Pessoa fictícia ACF tres','nascimento','1990-01-01'),termo) returning solicitacao_id into s2;
  insert into genesis_private.autocadastros(autor_auth_id,campus_id,operacao_id,dados,termo_sistema)
    values(auths[4],b,gen_random_uuid(),jsonb_build_object('nome','Pessoa fictícia ACF quatro','nascimento','1990-01-01'),termo) returning solicitacao_id into s3;

  execute 'set local role authenticated';
  -- Sem competência (operador da Bahia sem administração de pessoas): recusado.
  perform set_config('request.jwt.claims',claims[2],true);
  begin perform public.revisar_autocadastro(gen_random_uuid(),s3,b,true); raise exception 'sem competência aprovou';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[1],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  -- Conta de Gestão sem ficha: aprovada, reaproveita a mesma conta, preserva atribuição.
  assert public.revisar_autocadastro(op1,s1,b,true)=s1;
  assert public.revisar_autocadastro(op1,s1,b,true)=s1, 'repetição com a mesma operação não duplica';
  execute 'reset role';
  select pessoa_id into pid from genesis_private.usuarios where usuario_id=us[2];
  assert pid is not null, 'conta recebeu a ficha';
  assert (select count(*) from genesis_private.usuarios where auth_user_id=auths[2])=1, 'sem conta duplicada';
  assert exists(select 1 from genesis_private.atribuicoes_acesso where usuario_id=us[2] and papel='operador' and revogado_em is null), 'acesso preservado';
  assert exists(select 1 from genesis_private.vinculos_pessoa_campus where pessoa_id=pid and campus_id=b and fim_em is null), 'vínculo ao campus do pedido';
  assert (select estado from genesis_private.autocadastros where solicitacao_id=s1)='aprovado';
  assert (select count(*) from genesis_private.aceites_lgpd where pessoa_id=pid)=1, 'aceite registrado uma vez';
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true);
  -- Conta que já tem ficha: duplicidade real, nada gravado.
  begin perform public.revisar_autocadastro(gen_random_uuid(),s2,b,true); raise exception 'duplicidade aprovada';
  exception when unique_violation then get stacked diagnostics e=message_text; assert e like 'A conta já possui cadastro%'; end;
  -- Conta nova: cria a conta interna normalmente.
  perform public.revisar_autocadastro(gen_random_uuid(),s3,b,true);
  execute 'reset role';
  assert (select estado from genesis_private.autocadastros where solicitacao_id=s2)='pendente', 'pedido duplicado intacto';
  assert (select pessoa_id from genesis_private.usuarios where usuario_id=us[3])=antiga, 'ficha existente não sobrescrita';
  assert (select count(*) from public.pessoas where nome='Pessoa fictícia ACF tres')=0, 'sem ficha criada na duplicidade';
  assert exists(select 1 from genesis_private.usuarios where auth_user_id=auths[4] and pessoa_id is not null and ativo), 'conta nova criada';
end $test$;
select 'autocadastro_conta_sem_ficha ok' resultado;
rollback;
