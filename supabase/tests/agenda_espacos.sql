begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  auth_admin uuid:=gen_random_uuid(); auth_member uuid:=gen_random_uuid(); auth_united uuid:=gen_random_uuid();
  sessao uuid:=gen_random_uuid(); sessao_united uuid:=gen_random_uuid(); admin_id uuid; united_id uuid; pessoa uuid;
  bahia uuid; rio uuid; tipo uuid; local1 uuid; local2 uuid; atividade uuid; dia date;
  item1 uuid; item2 uuid; item3 uuid; culto uuid; item_culto uuid; dados jsonb; cotas jsonb;
begin
  assert not has_function_privilege('anon','public.agenda_espacos(uuid,date,date)','execute');
  assert not has_table_privilege('authenticated','genesis_private.agenda_reservas','select');
  select campus_id into strict bahia from public.campus where codigo='bahia';
  select campus_id into strict rio from public.campus where codigo='rio';
  select tipo_id into strict tipo from genesis_private.agenda_tipos where campus_id=bahia and referencia='reuniao';
  insert into auth.users(id,email,email_confirmed_at) values
    (auth_admin,'reserva-admin-'||auth_admin||'@example.invalid',now()),
    (auth_member,'reserva-member-'||auth_member||'@example.invalid',now()),
    (auth_united,'reserva-united-'||auth_united||'@example.invalid',now());
  insert into auth.sessions(id,user_id) values (sessao,auth_admin),(sessao_united,auth_united);
  insert into public.pessoas(nome) values('Genesiano fictício · teste de espaços') returning pessoa_id into pessoa;
  insert into genesis_private.usuarios(auth_user_id,pessoa_id,ativo) values(auth_member,pessoa,true);
  insert into genesis_private.usuarios(auth_user_id,ativo) values(auth_admin,true) returning usuario_id into admin_id;
  insert into genesis_private.usuarios(auth_user_id,ativo) values(auth_united,true) returning usuario_id into united_id;
  insert into genesis_private.atribuicoes_acesso(usuario_id,campus_id,escopo,papel,concedido_por_usuario_id)
    values(admin_id,bahia,'campus','admin_campus',admin_id),(united_id,null,'global','united_gestao',united_id);
  insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,bahia,now());
  insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
    values(pessoa,'genesiano',admin_id,bahia,1);

  perform set_config('request.jwt.claims',jsonb_build_object('sub',auth_admin,'role','authenticated','aal','aal1','session_id',sessao)::text,true);
  dia:=current_date+30;
  assert public.agenda_salvar_modelo(gen_random_uuid(),bahia,null,'Modelo fictício de culto',90,true) is not null;
  assert jsonb_array_length(public.agenda_modelos(bahia))>=1;
  local1:=public.igrejas_salvar_espaco(gen_random_uuid(),bahia,null,'Sala fictícia A',false,true);
  local2:=public.igrejas_salvar_espaco(gen_random_uuid(),bahia,null,'Sala fictícia B',true,true);
  dados:=jsonb_build_object('tipo_id',tipo,'titulo','Atividade reservada fictícia','modalidade','presencial','inicio',dia||'T18:00',
   'fim',dia||'T19:00','estado','confirmada','visibilidade','gestao','frequencia','unica');
  atividade:=public.agenda_criar_atividade(gen_random_uuid(),bahia,dados);
  item1:=md5('agenda:'||atividade::text||':'||dia)::uuid;
  assert public.agenda_reservar(gen_random_uuid(),bahia,item1,dia,array[local1,local2],30,15,null,null)=item1;
  assert (select count(*)=2 from genesis_private.agenda_reservas where ocorrencia_id=item1 and (upper(periodo)-lower(periodo))=interval '105 minutes');

  item2:=md5('agenda:'||public.agenda_criar_atividade(gen_random_uuid(),bahia,dados||jsonb_build_object(
    'titulo','Atividade concorrente fictícia','inicio',dia||'T19:10','fim',dia||'T20:00'))||':'||dia)::uuid;
  begin
    perform public.agenda_reservar(gen_random_uuid(),bahia,item2,dia,array[local2,local1],0,0,null,'Exceção sem competência');
    raise exception 'Conflito de desmontagem não detectado';
  exception when exclusion_violation then null; end;
  assert not exists(select 1 from genesis_private.agenda_reservas where ocorrencia_id=item2);
  assert public.agenda_reservar(gen_random_uuid(),bahia,item2,dia,array[local2],0,0,null,null)=item2;
  item3:=md5('agenda:'||public.agenda_criar_atividade(gen_random_uuid(),bahia,dados||jsonb_build_object(
    'titulo','Atividade de limite fictícia','inicio',dia||'T19:15','fim',dia||'T20:00'))||':'||dia)::uuid;
  assert public.agenda_reservar(gen_random_uuid(),bahia,item3,dia,array[local1],0,0,null,null)=item3;
  begin
    perform public.agenda_divulgar(gen_random_uuid(),bahia,item1,dia,'Não divulgar','',true);
    raise exception 'Atividade restrita admitida na agenda pública';
  exception when invalid_parameter_value then null; end;
  insert into genesis_private.tipos_culto(campus_id,nome,dia_semana,horario,ativo)
   values(bahia,'Celebração fictícia de Igrejas',extract(dow from dia)::smallint,'10:00',true) returning tipo_id into culto;
  item_culto:=md5('igrejas:'||culto||':'||dia)::uuid;
  assert public.agenda_celebracao_especial(gen_random_uuid(),bahia,item_culto,dia,'Celebração especial fictícia','Substituição fictícia')=item_culto;
  assert (select count(*)=1 from jsonb_array_elements(public.agenda_consultar(bahia,dia,dia)->'ocorrencias') o where o->>'id'=item_culto::text and o->>'titulo'='Celebração especial fictícia');
  atividade:=public.agenda_criar_atividade(gen_random_uuid(),bahia,dados||jsonb_build_object(
    'titulo','Título interno de teste','visibilidade','campus','inicio',dia||'T10:00','fim',dia||'T11:00','descricao','Informação interna fictícia'));
  item3:=md5('agenda:'||atividade||':'||dia)::uuid;
  assert public.agenda_divulgar(gen_random_uuid(),bahia,item3,dia,'Título público fictício','Descrição pública fictícia',true)=item3;
  assert exists(select 1 from jsonb_array_elements(public.agenda_publica(dia,dia)) q where q->>'titulo'='Título público fictício');
  assert not exists(select 1 from jsonb_array_elements(public.agenda_publica(dia,dia)) q where q->>'descricao'='Informação interna fictícia');

  perform set_config('request.jwt.claims',jsonb_build_object('sub',auth_member,'role','authenticated')::text,true);
  cotas:=public.agenda_espacos(bahia,dia,dia)->'ocupacao';
  assert jsonb_array_length(cotas)=4;
  perform public.agenda_seguir(bahia,item3,dia,true);
  assert (public.agenda_minha(bahia)->'compromissos') @> jsonb_build_array(jsonb_build_object('id',item3));
  assert not exists(select 1 from jsonb_array_elements(cotas) x where x ? 'ocorrencia' or x ? 'reserva');
  begin
    perform public.agenda_espacos(rio,dia,dia);
    raise exception 'Acesso a ocupação de outro campus aceito';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claims',jsonb_build_object('sub',auth_united,'role','authenticated','aal','aal1','session_id',sessao_united)::text,true);
  assert public.agenda_reservar(gen_random_uuid(),bahia,item2,dia,array[local1],0,0,null,'Autorização United fictícia')=item2;
  assert (public.painel_genesianos(bahia)->>'total')::integer>=1;
  perform public.agenda_revisar_ocorrencia(gen_random_uuid(),bahia,atividade,dia,0,'{"motivo":"Cancelamento da atividade pública fictícia","cancelar":true}');
  assert not exists(select 1 from jsonb_array_elements(public.agenda_publica(dia,dia)) q where q->>'titulo'='Título público fictício');
  select a.origem_id into atividade from genesis_private.agenda_reservas a where a.ocorrencia_id=item1 limit 1;
  assert exists(select 1 from genesis_private.agenda_reservas where ocorrencia_id=item2
    and espaco_id=local1 and usa_excecao and autoridade=united_id and cardinality(conflitos)>0);
  begin
    perform public.agenda_revisar_ocorrencia(gen_random_uuid(),bahia,atividade,dia,0,jsonb_build_object(
      'motivo','Teste de reagendamento','cancelar',false,'inicio',dia||'T19:30','fim',dia||'T20:30'));
    raise exception 'Reagendamento concorrente aceito';
  exception when exclusion_violation then null; end;
  perform public.agenda_revisar_ocorrencia(gen_random_uuid(),bahia,atividade,dia,0,'{"motivo":"Teste de cancelamento","cancelar":true}');
  assert (select count(*)=2 from genesis_private.agenda_reservas where ocorrencia_id=item1 and liberado_em is not null);
  perform set_config('request.jwt.claims',jsonb_build_object('sub',auth_member,'role','authenticated')::text,true);
  assert (public.agenda_minha(bahia)->'avisos') @> jsonb_build_array(jsonb_build_object('id',item3,'cancelada',true));
  perform public.agenda_marcar_aviso(item3,1);
  assert jsonb_array_length(public.agenda_minha(bahia)->'avisos')=0;
  begin
    perform public.painel_genesianos(bahia);
    raise exception 'Genesiano sem gestão acessou o painel';
  exception when insufficient_privilege then null; end;
end;
$test$;
rollback;
