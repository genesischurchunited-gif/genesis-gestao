-- Etapa 08 · A15-06: o motor institucional de Escalas aceita as funções do Connect
-- ("Recepção e coleta de dados"; "Acompanhamento dos contatos") no componente Connect do catálogo.
-- Somente a gestão United cadastra (2FA na interface). Dados fictícios, rollback: nada fica gravado.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  connect_id uuid; conta uuid; sessao uuid; usuario uuid; claims text[]:='{}'; usuarios uuid[]:='{}'; b uuid;
  f1 uuid; f2 uuid;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select componente_id into strict connect_id from public.componentes_institucionais where nome='Connect';
  for i in 1..2 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'connect-funcoes-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into genesis_private.usuarios(auth_user_id,ativo) values(conta,true) returning usuario_id into usuario;
    usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id)
    values(usuarios[1],'global',null,'united_gestao',usuarios[1]),(usuarios[2],'campus',b,'admin_campus',usuarios[1]);

  execute 'set local role authenticated';
  -- Administração de campus não altera o catálogo United.
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin
    perform public.cadastrar_funcao_ministerial(gen_random_uuid(),connect_id,'Recepção e coleta de dados');
    raise exception 'Admin de campus cadastrou função United';
  exception when insufficient_privilege then null; end;

  -- Gestão United cadastra as duas funções aprovadas no A15-06.
  perform set_config('request.jwt.claims',claims[1],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  f1:=public.cadastrar_funcao_ministerial(gen_random_uuid(),connect_id,' Recepção e coleta de dados ');
  f2:=public.cadastrar_funcao_ministerial(gen_random_uuid(),connect_id,'Acompanhamento dos contatos');
  execute 'reset role';
  assert (select count(*) from genesis_private.funcoes_ministeriais where componente_id=connect_id and funcao_id in (f1,f2) and ativo)=2;
  assert (select nome from genesis_private.funcoes_ministeriais where funcao_id=f1)='Recepção e coleta de dados', 'nome sem espaços extras';
  -- Cadastro auditado.
  assert (select count(*) from genesis_private.eventos_auditoria a where a.acao='cadastrar_funcao_ministerial' and a.registro_id in (f1,f2) and a.ator_usuario_id=usuarios[1])=2, 'auditoria';
  -- O motor de Escalas aceita necessidade de vagas para as funções do Connect (mesma tabela das demais funções).
  assert exists(select 1 from information_schema.columns where table_schema='genesis_private' and table_name='escala_necessidades' and column_name='funcao_id');
end $test$;
select 'adendo15_connect_funcoes_escala ok' resultado;
rollback;
