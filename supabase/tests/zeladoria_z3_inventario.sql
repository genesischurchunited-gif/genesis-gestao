-- A16 Z3 · Inventário semestral da Zeladoria (A16-06, A16-07). Dados fictícios, rollback.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; comp uuid; conta uuid; sessao uuid; usuario uuid; usuarios uuid[]:='{}'; claims text[]:='{}'; p uuid[]:='{}';
  x uuid; e text; ctx jsonb; s1 uuid; s2 uuid; b1 uuid; b2 uuid; inv uuid; op uuid; fim jsonb; ja_inicio boolean; ir uuid;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  select componente_id into strict comp from public.componentes_institucionais where codigo='zeladoria' and ativo;
  -- Competência vigente: junho e dezembro.
  assert genesis_private.zeladoria_inv_competencia('2026-05-31')='2025-12-01' and genesis_private.zeladoria_inv_competencia('2026-06-01')='2026-06-01'
    and genesis_private.zeladoria_inv_competencia('2026-11-30')='2026-06-01' and genesis_private.zeladoria_inv_competencia('2026-12-01')='2026-12-01', 'competências';
  -- 1 líder L; 2 integrante designado I; 3 integrante não designado N; 4 pastor responsável P; 5 sem vínculo O; 6 líder do Rio R
  for k in 1..6 loop
    insert into public.pessoas(nome) values('Pessoa fictícia ZI '||k) returning pessoa_id into x;
    p:=array_append(p,x);
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(x,case when k=6 then r else b end,now()-interval '1 day');
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'zi-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,x) returning usuario_id into usuario;
    usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(x,'genesiano',usuarios[1],case when k=6 then r else b end,1);
  end loop;
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,inicio_em,autor,classe) values
    (b,comp,p[1],now()-interval '1 day',usuarios[1],'principal'),(r,comp,p[6],now()-interval '1 day',usuarios[1],'principal');
  insert into genesis_private.ministerio_vinculos(campus_id,componente_id,pessoa_id,inicio_em,autor,concordancia_registrada,alinhamento_pastoral) values
    (b,comp,p[2],now()-interval '1 day',usuarios[1],true,true),(b,comp,p[3],now()-interval '1 day',usuarios[1],true,true);
  insert into genesis_private.zeladoria_designacoes(campus_id,pessoa_id,atividade,autor) values(b,p[2],'contagem',usuarios[1]);
  insert into genesis_private.campus_responsaveis(campus_id,pessoa_id,funcao,inicio_em,autor) values(b,p[4],'pastor_responsavel',now()-interval '1 day',usuarios[1]);
  insert into genesis_private.igrejas_espacos(campus_id,nome) values(b,'Sala fictícia ZI A '||gen_random_uuid()) returning espaco_id into s1;
  insert into genesis_private.igrejas_espacos(campus_id,nome) values(b,'Sala fictícia ZI B '||gen_random_uuid()) returning espaco_id into s2;
  insert into genesis_private.zeladoria_bens(campus_id,descricao,criado_por) values(b,'Cadeira fictícia ZI '||gen_random_uuid(),usuarios[1]) returning bem_id into b1;
  insert into genesis_private.zeladoria_bens(campus_id,descricao,criado_por) values(b,'Mesa fictícia ZI '||gen_random_uuid(),usuarios[1]) returning bem_id into b2;
  insert into genesis_private.zeladoria_bens_saldos(bem_id,espaco_id,estado,quantidade) values(b1,s1,'bom',5),(b1,null,'regular',2),(b2,s2,'ruim',1);
  ja_inicio:=exists(select 1 from genesis_private.zeladoria_inventario_alertas where campus_id=b and competencia='2026-12-01' and marco='inicio');
  assert not exists(select 1 from genesis_private.zeladoria_inventarios where campus_id=b and competencia='2026-12-01'), 'pré-condição: sem inventário de 12/2026';

  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  ctx:=public.zeladoria_inventario(b);
  assert ctx->>'situacao'='nao_iniciado' and ctx->>'competencia'='2026-12-01' and ctx->'inventario'='null'::jsonb, 'não iniciado';
  perform public.zeladoria_inventario(b);
  execute 'reset role';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_inventario' and dados->>'marco'='inicio' and pessoa_id in (p[1],p[4]))
    =case when ja_inicio then 0 else 2 end, 'alerta de chegada, único';
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true);
  -- Início: fotografia por bem × local, idempotente e única.
  op:=gen_random_uuid();
  inv:=public.zeladoria_inventario_iniciar(op,b);
  assert public.zeladoria_inventario_iniciar(op,b)=inv, 'início idempotente';
  begin perform public.zeladoria_inventario_iniciar(gen_random_uuid(),b); raise exception 'segundo inventário';
  exception when invalid_parameter_value then null; end;
  ctx:=public.zeladoria_inventario(b);
  assert ctx->>'situacao'='em_andamento' and (select count(*) from jsonb_array_elements(ctx->'inventario'->'itens') i where (i->>'bem')::uuid in (b1,b2))=3, 'três itens';
  -- Integrante designado conta na área pessoal; não designado não conta; designado não encerra.
  perform set_config('request.jwt.claims',claims[2],true);
  ctx:=public.zeladoria_inventario(b);
  assert (ctx->'perfil'->>'contagem')::boolean and ctx->'historico'='null'::jsonb and jsonb_array_length(ctx->'bens')>=2, 'designado';
  perform public.zeladoria_inventario_contar(gen_random_uuid(),b,inv,b1,s1,4,1,0,'Uma cadeira com risco (fictício)');
  begin perform public.zeladoria_inventario_encerrar(gen_random_uuid(),b,inv); raise exception 'designado encerrou';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[3],true);
  begin perform public.zeladoria_inventario_contar(gen_random_uuid(),b,inv,b1,null,2,0,0,null); raise exception 'não designado contou';
  exception when insufficient_privilege then null; end;
  -- Liderança: conta o templo, inclui local novo, valida entradas.
  perform set_config('request.jwt.claims',claims[1],true);
  perform public.zeladoria_inventario_contar(gen_random_uuid(),b,inv,b1,null,0,2,0,null);
  perform public.zeladoria_inventario_contar(gen_random_uuid(),b,inv,b1,s2,1,0,0,'Encontrada na sala B (fictício)');
  begin perform public.zeladoria_inventario_contar(gen_random_uuid(),b,inv,b1,s1,null,0,0,null); raise exception 'contagem incompleta aceita';
  exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_inventario_encerrar(gen_random_uuid(),b,inv); raise exception 'encerrou com item pendente';
  exception when invalid_parameter_value then get stacked diagnostics e=message_text; assert e like 'Registre a contagem de todos%', e; end;
  perform public.zeladoria_inventario_contar(gen_random_uuid(),b,inv,b2,s2,0,0,1,null);
  -- Encerramento: sem mudança de saldo, divergências preservadas, ciência, idempotente.
  op:=gen_random_uuid();
  fim:=public.zeladoria_inventario_encerrar(op,b,inv);
  assert fim->'inventario'->>'estado'='encerrado' and fim->>'situacao'='encerrado', 'encerrado';
  assert (select count(*) from jsonb_array_elements(fim->'inventario'->'itens') i where (i->>'divergente')::boolean and (i->>'bem')::uuid in (b1,b2))=2, 'duas divergências';
  assert (select count(*) from jsonb_array_elements(fim->'inventario'->'itens') i where (i->>'bem')::uuid=b1 and i->>'local'='Templo' and not (i->>'divergente')::boolean)=1, 'templo sem divergência';
  assert (public.zeladoria_inventario_encerrar(op,b,inv)->'inventario'->>'id')::uuid=inv, 'encerramento idempotente';
  begin perform public.zeladoria_inventario_contar(gen_random_uuid(),b,inv,b2,s2,1,0,0,null); raise exception 'alterou encerrado';
  exception when invalid_parameter_value then null; end;
  execute 'reset role';
  assert (select sum(quantidade) from genesis_private.zeladoria_bens_saldos where bem_id=b1)=7, 'saldo inalterado, sem baixa automática';
  assert (select count(*) from genesis_private.zeladoria_bens_movimentos where bem_id in (b1,b2))=0, 'nenhum movimento automático';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_inventario' and dados->>'marco'='encerrado' and pessoa_id in (p[1],p[4]) and titulo like '%2 divergência(s)%')=2, 'ciência do encerramento';
  execute 'set local role authenticated';
  -- Supervisão: consulta e histórico; não inicia nem conta.
  perform set_config('request.jwt.claims',claims[4],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  ctx:=public.zeladoria_inventario(b);
  assert (ctx->'perfil'->>'supervisor')::boolean and ctx->'bens'='null'::jsonb and (ctx->'historico'->0->>'divergencias')::int=2, 'supervisor';
  begin perform public.zeladoria_inventario_iniciar(gen_random_uuid(),b); raise exception 'supervisor iniciou';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[5],true);
  assert public.zeladoria_inventario(b)->'inventario' is null, 'sem vínculo não vê';
  -- Rio: 21 dias em andamento geram 10 e 20 dias, uma vez cada.
  execute 'reset role';
  if not exists(select 1 from genesis_private.zeladoria_inventarios where campus_id=r and competencia='2026-12-01') then
    delete from genesis_private.zeladoria_inventario_alertas where campus_id=r and competencia='2026-12-01';
    insert into genesis_private.zeladoria_inventarios(campus_id,competencia,iniciado_por,iniciado_em) values(r,'2026-12-01',usuarios[6],now()-interval '21 days') returning inventario_id into ir;
    assert genesis_private.zeladoria_inv_avaliar(r)='em_andamento', 'rio em andamento';
    perform genesis_private.zeladoria_inv_avaliar(r);
    assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_inventario' and pessoa_id=p[6] and dados->>'marco' in ('dia10','dia20'))=2, 'marcos 10 e 20 dias, únicos';
  end if;
  assert not has_function_privilege('anon','public.zeladoria_inventario(uuid,uuid)','execute'), 'anon sem acesso';
  assert not has_table_privilege('authenticated','genesis_private.zeladoria_inventarios','select'), 'tabela fechada';
  raise exception 'TESTE_OK zeladoria_z3_inventario';
end $test$;
rollback;
