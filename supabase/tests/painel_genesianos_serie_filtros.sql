-- DIR-PAINEL-GENESIANOS-SERIE-MENSAL-20261209 e DIR-PAINEL-GENESIANOS-CARDS-FILTROS-20261209. Dados fictícios, rollback por exceção final.
-- Série: ingressos e saídas em meses distintos, transferência, reativação, registros duplicados, cadastro direto já como Genesiano (conta como novo, decisão do Diretor 09/12/2026),
-- mês fora da cobertura (indisponível) versus mês sem evento (zero), fechamento e mês parcial, campus, permissões negativas.
-- Filtros: os seis indicadores coincidem com painel_genesianos; indicador inválido; permissão negativa.
set plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; fuso text; m0 timestamp; conta uuid; sessao uuid; pessoa uuid; usuario uuid;
  pessoas uuid[]:='{}'; usuarios uuid[]:='{}'; claims text[]:='{}';
  antes jsonb; depois jsonb; antes_r jsonb; depois_r jsonb; painel jsonb; vb uuid; k text; n integer; idx integer;
  t3 timestamptz; t2 timestamptz; t1 timestamptz;
begin
  select campus_id,fuso_iana into strict b,fuso from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  assert not has_function_privilege('anon','public.painel_genesianos_serie(uuid)','execute');
  assert not has_function_privilege('anon','public.painel_genesianos_relacao(uuid,text)','execute');
  m0:=date_trunc('month',statement_timestamp() at time zone fuso);
  t3:=(m0-interval '3 months') at time zone fuso; t2:=(m0-interval '2 months') at time zone fuso; t1:=(m0-interval '1 month') at time zone fuso;

  -- Usuários: 1 united_gestao (competência vigente do painel e da Relação), 2 visualizador BA, 3 admin de campus RJ (sem gestão). Pessoas fictícias P1..P6 sem conta.
  for i in 1..3 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'pgs-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Usuário fictício PGS '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,case when i=3 then r else b end,now()-interval '1 day');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,case when i=3 then r else b end,1);
    usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id) values
    (usuarios[1],'global',null,'united_gestao',usuarios[1]),(usuarios[2],'campus',b,'visualizador',usuarios[1]),(usuarios[3],'campus',r,'admin_campus',usuarios[1]);

  -- Linha de base (antes dos fictícios), BA e RJ.
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  antes:=public.painel_genesianos_serie(b);
  antes_r:=public.painel_genesianos_serie(r);
  execute 'reset role';
  assert jsonb_array_length(antes->'meses')=12 and (antes->'meses'->11->>'parcial')::boolean and not (antes->'meses'->10->>'parcial')::boolean;

  for i in 1..6 loop
    insert into public.pessoas(nome) values('Pessoa fictícia PGS '||i) returning pessoa_id into pessoa;
    pessoas:=array_append(pessoas,pessoa);
  end loop;
  insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em)
    select pessoas[i],case when i=5 then r else b end,t3+interval '1 day' from generate_series(1,6) i;
  insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia,registrada_em) values
    -- P1: frequentador (M-3) → Genesiano (M-2): novo em M-2.
    (pessoas[1],'frequentador',usuarios[1],b,1,t3+interval '2 days'),(pessoas[1],'genesiano',usuarios[1],b,2,t2+interval '5 days'),
    -- P2: cadastrado já Genesiano (M-3): novo ingresso em M-3 (decisão do Diretor); transferido ao RJ em M-1.
    (pessoas[2],'genesiano',usuarios[1],b,1,t3+interval '2 days'),
    -- P4: frequentador (M-2) → Genesiano (M-2) → membro (M-1): um ingresso só.
    (pessoas[4],'frequentador',usuarios[1],b,1,t2+interval '1 day'),(pessoas[4],'genesiano',usuarios[1],b,2,t2+interval '6 days'),
    (pessoas[4],'genesiano_membro',usuarios[1],b,3,t1+interval '3 days'),
    -- P5 (RJ): frequentador (M-3) → Genesiano (M-1).
    (pessoas[5],'frequentador',usuarios[1],r,1,t3+interval '2 days'),(pessoas[5],'genesiano',usuarios[1],r,2,t1+interval '4 days'),
    -- P6: Genesiano (M-3) → desligado (M-2) → Genesiano de novo (M-1): reativação não é novo ingresso.
    (pessoas[6],'frequentador',usuarios[1],b,1,t3+interval '2 days'),(pessoas[6],'genesiano',usuarios[1],b,2,t3+interval '3 days'),
    (pessoas[6],'desligado',usuarios[1],b,3,t2+interval '2 days'),(pessoas[6],'genesiano',usuarios[1],b,4,t1+interval '2 days');
  -- P3: só frequentador (nunca entra).
  insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia,registrada_em)
    values(pessoas[3],'frequentador',usuarios[1],b,1,t3+interval '2 days');
  -- Transferência de P2: encerra o vínculo BA e abre RJ em M-1.
  select vinculo_id into strict vb from genesis_private.vinculos_pessoa_campus where pessoa_id=pessoas[2] and campus_id=b;
  update genesis_private.vinculos_pessoa_campus set fim_em=t1+interval '10 days',encerrado_por_usuario_id=usuarios[1],motivo_encerramento='transferencia' where vinculo_id=vb;
  insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em,origem_vinculo_id) values(pessoas[2],r,t1+interval '10 days',vb);

  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true);
  depois:=public.painel_genesianos_serie(b);
  painel:=public.painel_genesianos(b);
  -- Reconciliação: mês aberto (parcial) = indicador atual.
  assert (depois->'meses'->11->>'ativos')::integer=(painel->>'total')::integer, 'mês parcial reconcilia com painel_genesianos';
  -- Cobertura: M-4 sem fonte (indisponível, null); M-3 disponível com cobertura parcial.
  assert not (depois->'meses'->7->>'disponivel')::boolean and depois->'meses'->7->'ativos'='null'::jsonb and depois->'meses'->7->'novos'='null'::jsonb, 'fora da cobertura = indisponível';
  assert (depois->'meses'->8->>'disponivel')::boolean and (depois->'meses'->8->>'cobertura_parcial')::boolean;
  -- Deltas esperados por mês (índice 8 = M-3 ... 11 = M0): ativos e novos (M-3: P6 e P2 cadastro direto; M-2: P1 e P4).
  for idx in 8..11 loop
    assert (depois->'meses'->idx->>'ativos')::integer-coalesce((antes->'meses'->idx->>'ativos')::integer,0)
      =(array[2,3,3,3])[idx-7], format('ativos %s', idx);
    assert (depois->'meses'->idx->>'novos')::integer-coalesce((antes->'meses'->idx->>'novos')::integer,0)
      =(array[2,2,0,0])[idx-7], format('novos %s', idx);
    assert not (depois->'meses'->idx ? 'sem_data_comprovada'), 'campo sem_data_comprovada removido';
  end loop;
  -- Mês sem evento comprovado dentro da cobertura: zero, não null (M-1 e M0 sem novos).
  assert depois->'meses'->10->'novos' is not null and depois->'meses'->10->'novos'<>'null'::jsonb;

  -- Filtros: cada indicador devolve exatamente o total do card.
  foreach k in array array['ativos','batizados','menores','ficha','email','escolaridade'] loop
    n:=jsonb_array_length(public.painel_genesianos_relacao(b,k));
    assert n=(painel->>(case k when 'ativos' then 'total' when 'menores' then 'menores_vinculados' when 'ficha' then 'sem_ficha'
      when 'email' then 'sem_email' when 'escolaridade' then 'sem_escolaridade' else k end))::integer, 'filtro '||k;
  end loop;
  assert public.painel_genesianos_relacao(b,'ativos') @> to_jsonb(array[pessoas[1],pessoas[4],pessoas[6]]);
  assert not public.painel_genesianos_relacao(b,'ativos') @> to_jsonb(array[pessoas[2]]) and not public.painel_genesianos_relacao(b,'ativos') @> to_jsonb(array[pessoas[3]]);
  assert public.painel_genesianos_relacao(b,'batizados') @> to_jsonb(array[pessoas[4]]) and not public.painel_genesianos_relacao(b,'batizados') @> to_jsonb(array[pessoas[1]]);
  assert public.painel_genesianos_relacao(b,'ficha') @> to_jsonb(array[pessoas[1],pessoas[4],pessoas[6]]);
  begin perform public.painel_genesianos_relacao(b,'todos'); raise exception 'indicador inválido aceito'; exception when invalid_parameter_value then null; end;

  -- RJ: transferência não é ingresso; P5 entra em M-1.
  depois_r:=public.painel_genesianos_serie(r);
  assert (depois_r->'meses'->10->>'novos')::integer-coalesce((antes_r->'meses'->10->>'novos')::integer,0)=1, 'RJ novos M-1';
  assert (depois_r->'meses'->10->>'ativos')::integer-coalesce((antes_r->'meses'->10->>'ativos')::integer,0)=2, 'RJ ativos M-1 (P2 transferido + P5)';
  assert (depois_r->'meses'->9->>'ativos')::integer-coalesce((antes_r->'meses'->9->>'ativos')::integer,0)=0, 'RJ M-2 sem P2';
  -- Permissões negativas: administrador de campus (RJ) e visualizador (BA), sem a competência de gestão, não veem.
  perform set_config('request.jwt.claims',claims[3],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.painel_genesianos_serie(r); raise exception 'Admin RJ viu série'; exception when insufficient_privilege then null; end;
  begin perform public.painel_genesianos_serie(b); raise exception 'RJ viu série BA'; exception when insufficient_privilege then null; end;
  begin perform public.painel_genesianos_relacao(b,'ativos'); raise exception 'RJ viu relação BA'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.painel_genesianos_serie(b); raise exception 'Visualizador viu série'; exception when insufficient_privilege then null; end;
  begin perform public.painel_genesianos_relacao(b,'menores'); raise exception 'Visualizador viu relação'; exception when insufficient_privilege then null; end;
  begin perform public.painel_genesianos_serie(null); raise exception 'sem campus'; exception when insufficient_privilege then null; end;
  execute 'reset role';
  raise exception 'TESTE_OK painel_genesianos_serie_filtros';
end
$test$;
