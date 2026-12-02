begin;
set local plpgsql.check_asserts=on;

do $test$
declare
  auth_local uuid:=gen_random_uuid();
  auth_united uuid:=gen_random_uuid();
  sessao_united uuid:=gen_random_uuid();
  united uuid;
  pessoa uuid;
  bahia uuid;
  rio uuid;
  jornada jsonb;
  minuta jsonb;
  alvo uuid;
begin
  assert not has_function_privilege('anon','public.mapa_institucional(uuid)','execute');
  assert not has_table_privilege('authenticated','genesis_private.versoes_processo','select');
  select campus_id into strict bahia from public.campus where codigo='bahia';
  select campus_id into strict rio from public.campus where codigo='rio';
  insert into auth.users(id,email,email_confirmed_at) values
    (auth_local,'teste-mapa-local-'||auth_local||'@example.invalid',now()),
    (auth_united,'teste-mapa-united-'||auth_united||'@example.invalid',now());
  insert into auth.sessions(id,user_id) values (sessao_united,auth_united);
  insert into public.pessoas(nome) values ('Genesiano fictício · teste do mapa') returning pessoa_id into pessoa;
  insert into genesis_private.usuarios(auth_user_id,pessoa_id,ativo) values (auth_local,pessoa,true);
  insert into genesis_private.usuarios(auth_user_id,ativo) values (auth_united,true) returning usuario_id into united;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,papel,concedido_por_usuario_id)
    values(united,'global','united_gestao',united);
  insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,bahia,now());
  insert into genesis_private.historico_situacao_eclesiastica(
    pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia
  ) values(pessoa,'genesiano',united,bahia,1);
  select processo_id into strict alvo from genesis_private.processos_institucionais where codigo='jornada-acolhimento';

  perform set_config('request.jwt.claims',jsonb_build_object('sub',auth_local,'role','authenticated')::text,true);
  assert jsonb_array_length(public.campus_mapa_institucional())=1;
  assert jsonb_array_length(public.mapa_institucional(bahia)->'eixos')=6;
  assert (select sum(jsonb_array_length(e->'componentes'))=24
    from jsonb_array_elements(public.mapa_institucional(bahia)->'eixos') e);
  jornada:=jsonb_path_query_first(public.mapa_institucional(bahia)->'processos', '$[*] ? (@.codigo == "jornada-acolhimento")');
  assert jsonb_array_length(jornada->'conteudo'->'caminhos')=3;
  begin
    perform public.mapa_institucional(rio);
    raise exception 'Acesso a outro campus foi aceito';
  exception when insufficient_privilege then null; end;
  begin
    perform public.edicao_processo_institucional(alvo);
    raise exception 'Genesiano comum consultou edição';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claims',jsonb_build_object('sub',auth_united,'role','authenticated','aal','aal1','session_id',sessao_united)::text,true);
  assert jsonb_array_length(public.campus_mapa_institucional())=4;
  begin
    perform public.salvar_processo_institucional(gen_random_uuid(),alvo,1,1,'{"descricao":"Inválido","caminhos":[],"orientacoes":[]}','salvar');
    raise exception 'Processo sem caminho foi aceito';
  exception when invalid_parameter_value then null; end;
  assert public.salvar_processo_institucional(gen_random_uuid(),alvo,1,1,jornada->'conteudo','salvar')=alvo;
  assert jsonb_path_query_first(public.mapa_institucional(bahia)->'processos', '$[*] ? (@.codigo == "jornada-acolhimento")')->>'versao'='1';
  minuta:=public.edicao_processo_institucional(alvo);
  assert minuta->>'estado'='minuta';
  begin
    perform public.salvar_processo_institucional(gen_random_uuid(),alvo,2,1,null,'publicar');
    raise exception 'Publicação direta de minuta foi aceita';
  exception when invalid_parameter_value then null; end;
  assert public.salvar_processo_institucional(gen_random_uuid(),alvo,2,1,null,'encaminhar')=alvo;
  assert public.salvar_processo_institucional(gen_random_uuid(),alvo,2,2,null,'publicar')=alvo;
  assert jsonb_path_query_first(public.mapa_institucional(bahia)->'processos', '$[*] ? (@.codigo == "jornada-acolhimento")')->>'versao'='2';
  assert (select responsavel_usuario_id=united from genesis_private.processos_institucionais where processo_id=alvo);
  assert (select count(*)=3 from genesis_private.eventos_auditoria where registro_id=alvo);
end;
$test$;

rollback;
