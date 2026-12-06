-- DIR-GC-SEM-CAMPO-CONCORDANCIA-20261206 · GC04/GC05: inclusão inicial sem texto, sem fabricar aceite. Dados fictícios, rollback.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; conta uuid; sessao uuid; usuario uuid; usuarios uuid[]:='{}'; claims text[]:='{}';
  p1 uuid; p2 uuid; p3 uuid; g1 uuid; g2 uuid; gr uuid; v uuid; row record;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  for i in 1..2 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'gc-concordancia-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into genesis_private.usuarios(auth_user_id,ativo) values(conta,true) returning usuario_id into usuario;
    usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id)
    values(usuarios[1],'global',null,'united_gestao',usuarios[1]),(usuarios[2],'campus',b,'admin_campus',usuarios[1]);
  -- Genesianos fictícios: p1 e p2 na Bahia, p3 no Rio.
  foreach v in array array[b,b,r] loop
    insert into public.pessoas(nome) values('Pessoa fictícia GC '||gen_random_uuid()) returning pessoa_id into p3;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(p3,v,now()-interval '1 day');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(p3,'genesiano',usuarios[1],v,1);
    if p1 is null then p1:=p3; elsif p2 is null then p2:=p3; end if;
  end loop;
  insert into genesis_private.gcs(campus_id,nome,bairro,dia_semana,horario) values(b,'GC fictício A '||gen_random_uuid(),'Bairro fictício',3,'19:30') returning gc_id into g1;
  insert into genesis_private.gcs(campus_id,nome,bairro,dia_semana,horario) values(b,'GC fictício B '||gen_random_uuid(),'Bairro fictício',4,'19:30') returning gc_id into g2;
  insert into genesis_private.gcs(campus_id,nome,bairro,dia_semana,horario) values(r,'GC fictício R '||gen_random_uuid(),'Bairro fictício',4,'19:30') returning gc_id into gr;

  execute 'set local role authenticated';
  -- Admin de campus sem gestão: recusado (autorização preservada).
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.gc_vincular(gen_random_uuid(),b,g1,p1,true,null); raise exception 'Sem gestão incluiu';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claims',claims[1],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  -- Sem texto: permitido, grava NULL (nenhum aceite fabricado).
  v:=public.gc_vincular(gen_random_uuid(),b,g1,p1,true,null);
  -- Texto em branco também vira NULL; texto informado é preservado.
  perform public.gc_vincular(gen_random_uuid(),b,g2,p2,true,'   ');
  execute 'reset role';
  select * into row from genesis_private.gc_participacoes where participacao_id=v;
  assert row.concordancia is null and row.registrada_por=usuarios[1] and row.iniciada_em is not null, 'sem aceite fabricado; ator e data';
  assert (select concordancia from genesis_private.gc_participacoes where pessoa_id=p2 and encerrada_em is null) is null;
  assert (select count(*) from genesis_private.eventos_auditoria where acao='gc_vincular' and registro_id=v and ator_usuario_id=usuarios[1])=1, 'auditoria';
  execute 'set local role authenticated';
  -- Único vínculo formal ativo: segunda inclusão da mesma pessoa em outro GC é recusada.
  begin perform public.gc_vincular(gen_random_uuid(),b,g2,p1,true,null); raise exception 'Segundo vínculo formal aceito';
  exception when unique_violation then null; end;
  -- Visita não vira vínculo.
  begin perform public.gc_vincular(gen_random_uuid(),b,g1,p3,false,null); raise exception 'Visita virou vínculo';
  exception when invalid_parameter_value then null; end;
  -- Pessoa de outro campus e GC de outro campus: recusados.
  begin perform public.gc_vincular(gen_random_uuid(),b,g1,p3,true,null); raise exception 'Pessoa de outro campus incluída';
  exception when invalid_parameter_value then null; end;
  begin perform public.gc_vincular(gen_random_uuid(),b,gr,p3,true,null); raise exception 'GC de outro campus aceito';
  exception when invalid_parameter_value then null; end;
  -- Texto acima de 500 caracteres: recusado.
  execute 'reset role';
  update genesis_private.gc_participacoes set encerrada_em=now(),motivo_encerramento='teste' where pessoa_id=p2 and encerrada_em is null;
  execute 'set local role authenticated';
  begin perform public.gc_vincular(gen_random_uuid(),b,g2,p2,true,repeat('x',501)); raise exception 'Texto longo aceito';
  exception when invalid_parameter_value then null; end;
  execute 'reset role';
  assert exists(select 1 from pg_constraint where conname='gc_participacoes_concordancia_check'
    and pg_get_constraintdef(oid) like '%concordancia IS NULL%');
end $test$;
select 'gc_inclusao_sem_concordancia ok' resultado;
rollback;
