do $teste$
declare a uuid:=gen_random_uuid(); s uuid:=gen_random_uuid(); p uuid; u uuid; c uuid; d jsonb; operacao uuid:=gen_random_uuid();
begin
  select campus_id into strict c from public.campus where codigo='bahia';
  insert into auth.users(id,email,email_confirmed_at) values(a,'perfil-'||a||'@example.invalid',now());
  insert into auth.sessions(id,user_id) values(s,a);
  insert into public.pessoas(nome) values('Cadastro fictício · 0.5.3') returning pessoa_id into p;
  insert into genesis_private.usuarios(auth_user_id,pessoa_id,ativo) values(a,p,true) returning usuario_id into u;
  insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(p,c,now());
  insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,profissao,telefone_alternativo,endereco,registrado_por)
  values(p,date '1980-01-01','Profissão anterior','010000000','Endereço anterior',u);
  perform set_config('request.jwt.claims',jsonb_build_object('sub',a,'role','authenticated','aal','aal1','session_id',s)::text,true);
  assert public.atualizar_meu_cadastro(gen_random_uuid(),'{"escolaridade":"Superior completo"}')=p;
  assert public.meu_cadastro_pessoal()#>>'{dados,profissao}'='Profissão anterior';
  assert public.atualizar_meu_cadastro(operacao,'{"profissoes":["Administrador","Polícia Militar"],"profissao_outra":"Outra atividade"}')=p;
  assert public.atualizar_meu_cadastro(operacao,'{"profissoes":["Administrador","Polícia Militar"],"profissao_outra":"Outra atividade"}')=p;
  d:=public.meu_cadastro_pessoal()->'dados';
  assert d->'profissoes'='["Administrador","Polícia Militar"]'::jsonb;
  assert d->>'profissao_outra'='Outra atividade';
  assert d->>'telefone_alternativo'='010000000' and d->>'endereco'='Endereço anterior';
  assert d->>'escolaridade'='Superior completo' and d->>'nascimento'='1980-01-01';
  begin
    perform public.atualizar_meu_cadastro(gen_random_uuid(),'{"escolaridade":"texto livre"}');
    raise exception 'Escolaridade fora da lista foi aceita';
  exception when invalid_parameter_value then null; end;
  assert not has_function_privilege('anon','public.atualizar_meu_cadastro(uuid,jsonb)','execute');
end;
$teste$;
select 'perfil_053_ok' as resultado;
