-- A16-17 · Líder funcional e frequência da limpeza. Dados fictícios, rollback.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; comp uuid; adm uuid; conta uuid; sessao uuid; usuario uuid; usuarios uuid[]:='{}'; c text[]:='{}'; p uuid[]:='{}';
  x uuid; ctx jsonb; eq1 uuid; atv uuid; tipo_l uuid; fuso text; agora timestamp; ini timestamp; d date[]; op uuid; n integer; esc0 bigint;
begin
  select campus_id, fuso_iana into strict b, fuso from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  select componente_id, eixo_id into strict comp, adm from public.componentes_institucionais where codigo='zeladoria' and ativo;
  -- 1 líder da Zeladoria L; 2 Obreiro O; 3 pastor responsável P; 4 G1 (líder da equipe); 5 G2; 6 X (fora da equipe);
  -- 7 pastor do eixo da Zeladoria (United); 8 G3
  for k in 1..8 loop
    insert into public.pessoas(nome) values('Pessoa fictícia ZFREQ '||k) returning pessoa_id into x;
    p:=array_append(p,x);
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(x,b,now()-interval '60 days');
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'zfreq-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,x) returning usuario_id into usuario;
    usuarios:=array_append(usuarios,usuario);
    c:=array_append(c,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(x,'genesiano',usuarios[1],b,1);
  end loop;
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,inicio_em,autor,classe) values
    (b,comp,p[1],now()-interval '60 days',usuarios[1],'principal');
  insert into genesis_private.campus_responsaveis(campus_id,pessoa_id,funcao,inicio_em,autor) values
    (b,p[3],'pastor_responsavel',now()-interval '60 days',usuarios[1]),(b,p[2],'obreiro',now()-interval '60 days',usuarios[1]);
  insert into genesis_private.liderancas_eixo(eixo_id,pessoa_id,vinculo_local_id,inicio_em) values(adm,p[7],null,now()-interval '60 days');
  -- Equipe com série semanal iniciada há quatro semanas (criada diretamente: a programação pela interface só aceita datas futuras).
  insert into genesis_private.zeladoria_limpeza_equipes(campus_id,nome,criado_por) values(b,'Equipe fictícia ZFREQ '||gen_random_uuid(),usuarios[1])
    returning equipe_id into eq1;
  insert into genesis_private.zeladoria_limpeza_membros(equipe_id,campus_id,pessoa_id,inicio_em,autor)
    select eq1,b,unnest(array[p[4],p[5],p[8]]),now()-interval '40 days',usuarios[1];
  insert into genesis_private.zeladoria_limpeza_lideres(equipe_id,campus_id,pessoa_id,inicio_em,autor) values(eq1,b,p[4],now()-interval '40 days',usuarios[1]);
  insert into genesis_private.agenda_tipos(campus_id,referencia,nome,ativo) values(b,'zeladoria_limpeza','Limpeza',false) on conflict (campus_id,referencia) do nothing;
  select tipo_id into strict tipo_l from genesis_private.agenda_tipos where campus_id=b and referencia='zeladoria_limpeza';
  agora:=(now() at time zone fuso)::timestamp; ini:=date_trunc('minute',agora-interval '28 days'-interval '1 hour');
  insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,fuso,frequencia,intervalo,estado,visibilidade,autor)
    values(b,tipo_l,'Limpeza · fictícia ZFREQ','','presencial',ini,ini+interval '2 hours',fuso,'semanal',1,'confirmada','gestao',usuarios[1]) returning atividade_id into atv;
  insert into genesis_private.zeladoria_limpeza_series(equipe_id,campus_id,atividade_id,autor) values(eq1,b,atv,usuarios[1]);
  d:=array[ini::date, ini::date+7, ini::date+14, ini::date+21, ini::date+28, ini::date+35];  -- d[1..5] realizadas; d[6] futura
  select count(*) into esc0 from genesis_private.escala_designacoes;

  execute 'set local role authenticated';
  -- Integrante comum, pessoa fora da equipe e Obreiro: sem frequência.
  perform set_config('request.jwt.claims',c[5],true);
  begin perform public.zeladoria_limpeza_frequencia(b,eq1,atv,d[1]); raise exception 'integrante comum consultou'; exception when insufficient_privilege then null; end;
  begin perform public.zeladoria_limpeza_frequencia_registrar(gen_random_uuid(),b,eq1,atv,d[1],jsonb_build_array(jsonb_build_object('pessoa',p[5],'situacao','presente')));
    raise exception 'integrante comum registrou'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',c[6],true);
  begin perform public.zeladoria_limpeza_frequencia(b,eq1,atv,d[1]); raise exception 'pessoa fora consultou'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',c[2],true);
  begin perform public.zeladoria_limpeza_frequencia(b,eq1,atv,d[1]); raise exception 'Obreiro consultou frequência'; exception when insufficient_privilege then null; end;
  begin perform public.zeladoria_limpeza_realizadas(b); raise exception 'Obreiro consultou realizadas'; exception when insufficient_privilege then null; end;

  -- Líder da equipe (G1): consulta, validações e registro.
  perform set_config('request.jwt.claims',c[4],true);
  ctx:=public.zeladoria_limpeza_frequencia(b,eq1,atv,d[1]);
  assert (ctx->>'pode_registrar')::boolean and not (ctx->>'pode_designar')::boolean and (ctx->>'lider_pessoa')::uuid=p[4], 'líder consulta';
  assert jsonb_array_length(ctx->'integrantes')=3, 'composição da data';
  begin perform public.zeladoria_limpeza_frequencia_registrar(gen_random_uuid(),b,eq1,atv,d[6],jsonb_build_array(jsonb_build_object('pessoa',p[5],'situacao','presente')));
    raise exception 'registrou futura'; exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_limpeza_frequencia_registrar(gen_random_uuid(),b,eq1,atv,d[1],jsonb_build_array(jsonb_build_object('pessoa',p[6],'situacao','presente')));
    raise exception 'pessoa fora da composição'; exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_limpeza_frequencia_registrar(gen_random_uuid(),b,eq1,atv,d[1],jsonb_build_array(jsonb_build_object('pessoa',p[5],'situacao','falta')));
    raise exception 'situação inválida'; exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_limpeza_frequencia_registrar(gen_random_uuid(),b,eq1,atv,d[1],jsonb_build_array(jsonb_build_object('pessoa',p[5],'situacao','presente'),
    jsonb_build_object('pessoa',p[5],'situacao','presente'))); raise exception 'pessoa repetida'; exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_limpeza_frequencia_registrar(gen_random_uuid(),b,eq1,atv,d[1]+1,jsonb_build_array(jsonb_build_object('pessoa',p[5],'situacao','presente')));
    raise exception 'data fora da série'; exception when invalid_parameter_value then null; end;
  op:=gen_random_uuid();
  n:=public.zeladoria_limpeza_frequencia_registrar(op,b,eq1,atv,d[1],jsonb_build_array(jsonb_build_object('pessoa',p[5],'situacao','ausencia_nao_justificada'),
    jsonb_build_object('pessoa',p[4],'situacao','presente'),jsonb_build_object('pessoa',p[8],'situacao','presente')));
  assert n=3, 'três registros';
  assert public.zeladoria_limpeza_frequencia_registrar(op,b,eq1,atv,d[1],jsonb_build_array(jsonb_build_object('pessoa',p[5],'situacao','ausencia_nao_justificada'),
    jsonb_build_object('pessoa',p[4],'situacao','presente'),jsonb_build_object('pessoa',p[8],'situacao','presente')))=0, 'idempotente';
  perform public.zeladoria_limpeza_frequencia_registrar(gen_random_uuid(),b,eq1,atv,d[2],jsonb_build_array(jsonb_build_object('pessoa',p[5],'situacao','ausencia_justificada','justificativa','Motivo fictício')));
  perform public.zeladoria_limpeza_frequencia_registrar(gen_random_uuid(),b,eq1,atv,d[3],jsonb_build_array(jsonb_build_object('pessoa',p[5],'situacao','ausencia_nao_justificada')));
  execute 'reset role';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_limpeza_ausencias' and dados->>'pessoa'=p[5]::text)=0,
    'justificativa interrompe a sequência';
  execute 'set local role authenticated';
  -- d[4] sem registro de G2 (somente G1): não conta como falta nem interrompe.
  perform public.zeladoria_limpeza_frequencia_registrar(gen_random_uuid(),b,eq1,atv,d[4],jsonb_build_array(jsonb_build_object('pessoa',p[4],'situacao','presente')));
  perform public.zeladoria_limpeza_frequencia_registrar(gen_random_uuid(),b,eq1,atv,d[5],jsonb_build_array(jsonb_build_object('pessoa',p[5],'situacao','ausencia_nao_justificada')));
  execute 'reset role';
  select count(*) into n from genesis_private.alertas_internos where tipo='zeladoria_limpeza_ausencias' and dados->>'pessoa'=p[5]::text;
  assert n>=2 and n=(select count(distinct pessoa_id) from genesis_private.alertas_internos where tipo='zeladoria_limpeza_ausencias' and dados->>'pessoa'=p[5]::text), 'um alerta por destinatário';
  assert (select array_agg(pessoa_id) from genesis_private.alertas_internos where tipo='zeladoria_limpeza_ausencias' and dados->>'pessoa'=p[5]::text)
    @> array[p[1],p[7]], 'liderança da Zeladoria e pastor do eixo';
  assert not exists(select 1 from genesis_private.alertas_internos where tipo='zeladoria_limpeza_ausencias' and dados->>'pessoa'=p[5]::text
    and pessoa_id=any(array[p[2],p[3],p[4],p[5],p[8]])), 'Obreiro, pastor responsável e integrantes não recebem';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_limpeza_ausencias' and dados->>'pessoa'=p[5]::text
    and dados->'ocorrencias'->0->>'data'=d[3]::text and dados->'ocorrencias'->1->>'data'=d[5]::text)=n, 'par de ocorrências';
  execute 'set local role authenticated';
  -- Correção preserva histórico; dedupe ao voltar ao mesmo par.
  perform public.zeladoria_limpeza_frequencia_registrar(gen_random_uuid(),b,eq1,atv,d[3],jsonb_build_array(jsonb_build_object('pessoa',p[5],'situacao','presente')));
  ctx:=public.zeladoria_limpeza_frequencia(b,eq1,atv,d[3]);
  assert jsonb_array_length(ctx->'historico')=2 and (select y->>'situacao' from jsonb_array_elements(ctx->'integrantes') y where (y->>'pessoa')::uuid=p[5])='presente', 'histórico';
  perform public.zeladoria_limpeza_frequencia_registrar(gen_random_uuid(),b,eq1,atv,d[3],jsonb_build_array(jsonb_build_object('pessoa',p[5],'situacao','ausencia_nao_justificada')));
  execute 'reset role';
  assert (select count(*) from genesis_private.alertas_internos where tipo='zeladoria_limpeza_ausencias' and dados->>'pessoa'=p[5]::text)=n, 'sem alerta duplicado';
  assert (select count(*) from genesis_private.zeladoria_limpeza_frequencias where equipe_id=eq1 and substituido_em is not null)=2, 'substituídos no histórico';
  execute 'set local role authenticated';
  -- Líder comum não designa.
  begin perform public.zeladoria_limpeza_lider_ocorrencia(gen_random_uuid(),b,eq1,atv,d[4],p[8]); raise exception 'líder da equipe designou';
  exception when insufficient_privilege then null; end;
  ctx:=public.zeladoria_limpeza_lideradas();
  assert jsonb_array_length(ctx->'ocorrencias')=5, 'lideradas G1';

  -- Liderança da Zeladoria: líder por ocorrência, consulta e correção.
  perform set_config('request.jwt.claims',c[1],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.zeladoria_limpeza_lider_ocorrencia(gen_random_uuid(),b,eq1,atv,d[4],p[6]); raise exception 'líder fora da equipe';
  exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_limpeza_lider_ocorrencia(gen_random_uuid(),b,eq1,atv,d[4]+1,p[8]); raise exception 'data fora da série';
  exception when invalid_parameter_value then null; end;
  perform public.zeladoria_limpeza_lider_ocorrencia(gen_random_uuid(),b,eq1,atv,d[4],p[8]);
  perform public.zeladoria_limpeza_lider_ocorrencia(gen_random_uuid(),b,eq1,atv,d[6],p[5]);
  ctx:=public.zeladoria_limpeza(b);
  assert (select y->>'lider' from jsonb_array_elements(ctx->'ocorrencias') y where y->>'data_original'=d[6]::text)='Pessoa fictícia ZFREQ 5'
    and (select (y->>'lider_ocorrencia')::boolean from jsonb_array_elements(ctx->'ocorrencias') y where y->>'data_original'=d[6]::text), 'líder da data na escala';
  ctx:=public.zeladoria_limpeza_realizadas(b);
  assert (select (y->>'registrados')::int from jsonb_array_elements(ctx->'ocorrencias') y where (y->>'atividade')::uuid=atv and y->>'data_original'=d[1]::text)=3, 'resumo';
  assert (select (y->>'quantidade')::int from jsonb_array_elements(ctx->'sequencias') y where y->>'nome'='Pessoa fictícia ZFREQ 5')=2, 'sequência aberta';
  perform public.zeladoria_limpeza_frequencia_registrar(gen_random_uuid(),b,eq1,atv,d[5],jsonb_build_array(jsonb_build_object('pessoa',p[5],'situacao','ausencia_justificada')));
  ctx:=public.zeladoria_limpeza_realizadas(b);
  assert (select count(*) from jsonb_array_elements(ctx->'sequencias') y where y->>'nome'='Pessoa fictícia ZFREQ 5')=0, 'liderança corrige e encerra sequência';

  -- Líder designado para a data registra só aquela data; o líder da equipe perde aquela data.
  perform set_config('request.jwt.claims',c[8],true);
  perform public.zeladoria_limpeza_frequencia_registrar(gen_random_uuid(),b,eq1,atv,d[4],jsonb_build_array(jsonb_build_object('pessoa',p[5],'situacao','presente')));
  begin perform public.zeladoria_limpeza_frequencia_registrar(gen_random_uuid(),b,eq1,atv,d[3],jsonb_build_array(jsonb_build_object('pessoa',p[5],'situacao','presente')));
    raise exception 'designado registrou outra data'; exception when insufficient_privilege then null; end;
  ctx:=public.zeladoria_limpeza_lideradas();
  assert jsonb_array_length(ctx->'ocorrencias')=1 and ctx->'ocorrencias'->0->>'data_original'=d[4]::text, 'lideradas G3';
  perform set_config('request.jwt.claims',c[4],true);
  begin perform public.zeladoria_limpeza_frequencia_registrar(gen_random_uuid(),b,eq1,atv,d[4],jsonb_build_array(jsonb_build_object('pessoa',p[5],'situacao','presente')));
    raise exception 'líder da equipe registrou data designada a outro'; exception when insufficient_privilege then null; end;
  -- Escala pessoal mostra o líder da data.
  perform set_config('request.jwt.claims',c[5],true);
  ctx:=public.zeladoria_limpeza_minha();
  assert (select (y->>'sou_lider')::boolean from jsonb_array_elements(ctx->'ocorrencias') y where y->>'inicio' like d[6]::text||'%'), 'G2 líder da data futura';
  -- Retorno ao líder da equipe.
  perform set_config('request.jwt.claims',c[1],true);
  perform public.zeladoria_limpeza_lider_ocorrencia(gen_random_uuid(),b,eq1,atv,d[6],null);
  ctx:=public.zeladoria_limpeza(b);
  assert (select y->>'lider' from jsonb_array_elements(ctx->'ocorrencias') y where y->>'data_original'=d[6]::text)='Pessoa fictícia ZFREQ 4', 'volta ao líder da equipe';
  begin perform public.zeladoria_limpeza_frequencia(r,eq1,atv,d[1]); raise exception 'outro campus'; exception when invalid_parameter_value then null; end;

  -- Supervisão (pastor responsável) consulta e não registra.
  perform set_config('request.jwt.claims',c[3],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  ctx:=public.zeladoria_limpeza_frequencia(b,eq1,atv,d[1]);
  assert not (ctx->>'pode_registrar')::boolean, 'supervisão não registra';
  perform public.zeladoria_limpeza_realizadas(b);
  begin perform public.zeladoria_limpeza_frequencia_registrar(gen_random_uuid(),b,eq1,atv,d[1],jsonb_build_array(jsonb_build_object('pessoa',p[5],'situacao','presente')));
    raise exception 'supervisão registrou'; exception when insufficient_privilege then null; end;

  execute 'reset role';
  assert (select count(*) from genesis_private.escala_designacoes)=esc0, 'sem escala de serviço';
  assert (select count(*) from genesis_private.ministerio_vinculos where pessoa_id=any(p))=0, 'sem vínculo ministerial';
  assert (select count(*) from genesis_private.eventos_auditoria where acao='zeladoria_limpeza_frequencia_registrar' and registro_id=eq1)>=8, 'auditoria';
  assert not has_table_privilege('authenticated','genesis_private.zeladoria_limpeza_frequencias','select'), 'tabela fechada';
  assert not has_function_privilege('authenticated','genesis_private.zeladoria_limpeza_avaliar_sequencia(uuid,uuid,uuid,uuid,date)','execute'), 'função privada';
  assert not has_function_privilege('anon','public.zeladoria_limpeza_frequencia_registrar(uuid,uuid,uuid,uuid,date,jsonb)','execute'), 'anon';
  raise exception 'TESTE_OK A16-17';
end $test$;
rollback;
