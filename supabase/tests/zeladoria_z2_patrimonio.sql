-- A16 Z2 · Patrimônio da Zeladoria (A16-05, A16-08). Dados fictícios, rollback.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; comp uuid; conta uuid; sessao uuid; usuario uuid; usuarios uuid[]:='{}'; claims text[]:='{}'; p uuid[]:='{}';
  x uuid; e text; ctx jsonb; s1 uuid; s2 uuid; sr uuid; bem uuid; op uuid; v jsonb;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  select componente_id into strict comp from public.componentes_institucionais where codigo='zeladoria' and ativo;
  -- 1 líder principal L; 2 pastor responsável P; 3 Genesiano sem vínculo O; 4 líder da Zeladoria do Rio R
  for k in 1..4 loop
    insert into public.pessoas(nome) values('Pessoa fictícia ZP '||k) returning pessoa_id into x;
    p:=array_append(p,x);
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(x,case when k=4 then r else b end,now()-interval '1 day');
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'zp-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,x) returning usuario_id into usuario;
    usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(x,'genesiano',usuarios[1],case when k=4 then r else b end,1);
  end loop;
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,inicio_em,autor,classe) values
    (b,comp,p[1],now()-interval '1 day',usuarios[1],'principal'),(r,comp,p[4],now()-interval '1 day',usuarios[1],'principal');
  insert into genesis_private.campus_responsaveis(campus_id,pessoa_id,funcao,inicio_em,autor) values(b,p[2],'pastor_responsavel',now()-interval '1 day',usuarios[1]);
  insert into genesis_private.igrejas_espacos(campus_id,nome) values(b,'Sala fictícia ZP A '||gen_random_uuid()) returning espaco_id into s1;
  insert into genesis_private.igrejas_espacos(campus_id,nome) values(b,'Sala fictícia ZP B '||gen_random_uuid()) returning espaco_id into s2;
  insert into genesis_private.igrejas_espacos(campus_id,nome) values(r,'Sala fictícia ZP Rio '||gen_random_uuid()) returning espaco_id into sr;

  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true);
  assert not (public.zeladoria_patrimonio(b)->'perfil'->>'gestor')::boolean, 'Genesiano sem gestão';
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  -- Cadastro com quantidades por local e conservação (templo = sem ambiente), idempotente.
  op:=gen_random_uuid();
  bem:=public.zeladoria_bem_salvar(op,b,null,'Cadeira plástica fictícia branca',null,false,
    jsonb_build_array(jsonb_build_object('espaco',s1,'estado','bom','quantidade',5),jsonb_build_object('espaco','','estado','regular','quantidade',2)));
  assert public.zeladoria_bem_salvar(op,b,null,'Cadeira plástica fictícia branca',null,false,
    jsonb_build_array(jsonb_build_object('espaco',s1,'estado','bom','quantidade',5),jsonb_build_object('espaco','','estado','regular','quantidade',2)))=bem, 'cadastro idempotente';
  ctx:=public.zeladoria_patrimonio(b);
  select x2 into v from jsonb_array_elements(ctx->'bens') x2 where x2->>'id'=bem::text;
  assert (v->>'total')::int=7 and v->>'codigo' ~ '^PAT-[0-9]{6}$' and v->>'origem'='legado' and v->'valor_aquisicao'='null'::jsonb, 'bem cadastrado';
  assert exists(select 1 from jsonb_array_elements(v->'saldos') s where s->>'local'='Templo' and (s->>'quantidade')::int=2), 'templo';
  assert jsonb_array_length(ctx->'espacos')>=2 and not exists(select 1 from jsonb_array_elements(ctx->'espacos') s where s->>'id'=sr::text), 'só ambientes do campus';
  begin perform public.zeladoria_bem_salvar(gen_random_uuid(),b,null,' cadeira plástica fictícia BRANCA ',null,false,jsonb_build_array(jsonb_build_object('espaco','','estado','bom','quantidade',1)));
    raise exception 'descrição duplicada aceita'; exception when unique_violation then null; end;
  begin perform public.zeladoria_bem_salvar(gen_random_uuid(),b,null,'Mesa fictícia',null,false,jsonb_build_array(jsonb_build_object('espaco',sr,'estado','bom','quantidade',1)));
    raise exception 'ambiente de outro campus aceito'; exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_bem_salvar(gen_random_uuid(),b,null,'Mesa fictícia',null,false,jsonb_build_array(jsonb_build_object('espaco','','estado','bom','quantidade',0)));
    raise exception 'total zero aceito'; exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_bem_salvar(gen_random_uuid(),b,null,'Mesa fictícia',-5,false,jsonb_build_array(jsonb_build_object('espaco','','estado','bom','quantidade',1)));
    raise exception 'valor negativo aceito'; exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_bem_salvar(gen_random_uuid(),b,null,'Mesa fictícia',null,false,jsonb_build_array(jsonb_build_object('espaco','','estado','otimo','quantidade',1)));
    raise exception 'conservação inválida aceita'; exception when invalid_parameter_value then null; end;
  -- Edição só dos dados: valor conhecido e bem novo.
  assert public.zeladoria_bem_salvar(gen_random_uuid(),b,bem,'Cadeira plástica fictícia branca',89.90,true,null)=bem, 'edição';
  -- Transferência: local e conservação mudam, código e total permanecem.
  op:=gen_random_uuid();
  perform public.zeladoria_bem_transferir(op,b,bem,3,s1,'bom',s2,'ruim');
  perform public.zeladoria_bem_transferir(op,b,bem,3,s1,'bom',s2,'ruim');
  begin perform public.zeladoria_bem_transferir(gen_random_uuid(),b,bem,3,s1,'bom',s2,'bom'); raise exception 'transferiu acima do saldo';
  exception when invalid_parameter_value then get stacked diagnostics e=message_text; assert e like 'Quantidade maior que a disponível%(2)%', e; end;
  begin perform public.zeladoria_bem_transferir(gen_random_uuid(),b,bem,1,s1,'bom',s1,'bom'); raise exception 'origem igual destino';
  exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_bem_transferir(gen_random_uuid(),b,bem,1,s1,'bom',sr,'bom'); raise exception 'destino em outro campus';
  exception when invalid_parameter_value then null; end;
  -- Baixa: justificativa obrigatória, direta, com ciência ao pastor responsável.
  begin perform public.zeladoria_bem_baixar(gen_random_uuid(),b,bem,1,s2,'ruim','  '); raise exception 'baixa sem justificativa';
  exception when invalid_parameter_value then null; end;
  op:=gen_random_uuid();
  perform public.zeladoria_bem_baixar(op,b,bem,1,s2,'ruim','Quebrada sem conserto (fictício)');
  perform public.zeladoria_bem_baixar(op,b,bem,1,s2,'ruim','Quebrada sem conserto (fictício)');
  begin perform public.zeladoria_bem_baixar(gen_random_uuid(),b,bem,5,s2,'ruim','Excesso fictício'); raise exception 'baixa acima do saldo';
  exception when invalid_parameter_value then null; end;
  ctx:=public.zeladoria_patrimonio(b);
  select x2 into v from jsonb_array_elements(ctx->'bens') x2 where x2->>'id'=bem::text;
  assert (v->>'total')::int=6 and (v->>'novo')::boolean and (v->>'valor_aquisicao')::numeric=89.90, 'total após baixa e edição';
  assert exists(select 1 from jsonb_array_elements(v->'saldos') s where s->>'espaco'=s2::text and s->>'estado'='ruim' and (s->>'quantidade')::int=2), 'saldo destino';
  assert jsonb_array_length(ctx->'baixas')=1 and ctx->'baixas'->0->>'justificativa'='Quebrada sem conserto (fictício)', 'registro da baixa';
  assert jsonb_array_length(public.zeladoria_bem_historico(b,bem))=4, 'histórico: 2 cadastros, 1 transferência, 1 baixa';
  execute 'reset role';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_baixa' and (dados->>'bem')::uuid=bem and pessoa_id=p[2])=1, 'ciência ao pastor responsável, uma vez';
  assert (select count(*) from genesis_private.zeladoria_bens where bem_id=bem and codigo=v->>'codigo')=1, 'código estável';
  execute 'set local role authenticated';
  -- Pastor responsável: consulta, não altera.
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  ctx:=public.zeladoria_patrimonio(b);
  assert (ctx->'perfil'->>'supervisor')::boolean and not (ctx->'perfil'->>'gestor')::boolean, 'supervisor';
  assert jsonb_array_length(public.zeladoria_bem_historico(b,bem))=4, 'supervisor lê histórico';
  begin perform public.zeladoria_bem_baixar(gen_random_uuid(),b,bem,1,s1,'bom','Teste fictício'); raise exception 'supervisor baixou';
  exception when insufficient_privilege then null; end;
  -- Sem vínculo: nada.
  perform set_config('request.jwt.claims',claims[3],true);
  assert (public.zeladoria_patrimonio(b)->'bens') is null, 'sem vínculo não vê';
  begin perform public.zeladoria_bem_historico(b,bem); raise exception 'sem vínculo leu histórico';
  exception when insufficient_privilege then null; end;
  -- Líder do Rio não alcança a Bahia.
  perform set_config('request.jwt.claims',claims[4],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.zeladoria_bem_transferir(gen_random_uuid(),b,bem,1,s1,'bom',s2,'bom'); raise exception 'Rio transferiu na Bahia';
  exception when insufficient_privilege then null; end;
  begin perform public.zeladoria_bem_transferir(gen_random_uuid(),r,bem,1,s1,'bom',null,'bom'); raise exception 'Rio moveu bem da Bahia';
  exception when invalid_parameter_value then null; end;
  execute 'reset role';
  assert not has_function_privilege('anon','public.zeladoria_patrimonio(uuid)','execute'), 'anon sem acesso';
  assert not has_table_privilege('authenticated','genesis_private.zeladoria_bens','select'), 'tabela fechada';
  raise exception 'TESTE_OK zeladoria_z2_patrimonio';
end $test$;
rollback;
