-- Etapa 08 · A15-09: visão consolidada dos indicadores do Connect. Dados fictícios, rollback.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; conta uuid; sessao uuid; pessoa uuid; usuario uuid; campus_alvo uuid;
  pessoas uuid[]:='{}'; usuarios uuid[]:='{}'; claims text[]:='{}'; res jsonb; linha jsonb; ativos int; soma bigint;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  select count(*) into ativos from public.campus where ativo;
  assert not has_function_privilege('anon','public.connect_indicadores_consolidado(date,date,text,text)','execute');
  assert has_function_privilege('authenticated','public.connect_indicadores_consolidado(date,date,text,text)','execute');

  -- 1 líder do Connect na Bahia; 2 gestão United (global); 3 integrante na Bahia; 4 líder no Rio; 5 visualizador sem Connect.
  for i in 1..5 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid(); campus_alvo:=case when i=4 then r else b end;
    insert into auth.users(id,email,email_confirmed_at) values(conta,'connect-consolidado-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia Consolidado '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,campus_alvo,now()-interval '1 day');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,campus_alvo,1);
    pessoas:=array_append(pessoas,pessoa); usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id)
    values(usuarios[1],'campus',b,'visualizador',usuarios[1]),(usuarios[2],'global',null,'united_gestao',usuarios[1]),
      (usuarios[3],'campus',b,'visualizador',usuarios[1]),(usuarios[4],'campus',r,'visualizador',usuarios[1]),
      (usuarios[5],'campus',b,'visualizador',usuarios[1]);
  insert into genesis_private.connect_equipe(campus_id,pessoa_id,papel,autor) values
    (b,pessoas[1],'lider',usuarios[1]),(b,pessoas[3],'integrante',usuarios[1]),(r,pessoas[4],'lider',usuarios[1]);

  execute 'set local role authenticated';
  -- Líder da Bahia: somente a Bahia, sem detalhamento nominal.
  perform set_config('request.jwt.claims',claims[1],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  res:=public.connect_indicadores_consolidado(current_date-90,current_date);
  assert jsonb_array_length(res->'campi')=1 and (res->'campi'->0->>'campus_id')::uuid=b, 'líder vê só o próprio campus';
  assert not (res->'campi'->0 ? 'por_responsavel'), 'sem detalhamento por integrante';
  assert (res->'total'->>'total')::bigint=(res->'campi'->0->>'total')::bigint;
  -- Coincide com os indicadores do próprio campus.
  assert (res->'campi'->0->>'total')=(public.connect_indicadores(b,current_date-90,current_date)->>'total');

  -- Gestão United: todos os campus ativos; total é a soma.
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  res:=public.connect_indicadores_consolidado(current_date-90,current_date);
  assert jsonb_array_length(res->'campi')=ativos, 'gestão global vê os campus ativos';
  soma:=0; for linha in select * from jsonb_array_elements(res->'campi') loop
    assert not (linha ? 'por_responsavel'); soma:=soma+(linha->>'em_acompanhamento')::bigint; end loop;
  assert soma=(res->'total'->>'em_acompanhamento')::bigint, 'total consolidado = soma dos campus';

  -- Líder do Rio: somente o Rio.
  perform set_config('request.jwt.claims',claims[4],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  res:=public.connect_indicadores_consolidado(current_date-30,current_date);
  assert jsonb_array_length(res->'campi')=1 and (res->'campi'->0->>'campus_id')::uuid=r;

  -- Integrante e visualizador sem Connect: recusados.
  for i in 1..2 loop
    perform set_config('request.jwt.claims',claims[case i when 1 then 3 else 5 end],true);
    perform public.alternar_modo_sessao(gen_random_uuid(),false);
    begin
      perform public.connect_indicadores_consolidado(current_date-30,current_date);
      raise exception 'Perfil sem liderança viu indicadores consolidados';
    exception when insufficient_privilege then null; end;
  end loop;

  -- Período inválido.
  perform set_config('request.jwt.claims',claims[1],true);
  begin
    perform public.connect_indicadores_consolidado(current_date,current_date-1);
    raise exception 'Período invertido aceito';
  exception when invalid_parameter_value then null; end;
  begin
    perform public.connect_indicadores_consolidado(current_date-800,current_date);
    raise exception 'Período acima de dois anos aceito';
  exception when invalid_parameter_value then null; end;

  -- Modo Genesiano: recusado.
  perform public.alternar_modo_sessao(gen_random_uuid(),true);
  begin
    perform public.connect_indicadores_consolidado(current_date-30,current_date);
    raise exception 'Modo Genesiano viu indicadores';
  exception when insufficient_privilege then null; end;

  -- Sessão inexistente: recusada.
  perform set_config('request.jwt.claims',jsonb_build_object('sub',gen_random_uuid(),'role','authenticated','aal','aal1','session_id',gen_random_uuid())::text,true);
  begin
    perform public.connect_indicadores_consolidado(current_date-30,current_date);
    raise exception 'Sessão inválida viu indicadores';
  exception when insufficient_privilege then null; end;
end $test$;
select 'adendo15_connect_indicadores_consolidado ok' resultado;
rollback;
