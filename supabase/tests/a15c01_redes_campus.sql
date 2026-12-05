-- A15-C01-R009 · campus_redes_ativas: somente redes ativas, somente usuário autenticado ativo. Dados fictícios, rollback.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare b uuid; conta uuid:=gen_random_uuid(); sessao uuid:=gen_random_uuid(); pessoa uuid; usuario uuid; dados jsonb;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  assert not has_function_privilege('anon','public.campus_redes_ativas(uuid)','execute');
  insert into auth.users(id,email,email_confirmed_at) values(conta,'c01r-'||conta||'@example.invalid',now());
  insert into auth.sessions(id,user_id) values(sessao,conta);
  insert into public.pessoas(nome) values('Pessoa fictícia C01 redes') returning pessoa_id into pessoa;
  insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
  insert into genesis_private.campus_redes(campus_id,plataforma,url,ativo,atualizado_por) values
    (b,'instagram','https://www.instagram.com/ficticia_c01r/',true,usuario),(b,'youtube','https://www.youtube.com/@ficticia_c01r',false,usuario);
  perform set_config('request.jwt.claims',jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text,true);
  execute 'set local role authenticated';
  dados:=public.campus_redes_ativas(b);
  assert dados::text like '%ficticia_c01r/%' and dados::text not like '%@ficticia_c01r%', 'somente redes ativas';
  perform set_config('request.jwt.claims','{"role":"authenticated","sub":"00000000-0000-4000-8000-000000000000"}',true);
  assert public.campus_redes_ativas(b)='[]'::jsonb, 'conta sem usuário ativo não lê';
  execute 'reset role';
end
$test$;
rollback;
select 'a15c01_redes_campus ok' as resultado;
