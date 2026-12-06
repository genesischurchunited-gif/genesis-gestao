-- Etapa 08 · A15-09: filtros dos indicadores do Connect por categoria e celebração. Dados fictícios, rollback.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; conta uuid; sessao uuid; pessoa uuid; usuario uuid; usuarios uuid[]:='{}'; claims text[]:='{}'; pessoas uuid[]:='{}';
  cel text:='Culto fictício '||gen_random_uuid(); outra text:='Culto fictício outro '||gen_random_uuid();
  ct uuid; tudo jsonb; vis jsonb; res jsonb; i int;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  for i in 1..2 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'connect-filtros-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia Filtros '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,b,now()-interval '1 day');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,b,1);
    pessoas:=array_append(pessoas,pessoa); usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id)
    values(usuarios[1],'campus',b,'visualizador',usuarios[1]),(usuarios[2],'global',null,'united_gestao',usuarios[1]);
  insert into genesis_private.connect_equipe(campus_id,pessoa_id,papel,autor) values(b,pessoas[1],'lider',usuarios[1]);

  -- Três contatos fictícios: visitante na celebração X; visitante sem celebração; não enturmado na X que retornou em outra celebração.
  for i in 1..3 loop
    insert into genesis_private.connect_contatos(campus_id,nome,sexo,nascimento,telefone,cidade,bairro,classificacao,intencao)
      values(b,'Contato fictício filtro '||i||' '||gen_random_uuid(),'feminino',('1990-01-0'||i)::date,'7598888000'||i,'Cidade fictícia','Bairro fictício',
        case when i=3 then 'nao_enturmado' else 'visitante' end,'integrar') returning contato_id into ct;
    if i<>2 then
      insert into genesis_private.connect_historico(contato_id,tipo,autor,dados,registrado_em)
        values(ct,'acolhimento',null,jsonb_build_object('canal','recepcao','celebracao',cel),statement_timestamp()-interval '1 hour');
    end if;
    if i=3 then -- retorno posterior em outra celebração não muda a celebração de chegada
      insert into genesis_private.connect_historico(contato_id,tipo,autor,dados) values(ct,'acolhimento',null,jsonb_build_object('canal','recepcao','celebracao',outra));
    end if;
  end loop;

  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  -- Sem filtro: mesma forma de antes, com lista de celebrações do período.
  tudo:=public.connect_indicadores(b,current_date-1,current_date);
  assert (tudo->'filtros'->>'categoria') is null and (tudo->'filtros'->>'celebracao') is null;
  assert tudo->'celebracoes' ? cel, 'celebração de chegada listada';
  assert not (tudo->'celebracoes' ? outra), 'celebração de retorno não conta como chegada';
  assert jsonb_typeof(tudo->'por_responsavel')='array';
  -- Categoria: total filtrado = contagem da categoria sem filtro.
  vis:=public.connect_indicadores(b,current_date-1,current_date,'visitante');
  assert (vis->>'total')::int=(tudo->'por_categoria'->>'visitante')::int, 'filtro de categoria';
  assert (vis->'por_categoria') - 'visitante' = '{}'::jsonb, 'só a categoria filtrada';
  -- Celebração: os dois contatos que chegaram na X.
  res:=public.connect_indicadores(b,current_date-1,current_date,null,'  '||cel||' ');
  assert (res->>'total')::int=2, 'filtro de celebração (com espaços)';
  assert res->'filtros'->>'celebracao'=cel;
  -- Combinados: visitante na X.
  res:=public.connect_indicadores(b,current_date-1,current_date,'visitante',cel);
  assert (res->>'total')::int=1, 'filtros combinados';
  res:=public.connect_indicadores(b,current_date-1,current_date,null,outra);
  assert (res->>'total')::int=0, 'retorno não entra no filtro de chegada';
  -- Valores inválidos.
  begin perform public.connect_indicadores(b,current_date-1,current_date,'membro'); raise exception 'Categoria inválida aceita';
  exception when invalid_parameter_value then null; end;
  begin perform public.connect_indicadores(b,current_date-1,current_date,null,repeat('x',81)); raise exception 'Celebração longa aceita';
  exception when invalid_parameter_value then null; end;
  -- Consolidado aplica os mesmos filtros.
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  res:=public.connect_indicadores_consolidado(current_date-1,current_date,null,cel);
  assert (res->'total'->>'total')::int=2, 'consolidado com filtro de celebração';
  assert not (res->'campi'->0 ? 'celebracoes') and not (res->'campi'->0 ? 'filtros') and not (res->'campi'->0 ? 'por_responsavel');
  res:=public.connect_indicadores_consolidado(current_date-1,current_date,'nao_enturmado',cel);
  assert (res->'total'->>'total')::int=1;
  -- Guardas preservadas: Modo Genesiano recusado.
  perform public.alternar_modo_sessao(gen_random_uuid(),true);
  begin perform public.connect_indicadores(b,current_date-1,current_date,'visitante'); raise exception 'Modo Genesiano viu indicadores';
  exception when insufficient_privilege then null; end;
end $test$;
select 'adendo15_connect_indicadores_filtros ok' resultado;
rollback;
