-- A16-14 · Espaços, suspensões e reservas. Dados fictícios, rollback.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; comp uuid; sec uuid; conta uuid; sessao uuid; usuario uuid; usuarios uuid[]:='{}'; c text[]:='{}'; p uuid[]:='{}';
  x uuid; ctx jsonb; esp uuid; esp2 uuid; espr uuid; tp uuid; at1 uuid; at2 uuid; s1 uuid; s2 uuid; sm uuid; pd1 uuid; pd2 uuid; op uuid;
  fuso text; agora timestamp; n int;
begin
  select campus_id, fuso_iana into strict b, fuso from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  select componente_id into strict comp from public.componentes_institucionais where codigo='zeladoria' and ativo;
  select componente_id into strict sec from public.componentes_institucionais where codigo='secretaria' and ativo;
  -- 1 líder da Zeladoria L; 2 Obreiro O; 3 pastor responsável P; 4 liderança da Secretaria S; 5 Gestor A (autor das atividades);
  -- 6 Genesiano X; 7 líder da Zeladoria no Rio R; 8 Master M (vínculo no Rio)
  for k in 1..8 loop
    insert into public.pessoas(nome) values('Pessoa fictícia ZAMB '||k) returning pessoa_id into x;
    p:=array_append(p,x);
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(x,case when k in (7,8) then r else b end,now()-interval '1 day');
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'zamb-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,x) returning usuario_id into usuario;
    usuarios:=array_append(usuarios,usuario);
    c:=array_append(c,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(x,'genesiano',usuarios[1],case when k in (7,8) then r else b end,1);
  end loop;
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,inicio_em,autor,classe) values
    (b,comp,p[1],now()-interval '1 day',usuarios[1],'principal'),(b,sec,p[4],now()-interval '1 day',usuarios[1],'principal'),
    (r,comp,p[7],now()-interval '1 day',usuarios[1],'principal');
  insert into genesis_private.campus_responsaveis(campus_id,pessoa_id,funcao,inicio_em,autor) values
    (b,p[3],'pastor_responsavel',now()-interval '1 day',usuarios[1]),(b,p[2],'obreiro',now()-interval '1 day',usuarios[1]);
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id)
    values(usuarios[5],'campus',b,'admin_campus',usuarios[5]),(usuarios[8],'global',null,'united_gestao',usuarios[8]);
  insert into genesis_private.igrejas_espacos(campus_id,nome) values(b,'Sala fictícia ZAMB A '||gen_random_uuid()) returning espaco_id into esp;
  insert into genesis_private.igrejas_espacos(campus_id,nome) values(b,'Sala fictícia ZAMB B '||gen_random_uuid()) returning espaco_id into esp2;
  insert into genesis_private.igrejas_espacos(campus_id,nome) values(r,'Sala fictícia ZAMB R '||gen_random_uuid()) returning espaco_id into espr;
  agora:=date_trunc('minute',(now() at time zone fuso)::timestamp);
  insert into genesis_private.agenda_tipos(campus_id,referencia,nome) values(b,'zamb-'||gen_random_uuid(),'Tipo fictício') returning tipo_id into tp;
  insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,fuso,frequencia,intervalo,estado,visibilidade,autor)
    values(b,tp,'Atividade fictícia aberta','','presencial',agora+interval '2 days',agora+interval '2 days 2 hours',fuso,'unica',1,'planejada','campus',usuarios[5]) returning atividade_id into at1;
  insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,fuso,frequencia,intervalo,estado,visibilidade,autor)
    values(b,tp,'Atividade fictícia de gestão','','presencial',agora+interval '1 day',agora+interval '1 day 1 hour',fuso,'unica',1,'planejada','gestao',usuarios[5]) returning atividade_id into at2;
  insert into genesis_private.agenda_reservas(campus_id,espaco_id,ocorrencia_id,fonte,origem_id,montagem,desmontagem,periodo,criado_por) values
    (b,esp,gen_random_uuid(),'agenda',at1,0,0,tstzrange((agora+interval '2 days') at time zone fuso,(agora+interval '2 days 2 hours') at time zone fuso,'[)'),usuarios[5]),
    (b,esp,gen_random_uuid(),'agenda',at2,0,0,tstzrange((agora+interval '1 day') at time zone fuso,(agora+interval '1 day 1 hour') at time zone fuso,'[)'),usuarios[5]);

  execute 'set local role authenticated';
  -- Sem perfil e Obreiro: o Obreiro consulta, solicita e não determina.
  perform set_config('request.jwt.claims',c[6],true);
  ctx:=public.zeladoria_ambientes(b);
  assert not (ctx->'perfil'->>'obreiro')::boolean and not (ctx->'perfil'->>'gestor')::boolean and ctx->'espacos' is null, 'sem perfil';
  begin perform public.zeladoria_suspensao_solicitar(gen_random_uuid(),b,esp2,agora,agora+interval '1 day','Vazamento'); raise exception 'Genesiano solicitou';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',c[2],true);
  begin perform public.zeladoria_espaco_suspender(gen_random_uuid(),b,esp,agora,agora+interval '1 day','Obreiro'); raise exception 'Obreiro suspendeu';
  exception when insufficient_privilege then null; end;
  begin perform public.zeladoria_suspensao_solicitar(gen_random_uuid(),b,espr,agora,agora+interval '1 day','Vazamento'); raise exception 'ambiente de outro campus';
  exception when invalid_parameter_value then null; end;
  pd1:=public.zeladoria_suspensao_solicitar(gen_random_uuid(),b,esp2,agora+interval '5 days',agora+interval '6 days','Infiltração no teto (fictício)');
  pd2:=public.zeladoria_suspensao_solicitar(gen_random_uuid(),b,esp2,agora+interval '8 days',null,'Piso solto (fictício)');
  begin perform public.zeladoria_suspensao_decidir(gen_random_uuid(),b,pd1,true,null); raise exception 'Obreiro decidiu';
  exception when insufficient_privilege then null; end;
  ctx:=public.zeladoria_ambientes(b);
  assert (ctx->'perfil'->>'obreiro')::boolean and jsonb_array_length(ctx->'pedidos')=2 and ctx->'historico'='null'::jsonb, 'Obreiro vê os próprios pedidos';
  -- Liderança da Zeladoria: validações, suspensão com reservas existentes, sem cancelamento.
  perform set_config('request.jwt.claims',c[1],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.zeladoria_espaco_suspender(gen_random_uuid(),b,esp,agora,agora+interval '3 days','ab'); raise exception 'sem justificativa';
  exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_espaco_suspender(gen_random_uuid(),b,esp,agora,agora,'Reforma fictícia'); raise exception 'período vazio';
  exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_espaco_suspender(gen_random_uuid(),b,esp,agora-interval '3 days',agora-interval '1 day','Reforma fictícia'); raise exception 'período passado';
  exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_espaco_suspender(gen_random_uuid(),b,espr,agora,agora+interval '1 day','Reforma fictícia'); raise exception 'outro campus';
  exception when invalid_parameter_value then null; end;
  op:=gen_random_uuid();
  s1:=public.zeladoria_espaco_suspender(op,b,esp,agora-interval '1 hour',agora+interval '3 days','Reforma elétrica fictícia');
  assert public.zeladoria_espaco_suspender(op,b,esp,agora-interval '1 hour',agora+interval '3 days','Reforma elétrica fictícia')=s1, 'idempotente';
  begin perform public.zeladoria_espaco_suspender(gen_random_uuid(),b,esp,agora+interval '2 days',agora+interval '4 days','Outra fictícia'); raise exception 'sobreposta';
  exception when exclusion_violation then null; end;
  ctx:=public.zeladoria_ambientes(b);
  assert (select (y->>'suspenso')::boolean from jsonb_array_elements(ctx->'espacos') y where (y->>'id')::uuid=esp), 'indicação visual';
  assert (select (y->>'n_afetadas')::int from jsonb_array_elements(ctx->'suspensoes') y where (y->>'id')::uuid=s1)=2, 'duas reservas identificadas';
  assert (select count(*) from jsonb_array_elements(ctx->'suspensoes') y, jsonb_array_elements(y->'afetadas') a
    where (y->>'id')::uuid=s1 and a->>'titulo'='Atividade fictícia aberta')=1, 'título visível';
  assert (select count(*) from jsonb_array_elements(ctx->'suspensoes') y, jsonb_array_elements(y->'afetadas') a
    where (y->>'id')::uuid=s1 and a->>'titulo'='Atividade reservada à gestão')=1, 'confidencialidade da atividade de gestão';
  -- Pedidos do Obreiro: atender gera suspensão; recusar exige motivo.
  begin perform public.zeladoria_suspensao_decidir(gen_random_uuid(),b,pd2,false,''); raise exception 'recusou sem motivo';
  exception when invalid_parameter_value then null; end;
  perform public.zeladoria_suspensao_decidir(gen_random_uuid(),b,pd1,true,null);
  perform public.zeladoria_suspensao_decidir(gen_random_uuid(),b,pd2,false,'Avaliado: piso seguro (fictício)');
  begin perform public.zeladoria_suspensao_decidir(gen_random_uuid(),b,pd2,true,null); raise exception 'decidiu duas vezes';
  exception when invalid_parameter_value then null; end;
  -- Liderança de outro campus não suspende; supervisão consulta e não suspende; Master opera.
  perform set_config('request.jwt.claims',c[7],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.zeladoria_espaco_suspender(gen_random_uuid(),b,esp2,agora,agora+interval '1 day','Fictícia'); raise exception 'outro campus suspendeu';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',c[3],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  ctx:=public.zeladoria_ambientes(b);
  assert (ctx->'perfil'->>'supervisor')::boolean and jsonb_array_length(ctx->'pedidos')=2, 'supervisão consulta';
  begin perform public.zeladoria_espaco_liberar(gen_random_uuid(),b,s1,'Supervisão fictícia'); raise exception 'supervisão liberou';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',c[8],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  sm:=public.zeladoria_espaco_suspender(gen_random_uuid(),b,esp2,agora+interval '20 days',agora+interval '21 days','Dedetização fictícia');
  -- Agenda: indicação da suspensão e da reserva afetada na consulta de espaços (Gestor do campus).
  perform set_config('request.jwt.claims',c[5],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  ctx:=public.agenda_espacos(b,(agora)::date,(agora+interval '3 days')::date);
  assert (select (y->>'suspenso')::boolean from jsonb_array_elements(ctx->'espacos') y where (y->>'id')::uuid=esp), 'Agenda indica suspenso';
  assert (select count(*) from jsonb_array_elements(ctx->'suspensoes') y where y->>'espaco' like 'Sala fictícia ZAMB A%')=1, 'Agenda lista a suspensão';
  assert (select count(*) from jsonb_array_elements(ctx->'ocupacao') y where y->>'espaco' like 'Sala fictícia ZAMB A%' and (y->>'suspensa')::boolean)=2, 'reservas marcadas';
  -- Liberação pela liderança: mantém o histórico e devolve a disponibilidade.
  perform set_config('request.jwt.claims',c[1],true);
  begin perform public.zeladoria_espaco_liberar(gen_random_uuid(),b,s1,'ok'); raise exception 'liberou sem motivo';
  exception when invalid_parameter_value then null; end;
  perform public.zeladoria_espaco_liberar(gen_random_uuid(),b,s1,'Reforma concluída (fictício)');
  begin perform public.zeladoria_espaco_liberar(gen_random_uuid(),b,s1,'De novo fictício'); raise exception 'liberou duas vezes';
  exception when invalid_parameter_value then null; end;
  ctx:=public.zeladoria_ambientes(b);
  assert not (select (y->>'suspenso')::boolean from jsonb_array_elements(ctx->'espacos') y where (y->>'id')::uuid=esp), 'disponível após liberação';
  assert (select h->>'liberacao_motivo' from jsonb_array_elements(ctx->'historico') h where (h->>'id')::uuid=s1)='Reforma concluída (fictício)', 'histórico';
  execute 'reset role';
  -- Bloqueio no servidor: nova reserva incompatível recusada; fora do período e em outro ambiente, permitida; nada cancelado.
  begin
    insert into genesis_private.agenda_reservas(campus_id,espaco_id,ocorrencia_id,fonte,origem_id,montagem,desmontagem,periodo,criado_por)
      values(b,esp2,gen_random_uuid(),'agenda',at1,0,0,tstzrange((agora+interval '20 days 2 hours') at time zone fuso,(agora+interval '20 days 3 hours') at time zone fuso,'[)'),usuarios[5]);
    raise exception 'reservou ambiente suspenso';
  exception when exclusion_violation then null; end;
  insert into genesis_private.agenda_reservas(campus_id,espaco_id,ocorrencia_id,fonte,origem_id,montagem,desmontagem,periodo,criado_por)
    values(b,esp2,gen_random_uuid(),'agenda',at1,0,0,tstzrange((agora+interval '22 days') at time zone fuso,(agora+interval '22 days 1 hour') at time zone fuso,'[)'),usuarios[5]);
  insert into genesis_private.agenda_reservas(campus_id,espaco_id,ocorrencia_id,fonte,origem_id,montagem,desmontagem,periodo,criado_por)
    values(b,esp,gen_random_uuid(),'agenda',at1,0,0,tstzrange((agora+interval '1 day 3 hours') at time zone fuso,(agora+interval '1 day 4 hours') at time zone fuso,'[)'),usuarios[5]);
  assert (select count(*) from genesis_private.agenda_reservas where espaco_id=esp and liberado_em is null)=3, 'reservas preservadas; liberada aceita nova';
  assert (select count(*) from genesis_private.zeladoria_suspensoes where espaco_id=esp2 and liberado_em is null)=2, 'pedido atendido e Master';
  assert (select estado from genesis_private.zeladoria_suspensao_pedidos where pedido_id=pd1)='atendido'
    and (select estado from genesis_private.zeladoria_suspensao_pedidos where pedido_id=pd2)='recusado', 'pedidos decididos';
  -- Avisos internos deduplicados por suspensão e marco; sem aviso ao autor.
  select suspensao_id into s2 from genesis_private.zeladoria_suspensao_pedidos where pedido_id=pd1;
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_ambiente' and (dados->>'suspensao')::uuid=s1 and dados->>'marco'='suspensao' and pessoa_id=p[3])=1, 'pastor responsável';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_ambiente' and (dados->>'suspensao')::uuid=s1 and dados->>'marco'='suspensao' and pessoa_id=p[4])=1, 'Secretaria';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_ambiente' and (dados->>'suspensao')::uuid=s1 and dados->>'marco'='remanejamento' and pessoa_id=p[5])=1, 'responsável da atividade';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_ambiente' and (dados->>'suspensao')::uuid=s1 and pessoa_id=p[1])=0, 'sem aviso ao autor';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_ambiente' and pessoa_id=p[6])=0, 'Genesiano sem aviso';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_ambiente' and (dados->>'suspensao')::uuid=s1 and dados->>'marco'='liberacao' and pessoa_id in (p[3],p[4]))=2, 'aviso de liberação';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_ambiente' and (dados->>'pedido')::uuid=pd1 and dados->>'marco'='pedido' and pessoa_id=p[1])=1, 'pedido à liderança';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_ambiente' and (dados->>'pedido')::uuid in (pd1,pd2) and dados->>'marco' in ('pedido_atendido','pedido_recusado') and pessoa_id=p[2])=2, 'decisões ao Obreiro';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_ambiente' and (dados->>'suspensao')::uuid=s2 and dados->>'marco'='suspensao' and pessoa_id=p[3])=1
    and (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_ambiente' and (dados->>'suspensao')::uuid=s2 and pessoa_id=p[1])=0, 'pedido atendido avisa como suspensão';
  -- Histórico imutável; funções e tabelas fechadas.
  begin update genesis_private.zeladoria_suspensoes set motivo='alterado' where suspensao_id=s1; raise exception 'alterou suspensão';
  exception when insufficient_privilege then null; end;
  begin delete from genesis_private.zeladoria_suspensoes where suspensao_id=sm; raise exception 'apagou suspensão';
  exception when insufficient_privilege then null; end;
  assert (select count(*) from genesis_private.eventos_auditoria where acao in ('zeladoria_espaco_suspender','zeladoria_espaco_liberar','zeladoria_suspensao_solicitar','zeladoria_suspensao_decidir')
    and campus_id=b and registro_id in (s1,sm,pd1,pd2))>=6, 'auditoria';
  assert not has_function_privilege('anon','public.zeladoria_ambientes(uuid)','execute'), 'anon sem acesso';
  assert not has_function_privilege('authenticated','genesis_private.zeladoria_suspender(uuid,uuid,tstzrange,text)','execute'), 'função privada';
  assert not has_table_privilege('authenticated','genesis_private.zeladoria_suspensoes','select'), 'tabela fechada';
  raise exception 'TESTE_OK zeladoria_a16_14_ambientes';
end $test$;
rollback;
