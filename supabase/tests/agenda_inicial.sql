begin;
set local plpgsql.check_asserts=on;

do $test$
declare
  auth_local uuid:=gen_random_uuid();
  auth_admin uuid:=gen_random_uuid();
  sessao uuid:=gen_random_uuid();
  admin_id uuid;
  pessoa uuid;
  bahia uuid;
  rio uuid;
  tipo uuid;
  tipo_rio uuid;
  atividade uuid;
  operacao uuid:=gen_random_uuid();
  dados jsonb;
  rows jsonb;
  filtradas jsonb;
  id_compartilhado text;
begin
  assert not has_function_privilege('anon','public.agenda_consultar(uuid,date,date)','execute');
  assert not has_table_privilege('authenticated','genesis_private.agenda_atividades','select');
  select campus_id into strict bahia from public.campus where codigo='bahia';
  select campus_id into strict rio from public.campus where codigo='rio';
  select tipo_id into strict tipo from genesis_private.agenda_tipos where campus_id=bahia and referencia='reuniao';
  select tipo_id into strict tipo_rio from genesis_private.agenda_tipos where campus_id=rio and referencia='reuniao';
  assert (select count(*)=8 from genesis_private.agenda_tipos where campus_id=bahia and referencia is not null);
  insert into auth.users(id,email,email_confirmed_at) values
    (auth_local,'teste-agenda-local-'||auth_local||'@example.invalid',now()),
    (auth_admin,'teste-agenda-admin-'||auth_admin||'@example.invalid',now());
  insert into auth.sessions(id,user_id) values (sessao,auth_admin);
  insert into public.pessoas(nome) values('Genesiano fictício · teste de agenda') returning pessoa_id into pessoa;
  insert into genesis_private.usuarios(auth_user_id,pessoa_id,ativo) values(auth_local,pessoa,true);
  insert into genesis_private.usuarios(auth_user_id,ativo) values(auth_admin,true) returning usuario_id into admin_id;
  insert into genesis_private.atribuicoes_acesso(usuario_id,campus_id,escopo,papel,concedido_por_usuario_id)
    values(admin_id,bahia,'campus','admin_campus',admin_id);
  insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,bahia,now());
  insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
    values(pessoa,'genesiano',admin_id,bahia,1);
  insert into genesis_private.tipos_culto(campus_id,nome,dia_semana,horario,ativo)
    values(bahia,'Celebração fictícia de Igrejas',0,'18:00',true);
  dados:=jsonb_build_object('tipo_id',tipo,'titulo','Atividade fictícia SQL','modalidade','presencial','inicio','2027-01-31T19:00',
   'fim','2027-01-31T21:00','estado','confirmada','visibilidade','campus','frequencia','mensal','limite_quantidade','2');

  perform set_config('request.jwt.claims',jsonb_build_object('sub',auth_admin,'role','authenticated','aal','aal1','session_id',sessao)::text,true);
  begin
    perform public.agenda_criar_atividade(gen_random_uuid(),bahia,dados||jsonb_build_object('tipo_id',tipo_rio));
    raise exception 'Tipo de outro campus aceito';
  exception when invalid_parameter_value then null; end;
  atividade:=public.agenda_criar_atividade(operacao,bahia,dados);
  assert public.agenda_criar_atividade(operacao,bahia,dados)=atividade;
  assert public.agenda_criar_atividade(gen_random_uuid(),bahia,
    dados||'{"titulo":"Reserva de gestão fictícia","visibilidade":"gestao"}') is not null;
  assert public.agenda_salvar_tipo(gen_random_uuid(),bahia,null,'Tipo fictício personalizado',true) is not null;
  rows:=public.agenda_consultar(bahia,'2027-01-30','2027-04-03')->'ocorrencias';
  select jsonb_agg(e) into filtradas from jsonb_array_elements(rows) e where e->>'titulo'='Atividade fictícia SQL';
  assert jsonb_array_length(filtradas)=2;
  assert filtradas->1->>'inicio_local'='2027-03-31T19:00:00';
  id_compartilhado:=filtradas->0->>'id';
  assert exists(select 1 from jsonb_array_elements(rows) e where e->>'titulo'='Reserva de gestão fictícia');
  assert exists(select 1 from genesis_private.eventos_auditoria where registro_id=atividade and acao='agenda_criar_atividade');
  assert public.agenda_revisar_ocorrencia(gen_random_uuid(),bahia,atividade,'2027-03-31',0,
    '{"motivo":"Teste de reagendamento","cancelar":false,"inicio":"2027-04-08T19:00","fim":"2027-04-08T21:00"}')::text=filtradas->1->>'id';
  rows:=public.agenda_consultar(bahia,'2027-04-08','2027-04-08')->'ocorrencias';
  assert exists(select 1 from jsonb_array_elements(rows) e where e->>'id'=filtradas->1->>'id');
  assert public.agenda_revisar_ocorrencia(gen_random_uuid(),bahia,atividade,'2027-03-31',1,
    '{"motivo":"Teste de cancelamento","cancelar":true}')::text=filtradas->1->>'id';
  rows:=public.agenda_consultar(bahia,'2027-04-08','2027-04-08')->'ocorrencias';
  assert exists(select 1 from jsonb_array_elements(rows) e where e->>'id'=filtradas->1->>'id' and e->>'estado'='cancelada');

  perform set_config('request.jwt.claims',jsonb_build_object('sub',auth_local,'role','authenticated')::text,true);
  rows:=public.agenda_consultar(bahia,'2027-01-31','2027-01-31')->'ocorrencias';
  assert exists(select 1 from jsonb_array_elements(rows) e where e->>'id'=id_compartilhado);
  assert (select count(*)=1 from jsonb_array_elements(rows) e
    where e->>'titulo'='Celebração fictícia de Igrejas' and e->>'fonte'='igrejas');
  assert not exists(select 1 from jsonb_array_elements(rows) e where e->>'titulo'='Reserva de gestão fictícia');
  begin
    perform public.agenda_consultar(rio,'2027-01-31','2027-01-31');
    raise exception 'Leitura multicampus indevida';
  exception when insufficient_privilege then null; end;
  begin
    perform public.agenda_criar_atividade(gen_random_uuid(),bahia,dados);
    raise exception 'Escrita de Genesiano comum admitida';
  exception when insufficient_privilege then null; end;
  assert genesis_private.agenda_no_limite('2096-02-29','2104-02-29','anual',8,2);
end;
$test$;

rollback;
