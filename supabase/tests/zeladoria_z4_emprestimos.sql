-- A16 Z4 · Empréstimos, termo e devoluções (A16-09, A16-10, A16-11). Dados fictícios, rollback.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; comp uuid; conta uuid; sessao uuid; usuario uuid; usuarios uuid[]:='{}'; claims text[]:='{}'; p uuid[]:='{}';
  x uuid; e text; ctx jsonb; bem uuid; e1 uuid; e2 uuid; op uuid; t1 uuid; t2 uuid; t3 uuid; it1 uuid; hoje date; ministerio uuid;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  select componente_id into strict comp from public.componentes_institucionais where codigo='zeladoria' and ativo;
  select componente_id into ministerio from public.componentes_institucionais where ativo and codigo<>'zeladoria' order by nome limit 1;
  -- 1 líder L; 2 integrante designado para entrega I; 3 responsável R; 4 outro Genesiano X; 5 integrante não designado N; 6 Genesiano do Rio; 7 pastor responsável P
  for k in 1..7 loop
    insert into public.pessoas(nome) values('Pessoa fictícia ZE '||k) returning pessoa_id into x;
    p:=array_append(p,x);
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(x,case when k=6 then r else b end,now()-interval '1 day');
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'ze-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,x) returning usuario_id into usuario;
    usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(x,'genesiano',usuarios[1],case when k=6 then r else b end,1);
  end loop;
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,inicio_em,autor,classe) values(b,comp,p[1],now()-interval '1 day',usuarios[1],'principal');
  insert into genesis_private.ministerio_vinculos(campus_id,componente_id,pessoa_id,inicio_em,autor,concordancia_registrada,alinhamento_pastoral) values
    (b,comp,p[2],now()-interval '1 day',usuarios[1],true,true),(b,comp,p[5],now()-interval '1 day',usuarios[1],true,true);
  insert into genesis_private.zeladoria_designacoes(campus_id,pessoa_id,atividade,autor) values(b,p[2],'entrega',usuarios[1]);
  insert into genesis_private.campus_responsaveis(campus_id,pessoa_id,funcao,inicio_em,autor) values(b,p[7],'pastor_responsavel',now()-interval '1 day',usuarios[1]);
  insert into genesis_private.zeladoria_bens(campus_id,descricao,criado_por) values(b,'Cadeira fictícia ZE '||gen_random_uuid(),usuarios[1]) returning bem_id into bem;
  insert into genesis_private.zeladoria_bens_saldos(bem_id,espaco_id,estado,quantidade) values(bem,null,'bom',5);
  hoje:=genesis_private.zeladoria_hoje(b);

  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  -- Validações do registro.
  begin perform public.zeladoria_emprestimo_registrar(gen_random_uuid(),b,p[6],'externo',null,null,'Igreja fictícia','Evento',null,null,
    jsonb_build_array(jsonb_build_object('bem',bem,'espaco','','estado','bom','quantidade',1))); raise exception 'responsável de outro campus';
  exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_emprestimo_registrar(gen_random_uuid(),b,p[3],'externo',null,null,'  ','Evento',null,null,
    jsonb_build_array(jsonb_build_object('bem',bem,'espaco','','estado','bom','quantidade',1))); raise exception 'externo sem destinatário';
  exception when invalid_parameter_value then null; end;
  -- Externo com prazo vencido (data passada), idempotente.
  op:=gen_random_uuid();
  e1:=public.zeladoria_emprestimo_registrar(op,b,p[3],'externo',null,null,'Igreja fictícia receptora','Conferência fictícia',hoje-10,hoje-1,
    jsonb_build_array(jsonb_build_object('bem',bem,'espaco','','estado','bom','quantidade',3,'observacao','Uma riscada no encosto')));
  assert public.zeladoria_emprestimo_registrar(op,b,p[3],'externo',null,null,'Igreja fictícia receptora','Conferência fictícia',hoje-10,hoje-1,
    jsonb_build_array(jsonb_build_object('bem',bem,'espaco','','estado','bom','quantidade',3,'observacao','Uma riscada no encosto')))=e1, 'registro idempotente';
  begin perform public.zeladoria_emprestimo_registrar(gen_random_uuid(),b,p[3],'externo',null,null,'Outra igreja fictícia','Evento',null,null,
    jsonb_build_array(jsonb_build_object('bem',bem,'espaco','','estado','bom','quantidade',3))); raise exception 'duplo comprometimento';
  exception when invalid_parameter_value then null; end;
  -- Integrante designado registra o segundo empréstimo, interno e indeterminado.
  perform set_config('request.jwt.claims',claims[2],true);
  e2:=public.zeladoria_emprestimo_registrar(gen_random_uuid(),b,p[3],'ministerio',coalesce(ministerio,comp),null,null,'Culto fictício',null,null,
    jsonb_build_array(jsonb_build_object('bem',bem,'espaco','','estado','bom','quantidade',2)));
  assert jsonb_array_length(public.zeladoria_emprestimos(b)->'disponiveis')=0, 'nada disponível';
  perform set_config('request.jwt.claims',claims[5],true);
  begin perform public.zeladoria_emprestimo_registrar(gen_random_uuid(),b,p[3],'externo',null,null,'Igreja fictícia','Evento',null,null,
    jsonb_build_array(jsonb_build_object('bem',bem,'espaco','','estado','bom','quantidade',1))); raise exception 'não designado registrou';
  exception when insufficient_privilege then null; end;
  -- Transferência e baixa respeitam o emprestado.
  perform set_config('request.jwt.claims',claims[1],true);
  begin perform public.zeladoria_bem_transferir(gen_random_uuid(),b,bem,1,null,'bom',null,'regular'); raise exception 'transferiu emprestado';
  exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_bem_baixar(gen_random_uuid(),b,bem,1,null,'bom','Teste fictício'); raise exception 'baixou emprestado';
  exception when invalid_parameter_value then null; end;
  -- Termo: só o próprio responsável aceita; contestação não é aceite; correção gera nova versão.
  perform set_config('request.jwt.claims',claims[3],true);
  ctx:=public.zeladoria_meus_emprestimos();
  assert jsonb_array_length(ctx->'pendentes')=2, 'dois termos pendentes';
  select (y->>'termo')::uuid into t1 from jsonb_array_elements(ctx->'pendentes') y where y->>'texto' like '%Igreja fictícia receptora%';
  select (y->>'termo')::uuid into t2 from jsonb_array_elements(ctx->'pendentes') y where y->>'texto' like '%prazo indeterminado%';
  assert (select y->>'texto' from jsonb_array_elements(ctx->'pendentes') y where (y->>'termo')::uuid=t1)
    like 'GÊNESIS CHURCH — TERMO DE RESPONSABILIDADE POR EMPRÉSTIMO DE BENS%Pessoa fictícia ZE 3%| 3 | Bom | Uma riscada no encosto%Declaro estar ciente%', 'texto aprovado';
  perform set_config('request.jwt.claims',claims[1],true);
  begin perform public.zeladoria_termo_aceitar(gen_random_uuid(),t1); raise exception 'liderança aceitou por terceiro';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[3],true);
  perform public.zeladoria_termo_aceitar(gen_random_uuid(),t1);
  begin perform public.zeladoria_termo_aceitar(gen_random_uuid(),t1); raise exception 'aceitou duas vezes';
  exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_termo_contestar(gen_random_uuid(),t2,''); raise exception 'contestação sem motivo';
  exception when invalid_parameter_value then null; end;
  perform public.zeladoria_termo_contestar(gen_random_uuid(),t2,'Não retirei estes bens (fictício)');
  assert jsonb_array_length(public.zeladoria_meus_emprestimos()->'pendentes')=0, 'contestação libera';
  perform set_config('request.jwt.claims',claims[2],true);
  begin perform public.zeladoria_emprestimo_corrigir(gen_random_uuid(),b,e2,p[4],'Atribuição corrigida'); raise exception 'integrante corrigiu';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[1],true);
  t3:=public.zeladoria_emprestimo_corrigir(gen_random_uuid(),b,e2,p[4],'Retirada feita por outra pessoa (fictício)');
  begin perform public.zeladoria_emprestimo_corrigir(gen_random_uuid(),b,e1,p[4],'Teste fictício'); raise exception 'trocou responsável de termo aceito';
  exception when invalid_parameter_value then null; end;
  perform set_config('request.jwt.claims',claims[4],true);
  assert (public.zeladoria_meus_emprestimos()->'pendentes'->0->>'termo')::uuid=t3, 'novo responsável vê o termo';
  perform public.zeladoria_termo_aceitar(gen_random_uuid(),t3);
  -- Atraso: alerta único ao responsável e à liderança; indeterminado não atrasa. Supervisão consulta.
  perform set_config('request.jwt.claims',claims[7],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  ctx:=public.zeladoria_emprestimos(b);
  assert (ctx->'perfil'->>'supervisor')::boolean and not (ctx->'perfil'->>'gestor')::boolean and ctx->'disponiveis'='null'::jsonb, 'supervisor';
  assert (select count(*) from jsonb_array_elements(ctx->'emprestimos') y where (y->>'id')::uuid in (e1,e2))=2, 'supervisor vê';
  assert (select (y->>'atrasado')::boolean from jsonb_array_elements(ctx->'emprestimos') y where (y->>'id')::uuid=e1), 'atrasado';
  assert (select coalesce((y->>'atrasado')::boolean,false) from jsonb_array_elements(ctx->'emprestimos') y where (y->>'id')::uuid=e2)=false, 'indeterminado não atrasa';
  assert jsonb_array_length((select y->'termos' from jsonb_array_elements(ctx->'emprestimos') y where (y->>'id')::uuid=e2))=2, 'histórico de termos';
  begin perform public.zeladoria_emprestimo_devolver(gen_random_uuid(),b,null,1,'bom',null); raise exception 'supervisor devolveu';
  exception when insufficient_privilege then null; end;
  perform public.zeladoria_emprestimos(b);
  execute 'reset role';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_emprestimo' and dados->>'marco'='atraso' and pessoa_id in (p[1],p[3]))=2, 'alerta de atraso único';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_emprestimo' and dados->>'marco'='termo' and pessoa_id in (p[3],p[4]))=3, 'avisos de termo';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_emprestimo' and dados->>'marco' like 'contestacao%' and pessoa_id=p[1])=1, 'contestação à liderança';
  -- Termo imutável.
  begin update genesis_private.zeladoria_emprestimo_termos set texto='alterado' where termo_id=t1; raise exception 'alterou texto';
  exception when insufficient_privilege then null; end;
  begin delete from genesis_private.zeladoria_emprestimo_termos where termo_id=t2; raise exception 'apagou termo';
  exception when insufficient_privilege then null; end;
  select item_id into it1 from genesis_private.zeladoria_emprestimo_itens where emprestimo_id=e1;
  -- Devolução parcial com nova condição e total; nunca acima do pendente.
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.zeladoria_emprestimo_devolver(gen_random_uuid(),b,it1,1,'regular','Assento rasgado na volta (fictício)');
  begin perform public.zeladoria_emprestimo_devolver(gen_random_uuid(),b,it1,3,'bom',null); raise exception 'devolveu acima do pendente';
  exception when invalid_parameter_value then get stacked diagnostics e=message_text; assert e like 'Quantidade maior que a pendente (2)%', e; end;
  perform public.zeladoria_emprestimo_devolver(gen_random_uuid(),b,it1,2,'bom',null);
  begin perform public.zeladoria_emprestimo_devolver(gen_random_uuid(),b,it1,1,'bom',null); raise exception 'devolveu encerrado';
  exception when invalid_parameter_value then null; end;
  execute 'reset role';
  assert (select estado from genesis_private.zeladoria_emprestimos where emprestimo_id=e1)='encerrado', 'encerrado na devolução total';
  assert (select estado from genesis_private.zeladoria_emprestimos where emprestimo_id=e2)='ativo', 'segundo ativo';
  assert (select sum(quantidade) from genesis_private.zeladoria_bens_saldos where bem_id=bem)=5, 'patrimônio preservado';
  assert (select quantidade from genesis_private.zeladoria_bens_saldos where bem_id=bem and estado='regular')=1, 'nova condição registrada';
  assert (select count(*) from genesis_private.zeladoria_bens_movimentos where bem_id=bem and tipo='transferencia' and justificativa like 'Devolução do empréstimo EMP-%')=1, 'transferência informacional';
  assert (select count(*) from genesis_private.zeladoria_bens_movimentos where bem_id=bem and tipo='baixa')=0, 'sem baixa automática';
  assert genesis_private.zeladoria_emprestado(bem,null,'bom')=2, 'emprestado restante';
  assert not has_function_privilege('anon','public.zeladoria_emprestimos(uuid)','execute'), 'anon sem acesso';
  assert not has_table_privilege('authenticated','genesis_private.zeladoria_emprestimos','select'), 'tabela fechada';
  raise exception 'TESTE_OK zeladoria_z4_emprestimos';
end $test$;
rollback;
