-- DIR-CAMPUS-DADOS-JURIDICOS-20261208 · dados institucionais do Campus. Dados fictícios; desfeito ao fim (exceção final).
do $test$
declare
  b uuid; ar uuid; r uuid; conta uuid; sessao uuid; pessoa uuid; usuario uuid; us uuid[]:='{}'; c text[]:='{}';
  v int; j jsonb; ok boolean; orig_b jsonb; orig_ar jsonb;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict ar from public.campus where codigo='buenos_aires';
  select campus_id into strict r from public.campus where codigo='rio';
  -- 1 admin Bahia; 2 admin Buenos Aires; 3 Genesiano comum Bahia; 4 admin Rio
  for k in 1..4 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'cdj-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia CDJ '||k) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,case k when 2 then ar when 4 then r else b end,now()-interval '1 day');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,case k when 2 then ar when 4 then r else b end,1);
    us:=array_append(us,usuario);
    c:=array_append(c,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id) values
    (us[1],'campus',b,'admin_campus',us[1]),(us[2],'campus',ar,'admin_campus',us[2]),(us[4],'campus',r,'admin_campus',us[4]);
  select to_jsonb(d) into orig_b from genesis_private.campus_dados d where d.campus_id=b;

  execute 'set local role authenticated';
  -- Admin Bahia: lê nome/país; salva razão social, CNPJ válido (com máscara), sem e-mail.
  perform set_config('request.jwt.claims',c[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  j:=public.cadastro_base(b);
  assert j#>>'{campus,pais}'='BR' and (j#>>'{permissoes,admin}')::boolean, 'leitura com país';
  v:=public.cadastro_dados_salvar(gen_random_uuid(),b,(j#>>'{dados,versao}')::int,jsonb_build_object('endereco',coalesce(j#>>'{dados,endereco}','Rua fictícia 1'),
    'bairro',j#>>'{dados,bairro}','cidade',j#>>'{dados,cidade}','cep',j#>>'{dados,cep}',
    'razao_social','Igreja Fictícia de Teste','identificador','11.222.333/0001-81','email_institucional',''));
  j:=public.cadastro_base(b);
  assert j#>>'{dados,identificador}'='11222333000181' and j#>>'{dados,identificador_tipo}'='cnpj' and j#>'{dados,email_institucional}'='null'::jsonb
    and j#>>'{dados,privacidade_canal}'='secretaria' and j#>>'{dados,razao_social}'='Igreja Fictícia de Teste', 'persistência BR';
  -- CNPJ inválido, repetido e curto recusados.
  foreach orig_ar in array array['"11.222.333/0001-82"','"11111111111111"','"1234"']::jsonb[] loop
    ok:=false; begin perform public.cadastro_dados_salvar(gen_random_uuid(),b,v,jsonb_build_object('endereco','Rua fictícia 1','identificador',orig_ar));
    exception when invalid_parameter_value then ok:=true; end; assert ok, 'CNPJ inválido recusado: '||orig_ar;
  end loop;
  -- E-mail inválido recusado; válido aceito.
  ok:=false; begin perform public.cadastro_dados_salvar(gen_random_uuid(),b,v,jsonb_build_object('endereco','Rua fictícia 1','email_institucional','sem-arroba'));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'e-mail inválido';
  v:=public.cadastro_dados_salvar(gen_random_uuid(),b,v,jsonb_build_object('endereco','Rua fictícia 1','email_institucional','Contato@Exemplo.invalid'));
  -- Cliente anterior (só endereço) preserva os dados jurídicos.
  v:=public.cadastro_dados_salvar(gen_random_uuid(),b,v,jsonb_build_object('endereco','Rua fictícia 2','bairro',null,'cidade',null,'cep',null));
  j:=public.cadastro_base(b);
  assert j#>>'{dados,identificador}'='11222333000181' and j#>>'{dados,email_institucional}'='contato@exemplo.invalid' and j#>>'{dados,endereco}'='Rua fictícia 2', 'chaves ausentes preservadas';
  -- Concorrência: versão antiga recusada.
  ok:=false; begin perform public.cadastro_dados_salvar(gen_random_uuid(),b,v-1,jsonb_build_object('endereco','Rua fictícia 3'));
  exception when serialization_failure then ok:=true; end; assert ok, 'versão concorrente';
  -- Histórico antes/depois com autoria.
  assert jsonb_array_length(j->'dados_historico')>=3 and j#>>'{dados_historico,0,depois,endereco}'='Rua fictícia 2'
    and j#>>'{dados_historico,0,antes,endereco}'='Rua fictícia 1' and j#>>'{dados_historico,0,autor}'='Pessoa fictícia CDJ 1', 'histórico';
  -- Escopo: admin Bahia não lê nem salva Rio.
  ok:=false; begin perform public.cadastro_dados_salvar(gen_random_uuid(),r,null,jsonb_build_object('endereco','Rua fictícia'));
  exception when insufficient_privilege then ok:=true; end; assert ok, 'fora do campus';

  -- Buenos Aires: identificador do país com rótulo; CNPJ e rótulo ausente recusados.
  perform set_config('request.jwt.claims',c[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  ok:=false; begin perform public.cadastro_dados_salvar(gen_random_uuid(),ar,null,jsonb_build_object('identificador','30-12345678-9'));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'exterior sem rótulo';
  ok:=false; begin perform public.cadastro_dados_salvar(gen_random_uuid(),ar,null,jsonb_build_object('identificador','11222333000181','identificador_rotulo','cnpj'));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'CNPJ fora do Brasil';
  v:=public.cadastro_dados_salvar(gen_random_uuid(),ar,null,jsonb_build_object('razao_social','Iglesia Ficticia','identificador','30-12345678-9','identificador_rotulo','CUIT'));
  j:=public.cadastro_base(ar);
  assert j#>>'{dados,identificador_tipo}'='outro' and j#>>'{dados,identificador_rotulo}'='CUIT' and j#>'{dados,email_institucional}'='null'::jsonb, 'exterior persistido';
  -- Remover identificador limpa tipo e rótulo.
  v:=public.cadastro_dados_salvar(gen_random_uuid(),ar,v,jsonb_build_object('identificador',''));
  assert public.cadastro_base(ar)#>'{dados,identificador_rotulo}'='null'::jsonb, 'remoção do identificador';

  -- Genesiano comum: sem Cadastro Base e sem salvar.
  perform set_config('request.jwt.claims',c[3],true);
  ok:=false; begin perform public.cadastro_dados_salvar(gen_random_uuid(),b,null,'{}'::jsonb);
  exception when insufficient_privilege then ok:=true; end; assert ok, 'Genesiano comum';
  ok:=false; begin perform public.cadastro_base(b); exception when insufficient_privilege then ok:=true; end; assert ok, 'Genesiano sem leitura';

  execute 'reset role';
  assert (genesis_private.campus_dados_institucionais(b))->>'identificador_rotulo'='CNPJ', 'fonte única';
  assert (select count(*) from genesis_private.eventos_auditoria where acao='cadastro_dados_salvar' and ator_usuario_id=any(us))=5, 'auditoria (5 gravações aceitas)';
  assert not has_function_privilege('anon','public.cadastro_dados_salvar(uuid,uuid,integer,jsonb)','execute')
    and not has_function_privilege('authenticated','genesis_private.campus_dados_institucionais(uuid)','execute')
    and not has_table_privilege('authenticated','genesis_private.campus_dados_historico','select'), 'permissões';
  raise exception 'TESTE_OK CAMPUS-DADOS-JURIDICOS';
end $test$;
