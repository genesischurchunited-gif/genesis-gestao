-- A16 Z1 · Estoque da Zeladoria (A16-02, A16-03, A16-04, designação de contagem). Dados fictícios, rollback.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; comp uuid; conta uuid; sessao uuid; usuario uuid; usuarios uuid[]:='{}'; claims text[]:='{}'; p uuid[]:='{}';
  x uuid; e text; ctx jsonb; m1 uuid; m2 uuid; conf uuid; op uuid; ext jsonb;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  select componente_id into strict comp from public.componentes_institucionais where codigo='zeladoria' and ativo;
  -- 1 líder principal L; 2 liderança compartilhada C; 3 integrante designado I; 4 integrante não designado N;
  -- 5 pastor responsável P (supervisão); 6 Genesiano sem vínculo O; 7 líder da Zeladoria do Rio R
  for k in 1..7 loop
    insert into public.pessoas(nome) values('Pessoa fictícia ZL '||k) returning pessoa_id into x;
    p:=array_append(p,x);
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(x,case when k=7 then r else b end,now()-interval '1 day');
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'zl-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,x) returning usuario_id into usuario;
    usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  for k in 1..7 loop
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(p[k],'genesiano',usuarios[1],case when k=7 then r else b end,1);
  end loop;
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,inicio_em,autor,classe) values
    (b,comp,p[1],now()-interval '1 day',usuarios[1],'principal'),(b,comp,p[2],now()-interval '1 day',usuarios[1],'compartilhada'),
    (r,comp,p[7],now()-interval '1 day',usuarios[1],'principal');
  insert into genesis_private.ministerio_vinculos(campus_id,componente_id,pessoa_id,inicio_em,autor,concordancia_registrada,alinhamento_pastoral) values
    (b,comp,p[3],now()-interval '1 day',usuarios[1],true,true),(b,comp,p[4],now()-interval '1 day',usuarios[1],true,true);
  insert into genesis_private.campus_responsaveis(campus_id,pessoa_id,funcao,inicio_em,autor) values(b,p[5],'pastor_responsavel',now()-interval '1 day',usuarios[1]);

  execute 'set local role authenticated';
  -- Modo Genesiano: a liderança não gere.
  perform set_config('request.jwt.claims',claims[1],true);
  ctx:=public.zeladoria_contexto(b);
  assert not (ctx->'perfil'->>'gestor')::boolean, 'Genesiano sem gestão';
  begin perform public.zeladoria_material_salvar(gen_random_uuid(),b,null,'Papel toalha',null,'pacote',2); raise exception 'Genesiano gravou';
  exception when insufficient_privilege then null; end;
  -- Modo Gestão: líder principal cadastra, idempotente.
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert (public.zeladoria_contexto(b)->'perfil'->>'gestor')::boolean, 'principal é gestor';
  op:=gen_random_uuid();
  m1:=public.zeladoria_material_salvar(op,b,null,'Papel toalha fictício','Folha dupla','pacote',3);
  assert public.zeladoria_material_salvar(op,b,null,'Papel toalha fictício','Folha dupla','pacote',3)=m1, 'cadastro idempotente';
  begin perform public.zeladoria_material_salvar(gen_random_uuid(),b,null,' papel toalha fictício ',null,'pacote',1); raise exception 'nome duplicado aceito';
  exception when unique_violation then null; end;
  begin perform public.zeladoria_material_salvar(gen_random_uuid(),b,null,'Desinfetante fictício',null,'litro',-1); raise exception 'mínimo negativo aceito';
  exception when invalid_parameter_value then null; end;
  m2:=public.zeladoria_material_salvar(gen_random_uuid(),b,null,'Desinfetante fictício',null,'litro',2);
  -- Material novo com saldo 0 ≤ mínimo: um alerta por líder vigente, deduplicado por episódio.
  execute 'reset role';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_estoque_minimo' and (dados->>'material')::uuid=m1)=2, 'alerta para principal e compartilhada';
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true);
  -- Movimentos: entrada, saída sem negativo, ajuste com motivo.
  op:=gen_random_uuid();
  assert public.zeladoria_movimentar(op,b,m1,'entrada',10,null)=10, 'entrada';
  assert public.zeladoria_movimentar(op,b,m1,'entrada',10,null)=10, 'entrada idempotente';
  begin perform public.zeladoria_movimentar(gen_random_uuid(),b,m1,'saida',11,null); raise exception 'saldo negativo aceito';
  exception when invalid_parameter_value then get stacked diagnostics e=message_text; assert e like 'Saída maior que o saldo%', e; end;
  begin perform public.zeladoria_movimentar(gen_random_uuid(),b,m1,'ajuste',4,''); raise exception 'ajuste sem motivo aceito';
  exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_movimentar(gen_random_uuid(),b,m1,'saida',0,null); raise exception 'saída zero aceita';
  exception when invalid_parameter_value then null; end;
  assert public.zeladoria_movimentar(gen_random_uuid(),b,m1,'saida',8,null)=2, 'saída';
  execute 'reset role';
  -- Saiu do mínimo (10) e voltou (2): novo episódio gera novo alerta.
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_estoque_minimo' and (dados->>'material')::uuid=m1)=4, 'novo episódio, novo alerta';
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true);
  assert public.zeladoria_movimentar(gen_random_uuid(),b,m1,'ajuste',5,'Recontagem fictícia')=5, 'ajuste';
  assert public.zeladoria_movimentar(gen_random_uuid(),b,m2,'entrada',6,null)=6, 'entrada m2';
  assert jsonb_array_length(public.zeladoria_movimentos(b,m1))=3, 'histórico do material';
  -- Desativar exige saldo zero.
  begin perform public.zeladoria_material_desativar(gen_random_uuid(),b,m1); raise exception 'desativou com saldo';
  exception when invalid_parameter_value then null; end;
  -- Dia da conferência (31: último dia válido em meses curtos), idempotente.
  op:=gen_random_uuid();
  perform public.zeladoria_conferencia_configurar(op,b,31);
  perform public.zeladoria_conferencia_configurar(op,b,31);
  ctx:=public.zeladoria_contexto(b);
  assert (ctx->>'dia_efetivo')::int=extract(day from (date_trunc('month',(ctx->>'hoje')::date)+interval '1 month'-interval '1 day'))::int, 'dia efetivo';
  begin perform public.zeladoria_conferencia_configurar(gen_random_uuid(),b,32); raise exception 'dia 32 aceito';
  exception when invalid_parameter_value then null; end;
  -- Designação: só integrante do campus; idempotente; encerramento sem vigente recusado.
  begin perform public.zeladoria_designar(gen_random_uuid(),b,p[6],'contagem',true); raise exception 'não integrante designado';
  exception when invalid_parameter_value then null; end;
  op:=gen_random_uuid();
  perform public.zeladoria_designar(op,b,p[3],'contagem',true);
  perform public.zeladoria_designar(op,b,p[3],'contagem',true);
  perform public.zeladoria_designar(gen_random_uuid(),b,p[3],'contagem',true);
  begin perform public.zeladoria_designar(gen_random_uuid(),b,p[4],'contagem',false); raise exception 'encerrou inexistente';
  exception when invalid_parameter_value then null; end;
  assert (select count(*) from jsonb_array_elements(public.zeladoria_contexto(b)->'integrantes') i where (i->>'contagem')::boolean)=1, 'uma designação';
  -- Conferência: início único com fotografia do saldo.
  op:=gen_random_uuid();
  conf:=public.zeladoria_conferencia_iniciar(op,b);
  assert public.zeladoria_conferencia_iniciar(op,b)=conf, 'início idempotente';
  begin perform public.zeladoria_conferencia_iniciar(gen_random_uuid(),b); raise exception 'segunda conferência';
  exception when invalid_parameter_value then null; end;

  -- Integrante designado conta na área pessoal (Modo Genesiano), sem gestão.
  perform set_config('request.jwt.claims',claims[3],true);
  ctx:=public.zeladoria_contexto(b);
  assert (ctx->'perfil'->>'contagem')::boolean and not (ctx->'perfil'->>'gestor')::boolean, 'designado conta';
  assert jsonb_array_length(ctx->'conferencia'->'itens')=2 and ctx->'integrantes'='null'::jsonb, 'itens sem lista de integrantes';
  perform public.zeladoria_conferencia_contar(gen_random_uuid(),b,conf,m1,3);
  begin perform public.zeladoria_movimentar(gen_random_uuid(),b,m1,'entrada',1,null); raise exception 'designado movimentou';
  exception when insufficient_privilege then null; end;
  begin perform public.zeladoria_conferencia_concluir(gen_random_uuid(),b,conf); raise exception 'designado concluiu';
  exception when insufficient_privilege then null; end;
  -- Integrante não designado e Genesiano sem vínculo: sem acesso.
  perform set_config('request.jwt.claims',claims[4],true);
  assert not (public.zeladoria_contexto(b)->'perfil'->>'contagem')::boolean, 'não designado';
  begin perform public.zeladoria_conferencia_contar(gen_random_uuid(),b,conf,m2,1); raise exception 'não designado contou';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[6],true);
  ctx:=public.zeladoria_contexto(b);
  assert ctx->'materiais' is null and not (ctx->'perfil'->>'supervisor')::boolean, 'sem vínculo não vê';
  -- Pastor responsável: consulta no Modo Gestão, não altera.
  perform set_config('request.jwt.claims',claims[5],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  ctx:=public.zeladoria_contexto(b);
  assert (ctx->'perfil'->>'supervisor')::boolean and not (ctx->'perfil'->>'gestor')::boolean and jsonb_array_length(ctx->'materiais')=2, 'supervisor lê';
  begin perform public.zeladoria_movimentar(gen_random_uuid(),b,m1,'entrada',1,null); raise exception 'supervisor movimentou';
  exception when insufficient_privilege then null; end;
  -- Líder de outro campus não alcança a Bahia.
  perform set_config('request.jwt.claims',claims[7],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert not (public.zeladoria_contexto(b)->'perfil'->>'gestor')::boolean, 'Rio não gere Bahia';
  begin perform public.zeladoria_material_salvar(gen_random_uuid(),b,null,'Item Rio fictício',null,'un',1); raise exception 'Rio gravou na Bahia';
  exception when insufficient_privilege then null; end;

  -- Liderança compartilhada conclui. Movimento durante a contagem é preservado.
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.zeladoria_conferencia_concluir(gen_random_uuid(),b,conf); raise exception 'concluiu incompleta';
  exception when invalid_parameter_value then get stacked diagnostics e=message_text; assert e like 'Registre a contagem de todos%', e; end;
  perform public.zeladoria_conferencia_contar(gen_random_uuid(),b,conf,m2,6);
  assert public.zeladoria_movimentar(gen_random_uuid(),b,m1,'entrada',2,null)=7, 'entrada durante a contagem';
  op:=gen_random_uuid();
  ext:=public.zeladoria_conferencia_concluir(op,b,conf);
  -- m1: sistema 5, contado 3 → divergência −2 sobre o saldo atual 7 = 5; m2: sem divergência.
  execute 'reset role';
  assert (select saldo from genesis_private.zeladoria_materiais where material_id=m1)=5, 'divergência aplicada';
  assert (select saldo from genesis_private.zeladoria_materiais where material_id=m2)=6, 'sem divergência';
  assert (select count(*) from genesis_private.zeladoria_movimentos where conferencia_id=conf)=1, 'um movimento de conferência';
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[2],true);
  assert ext->>'competencia' is not null and jsonb_array_length(ext->'necessidade')=0, 'extrato sem necessidade (5>3, 6>2)';
  assert public.zeladoria_conferencia_concluir(op,b,conf)=ext, 'conclusão idempotente devolve o extrato';
  ctx:=public.zeladoria_contexto(b);
  assert ctx->'conferencia'->>'estado'='concluida' and not (ctx->>'conferencia_pendente')::boolean, 'competência concluída';
  assert (ctx->'historico_conferencias'->0->>'divergencias')::int=1, 'histórico com divergência';
  -- Extrato de necessidade após saída até o mínimo.
  perform public.zeladoria_movimentar(gen_random_uuid(),b,m2,'saida',5,null);
  begin perform public.zeladoria_conferencia_contar(gen_random_uuid(),b,conf,m2,1); raise exception 'contou encerrada';
  exception when invalid_parameter_value then null; end;
  -- Desativação com saldo zero remove das listas.
  perform public.zeladoria_movimentar(gen_random_uuid(),b,m2,'saida',1,null);
  perform public.zeladoria_material_desativar(gen_random_uuid(),b,m2);
  assert jsonb_array_length(public.zeladoria_contexto(b)->'materiais')=1, 'desativado fora da lista';
  -- Anônimo sem execução.
  execute 'reset role';
  assert not has_function_privilege('anon','public.zeladoria_contexto(uuid)','execute'), 'anon sem acesso';
  assert not has_table_privilege('authenticated','genesis_private.zeladoria_materiais','select'), 'tabela fechada';
  raise exception 'TESTE_OK zeladoria_z1_estoque';
end $test$;
rollback;
