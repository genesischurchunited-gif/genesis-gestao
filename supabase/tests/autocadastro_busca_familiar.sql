begin;
do $teste$
declare
  ba uuid; rio uuid; id uuid; u uuid; s uuid; ator uuid; pessoa uuid;
  prefixo text := 'TesteParente' || left(replace(gen_random_uuid()::text,'-',''),8);
  campus_ref uuid; res jsonb; nomes text[] := array['Titular','Zélia Sobrenome','Ana','Rita','Menor','Visitante','Homônimo','Homônimo'];
begin
  select campus_id into strict ba from public.campus where codigo='bahia';
  select campus_id into strict rio from public.campus where codigo='rio';
  insert into public.pessoas(nome) values(prefixo || ' Titular') returning pessoa_id into pessoa;
  u:=gen_random_uuid(); s:=gen_random_uuid();
  insert into auth.users(id,email,email_confirmed_at) values(u,'teste-'||u||'@example.invalid',now());
  insert into auth.sessions(id,user_id) values(s,u);
  insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(u,true,pessoa) returning usuario_id into ator;
  insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,ba,now()-interval '1 day');
  insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
    values(pessoa,'genesiano',ator,ba,1);
  for k in 2..8 loop
    campus_ref:=case when k=4 then rio else ba end;
    insert into public.pessoas(nome) values(prefixo || ' ' || nomes[k] || case when k=2 then prefixo else '' end) returning pessoa_id into id;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(id,campus_ref,now()-interval '1 day');
    if k<>6 then
      insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
        values(id,'genesiano',ator,campus_ref,1);
    end if;
    insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,registrado_por)
      values(id,case when k=5 then (current_date-interval '12 years')::date else date '1990-01-01' end,ator);
  end loop;
  assert not has_function_privilege('anon','public.autocadastro_sugerir_familiar(text,text)','execute');
  perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated','aal','aal1','session_id',s)::text,true);
  execute 'set local role authenticated';
  assert public.autocadastro_sugerir_familiar('bahia','Te')->'nomes'='[]'::jsonb;
  assert public.autocadastro_sugerir_familiar('rio',prefixo)->>'habilitada'='false';
  res:=public.autocadastro_sugerir_familiar('bahia',prefixo);
  assert res->'nomes'=jsonb_build_array(prefixo||' Ana',prefixo||' Zélia Sobrenome'||prefixo), 'ordenado, sem próprio, menor, visitante, homônimo ou outro campo';
  res:=public.autocadastro_sugerir_familiar('bahia','zel');
  assert res->'nomes' @> jsonb_build_array(prefixo||' Zélia Sobrenome'||prefixo), 'primeiras letras de um nome do meio sem acento';
  res:=public.autocadastro_sugerir_familiar('bahia','sobrenome'||lower(prefixo));
  assert res->'nomes' @> jsonb_build_array(prefixo||' Zélia Sobrenome'||prefixo), 'prefixo de sobrenome';
  for k in 1..17 loop perform public.autocadastro_sugerir_familiar('bahia',prefixo); end loop;
  assert public.autocadastro_sugerir_familiar('bahia',prefixo)->>'aguarde'='true';
  execute 'reset role';
end $teste$;
select 'TESTE_OK sugestões de família por campo' as resultado;
rollback;
