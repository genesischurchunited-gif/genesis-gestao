-- Quero participar v1.0 · GC. Dados fictícios, rollback.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; conta uuid; sessao uuid; usuario uuid; usuarios uuid[]:='{}'; claims text[]:='{}'; pessoas_ids uuid[]:='{}';
  x uuid; g1 uuid; g2 uuid; g3 uuid; gr uuid; e text; lista jsonb; op uuid:=gen_random_uuid(); i uuid;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  -- 1 líder L de g1; 2 interessado adulto A; 3 menor M; 4 sem data S; 5 já vinculado V; 6 coordenador C; 7 adulto do Rio R
  for k in 1..7 loop
    insert into public.pessoas(nome) values('Pessoa fictícia QP '||k) returning pessoa_id into x;
    pessoas_ids:=array_append(pessoas_ids,x);
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(x,case when k=7 then r else b end,now()-interval '1 day');
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'qp-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,x) returning usuario_id into usuario;
    usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  for k in 1..7 loop
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoas_ids[k],'genesiano',usuarios[1],case when k=7 then r else b end,1);
    if k<>4 then insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,registrado_por)
      values(pessoas_ids[k],case k when 3 then current_date-interval '15 years' else date '1985-05-05' end,usuarios[1]); end if;
  end loop;
  insert into genesis_private.gcs(campus_id,nome,bairro,dia_semana,horario) values(b,'GC fictício QP1 '||gen_random_uuid(),'Bairro fictício',3,'19:30') returning gc_id into g1;
  insert into genesis_private.gcs(campus_id,nome,bairro,dia_semana,horario) values(b,'GC fictício QP2 '||gen_random_uuid(),'Bairro fictício',4,'19:30') returning gc_id into g2;
  insert into genesis_private.gcs(campus_id,nome,bairro,dia_semana,horario) values(b,'GC fictício QP3 '||gen_random_uuid(),'Bairro fictício',5,'19:30') returning gc_id into g3;
  insert into genesis_private.gcs(campus_id,nome,bairro,dia_semana,horario) values(r,'GC fictício QPR '||gen_random_uuid(),'Bairro fictício',5,'19:30') returning gc_id into gr;
  insert into genesis_private.gc_liderancas(gc_id,pessoa_id,inicio) values(g1,pessoas_ids[1],now()-interval '1 day'),(g3,pessoas_ids[1],now()-interval '1 day'),(gr,pessoas_ids[7],now()-interval '1 day');
  -- g2 sem líder. V vinculado formalmente a g3.
  insert into genesis_private.gc_participacoes(gc_id,pessoa_id,principal,registrada_por) values(g3,pessoas_ids[5],true,usuarios[1]);

  execute 'set local role authenticated';
  -- Diretório: id e liderança habilitada, sem nomes de líderes.
  perform set_config('request.jwt.claims',claims[2],true);
  lista:=public.gc_diretorio(b);
  assert (select (x2->>'lider_habilitado')::boolean from jsonb_array_elements(lista) x2 where x2->>'id'=g1::text), 'g1 habilitado';
  assert not (select (x2->>'lider_habilitado')::boolean from jsonb_array_elements(lista) x2 where x2->>'id'=g2::text), 'g2 sem líder';
  assert not exists(select 1 from jsonb_array_elements(lista) x2 where x2 ? 'lideres' or x2 ? 'lider'), 'sem nomes de líderes';
  assert not exists(select 1 from jsonb_array_elements(lista) x2 where x2->>'id'=gr::text), 'só o próprio campus';
  -- Envio no Modo Genesiano, idempotente e deduplicado.
  assert (public.gc_interesse_enviar(op,g1)->>'recebido')::boolean, 'enviado';
  perform public.gc_interesse_enviar(op,g1);
  perform public.gc_interesse_enviar(gen_random_uuid(),g1);
  execute 'reset role';
  assert (select count(*) from genesis_private.gc_interesses where gc_id=g1 and pessoa_id=pessoas_ids[2])=1, 'sem duplicação';
  assert not exists(select 1 from genesis_private.gc_participacoes where pessoa_id=pessoas_ids[2]), 'sem vínculo automático';
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[2],true);
  -- Sem líder: recusado.
  begin perform public.gc_interesse_enviar(gen_random_uuid(),g2); raise exception 'g2 aceito';
  exception when invalid_parameter_value then get stacked diagnostics e=message_text; assert e like 'Este GC ainda não tem liderança%', e; end;
  -- Outro campus: recusado.
  begin perform public.gc_interesse_enviar(gen_random_uuid(),gr); raise exception 'outro campus aceito';
  exception when insufficient_privilege then null; end;
  -- DIR-DELIBERACOES-MENORES-ZELADORIA-ALERTAS item 3: menor com conta própria manifesta interesse sem representação legal.
  perform set_config('request.jwt.claims',claims[3],true);
  assert (public.gc_interesse_enviar(gen_random_uuid(),g1)->>'recebido')::boolean, 'menor enviado';
  execute 'reset role';
  assert (select count(*) from genesis_private.gc_interesses where gc_id=g1 and pessoa_id=pessoas_ids[3])=1, 'menor registrado uma vez';
  assert not exists(select 1 from genesis_private.gc_participacoes where pessoa_id=pessoas_ids[3]), 'menor sem vínculo automático';
  assert not exists(select 1 from genesis_private.ministerio_vinculos where pessoa_id=pessoas_ids[3]), 'menor sem candidatura ministerial';
  execute 'set local role authenticated';
  -- Menor em GC sem líder continua recusado (guarda preservada).
  begin perform public.gc_interesse_enviar(gen_random_uuid(),g2); raise exception 'menor em g2 aceito';
  exception when invalid_parameter_value then get stacked diagnostics e=message_text; assert e like 'Este GC ainda não tem liderança%', e; end;
  -- Sem data de nascimento: recusado com orientação.
  perform set_config('request.jwt.claims',claims[4],true);
  begin perform public.gc_interesse_enviar(gen_random_uuid(),g1); raise exception 'sem data aceito';
  exception when invalid_parameter_value then get stacked diagnostics e=message_text; assert e like 'Registre sua data de nascimento%', e; end;
  -- Já vinculado: recusado.
  perform set_config('request.jwt.claims',claims[5],true);
  begin perform public.gc_interesse_enviar(gen_random_uuid(),g1); raise exception 'vinculado aceito';
  exception when invalid_parameter_value then get stacked diagnostics e=message_text; assert e like 'Você já tem vínculo%', e; end;
  -- Líder no Modo Genesiano não vê; no Modo Gestão vê só os seus.
  perform set_config('request.jwt.claims',claims[1],true);
  assert jsonb_array_length(public.gc_interesses_recebidos())=0, 'modo genesiano não lista';
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  lista:=public.gc_interesses_recebidos();
  assert jsonb_array_length(lista)=2, 'líder recebe adulto e menor';
  assert exists(select 1 from jsonb_array_elements(lista) y where y->>'pessoa'='Pessoa fictícia QP 3'), 'menor na lista do líder';
  i:=(select (y->>'id')::uuid from jsonb_array_elements(lista) y where y->>'pessoa'='Pessoa fictícia QP 2');
  -- Outro usuário (interessado/adulto qualquer) não trata.
  perform set_config('request.jwt.claims',claims[6],true);
  assert jsonb_array_length(public.gc_interesses_recebidos())=0, 'terceiro não vê';
  begin perform public.gc_interesse_tratar(gen_random_uuid(),i,'ciente'); raise exception 'terceiro tratou';
  exception when insufficient_privilege then null; end;
  -- Líder registra ciência e encerra.
  perform set_config('request.jwt.claims',claims[1],true);
  perform public.gc_interesse_tratar(gen_random_uuid(),i,'ciente');
  assert (select y->>'estado' from jsonb_array_elements(public.gc_interesses_recebidos()) y where y->>'id'=i::text)='ciente', 'ciente';
  perform public.gc_interesse_tratar(gen_random_uuid(),i,'encerrar');
  assert jsonb_array_length(public.gc_interesses_recebidos())=1, 'encerrado sai da lista (fica o do menor)';
  -- Liderança encerrada perde acesso imediatamente.
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.gc_interesse_enviar(gen_random_uuid(),g1);
  execute 'reset role';
  update genesis_private.gc_liderancas set fim=now() where gc_id=g1 and pessoa_id=pessoas_ids[1];
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true);
  assert jsonb_array_length(public.gc_interesses_recebidos())=0, 'acesso revogado';
  -- Sem acesso direto à tabela.
  begin perform 1 from genesis_private.gc_interesses limit 1; raise exception 'tabela acessível';
  exception when insufficient_privilege then null; end;
  execute 'reset role';
  raise notice 'gc_quero_participar: OK';
end $test$;
rollback;
