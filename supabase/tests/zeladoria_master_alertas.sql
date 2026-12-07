-- A16 · Master operacional e destinatários normativos (DIR-A16-Z2-MASTER-LEGADO-CIENCIA e DIR-A16-Z3-INVENTARIO-ALINHAMENTO). Dados fictícios, rollback.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; conta uuid; sessao uuid; usuario uuid; usuarios uuid[]:='{}'; claims text[]:='{}'; p uuid[]:='{}';
  x uuid; e text; ctx jsonb; bem uuid; bem2 uuid; mat uuid; inv uuid; mov uuid; op uuid;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  -- 1 Master (united_gestao global); 2 Gestor da Bahia (admin_campus); 3 pastor responsável da Bahia que também é Gestor (deduplicação);
  -- 4 Gestor do Rio; 5 Master sem pessoa vinculada não existe aqui: a conta 1 tem pessoa para receber ciência.
  for k in 1..4 loop
    insert into public.pessoas(nome) values('Pessoa fictícia ZM '||k) returning pessoa_id into x;
    p:=array_append(p,x);
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(x,case when k=4 then r else b end,now()-interval '1 day');
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'zm-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,x) returning usuario_id into usuario;
    usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,campus_id,escopo,papel,inicio_em,concedido_por_usuario_id) values
    (usuarios[1],null,'global','united_gestao',now()-interval '1 day',usuarios[1]),
    (usuarios[2],b,'campus','admin_campus',now()-interval '1 day',usuarios[1]),
    (usuarios[3],b,'campus','admin_campus',now()-interval '1 day',usuarios[1]),
    (usuarios[4],r,'campus','admin_campus',now()-interval '1 day',usuarios[1]);
  insert into genesis_private.campus_responsaveis(campus_id,pessoa_id,funcao,inicio_em,autor) values(b,p[3],'pastor_responsavel',now()-interval '1 day',usuarios[1]);

  execute 'set local role authenticated';
  -- Master no Modo Gestão: operação integral em qualquer campus ativo.
  perform set_config('request.jwt.claims',claims[1],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert (public.zeladoria_contexto(r)->'perfil'->>'gestor')::boolean, 'Master opera no Rio';
  mat:=public.zeladoria_material_salvar(gen_random_uuid(),r,null,'Material fictício ZM '||gen_random_uuid(),null,'un',2);
  perform public.zeladoria_movimentar(gen_random_uuid(),r,mat,'entrada',5,'Entrada fictícia');
  perform public.zeladoria_conferencia_configurar(gen_random_uuid(),r,10);
  -- Cadastro legado sem valor obrigatório, código único, origem identificada.
  bem:=public.zeladoria_bem_salvar(gen_random_uuid(),b,null,'Banco fictício ZM '||gen_random_uuid(),null,false,'[{"espaco":"","estado":"bom","quantidade":4}]'::jsonb);
  bem2:=public.zeladoria_bem_salvar(gen_random_uuid(),b,null,'Estante fictícia ZM '||gen_random_uuid(),null,false,'[{"espaco":"","estado":"regular","quantidade":1}]'::jsonb);
  perform public.zeladoria_bem_transferir(gen_random_uuid(),b,bem,1,null,'bom',null,'regular');
  -- Baixa justificada pelo Master, idempotente.
  op:=gen_random_uuid();
  mov:=public.zeladoria_bem_baixar(op,b,bem,1,null,'regular','Quebrado sem conserto (fictício)');
  assert public.zeladoria_bem_baixar(op,b,bem,1,null,'regular','Quebrado sem conserto (fictício)')=mov, 'baixa idempotente';
  begin perform public.zeladoria_bem_baixar(gen_random_uuid(),b,bem,1,null,'bom',''); raise exception 'baixa sem justificativa';
  exception when invalid_parameter_value then null; end;
  -- Inventário: Master inicia, conta e encerra.
  inv:=public.zeladoria_inventario_iniciar(gen_random_uuid(),b);
  perform public.zeladoria_inventario_contar(gen_random_uuid(),b,inv,bem,null,3,0,0,null);
  perform public.zeladoria_inventario_contar(gen_random_uuid(),b,inv,bem2,null,0,1,0,null);
  assert public.zeladoria_inventario_encerrar(gen_random_uuid(),b,inv)->'inventario'->>'estado'='encerrado', 'Master encerra';
  -- Master no Modo Genesiano não opera.
  perform public.alternar_modo_sessao(gen_random_uuid(),true);
  begin perform public.zeladoria_bem_baixar(gen_random_uuid(),b,bem,1,null,'bom','Teste fictício'); raise exception 'Master no Modo Genesiano operou';
  exception when insufficient_privilege then null; end;

  -- Gestor da Bahia: consulta no próprio campus, sem operar; fora do campus, nada.
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  ctx:=public.zeladoria_patrimonio(b);
  assert (ctx->'perfil'->>'supervisor')::boolean and not (ctx->'perfil'->>'gestor')::boolean, 'Gestor consulta';
  begin perform public.zeladoria_bem_baixar(gen_random_uuid(),b,bem,1,null,'bom','Teste fictício'); raise exception 'Gestor baixou';
  exception when insufficient_privilege then null; end;
  begin perform public.zeladoria_bem_salvar(gen_random_uuid(),b,null,'Bem fictício ZM',null,false,'[{"espaco":"","estado":"bom","quantidade":1}]'::jsonb); raise exception 'Gestor cadastrou';
  exception when insufficient_privilege then null; end;
  begin perform public.zeladoria_inventario_iniciar(gen_random_uuid(),r); raise exception 'Gestor iniciou fora do campus';
  exception when insufficient_privilege then null; end;
  ctx:=public.zeladoria_patrimonio(r);
  assert not (ctx->'perfil'->>'supervisor')::boolean and not (ctx->'perfil'->>'gestor')::boolean, 'Gestor fora do campus';
  execute 'reset role';

  assert (select origem from genesis_private.zeladoria_bens where bem_id=bem)='legado'
    and (select valor_aquisicao from genesis_private.zeladoria_bens where bem_id=bem) is null
    and (select codigo from genesis_private.zeladoria_bens where bem_id=bem) like 'PAT-%'
    and (select codigo from genesis_private.zeladoria_bens where bem_id=bem)<>(select codigo from genesis_private.zeladoria_bens where bem_id=bem2), 'legado sem valor, código único';
  assert (select sum(quantidade) from genesis_private.zeladoria_bens_saldos where bem_id=bem)=3, 'saldo após baixa e encerramento';
  assert (select count(*) from genesis_private.zeladoria_bens_movimentos where bem_id=bem and tipo='baixa')=1, 'uma baixa';
  -- Ciência da baixa: Master, Gestor e pastor responsável (que também é Gestor: um único alerta); Gestor do Rio, não.
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_baixa' and (dados->>'movimento')::uuid=mov and pessoa_id=p[1])=1, 'Master ciente';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_baixa' and (dados->>'movimento')::uuid=mov and pessoa_id=p[2])=1, 'Gestor ciente';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_baixa' and (dados->>'movimento')::uuid=mov and pessoa_id=p[3])=1, 'pastor e Gestor: um alerta';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_baixa' and (dados->>'movimento')::uuid=mov and pessoa_id=p[4])=0, 'Gestor de outro campus não';
  -- Inventário: chegada e encerramento para Master, Gestor e pastor; deduplicado.
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_inventario' and dados->>'marco'='encerrado' and pessoa_id=any(p[1:3]))=3, 'ciência do encerramento';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_inventario' and dados->>'marco'='encerrado' and pessoa_id=p[4])=0, 'Rio fora';
  assert not has_function_privilege('authenticated','genesis_private.zeladoria_master(uuid)','execute'), 'função privada';
  raise exception 'TESTE_OK zeladoria_master_alertas';
end $test$;
rollback;
