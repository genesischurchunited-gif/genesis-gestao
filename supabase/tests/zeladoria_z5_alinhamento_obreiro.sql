-- A16 Z5 · Alinhamento da rc.47 e COMPLEMENTO OBREIRO (A16-01, A16-02, A16-12, A16-13). Dados fictícios, rollback.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; comp uuid; outro uuid; conta uuid; sessao uuid; usuario uuid; usuarios uuid[]:='{}'; c1 text[]:='{}'; c2 text[]:='{}'; p uuid[]:='{}';
  x uuid; e text; ctx jsonb; mat uuid; m1 uuid; m2 uuid; m3 uuid; mr uuid; mo uuid; pv uuid; hoje date; ini date; op uuid; n int;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  select componente_id into strict comp from public.componentes_institucionais where codigo='zeladoria' and ativo;
  select componente_id into strict outro from public.componentes_institucionais where ativo and tipo='ministerio' and codigo<>'zeladoria' order by nome limit 1;
  -- 1 líder da Zeladoria L; 2 pastor responsável P; 3 Gestor G; 4 Master M (vínculo no Rio); 5 futuro Obreiro O;
  -- 6 Genesiano sem competência X; 7 pastor responsável do Rio Q; 8 líder de outro ministério S; 9 Genesiano do Rio Y
  for k in 1..9 loop
    insert into public.pessoas(nome) values('Pessoa fictícia ZOB '||k) returning pessoa_id into x;
    p:=array_append(p,x);
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(x,case when k in (4,7,9) then r else b end,now()-interval '1 day');
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'zob-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,x) returning usuario_id into usuario;
    usuarios:=array_append(usuarios,usuario);
    c1:=array_append(c1,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
    c2:=array_append(c2,jsonb_build_object('sub',conta,'role','authenticated','aal','aal2','session_id',sessao,
      'amr',jsonb_build_array(jsonb_build_object('method','totp','timestamp',extract(epoch from now())::bigint-60)))::text);
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(x,'genesiano',usuarios[1],case when k in (4,7,9) then r else b end,1);
  end loop;
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,inicio_em,autor,classe) values
    (b,comp,p[1],now()-interval '1 day',usuarios[1],'principal'),
    (b,outro,p[8],now()-interval '1 day',usuarios[1],'principal');
  insert into genesis_private.campus_responsaveis(campus_id,pessoa_id,funcao,inicio_em,autor) values
    (b,p[2],'pastor_responsavel',now()-interval '1 day',usuarios[1]),(r,p[7],'pastor_responsavel',now()-interval '1 day',usuarios[1]);
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id)
    values(usuarios[3],'campus',b,'admin_campus',usuarios[3]),(usuarios[4],'global',null,'united_gestao',usuarios[4]);
  insert into genesis_private.zeladoria_materiais(campus_id,nome,unidade,saldo,minimo,criado_por)
    values(b,'Material fictício ZOB '||gen_random_uuid(),'un',10,2,usuarios[1]) returning material_id into mat;
  hoje:=genesis_private.zeladoria_hoje(b);
  ini:=hoje-70;

  execute 'set local role authenticated';
  -- Sem competência: Genesiano comum, liderança de outro ministério e pastor de outro campus não designam.
  perform set_config('request.jwt.claims',c2[6],true);
  begin perform public.zeladoria_obreiro_definir(gen_random_uuid(),b,p[5],true); raise exception 'Genesiano designou';
  exception when insufficient_privilege then null; end;
  begin perform public.zeladoria_obreiros(b); raise exception 'Genesiano listou obreiros';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',c2[8],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert not (public.zeladoria_contexto(b)->'perfil'->>'designa_obreiro')::boolean, 'liderança de ministério não designa';
  begin perform public.zeladoria_obreiro_definir(gen_random_uuid(),b,p[5],true); raise exception 'líder de ministério designou';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',c2[7],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.zeladoria_obreiro_definir(gen_random_uuid(),b,p[5],true); raise exception 'pastor de outro campus designou';
  exception when insufficient_privilege then null; end;
  -- Pastor responsável local: 2FA obrigatório, sem autodesignação, pessoa do campus, idempotência.
  perform set_config('request.jwt.claims',c1[2],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert (public.zeladoria_contexto(b)->'perfil'->>'designa_obreiro')::boolean, 'pastor designa';
  begin perform public.zeladoria_obreiro_definir(gen_random_uuid(),b,p[5],true); raise exception 'designou sem 2FA';
  exception when insufficient_privilege then get stacked diagnostics e=pg_exception_detail; assert e='GENESIS_TOTP_REQUIRED', 'exige TOTP'; end;
  perform set_config('request.jwt.claims',c2[2],true);
  begin perform public.zeladoria_obreiro_definir(gen_random_uuid(),b,p[2],true); raise exception 'autodesignação';
  exception when insufficient_privilege then null; end;
  begin perform public.zeladoria_obreiro_definir(gen_random_uuid(),b,p[9],true); raise exception 'pessoa de outro campus';
  exception when invalid_parameter_value then null; end;
  assert (select count(*) from jsonb_array_elements(public.zeladoria_obreiro_pessoas(b,'fictícia ZOB')) y where (y->>'id')::uuid=p[9])=0, 'busca só no campus';
  op:=gen_random_uuid();
  x:=public.zeladoria_obreiro_definir(op,b,p[5],true);
  assert public.zeladoria_obreiro_definir(op,b,p[5],true)=x, 'idempotente';
  begin perform public.zeladoria_obreiro_definir(gen_random_uuid(),b,p[5],true); raise exception 'designou duas vezes';
  exception when invalid_parameter_value then null; end;
  assert jsonb_array_length(public.zeladoria_obreiros(b)->'obreiros')=1, 'obreiro vigente listado';
  -- Liderança de outro ministério registra solicitação: alerta à liderança e ao Obreiro.
  perform set_config('request.jwt.claims',c1[8],true);
  m1:=public.zeladoria_manutencao_registrar(gen_random_uuid(),b,null,null,'Porta emperrada','Porta lateral (fictício)','normal');
  -- Obreiro, no Modo Genesiano: estoque só leitura, manutenção do campus, registra inspeção; não conduz nem programa nem designa.
  perform set_config('request.jwt.claims',c1[5],true);
  ctx:=public.zeladoria_contexto(b);
  assert (ctx->'perfil'->>'obreiro')::boolean and not (ctx->'perfil'->>'gestor')::boolean and not (ctx->'perfil'->>'designa_obreiro')::boolean, 'perfil Obreiro';
  assert (select count(*) from jsonb_array_elements(ctx->'materiais') y where (y->>'id')::uuid=mat)=1 and not ctx ? 'conferencia' and not ctx ? 'integrantes', 'estoque operacional';
  assert not (public.zeladoria_contexto(r)->'perfil'->>'obreiro')::boolean and public.zeladoria_contexto(r)->'materiais'='null'::jsonb, 'fora do campus';
  ctx:=public.zeladoria_manutencoes(b);
  assert (ctx->'perfil'->>'obreiro')::boolean and (select count(*) from jsonb_array_elements(ctx->'manutencoes') y where (y->>'id')::uuid=m1)=1, 'Obreiro vê a manutenção do campus';
  m2:=public.zeladoria_manutencao_registrar(gen_random_uuid(),b,null,'Bebedouro','Vazamento','Bebedouro do hall pingando (fictício)','urgente');
  begin perform public.zeladoria_manutencao_atualizar(gen_random_uuid(),b,m1,'encaminhada','normal','Fictício',null); raise exception 'Obreiro conduziu';
  exception when insufficient_privilege then null; end;
  begin perform public.zeladoria_preventiva_salvar(gen_random_uuid(),b,null,'Revisão fictícia',null,'mensal',hoje); raise exception 'Obreiro programou';
  exception when insufficient_privilege then null; end;
  begin perform public.zeladoria_obreiro_definir(gen_random_uuid(),b,p[6],true); raise exception 'Obreiro designou';
  exception when insufficient_privilege then null; end;
  begin perform public.zeladoria_manutencao_registrar(gen_random_uuid(),r,null,null,'Porta emperrada','Porta lateral','normal'); raise exception 'Obreiro fora do campus';
  exception when insufficient_privilege then null; end;
  -- Liderança da Zeladoria conclui; aviso único ao solicitante; reincidência gera novo registro com referência.
  perform set_config('request.jwt.claims',c1[1],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  perform public.zeladoria_manutencao_atualizar(gen_random_uuid(),b,m1,'concluida','normal',null,'Dobradiça ajustada (fictício)');
  begin perform public.zeladoria_manutencao_atualizar(gen_random_uuid(),b,m1,'em_execucao','normal','Fictício','Voltou'); raise exception 'encerrada reabriu';
  exception when invalid_parameter_value then null; end;
  perform set_config('request.jwt.claims',c1[8],true);
  begin perform public.zeladoria_manutencao_registrar(gen_random_uuid(),b,null,null,'Vazamento','De novo','normal',m2); raise exception 'reincidência de aberta';
  exception when invalid_parameter_value then null; end;
  m3:=public.zeladoria_manutencao_registrar(gen_random_uuid(),b,null,null,'Porta emperrada de novo','Voltou a travar (fictício)','normal',m1);
  ctx:=public.zeladoria_manutencoes(b);
  assert (select y->>'anterior' from jsonb_array_elements(ctx->'manutencoes') y where (y->>'id')::uuid=m3)
    =(select y->>'codigo' from jsonb_array_elements(ctx->'manutencoes') y where (y->>'id')::uuid=m1), 'referência à anterior';
  assert (select y->>'estado' from jsonb_array_elements(ctx->'manutencoes') y where (y->>'id')::uuid=m1)='concluida', 'anterior preservada';
  -- Preventiva vencida após intervalo sem acesso: uma pendência representativa; âncora preservada; próxima data futura.
  perform set_config('request.jwt.claims',c1[1],true);
  pv:=public.zeladoria_preventiva_salvar(gen_random_uuid(),b,null,'Limpeza fictícia das calhas',null,'mensal',hoje+1);
  -- Gestor do campus: destitui (revogação imediata) e designa de novo.
  perform set_config('request.jwt.claims',c2[3],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  perform public.zeladoria_obreiro_definir(gen_random_uuid(),b,p[5],false);
  begin perform public.zeladoria_obreiro_definir(gen_random_uuid(),b,p[5],false); raise exception 'destituiu duas vezes';
  exception when invalid_parameter_value then null; end;
  perform set_config('request.jwt.claims',c1[5],true);
  assert not (public.zeladoria_contexto(b)->'perfil'->>'obreiro')::boolean and public.zeladoria_contexto(b)->'materiais'='null'::jsonb, 'revogação imediata';
  assert not (public.zeladoria_manutencoes(b)->'perfil'->>'obreiro')::boolean, 'sem manutenção após destituição';
  begin perform public.zeladoria_manutencao_registrar(gen_random_uuid(),b,null,null,'Porta emperrada','Porta lateral','normal'); raise exception 'destituído registrou';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',c2[3],true);
  ctx:=public.zeladoria_obreiros(b);
  assert jsonb_array_length(ctx->'obreiros')=0 and jsonb_array_length(ctx->'historico')=1 and ctx->'historico'->0->>'encerrado_por' is not null, 'histórico';
  perform public.zeladoria_obreiro_definir(gen_random_uuid(),b,p[5],true);
  -- Master com vínculo em outro campus: designação, destituição e operação integral.
  perform set_config('request.jwt.claims',c2[4],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert (public.zeladoria_contexto(b)->'perfil'->>'designa_obreiro')::boolean and (public.zeladoria_contexto(b)->'perfil'->>'gestor')::boolean, 'Master';
  perform public.zeladoria_obreiro_definir(gen_random_uuid(),b,p[5],false);
  perform public.zeladoria_obreiro_definir(gen_random_uuid(),b,p[5],true);
  mo:=public.zeladoria_manutencao_registrar(gen_random_uuid(),b,null,null,'Janela quebrada','Vidro trincado (fictício)','critica');
  perform public.zeladoria_manutencao_atualizar(gen_random_uuid(),b,mo,'encaminhada','urgente','Vidraceiro fictício',null);
  perform public.zeladoria_preventiva_salvar(gen_random_uuid(),b,null,'Dedetização fictícia',null,'trimestral',hoje+5);
  -- Supervisão preservada: pastor responsável consulta e não conduz.
  perform set_config('request.jwt.claims',c1[2],true);
  ctx:=public.zeladoria_manutencoes(b);
  assert (ctx->'perfil'->>'supervisor')::boolean and (select count(*) from jsonb_array_elements(ctx->'manutencoes') y where (y->>'id')::uuid in (m1,m2,m3,mo))=4, 'supervisão';
  begin perform public.zeladoria_manutencao_atualizar(gen_random_uuid(),b,mo,'pendente','normal',null,'x'); raise exception 'supervisor conduziu';
  exception when insufficient_privilege then null; end;
  -- Solicitante vê só as próprias.
  perform set_config('request.jwt.claims',c1[8],true);
  ctx:=public.zeladoria_manutencoes(b);
  assert (select count(*) from jsonb_array_elements(ctx->'manutencoes') y where (y->>'id')::uuid in (m2,mo))=0 and ctx->'preventivas'='null'::jsonb, 'solicitante sem gestão indevida';

  execute 'reset role';
  update genesis_private.zeladoria_preventivas set inicio=ini, proxima_data=ini where preventiva_id=pv;
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',c1[1],true);
  ctx:=public.zeladoria_manutencoes(b);
  ctx:=public.zeladoria_manutencoes(b);
  execute 'reset role';
  select count(*) into n from genesis_private.zeladoria_manutencoes where preventiva_id=pv;
  assert n=1, 'uma pendência representativa ('||n||')';
  assert (select descricao from genesis_private.zeladoria_manutencoes where preventiva_id=pv) like '%Pendência representativa de 3 datas vencidas sem registro, de '||to_char(ini,'DD/MM/YYYY')||'%', 'datas vencidas informadas';
  assert (select inicio from genesis_private.zeladoria_preventivas where preventiva_id=pv)=ini, 'âncora preservada';
  assert (select proxima_data from genesis_private.zeladoria_preventivas where preventiva_id=pv)>hoje, 'próxima data futura';
  assert (select proxima_data from genesis_private.zeladoria_preventivas where preventiva_id=pv)=genesis_private.zeladoria_prev_proxima(ini,'mensal',
    genesis_private.zeladoria_prev_proxima(ini,'mensal',genesis_private.zeladoria_prev_proxima(ini,'mensal',ini))), 'terceira data seguinte na série';
  -- Alertas: Obreiro recebe registro de manutenção e preventiva (vigente na hora), estoque mínimo; nunca o próprio autor.
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_manutencao' and (dados->>'manutencao')::uuid=m1 and dados->>'marco'='registro' and pessoa_id=p[5])=1, 'Obreiro alertado';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_manutencao' and (dados->>'manutencao')::uuid=m1 and dados->>'marco'='registro' and pessoa_id=p[1])=1, 'liderança alertada';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_manutencao' and (dados->>'manutencao')::uuid=m2 and pessoa_id=p[5])=0, 'sem alerta ao Obreiro autor';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_manutencao' and (dados->>'manutencao')::uuid=m2 and pessoa_id=p[1])=1, 'liderança alertada da inspeção do Obreiro';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_manutencao' and (dados->>'manutencao')::uuid=m1 and dados->>'marco'='concluida' and pessoa_id=p[8])=1, 'aviso único na conclusão';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_manutencao' and (dados->>'manutencao')::uuid=m1 and pessoa_id=p[8])=1, 'sem outros avisos ao solicitante';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_manutencao' and dados->>'marco'='preventiva' and pessoa_id=p[5]
    and (dados->>'manutencao')::uuid in (select manutencao_id from genesis_private.zeladoria_manutencoes where preventiva_id=pv))=1, 'preventiva ao Obreiro';
  update genesis_private.zeladoria_materiais set saldo=1 where material_id=mat;
  perform genesis_private.zeladoria_avaliar_minimo(mat);
  perform genesis_private.zeladoria_avaliar_minimo(mat);
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_estoque_minimo' and (dados->>'material')::uuid=mat and pessoa_id=p[5])=1, 'mínimo ao Obreiro';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_estoque_minimo' and (dados->>'material')::uuid=mat and pessoa_id=p[1])=1, 'mínimo à liderança';
  -- Vigência e histórico no banco; Obreiro não ganha perfil administrativo.
  assert (select count(*) from genesis_private.campus_responsaveis where campus_id=b and pessoa_id=p[5] and funcao='obreiro')=3, 'três períodos';
  assert (select count(*) from genesis_private.campus_responsaveis where campus_id=b and pessoa_id=p[5] and funcao='obreiro' and fim_em is null)=1, 'um vigente';
  assert not exists(select 1 from genesis_private.atribuicoes_acesso where usuario_id=usuarios[5]), 'sem atribuição administrativa';
  assert (select count(*) from genesis_private.eventos_auditoria where acao='zeladoria_obreiro_definir' and campus_id=b
    and registro_id in (select designacao_id from genesis_private.campus_responsaveis where pessoa_id=p[5]))>=4, 'auditoria';
  assert not has_function_privilege('anon','public.zeladoria_obreiro_definir(uuid,uuid,uuid,boolean)','execute'), 'anon sem acesso';
  assert not has_function_privilege('authenticated','genesis_private.zeladoria_obreiro(uuid)','execute'), 'função privada';
  insert into genesis_private.zeladoria_manutencoes(campus_id,origem,titulo,descricao,prioridade,solicitante_pessoa_id,solicitante_usuario)
    select b,'inspecao','Inspeção fictícia A16-19 '||g,'Apenas teste de contagem','normal',p[1],usuarios[1] from generate_series(1,301) g;
  select count(*) into n from genesis_private.zeladoria_manutencoes y
    where y.campus_id=b and y.estado not in ('concluida','cancelada');
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',c1[1],true);
  ctx:=public.zeladoria_manutencoes(b);
  assert jsonb_array_length(ctx->'manutencoes')=300 and (ctx->>'total_pendentes')::bigint=n, 'total após o limite da lista';
  perform set_config('request.jwt.claims',c1[5],true);
  assert (public.zeladoria_manutencoes(b)->>'total_pendentes')::bigint=n, 'mesmo total operacional para Obreiro';
  perform set_config('request.jwt.claims',c1[8],true);
  assert public.zeladoria_manutencoes(b)->>'total_pendentes' is null, 'solicitante sem total do campus';
  execute 'reset role';

end $test$;
select 'TESTE_OK A16-19 e regressão Z5/Obreiro' as resultado;
rollback;
