begin;
set local plpgsql.check_asserts=on;
do $test$
declare
 id_conta uuid:=gen_random_uuid(); id_alheio uuid:=gen_random_uuid(); id_pessoa uuid; id_usuario uuid; bahia uuid; rio uuid; resultado jsonb;
begin
 select campus_id into strict bahia from public.campus where codigo='bahia' and ativo;
 select campus_id into strict rio from public.campus where codigo='rio' and ativo;
 insert into auth.users(id,email) values(id_conta,'campus-teste-'||id_conta||'@example.invalid'),(id_alheio,'campus-teste-'||id_alheio||'@example.invalid');
 insert into public.pessoas(nome) values('Pessoa fictícia para teste do campus inicial') returning pessoa_id into id_pessoa;
 insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(id_conta,true,id_pessoa) returning usuario_id into id_usuario;
 insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,papel,concedido_por_usuario_id) values(id_usuario,'global','united_gestao',id_usuario);
 insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(id_pessoa,bahia,now()-interval '1 day');
 insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em,autorizacao_simultanea) values(id_pessoa,rio,now()-interval '2 days','Teste de vínculo simultâneo');
 perform set_config('request.jwt.claims',jsonb_build_object('sub',id_conta,'role','authenticated')::text,true);
 execute 'set local role authenticated';
 resultado:=public.contexto_ficha_pessoas();
 assert resultado->>'campus_vinculo'=bahia::text,'Vínculo principal não foi priorizado';
 assert resultado->>'pessoa'='true' and resultado->'admin'='[]'::jsonb,'Modo inicial mudou';
 perform set_config('request.jwt.claims',jsonb_build_object('sub',id_alheio,'role','authenticated')::text,true);
 assert public.contexto_ficha_pessoas()->>'campus_vinculo' is null,'Vínculo de outra pessoa apareceu';
 assert not has_function_privilege('anon','public.contexto_ficha_pessoas()','execute'),'Acesso anônimo';
 execute 'reset role';
 update genesis_private.vinculos_pessoa_campus set fim_em=now()-interval '1 hour', encerrado_por_usuario_id=id_usuario, motivo_encerramento='transferencia' where pessoa_id=id_pessoa and campus_id=bahia;
 perform set_config('request.jwt.claims',jsonb_build_object('sub',id_conta,'role','authenticated')::text,true);
 execute 'set local role authenticated';
 assert public.contexto_ficha_pessoas()->>'campus_vinculo'=rio::text,'Vínculo encerrado permaneceu no contexto';
 execute 'reset role';
end
$test$;
select 'Campus principal, vínculo encerrado, isolamento e modo inicial verificados' as teste;
rollback;
