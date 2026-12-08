-- SOL-ENG01-BUSCA-E-VISTORIA-MASTER-20261208 · busca interna sem acento. Dados fictícios; desfeito ao fim (exceção final).
do $test$
declare b uuid; r uuid; conta uuid; sessao uuid; pessoa uuid; usuario uuid; us uuid[]:='{}'; c text[]:='{}'; p uuid[]:='{}'; j jsonb; ok boolean;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  assert genesis_private.busca_normalizar('JOÃO Conceição Ñandú')='joao conceicao nandu', 'normalização';
  assert genesis_private.busca_normalizar(null)='', 'nulo';
  -- 1 Master global; 2 João Fictício ZBA (Bahia); 3 João Fictício ZBA (Rio); 4 Genesiano comum (Bahia)
  for k in 1..4 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'zba-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values(case when k in (2,3) then 'João Fictício ZBA' else 'Pessoa fictícia ZBA '||k end) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,case k when 3 then r else b end,now()-interval '1 day');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,case k when 3 then r else b end,1);
    us:=array_append(us,usuario); p:=array_append(p,pessoa);
    c:=array_append(c,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id) values(us[1],'global',null,'united_gestao',us[1]);
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',c[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  foreach j in array array['"Joao"','"JOAO fic"','"joão fictício"','"ficticio zba"']::jsonb[] loop
    assert (select count(*) from jsonb_array_elements(public.zeladoria_obreiro_pessoas(b,j#>>'{}')) x where (x->>'id')::uuid=p[2])=1, 'encontra '||j;
    assert (select count(*) from jsonb_array_elements(public.zeladoria_obreiro_pessoas(b,j#>>'{}')) x where (x->>'id')::uuid=p[3])=0, 'Rio fora do campus Bahia: '||j;
  end loop;
  assert (select count(*) from jsonb_array_elements(public.zeladoria_obreiro_pessoas(b,'Joaquim')) x where (x->>'id')::uuid=p[2])=0, 'sem falso positivo';
  assert (select count(*) from jsonb_array_elements(public.zeladoria_obreiro_pessoas(r,'joao ficticio')) x where (x->>'id')::uuid=p[3])=1, 'Rio no próprio campus';
  assert jsonb_array_length(public.zeladoria_obreiro_pessoas(b,'J'))=0, 'mínimo de 2 caracteres';
  -- Genesiano comum continua sem acesso.
  perform set_config('request.jwt.claims',c[4],true);
  ok:=false; begin perform public.zeladoria_obreiro_pessoas(b,'joao'); exception when insufficient_privilege then ok:=true; end; assert ok, 'Genesiano comum';
  ok:=false; begin perform public.zeladoria_emp_pessoas(b,'joao'); exception when insufficient_privilege then ok:=true; end; assert ok, 'Genesiano comum empréstimo';
  execute 'reset role';
  assert not has_function_privilege('authenticated','genesis_private.busca_normalizar(text)','execute'), 'função privada';
  raise exception 'TESTE_OK BUSCA-INTERNA-SEM-ACENTO';
end $test$;
