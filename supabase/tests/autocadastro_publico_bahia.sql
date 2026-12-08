-- Autocadastro Bahia: Auth, ficha e fila são etapas distintas. Somente dados fictícios.
begin;
do $test$
declare
  visitante uuid := gen_random_uuid();
  email_teste text := 'teste-' || visitante || '@example.invalid';
  termo uuid := (public.config_autocadastro('bahia','pt')#>>'{termos,sistema,termo_id}')::uuid;
  operacao uuid := gen_random_uuid();
  pedido uuid;
  campo text;
  ficha jsonb;
begin
  assert termo is not null, 'termo publicado';
  insert into auth.users(id,email) values(visitante,email_teste);
  ficha := jsonb_build_object('nome','Pessoa Fictícia Engenharia', 'nascimento','1990-01-01',
    'sexo','feminino','estado_civil','solteiro','tipo_documento','DNI', 'documento','TST' || left(visitante::text,8),
    'pais_residencia','BR','cep','44000-000','email_contato',email_teste,
    'escolaridade','Ensino médio completo','como_conheceu','Convite de amigo','batismo_declarado','Não');
  perform set_config('request.jwt.claims',jsonb_build_object('sub',visitante,'role','authenticated')::text,true);
  begin
    perform public.enviar_autocadastro(operacao,'bahia',ficha,termo,null,'pt');
    raise exception 'Ficha sem confirmação foi aceita';
  exception when insufficient_privilege then null;
  end;
  assert jsonb_array_length(public.meus_autocadastros('bahia'))=0;
  update auth.users set email_confirmed_at=now() where id=visitante;
  assert jsonb_array_length(public.meus_autocadastros('bahia'))=0, 'confirmar e-mail não cria ficha';
  for campo in select unnest(array['sexo','estado_civil','tipo_documento','documento']) loop
    begin
      perform public.enviar_autocadastro(gen_random_uuid(),'bahia',ficha-campo,termo,null,'pt');
      raise exception 'Campo obrigatório omitido: %', campo;
    exception when invalid_parameter_value then null;
    end;
  end loop;
  pedido:=public.enviar_autocadastro(operacao,'bahia',ficha,termo,null,'pt');
  assert public.enviar_autocadastro(operacao,'bahia',ficha,termo,null,'pt')=pedido;
  assert exists(select 1 from genesis_private.autocadastros a join public.campus c using(campus_id)
    where solicitacao_id=pedido and estado='pendente' and c.codigo='bahia'), 'ficha na fila correta';
  assert jsonb_array_length(public.meus_autocadastros('bahia'))=1;
  assert jsonb_array_length(public.meus_autocadastros('rio'))=0;
end $test$;
select 'TESTE_OK autocadastro fictício Bahia' as resultado;
rollback;
