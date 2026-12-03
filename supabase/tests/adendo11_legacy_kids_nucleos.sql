begin;
set local plpgsql.check_asserts=on;
do $teste$
declare
  conta uuid:=gen_random_uuid();
  sessao uuid:=gen_random_uuid();
  sessao_pessoal uuid:=gen_random_uuid();
  pessoa uuid;
  usuario uuid;
  local_conta uuid:=gen_random_uuid();
  local_sessao uuid:=gen_random_uuid();
  local_pessoa uuid;
  local_usuario uuid;
  bahia uuid;
  rio uuid;
  grupo uuid;
  grupo_rio uuid;
  operacao uuid:=gen_random_uuid();
  claims jsonb;
  nome text:='Núcleo fictício '||left(gen_random_uuid()::text,8);
begin
  select campus_id into strict bahia from public.campus where codigo='bahia';
  select campus_id into strict rio from public.campus where codigo='rio';
  assert not has_function_privilege('anon','public.kids_nucleos(uuid)','execute');
  assert not has_table_privilege('authenticated','genesis_private.kids_nucleos','select');
  assert not has_table_privilege('authenticated','genesis_private.kids_nucleos','insert');
  assert (select relrowsecurity from pg_class where oid='genesis_private.kids_nucleos'::regclass);
  assert (select idade_minima_servico=14 from public.componentes_institucionais where codigo='kids');

  insert into auth.users(id,email,email_confirmed_at)
    values(conta,'kids-'||conta||'@example.invalid',now()),(local_conta,'kids-'||local_conta||'@example.invalid',now());
  insert into auth.sessions(id,user_id) values(sessao,conta),(sessao_pessoal,conta),(local_sessao,local_conta);
  insert into public.pessoas(nome) values('Gestor fictício Kids') returning pessoa_id into pessoa;
  insert into public.pessoas(nome) values('Administrador local fictício Kids') returning pessoa_id into local_pessoa;
  insert into genesis_private.usuarios(auth_user_id,pessoa_id,ativo) values(conta,pessoa,true) returning usuario_id into usuario;
  insert into genesis_private.usuarios(auth_user_id,pessoa_id,ativo) values(local_conta,local_pessoa,true) returning usuario_id into local_usuario;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,papel,concedido_por_usuario_id,campus_id)
    values(usuario,'global','united_gestao',usuario,null),(local_usuario,'campus','admin_campus',usuario,bahia);

  claims:=jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao);
  perform set_config('request.jwt.claims',claims::text,true);
  begin
    perform public.kids_nucleos(bahia);
    raise exception 'Sessão iniciou com acesso de gestão';
  exception when insufficient_privilege then null; end;
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  grupo:=public.kids_salvar_nucleo(operacao,bahia,null,null,nome,3,5,8,true);
  assert grupo=public.kids_salvar_nucleo(operacao,bahia,null,null,nome,3,5,8,true);
  grupo_rio:=public.kids_salvar_nucleo(gen_random_uuid(),rio,null,null,nome,3,5,null,true);
  assert public.kids_nucleos(bahia) @> jsonb_build_array(jsonb_build_object('nucleo_id',grupo,'limite_por_ministro',8));
  assert not (public.kids_nucleos(bahia) @> jsonb_build_array(jsonb_build_object('nucleo_id',grupo_rio)));
  begin
    perform public.kids_salvar_nucleo(gen_random_uuid(),bahia,null,null,nome||' 2',5,9,7,true);
    raise exception 'Sobreposição ativa aceitou o mesmo limite de idade';
  exception when check_violation then null; end;
  begin
    perform public.kids_salvar_nucleo(gen_random_uuid(),rio,grupo,1,nome,3,5,8,true);
    raise exception 'Alteração cruzou campi';
  exception when insufficient_privilege then null; end;
  perform public.kids_salvar_nucleo(gen_random_uuid(),bahia,grupo,1,nome,3,5,9,true);
  begin
    perform public.kids_salvar_nucleo(gen_random_uuid(),bahia,grupo,1,nome,3,5,10,true);
    raise exception 'Atualização desatualizada foi aceita';
  exception when serialization_failure then null; end;
  assert (select count(*)=2 from genesis_private.eventos_auditoria where registro_id=grupo and acao='kids_salvar_nucleo');

  perform set_config('request.jwt.claims',(claims||jsonb_build_object('session_id',sessao_pessoal))::text,true);
  begin
    perform public.kids_salvar_nucleo(gen_random_uuid(),bahia,grupo,2,nome,3,5,10,true);
    raise exception 'Sessão pessoal alterou a configuração';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',local_conta,'role','authenticated','aal','aal1','session_id',local_sessao)::text,true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin
    perform public.kids_nucleos(bahia);
    raise exception 'Papel local recebeu configuração United';
  exception when insufficient_privilege then null; end;
end;
$teste$;
select 'a11k_nucleos_ok' as resultado;
rollback;
