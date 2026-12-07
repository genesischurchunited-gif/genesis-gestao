-- A16 Z5 · Inspeções, solicitações e manutenção preventiva (A16-12, A16-13). Dados fictícios, rollback.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; comp uuid; outro uuid; conta uuid; sessao uuid; usuario uuid; usuarios uuid[]:='{}'; claims text[]:='{}'; p uuid[]:='{}';
  x uuid; e text; ctx jsonb; esp uuid; espr uuid; m1 uuid; m2 uuid; op uuid; pv uuid; pv2 uuid; hoje date; px1 date; px2 date;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  select componente_id into strict comp from public.componentes_institucionais where codigo='zeladoria' and ativo;
  select componente_id into strict outro from public.componentes_institucionais where ativo and tipo='ministerio' and codigo<>'zeladoria' order by nome limit 1;
  -- 1 líder da Zeladoria L; 2 líder de outro ministério S; 3 Genesiano sem liderança X; 4 pastor responsável P; 5 líder de outro ministério no Rio R
  for k in 1..5 loop
    insert into public.pessoas(nome) values('Pessoa fictícia ZM5 '||k) returning pessoa_id into x;
    p:=array_append(p,x);
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(x,case when k=5 then r else b end,now()-interval '1 day');
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'zm5-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,x) returning usuario_id into usuario;
    usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(x,'genesiano',usuarios[1],case when k=5 then r else b end,1);
  end loop;
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,inicio_em,autor,classe) values
    (b,comp,p[1],now()-interval '1 day',usuarios[1],'principal'),
    (b,outro,p[2],now()-interval '1 day',usuarios[1],'principal'),
    (r,outro,p[5],now()-interval '1 day',usuarios[1],'principal');
  insert into genesis_private.campus_responsaveis(campus_id,pessoa_id,funcao,inicio_em,autor) values(b,p[4],'pastor_responsavel',now()-interval '1 day',usuarios[1]);
  insert into genesis_private.igrejas_espacos(campus_id,nome) values(b,'Sala fictícia ZM5 '||gen_random_uuid()) returning espaco_id into esp;
  insert into genesis_private.igrejas_espacos(campus_id,nome) values(r,'Sala fictícia ZM5 '||gen_random_uuid()) returning espaco_id into espr;
  hoje:=genesis_private.zeladoria_hoje(b);
  px1:=genesis_private.zeladoria_prev_proxima(hoje,'mensal',hoje);
  px2:=genesis_private.zeladoria_prev_proxima(hoje-40,'trimestral',hoje-1);
  assert genesis_private.zeladoria_prev_proxima('2026-01-31','mensal','2026-02-28')='2026-03-31', 'série ancorada no fim do mês';
  assert genesis_private.zeladoria_prev_proxima('2026-01-31','mensal','2026-01-30')='2026-01-31', 'primeira data';
  assert genesis_private.zeladoria_prev_proxima('2026-06-15','semestral','2026-06-15')='2026-12-15', 'semestral';

  execute 'set local role authenticated';
  -- Liderança de outro ministério (A10 §20): registra solicitação e acompanha só as próprias.
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  ctx:=public.zeladoria_contexto(b);
  assert (ctx->'perfil'->>'solicitante')::boolean and not (ctx->'perfil'->>'gestor')::boolean and coalesce(ctx->'materiais','null'::jsonb)='null'::jsonb, 'solicitante sem estoque';
  begin perform public.zeladoria_manutencao_registrar(gen_random_uuid(),b,espr,null,'Lâmpada queimada','Sala sem luz','normal'); raise exception 'ambiente de outro campus';
  exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_manutencao_registrar(gen_random_uuid(),b,esp,null,'Lâmpada queimada','Sala sem luz','baixa'); raise exception 'prioridade inválida';
  exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_manutencao_registrar(gen_random_uuid(),b,esp,null,'ab','Sala sem luz','normal'); raise exception 'sem problema';
  exception when invalid_parameter_value then null; end;
  op:=gen_random_uuid();
  m1:=public.zeladoria_manutencao_registrar(op,b,esp,'Luminária 2','Lâmpada queimada','Sala sem luz no fundo (fictício)','urgente');
  assert public.zeladoria_manutencao_registrar(op,b,esp,'Luminária 2','Lâmpada queimada','Sala sem luz no fundo (fictício)','urgente')=m1, 'idempotente';
  begin perform public.zeladoria_manutencao_atualizar(gen_random_uuid(),b,m1,'encaminhada','urgente','Eletricista fictício',null); raise exception 'solicitante conduziu';
  exception when insufficient_privilege then null; end;
  begin perform public.zeladoria_preventiva_salvar(gen_random_uuid(),b,null,'Revisão fictícia',null,'mensal',hoje); raise exception 'solicitante programou';
  exception when insufficient_privilege then null; end;
  -- Genesiano sem liderança e liderança de outro campus não registram.
  perform set_config('request.jwt.claims',claims[3],true);
  assert not (public.zeladoria_manutencoes(b)->'perfil'->>'solicitante')::boolean, 'Genesiano sem perfil';
  begin perform public.zeladoria_manutencao_registrar(gen_random_uuid(),b,null,null,'Porta emperrada','Porta lateral','normal'); raise exception 'Genesiano registrou';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[5],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.zeladoria_manutencao_registrar(gen_random_uuid(),b,null,null,'Porta emperrada','Porta lateral','normal'); raise exception 'outro campus registrou';
  exception when insufficient_privilege then null; end;
  -- Liderança da Zeladoria: inspeção crítica no Templo, triagem e fluxo completo.
  perform set_config('request.jwt.claims',claims[1],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  m2:=public.zeladoria_manutencao_registrar(gen_random_uuid(),b,null,null,'Fiação exposta','Tomada solta junto ao púlpito (fictício)','critica');
  begin perform public.zeladoria_manutencao_atualizar(gen_random_uuid(),b,m1,'encaminhada','normal','',null); raise exception 'encaminhou sem responsável';
  exception when invalid_parameter_value then null; end;
  perform public.zeladoria_manutencao_atualizar(gen_random_uuid(),b,m1,'encaminhada','normal','Eletricista fictício',null);
  begin perform public.zeladoria_manutencao_atualizar(gen_random_uuid(),b,m1,'encaminhada','normal','Eletricista fictício',''); raise exception 'nada mudou';
  exception when invalid_parameter_value then null; end;
  perform public.zeladoria_manutencao_atualizar(gen_random_uuid(),b,m1,'em_execucao','normal','Eletricista fictício','Peça comprada pela equipe');
  begin perform public.zeladoria_manutencao_atualizar(gen_random_uuid(),b,m1,'concluida','normal','Eletricista fictício',''); raise exception 'concluiu sem resolução';
  exception when invalid_parameter_value then null; end;
  perform public.zeladoria_manutencao_atualizar(gen_random_uuid(),b,m1,'concluida','normal','Eletricista fictício','Lâmpada trocada');
  begin perform public.zeladoria_manutencao_atualizar(gen_random_uuid(),b,m1,'pendente','normal',null,'Reabrir'); raise exception 'reabriu';
  exception when invalid_parameter_value then null; end;
  perform public.zeladoria_manutencao_atualizar(gen_random_uuid(),b,m2,'cancelada','critica',null,'Registro duplicado (fictício)');
  -- Preventiva: na data gera uma manutenção e um alerta, uma vez; data passada vai para a próxima da série.
  pv:=public.zeladoria_preventiva_salvar(gen_random_uuid(),b,null,'Filtros fictícios do ar-condicionado',esp,'mensal',hoje);
  pv2:=public.zeladoria_preventiva_salvar(gen_random_uuid(),b,null,'Revisão elétrica fictícia',null,'trimestral',hoje-40);
  ctx:=public.zeladoria_manutencoes(b);
  ctx:=public.zeladoria_manutencoes(b);
  assert (select count(*) from jsonb_array_elements(ctx->'manutencoes') y where y->>'origem'='preventiva' and y->>'titulo' like 'Filtros fictícios%')=1, 'uma preventiva gerada';
  assert (select (y->>'proxima_data')::date from jsonb_array_elements(ctx->'preventivas') y where (y->>'id')::uuid=pv)=px1, 'série avançou';
  assert (select (y->>'proxima_data')::date from jsonb_array_elements(ctx->'preventivas') y where (y->>'id')::uuid=pv2)=px2, 'data passada';
  assert (select (y->>'proxima_data')::date from jsonb_array_elements(ctx->'preventivas') y where (y->>'id')::uuid=pv2)>=hoje, 'não gera retroativo';
  perform public.zeladoria_preventiva_salvar(gen_random_uuid(),b,pv2,'Revisão elétrica fictícia geral',null,'semestral',hoje+10);
  perform public.zeladoria_preventiva_encerrar(gen_random_uuid(),b,pv2);
  begin perform public.zeladoria_preventiva_encerrar(gen_random_uuid(),b,pv2); raise exception 'encerrou duas vezes';
  exception when invalid_parameter_value then null; end;
  ctx:=public.zeladoria_manutencoes(b);
  assert jsonb_array_length(ctx->'preventivas')=1, 'encerrada sai da lista';
  -- Solicitante acompanha só a própria, já concluída, com histórico.
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  ctx:=public.zeladoria_manutencoes(b);
  assert jsonb_array_length(ctx->'manutencoes')=1 and ctx->'preventivas'='null'::jsonb, 'só a própria';
  assert ctx->'manutencoes'->0->>'estado'='concluida' and ctx->'manutencoes'->0->>'resolucao'='Lâmpada trocada'
    and ctx->'manutencoes'->0->>'origem'='solicitacao' and ctx->'manutencoes'->0->>'prioridade'='normal', 'resolução visível';
  assert jsonb_array_length(ctx->'manutencoes'->0->'eventos')=4, 'histórico completo';
  -- Supervisão (pastor responsável) consulta tudo, sem registrar nem conduzir.
  perform set_config('request.jwt.claims',claims[4],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  ctx:=public.zeladoria_manutencoes(b);
  assert (ctx->'perfil'->>'supervisor')::boolean and not (ctx->'perfil'->>'gestor')::boolean, 'supervisor';
  assert (select count(*) from jsonb_array_elements(ctx->'manutencoes') y where (y->>'id')::uuid in (m1,m2))=2, 'supervisor vê todas';
  begin perform public.zeladoria_manutencao_atualizar(gen_random_uuid(),b,m2,'pendente','normal',null,'x'); raise exception 'supervisor conduziu';
  exception when insufficient_privilege then null; end;
  begin perform public.zeladoria_manutencao_registrar(gen_random_uuid(),b,null,null,'Porta emperrada','Porta lateral','normal'); raise exception 'supervisor registrou';
  exception when insufficient_privilege then null; end;
  execute 'reset role';
  assert (select origem from genesis_private.zeladoria_manutencoes where manutencao_id=m2)='inspecao', 'origem inspeção';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_manutencao' and (dados->>'manutencao')::uuid=m1 and dados->>'marco'='registro' and pessoa_id=p[1])=1, 'alerta à liderança';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_manutencao' and (dados->>'manutencao')::uuid=m2 and dados->>'marco'='registro')=0, 'sem alerta ao próprio autor';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_manutencao' and (dados->>'manutencao')::uuid=m1 and dados->>'marco'='concluida' and pessoa_id=p[2])=1, 'resolução ao solicitante';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_manutencao' and dados->>'marco'='preventiva' and pessoa_id=p[1]
    and dados->>'manutencao' in (select manutencao_id::text from genesis_private.zeladoria_manutencoes where preventiva_id=pv))=1, 'alerta preventivo único';
  begin update genesis_private.zeladoria_manutencao_eventos set observacao='alterado' where manutencao_id=m1; raise exception 'alterou histórico';
  exception when insufficient_privilege then null; end;
  begin delete from genesis_private.zeladoria_manutencao_eventos where manutencao_id=m1; raise exception 'apagou histórico';
  exception when insufficient_privilege then null; end;
  assert not has_function_privilege('anon','public.zeladoria_manutencoes(uuid)','execute'), 'anon sem acesso';
  assert not has_function_privilege('authenticated','genesis_private.zeladoria_man_avaliar(uuid)','execute'), 'função privada';
  assert not has_table_privilege('authenticated','genesis_private.zeladoria_manutencoes','select'), 'tabela fechada';
  raise exception 'TESTE_OK zeladoria_z5_manutencao';
end $test$;
rollback;
