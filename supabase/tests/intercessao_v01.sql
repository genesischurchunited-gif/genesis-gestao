-- Intercessão V01 (I01–I18 da matriz; ARQ-TEATRO-INTERCESSAO-PACOTES-V01-20261209). Dados fictícios; rollback por exceção final.
-- Envio identificado e anônimo; validações; sem cadastro por terceiros; caixa por campus e intercessor ativo; registro individual
-- idempotente; arquivamento em 15 dias e reativação pela liderança; indicadores sem ranking; testemunho restrito; extrato
-- anonimizado com aviso literal; encorajamento unidirecional; área pessoal; administração sem acesso ao conteúdo; privacidade
-- do anônimo; limite diário; permissões (entrada pública fechada).
set plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; fuso text; hoje date; comp uuid; termo uuid;
  conta uuid; sessao uuid; pessoa uuid; usuario uuid; pessoas uuid[]:='{}'; us uuid[]:='{}'; claims text[]:='{}';
  j jsonb; ok boolean; opx uuid; n int; p1 uuid; p2 uuid; p3 uuid; t1 uuid; txt text; aud_antes int;
begin
  select campus_id,fuso_iana into strict b,fuso from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  hoje:=(statement_timestamp() at time zone fuso)::date;
  select componente_id into strict comp from public.componentes_institucionais where codigo='intercessao' and ativo;
  insert into genesis_private.termos_lgpd(versao,idioma,conteudo,publicado_em,finalidade)
    values('teste-intercessao-'||gen_random_uuid(),'pt','Texto fictício de teste do Termo do Genesiano.',now(),'genesiano') returning termo_id into termo;
  -- 1 admin BA; 2 líder Intercessão BA; 3 e 4 intercessores BA; 5 Genesiano autor BA; 6 intercessor RJ; 7 líder Intercessão RJ; 8 Genesiano sem papel.
  for i in 1..8 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'intercessao-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values(case when i=5 then 'Joana Fictícia Batista' else 'Pessoa fictícia Intercessão '||i end) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,case when i in (6,7) then r else b end,now()-interval '30 days');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,case when i in (6,7) then r else b end,1);
    insert into genesis_private.aceites_lgpd(pessoa_id,termo_id,aceito_por_pessoa_id,qualidade_aceitante,forma,aceito_em,registrado_por_usuario_id)
      values(pessoa,termo,pessoa,'propria_pessoa','digital',now()-interval '1 minute',usuario);
    pessoas:=array_append(pessoas,pessoa); us:=array_append(us,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id) values(us[1],'campus',b,'admin_campus',us[1]);
  update genesis_private.ministerio_liderancas set fim_em=statement_timestamp() where componente_id=comp and fim_em is null;
  update genesis_private.ministerio_vinculos set fim_em=statement_timestamp(),encerrado_por=us[1],motivo_encerramento='Isolamento do teste fictício'
    where componente_id=comp and fim_em is null;
  delete from genesis_private.intercessao_envios_dia;
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor,classe) values
    (b,comp,pessoas[2],us[1],'principal'),(r,comp,pessoas[7],us[1],'principal');
  insert into genesis_private.ministerio_vinculos(campus_id,componente_id,pessoa_id,inicio_em,autor,concordancia_registrada,alinhamento_pastoral) values
    (b,comp,pessoas[3],now()-interval '1 day',us[1],true,true),(b,comp,pessoas[4],now()-interval '1 day',us[1],true,true),
    (r,comp,pessoas[6],now()-interval '1 day',us[1],true,true);

  -- Leitura direta só para as asserções do teste (transação revertida; revogada antes das asserções de permissão).
  grant usage on schema genesis_private to authenticated; grant select on genesis_private.intercessao_pedidos, genesis_private.intercessao_registros, genesis_private.intercessao_encorajamentos, genesis_private.eventos_auditoria to authenticated;
  create policy teste_leitura on genesis_private.intercessao_pedidos for select to authenticated using (true);
  create policy teste_leitura on genesis_private.intercessao_registros for select to authenticated using (true);
  create policy teste_leitura on genesis_private.intercessao_encorajamentos for select to authenticated using (true);
  create policy teste_leitura on genesis_private.eventos_auditoria for select to authenticated using (true);
  execute 'set local role authenticated';
  for i in 1..8 loop perform set_config('request.jwt.claims',claims[i],true);
    begin perform public.alternar_modo_sessao(gen_random_uuid(),false); exception when insufficient_privilege then null; end; end loop;

  -- I01–I04: envio identificado e anônimo; categoria só no pedido; relato obrigatório; confirmação.
  perform set_config('request.jwt.claims',claims[5],true);
  j:=public.intercessao_contexto();
  assert (j->>'campus_vinculo')::uuid=b and jsonb_array_length(j->'caixa')=0 and jsonb_array_length(j->'lideranca')=0, 'I01 contexto do autor';
  opx:=gen_random_uuid();
  j:=public.intercessao_enviar(opx,b,jsonb_build_object('tipo','pedido','identificacao','genesiano','categoria','saude_fisica','descricao','Pedido fictício pela recuperação da cirurgia.'));
  assert (j->>'enviado')::boolean and j->>'tipo'='pedido', 'I04 confirmação';
  select pedido_id into strict p1 from genesis_private.intercessao_pedidos where envio_op=opx;
  j:=public.intercessao_enviar(opx,b,jsonb_build_object('tipo','pedido','identificacao','genesiano','categoria','saude_fisica','descricao','Pedido fictício pela recuperação da cirurgia.'));
  assert (select count(*) from genesis_private.intercessao_pedidos where envio_op=opx)=1, 'I09 envio repetido não duplica';
  ok:=false; begin perform public.intercessao_enviar(opx,b,jsonb_build_object('tipo','pedido','identificacao','genesiano','categoria','luto','descricao','Outro texto fictício.'));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'I09 operação reutilizada com outro conteúdo';
  opx:=gen_random_uuid();
  perform public.intercessao_enviar(opx,b,jsonb_build_object('tipo','pedido','identificacao','anonimo','categoria','financas_trabalho','descricao','Pedido anônimo fictício por emprego.'));
  select pedido_id into strict p2 from genesis_private.intercessao_pedidos where envio_op=opx;
  perform public.intercessao_enviar(gen_random_uuid(),b,jsonb_build_object('tipo','gratidao','identificacao','genesiano','categoria','luto','descricao','Testemunho fictício de gratidão.'));
  select pedido_id into strict t1 from genesis_private.intercessao_pedidos where tipo='gratidao' and campus_id=b order by criado_em desc limit 1;
  assert (select categoria is null from genesis_private.intercessao_pedidos where pedido_id=t1), 'I03 gratidão sem categoria';
  ok:=false; begin perform public.intercessao_enviar(gen_random_uuid(),b,jsonb_build_object('tipo','pedido','identificacao','genesiano','descricao','Sem categoria fictício.'));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'I03 categoria obrigatória no pedido';
  ok:=false; begin perform public.intercessao_enviar(gen_random_uuid(),b,jsonb_build_object('tipo','pedido','identificacao','genesiano','categoria','luto','descricao','  '));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'I03 relato obrigatório';
  ok:=false; begin perform public.intercessao_enviar(gen_random_uuid(),b,jsonb_build_object('tipo','pedido','identificacao','genesiano','categoria','inexistente','descricao','Categoria inválida fictícia.'));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'I03 categoria do catálogo';
  -- I06: sem cadastro por terceiros e sem modalidade externa na entrada autenticada.
  ok:=false; begin perform public.intercessao_enviar(gen_random_uuid(),b,jsonb_build_object('tipo','pedido','identificacao','genesiano','categoria','luto','descricao','Por terceiro fictício.','nome','Terceiro Fictício'));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'I06 nome de terceiro recusado';
  ok:=false; begin perform public.intercessao_enviar(gen_random_uuid(),b,jsonb_build_object('tipo','pedido','identificacao','externo','categoria','luto','descricao','Externo fictício.'));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'I06 externo fechado na entrada autenticada';
  -- I16/I18: anônimo sem autor e sem evento de auditoria ligado ao pedido.
  assert (select pessoa_id is null and identificacao='anonimo' from genesis_private.intercessao_pedidos where pedido_id=p2), 'I16 anônimo sem autor';
  assert not exists(select 1 from genesis_private.eventos_auditoria where registro_id=p2), 'I18 anônimo sem auditoria ligada';
  assert exists(select 1 from genesis_private.eventos_auditoria where registro_id=p1 and acao='intercessao_enviar'), 'I18 identificado auditado';
  -- I18: limite diário (10 envios por usuário e dia).
  perform set_config('request.jwt.claims',claims[8],true);
  for i in 1..10 loop perform public.intercessao_enviar(gen_random_uuid(),r,jsonb_build_object('tipo','pedido','identificacao','anonimo','categoria','outros','descricao','Envio fictício '||i)); end loop;
  ok:=false; begin perform public.intercessao_enviar(gen_random_uuid(),r,jsonb_build_object('tipo','pedido','identificacao','anonimo','categoria','outros','descricao','Envio fictício 11'));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'I18 limite diário';

  -- I07: caixa do campus para intercessor ativo; sem identificação; negativas fora do campus e sem papel.
  perform set_config('request.jwt.claims',claims[3],true);
  j:=public.intercessao_caixa(b);
  assert jsonb_array_length(j->'pendentes')=2, 'I07 caixa com os dois pedidos (sem testemunho)';
  assert not exists(select 1 from jsonb_array_elements(j->'pendentes') x where x ? 'pessoa_id' or x ? 'nome' or x ? 'identificado' or x::text like '%Joana%'), 'I07 caixa sem identificação';
  foreach n in array array[1,5,6,8] loop
    perform set_config('request.jwt.claims',claims[n],true);
    ok:=false; begin perform public.intercessao_caixa(b); exception when insufficient_privilege then ok:=true; end; assert ok, 'I07 caixa negada '||n;
  end loop;
  perform set_config('request.jwt.claims',claims[6],true);
  assert jsonb_array_length(public.intercessao_caixa(r)->'pendentes')=10, 'I07 caixa RJ só com pedidos RJ';
  ok:=false; begin perform public.intercessao_registrar(gen_random_uuid(),p1); exception when insufficient_privilege then ok:=true; end; assert ok, 'I07 registro fora do campus';

  -- I08/I09: marca individual com autoria e hora; outros preservados; repetição não duplica.
  perform set_config('request.jwt.claims',claims[3],true);
  opx:=gen_random_uuid();
  j:=public.intercessao_registrar(opx,p1); perform public.intercessao_registrar(opx,p1); perform public.intercessao_registrar(gen_random_uuid(),p1);
  assert (select count(*) from genesis_private.intercessao_registros where pedido_id=p1 and pessoa_id=pessoas[3])=1, 'I09 sem duplicar';
  assert jsonb_array_length(public.intercessao_caixa(b)->'pendentes')=1, 'I08 sai da pendência de quem registrou';
  perform set_config('request.jwt.claims',claims[4],true);
  assert jsonb_array_length(public.intercessao_caixa(b)->'pendentes')=2, 'I08 continua na pendência dos outros';
  ok:=false; begin perform public.intercessao_registrar(gen_random_uuid(),t1); exception when insufficient_privilege then ok:=true; end; assert ok, 'I05 testemunho fora da caixa';

  -- I12/I05: painel da liderança; indicadores; participação sem ranking; testemunho separado.
  perform set_config('request.jwt.claims',claims[2],true);
  j:=public.intercessao_painel(b,hoje-1,hoje);
  assert (j->'indicadores'->>'recebidos')::int=2 and (j->'indicadores'->>'com_registro')::int=1 and (j->'indicadores'->>'sem_registro')::int=1
    and (j->'indicadores'->>'percentual')::int=50, 'I12 indicadores';
  assert jsonb_array_length(j->'testemunhos')=1 and jsonb_array_length(j->'categorias')=2, 'I05/I12 testemunho fora dos indicadores';
  assert jsonb_array_length(j->'participacao')=1 and j->'participacao'->0->>'nome'='Pessoa fictícia Intercessão 3' and not (j->'participacao'->0 ? 'posicao'), 'I12 participação';
  assert not exists(select 1 from jsonb_array_elements(j->'pedidos') x where x::text like '%Joana%'), 'I18 painel sem nome do autor';
  foreach n in array array[1,3,5,7,8] loop
    perform set_config('request.jwt.claims',claims[n],true);
    ok:=false; begin perform public.intercessao_painel(b,hoje-1,hoje); exception when insufficient_privilege then ok:=true; end; assert ok, 'I05/I18 painel negado '||n;
  end loop;

  -- I13: extrato só da liderança; sem identificação; aviso literal.
  perform set_config('request.jwt.claims',claims[2],true);
  ok:=false; begin perform public.intercessao_extrato(gen_random_uuid(),p1,'Orem pela Joana na recuperação.'); exception when invalid_parameter_value then ok:=true; end; assert ok, 'I13 nome recusado';
  ok:=false; begin perform public.intercessao_extrato(gen_random_uuid(),p1,'Orem pela recuperação. Contato 71 99999-0000.'); exception when invalid_parameter_value then ok:=true; end; assert ok, 'I13 telefone recusado';
  ok:=false; begin perform public.intercessao_extrato(gen_random_uuid(),p1,'Orem, contato x@exemplo.invalid'); exception when invalid_parameter_value then ok:=true; end; assert ok, 'I13 e-mail recusado';
  txt:=public.intercessao_extrato(gen_random_uuid(),p1,'Orem pela recuperação de uma cirurgia.')->>'texto';
  assert txt like 'Pedido de oração · Saúde física%' and txt like '%Informação exclusiva do Ministério de Intercessão da Genesis Church, divulgada por sua liderança a grupos ou pessoas específicas. Favor não compartilhar.', 'I13 aviso literal';
  foreach n in array array[1,3,7] loop
    perform set_config('request.jwt.claims',claims[n],true);
    ok:=false; begin perform public.intercessao_extrato(gen_random_uuid(),p1,'Orem pela recuperação de uma cirurgia.'); exception when insufficient_privilege then ok:=true; end; assert ok, 'I13 extrato negado '||n;
  end loop;

  -- I15: encorajamento só para identificado; unidirecional; notificação interna.
  perform set_config('request.jwt.claims',claims[2],true);
  opx:=gen_random_uuid();
  perform public.intercessao_encorajar(opx,p1,'Estamos orando por você.','Salmos 46:1'); perform public.intercessao_encorajar(opx,p1,'Estamos orando por você.','Salmos 46:1');
  assert (select count(*) from genesis_private.intercessao_encorajamentos where pedido_id=p1)=1, 'I15 encorajamento idempotente';
  ok:=false; begin perform public.intercessao_encorajar(gen_random_uuid(),p2,'Encorajamento fictício.',null); exception when invalid_parameter_value then ok:=true; end; assert ok, 'I16 anônimo sem acompanhamento';
  perform set_config('request.jwt.claims',claims[3],true);
  ok:=false; begin perform public.intercessao_encorajar(gen_random_uuid(),p1,'Encorajamento fictício.',null); exception when insufficient_privilege then ok:=true; end; assert ok, 'I15 intercessor não envia';

  -- I14: titular vê só os próprios; registros com hora e sem nomes; encorajamento; marcar lidos.
  perform set_config('request.jwt.claims',claims[5],true);
  assert (public.intercessao_contexto()->>'encorajamentos_novos')::int=1, 'I15 notificação interna';
  j:=public.intercessao_meus_pedidos();
  assert jsonb_array_length(j)=2 and not exists(select 1 from jsonb_array_elements(j) x where (x->>'pedido_id')::uuid=p2), 'I14 só identificados próprios';
  assert exists(select 1 from jsonb_array_elements(j) x where (x->>'pedido_id')::uuid=p1 and jsonb_array_length(x->'registros')=1
    and jsonb_typeof(x->'registros'->0)='string' and x->'encorajamentos'->0->>'versiculo'='Salmos 46:1'), 'I14 registros e encorajamento';
  n:=public.intercessao_marcar_lidos();
  assert n=1 and (public.intercessao_contexto()->>'encorajamentos_novos')::int=0, 'I15 lido';
  perform set_config('request.jwt.claims',claims[8],true);
  assert jsonb_array_length(public.intercessao_meus_pedidos())=0, 'I14 anônimos do usuário 8 não aparecem';

  -- I10/I11: arquivamento em 15 dias; reativação só pela liderança; histórico preservado.
  execute 'reset role';
  update genesis_private.intercessao_pedidos set ciclo_inicio=statement_timestamp()-interval '16 days' where pedido_id=p1;
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[4],true);
  assert not exists(select 1 from jsonb_array_elements(public.intercessao_caixa(b)->'pendentes') x where (x->>'pedido_id')::uuid=p1), 'I10 arquivado sai da caixa';
  ok:=false; begin perform public.intercessao_registrar(gen_random_uuid(),p1); exception when invalid_parameter_value then ok:=true; end; assert ok, 'I10 arquivado sem registro';
  ok:=false; begin perform public.intercessao_reativar(gen_random_uuid(),p1); exception when insufficient_privilege then ok:=true; end; assert ok, 'I11 intercessor não reativa';
  perform set_config('request.jwt.claims',claims[2],true);
  assert exists(select 1 from jsonb_array_elements(public.intercessao_painel(b,hoje-1,hoje)->'pedidos') x where (x->>'pedido_id')::uuid=p1 and (x->>'arquivado')::boolean), 'I10 painel mostra arquivado';
  ok:=false; begin perform public.intercessao_reativar(gen_random_uuid(),p2); exception when invalid_parameter_value then ok:=true; end; assert ok, 'I11 ativo não reativa';
  opx:=gen_random_uuid();
  j:=public.intercessao_reativar(opx,p1); perform public.intercessao_reativar(opx,p1);
  assert (j->>'ciclo')::int=2 and (select ciclo from genesis_private.intercessao_pedidos where pedido_id=p1)=2, 'I11 novo ciclo único';
  assert (select count(*) from genesis_private.intercessao_registros where pedido_id=p1)=1, 'I10 histórico preservado';
  perform set_config('request.jwt.claims',claims[3],true);
  assert exists(select 1 from jsonb_array_elements(public.intercessao_caixa(b)->'pendentes') x where (x->>'pedido_id')::uuid=p1 and (x->>'ciclo')::int=2), 'I11 volta à caixa no novo ciclo';
  perform public.intercessao_registrar(gen_random_uuid(),p1);
  assert (select count(*) from genesis_private.intercessao_registros where pedido_id=p1 and pessoa_id=pessoas[3])=2, 'I08 registro por ciclo';

  -- I18: administração do campus (inclusive Master por competência administrativa) sem acesso ao conteúdo.
  perform set_config('request.jwt.claims',claims[1],true);
  j:=public.intercessao_contexto();
  assert jsonb_array_length(j->'caixa')=0 and jsonb_array_length(j->'lideranca')=0, 'I18 admin sem caixa e sem liderança';

  -- Permissões: entrada pública fechada; tabelas privadas.
  execute 'reset role';
  revoke select on genesis_private.intercessao_pedidos, genesis_private.intercessao_registros, genesis_private.intercessao_encorajamentos, genesis_private.eventos_auditoria from authenticated; revoke usage on schema genesis_private from authenticated;
  assert not has_function_privilege('anon','public.intercessao_enviar(uuid,uuid,jsonb)','execute')
    and not has_function_privilege('anon','public.intercessao_contexto()','execute')
    and not has_function_privilege('anon','public.intercessao_caixa(uuid)','execute')
    and not has_function_privilege('anon','public.intercessao_painel(uuid,date,date)','execute')
    and not has_function_privilege('authenticated','genesis_private.intercessao_lider(uuid)','execute')
    and not has_table_privilege('authenticated','genesis_private.intercessao_pedidos','select')
    and not has_table_privilege('authenticated','genesis_private.intercessao_registros','select')
    and not has_table_privilege('authenticated','genesis_private.intercessao_encorajamentos','select')
    and not has_table_privilege('authenticated','genesis_private.intercessao_envios_dia','select'), 'permissões';
  raise exception 'TESTE_OK intercessao_v01';
end $test$;
