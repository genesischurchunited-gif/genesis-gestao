begin;
set local plpgsql.check_asserts=on;

do $teste$
declare
  contas uuid[]:=array[gen_random_uuid(),gen_random_uuid(),gen_random_uuid(),gen_random_uuid(),gen_random_uuid(),gen_random_uuid()];
  sessoes uuid[]:=array[gen_random_uuid(),gen_random_uuid(),gen_random_uuid(),gen_random_uuid(),gen_random_uuid(),gen_random_uuid()];
  pessoas uuid[]:='{}';
  usuarios uuid[]:='{}';
  pessoa uuid;
  usuario uuid;
  vinculo_eixo uuid;
  eixo uuid;
  ba uuid;
  rj uuid;
  site uuid;
  pedido uuid;
  operacao uuid:=gen_random_uuid();
  sessao_pessoal uuid:=gen_random_uuid();
  inicial jsonb;
  claims jsonb[]:='{}';
  i integer;
begin
  select campus_id,organizacao_id into strict ba,site from public.campus where codigo='bahia';
  select campus_id into strict rj from public.campus where codigo='rio';
  select eixo_id into eixo from public.eixos where organizacao_id=site order by ordem limit 1;
  for i in 1..6 loop
    insert into auth.users(id,email,email_confirmed_at)
      values(contas[i],'com-teste-'||contas[i]||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessoes[i],contas[i]);
    insert into public.pessoas(nome) values('Comunicação fictícia '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id)
      values(contas[i],true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em)
      values(pessoa,case when i=6 then rj else ba end,now())
      returning vinculo_id into vinculo_eixo;
    insert into genesis_private.historico_situacao_eclesiastica(
      pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,case when i=6 then rj else ba end,1);
    if i=3 then
      insert into genesis_private.liderancas_eixo(eixo_id,pessoa_id,vinculo_local_id) values(eixo,pessoa,vinculo_eixo);
    end if;
    pessoas:=array_append(pessoas,pessoa);
    usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',contas[i],'role','authenticated','aal','aal1','session_id',sessoes[i]));
  end loop;
  insert into auth.sessions(id,user_id) values(sessao_pessoal,contas[2]);
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,papel,concedido_por_usuario_id)
    values(usuarios[1],'global','united_gestao',usuarios[1]);
  assert not has_function_privilege('anon','public.comunicacao_painel(uuid,timestamptz,uuid)','execute');
  assert not has_table_privilege('authenticated','genesis_private.comunicacao_demandas','select');
  assert not has_table_privilege('authenticated','genesis_private.comunicacao_equipe','insert');
  assert (select bool_and(relrowsecurity) and count(*)=4 from pg_class c
    join pg_namespace n on n.oid=c.relnamespace
    where n.nspname='genesis_private' and c.relkind='r' and c.relname like 'comunicacao_%');

  perform set_config('request.jwt.claims',claims[1]::text,true);
  assert public.comunicacao_contexto()='[]'::jsonb;
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert public.comunicacao_equipe_definir(gen_random_uuid(),ba,pessoas[2],'lider') is not null;
  assert public.comunicacao_equipe_definir(gen_random_uuid(),ba,pessoas[4],'integrante') is not null;
  assert public.comunicacao_equipe_definir(gen_random_uuid(),ba,pessoas[5],'integrante') is not null;
  assert public.comunicacao_equipe_definir(gen_random_uuid(),rj,pessoas[6],'lider') is not null;

  perform set_config('request.jwt.claims',claims[4]::text,true);
  begin
    perform public.comunicacao_abrir(gen_random_uuid(),ba,eixo,'Pedido','Descrição','Finalidade','Cobertura',current_date,null);
    raise exception 'Genesiano abriu demanda em acesso direto';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claims',claims[3]::text,true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  pedido:=public.comunicacao_abrir(operacao,ba,eixo,'Pedido fictício','Descrição fictícia','Divulgação','Cobertura',current_date,null);
  assert pedido=public.comunicacao_abrir(operacao,ba,eixo,'Pedido fictício','Descrição fictícia','Divulgação','Cobertura',current_date,null);
  assert jsonb_array_length(public.comunicacao_painel(ba)->'demandas')=1;
  begin
    perform public.comunicacao_triar(gen_random_uuid(),pedido,1,'em_analise',null,null,null,'{}');
    raise exception 'Solicitante realizou triagem';
  exception when insufficient_privilege then null; end;
  begin
    perform public.comunicacao_abrir(gen_random_uuid(),rj,eixo,'Pedido','Descrição','Finalidade','Cobertura',current_date,null);
    raise exception 'Solicitante abriu demanda em outro campus';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claims',claims[6]::text,true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin
    perform public.comunicacao_painel(ba);
    raise exception 'Líder do Rio consultou fila da Bahia';
  exception when insufficient_privilege then null; end;
  begin
    perform public.comunicacao_triar(gen_random_uuid(),pedido,1,'em_analise',null,null,null,'{}');
    raise exception 'Líder do Rio alterou demanda da Bahia';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claims',claims[2]::text,true);
  assert (public.contexto_modo_sessao()->>'genesiano')::boolean;
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert public.comunicacao_contexto() @> jsonb_build_array(ba);
  begin
    perform public.comunicacao_triar(gen_random_uuid(),pedido,1,'em_producao',null,null,null,array[pessoas[6]]);
    raise exception 'Responsável de outro campus foi atribuído';
  exception when invalid_parameter_value then null; end;
  operacao:=gen_random_uuid();
  assert public.comunicacao_triar(operacao,pedido,1,'em_producao','normal',current_date+5,'Nota interna',array[pessoas[4],pessoas[5]])=pedido;
  assert public.comunicacao_triar(operacao,pedido,1,'em_producao','normal',current_date+5,'Nota interna',array[pessoas[5],pessoas[4],pessoas[4]])=pedido;
  begin
    perform public.comunicacao_triar(gen_random_uuid(),pedido,1,'em_producao',null,null,null,'{}');
    raise exception 'Foi aceita uma edição desatualizada';
  exception when serialization_failure then null; end;
  inicial:=public.comunicacao_painel(ba)->'demandas'->0;
  assert inicial->>'data_desejada'=current_date::text;
  assert inicial->>'prazo_acordado'=(current_date+5)::text;
  assert jsonb_array_length(inicial->'historico')=2;

  perform set_config('request.jwt.claims',(claims[2]||jsonb_build_object('session_id',sessao_pessoal))::text,true);
  begin
    perform public.comunicacao_painel(ba);
    raise exception 'Sessão pessoal simultânea obteve acesso à fila';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claims',claims[4]::text,true);
  assert jsonb_array_length(public.comunicacao_minhas_atribuicoes())=1;
  perform set_config('request.jwt.claims',claims[5]::text,true);
  assert jsonb_array_length(public.comunicacao_minhas_atribuicoes())=1;
  perform set_config('request.jwt.claims',claims[3]::text,true);
  assert public.comunicacao_painel(ba)#>>'{demandas,0,historico,0,observacao}' is null;

  perform set_config('request.jwt.claims',claims[2]::text,true);
  perform public.comunicacao_triar(gen_random_uuid(),pedido,2,'aprovada','normal',current_date+5,null,array[pessoas[4]]);
  perform public.comunicacao_triar(gen_random_uuid(),pedido,3,'concluida','normal',current_date+5,null,array[pessoas[4]]);
  assert public.comunicacao_painel(ba)#>>'{demandas,0,situacao}'='concluida';
  assert (select count(*)=4 from genesis_private.comunicacao_historico h where h.demanda=pedido);
  assert (select count(*)=4 and bool_and(a.campus_id=ba) from genesis_private.eventos_auditoria a
    where a.registro_id=pedido and a.acao in ('comunicacao_abrir','comunicacao_triar'));
  assert (select count(*)=1 from genesis_private.comunicacao_atribuicoes a where a.demanda=pedido and a.fim_versao=3);
  perform set_config('request.jwt.claims',claims[4]::text,true);
  assert public.comunicacao_minhas_atribuicoes()='[]'::jsonb;
end;
$teste$;
select 'a11_central_demandas_ok' as resultado;
rollback;
