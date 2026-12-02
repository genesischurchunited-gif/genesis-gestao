begin;
set local plpgsql.check_asserts = on;

do $teste$
declare
  united_auth uuid := gen_random_uuid();
  local_auth uuid := gen_random_uuid();
  united_usuario uuid;
  local_usuario uuid;
  united_sessao uuid := gen_random_uuid();
  local_sessao uuid := gen_random_uuid();
  impacto uuid;
  operacao uuid := gen_random_uuid();
  campus_local uuid;
begin
  assert not has_function_privilege('anon', 'public.registrar_revisao_processo(uuid,uuid,integer,text,boolean,text)', 'execute');
  assert not has_table_privilege('authenticated', 'genesis_private.impactos_processos', 'update');

  select campus_id into strict campus_local from public.campus where codigo = 'bahia';
  insert into auth.users(id,email,email_confirmed_at) values
    (united_auth,'processo-united-'||united_auth||'@example.invalid',now()),
    (local_auth,'processo-local-'||local_auth||'@example.invalid',now());
  insert into auth.sessions(id,user_id) values (united_sessao,united_auth),(local_sessao,local_auth);
  insert into genesis_private.usuarios(auth_user_id,ativo) values (united_auth,true) returning usuario_id into united_usuario;
  insert into genesis_private.usuarios(auth_user_id,ativo) values (local_auth,true) returning usuario_id into local_usuario;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,papel,concedido_por_usuario_id)
    values (united_usuario,'global','united_gestao',united_usuario);
  insert into genesis_private.atribuicoes_acesso(usuario_id,campus_id,escopo,papel,concedido_por_usuario_id)
    values (local_usuario,campus_local,'campus','admin_campus',united_usuario);
  insert into genesis_private.impactos_processos (
    regra_codigo, processo, alteracao, documento, versao_anterior, nova_versao, responsavel_revisao, data_alteracao
  ) values ('TESTE-REVISAO', 'Processo fictício', 'Alteração fictícia', 'Documento fictício',
    '1', '2', 'A designar', current_date) returning impacto_id into impacto;

  perform set_config('request.jwt.claims',
    jsonb_build_object('sub',local_auth,'role','authenticated','aal','aal1','session_id',local_sessao)::text,true);
  assert public.impactos_processos() = '[]'::jsonb;
  begin
    perform public.registrar_revisao_processo(operacao,impacto,1,'Equipe fictícia',false,null);
    raise exception 'Gestor local alterou revisão da United';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claims',
    jsonb_build_object('sub',united_auth,'role','authenticated','aal','aal1','session_id',united_sessao)::text,true);
  assert public.impactos_processos() @> jsonb_build_array(jsonb_build_object('impacto_id',impacto,'situacao','necessita_revisao'));
  assert public.registrar_revisao_processo(operacao,impacto,1,'Equipe fictícia',false,null) = impacto;
  assert public.registrar_revisao_processo(operacao,impacto,1,'Equipe fictícia',false,null) = impacto;
  assert public.impactos_processos() @> jsonb_build_array(jsonb_build_object('impacto_id',impacto,'situacao','em_revisao','versao_revisao',2));
  begin
    perform public.registrar_revisao_processo(gen_random_uuid(),impacto,2,'Equipe fictícia',true,'  ');
    raise exception 'Conclusão sem evidência foi aceita';
  exception when invalid_parameter_value then null; end;
  begin
    perform public.registrar_revisao_processo(gen_random_uuid(),impacto,1,'Equipe fictícia',true,'Documento fictício v2');
    raise exception 'Revisão concorrente foi sobrescrita';
  exception when serialization_failure then null; end;
  assert public.registrar_revisao_processo(gen_random_uuid(),impacto,2,'Equipe fictícia',true,'Documento fictício v2') = impacto;
  assert public.impactos_processos() @> jsonb_build_array(jsonb_build_object(
    'impacto_id',impacto,'situacao','atualizado_apos_alteracao','evidencia_revisao','Documento fictício v2'));
  assert (select revisado_por_usuario_id = united_usuario and revisado_em is not null
    from genesis_private.impactos_processos where impacto_id = impacto);
  assert (select count(*) = 2 from genesis_private.eventos_auditoria
    where registro_id = impacto and acao = 'registrar_revisao_processo' and ator_usuario_id = united_usuario);
  begin
    perform public.registrar_revisao_processo(gen_random_uuid(),impacto,3,'Outro responsável',false,null);
    raise exception 'Registro concluído foi sobrescrito';
  exception when serialization_failure then null; end;
end;
$teste$;

rollback;
