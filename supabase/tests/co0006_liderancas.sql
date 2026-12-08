-- CO-0006: designações institucionais (resolvedor comum, principal/compartilhada, organograma e Agenda).
-- Dados fictícios; transação com ROLLBACK.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; fuso text; hoje date; trilha uuid; batismo uuid; connect uuid;
  conta uuid; sessao uuid; pessoa uuid; usuario uuid; pessoas uuid[]:='{}'; usuarios uuid[]:='{}'; claims text[]:='{}';
  tipo uuid; mapa jsonb; lids jsonb; ag jsonb; id1 uuid; id2 uuid; n integer; ok boolean; estado text;
begin
  select campus_id,fuso_iana into strict b,fuso from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  select componente_id into strict trilha from public.componentes_institucionais where codigo='trilha';
  select componente_id into strict batismo from public.componentes_institucionais where codigo='batismo';
  select componente_id into strict connect from public.componentes_institucionais where codigo='connect';
  hoje:=(statement_timestamp() at time zone fuso)::date;
  -- 1 admin Bahia; 2 principal; 3 compartilhada; 4 candidato a principal; 5 Connect líder; 6 Connect auxiliar;
  -- 7 Connect integrante; 8 líder no Rio; 9 designação encerrada; 10 legado sem classe; 11 genesiano sem designação;
  -- 12 designação vigente com vínculo encerrado.
  for i in 1..12 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'co6-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia CO6 '||lpad(i::text,2,'0')) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em)
      values(pessoa,case when i=8 then r else b end,now()-interval '30 days');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,case when i=8 then r else b end,1);
    insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,whatsapp,registrado_por) values(pessoa,'1990-01-01','7598886'||lpad(i::text,4,'0'),usuario);
    pessoas:=array_append(pessoas,pessoa); usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id) values(usuarios[1],'campus',b,'admin_campus',usuarios[1]);
  update genesis_private.vinculos_pessoa_campus set fim_em=now()-interval '1 day',encerrado_por_usuario_id=usuarios[1],motivo_encerramento='encerramento_autorizado'
    where pessoa_id=pessoas[12];
  insert into genesis_private.connect_equipe(campus_id,pessoa_id,papel,autor) values
    (b,pessoas[5],'lider',usuarios[1]),(b,pessoas[6],'auxiliar',usuarios[1]),(b,pessoas[7],'integrante',usuarios[1]);
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor,inicio_em,fim_em,encerrado_por) values
    (r,trilha,pessoas[8],usuarios[1],now()-interval '5 days',null,null),
    (b,trilha,pessoas[9],usuarios[1],now()-interval '10 days',now()-interval '2 days',usuarios[1]),
    (b,batismo,pessoas[10],usuarios[1],now()-interval '5 days',null,null),
    (b,trilha,pessoas[12],usuarios[1],now()-interval '5 days',null,null);
  insert into genesis_private.agenda_tipos(campus_id,nome) values(b,'Tipo fictício CO6') returning tipo_id into tipo;
  insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,fuso,frequencia,estado,visibilidade,autor)
    values(b,tipo,'Reunião fictícia CO6 lideranças','','presencial',hoje+time '10:00',hoje+time '11:00',fuso,'unica','confirmada','liderancas',usuarios[1]);

  execute 'set local role authenticated';
  -- Designações pelo admin do campus (Gestão).
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  id1:=public.ministerio_lideranca_definir(gen_random_uuid(),b,trilha,pessoas[2],true,'principal');
  perform public.ministerio_lideranca_definir(gen_random_uuid(),b,trilha,pessoas[3],true,'compartilhada');
  -- Segundo principal recusado (índice parcial).
  ok:=false; begin perform public.ministerio_lideranca_definir(gen_random_uuid(),b,trilha,pessoas[4],true,'principal');
  exception when unique_violation then ok:=true; end; assert ok, 'segundo principal recusado';
  -- Mesma classe: já ativa. Classe inválida: recusada. Autodesignação: recusada.
  ok:=false; begin perform public.ministerio_lideranca_definir(gen_random_uuid(),b,trilha,pessoas[2],true,'principal');
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'mesma classe recusada';
  ok:=false; begin perform public.ministerio_lideranca_definir(gen_random_uuid(),b,trilha,pessoas[4],true,'chefe');
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'classe inválida';
  ok:=false; begin perform public.ministerio_lideranca_definir(gen_random_uuid(),b,trilha,pessoas[1],true,'compartilhada');
  exception when insufficient_privilege then ok:=true; end; assert ok, 'autodesignação recusada';
  -- Pessoa sem vínculo ativo no campus: recusada.
  ok:=false; begin perform public.ministerio_lideranca_definir(gen_random_uuid(),b,batismo,pessoas[8],true,'compartilhada');
  exception when insufficient_privilege then ok:=true; end; assert ok, 'outro campus recusado';
  -- Chamada compatível de 5 argumentos (como cursos.js): designação legada sem classe.
  perform public.ministerio_lideranca_definir(op=>gen_random_uuid(),campus=>b,componente=>batismo,pessoa=>pessoas[11],ativo=>true);
  perform public.ministerio_lideranca_definir(op=>gen_random_uuid(),campus=>b,componente=>batismo,pessoa=>pessoas[11],ativo=>false);
  -- Reclassificação: principal → compartilhada encerra e reabre; depois o candidato assume como principal.
  id2:=public.ministerio_lideranca_definir(gen_random_uuid(),b,trilha,pessoas[2],true,'compartilhada');
  assert id2<>id1, 'nova designação na reclassificação';
  perform public.ministerio_lideranca_definir(gen_random_uuid(),b,trilha,pessoas[4],true,'principal');
  -- Idempotência por operação.
  conta:=gen_random_uuid();
  id1:=public.ministerio_lideranca_definir(conta,b,trilha,pessoas[4],false);
  assert public.ministerio_lideranca_definir(conta,b,trilha,pessoas[4],false)=id1, 'repetição idempotente';
  perform public.ministerio_lideranca_definir(gen_random_uuid(),b,trilha,pessoas[4],true,'principal');
  mapa:=public.mapa_institucional(b);
  -- Sem permissão de designação.
  perform set_config('request.jwt.claims',claims[11],true);
  ok:=false; begin perform public.ministerio_lideranca_definir(gen_random_uuid(),b,trilha,pessoas[3],false);
  exception when insufficient_privilege then ok:=true; end; assert ok, 'genesiano sem competência recusado';
  execute 'reset role';

  -- Histórico: nada apagado, vigências coerentes.
  assert (select count(*) from genesis_private.ministerio_liderancas where campus_id=b and componente_id=trilha and pessoa_id=pessoas[2])=2, 'histórico da reclassificação';
  assert (select count(*) from genesis_private.ministerio_liderancas where campus_id=b and componente_id=trilha and pessoa_id=pessoas[4])=2, 'histórico do encerramento';
  assert (select count(*) from genesis_private.ministerio_liderancas where campus_id=b and componente_id=trilha and fim_em is null and classe='principal')=1, 'um principal vigente';
  assert (select classe from genesis_private.ministerio_liderancas where pessoa_id=pessoas[10]) is null, 'legado sem classe preservado';
  assert (select count(*) from genesis_private.eventos_auditoria a where a.acao='ministerio_lideranca_definir'
    and a.ator_usuario_id=usuarios[1] and a.campus_id=b)=8, 'auditoria';
  -- Inserção direta concorrente de segundo principal também é barrada pelo índice.
  ok:=false; begin insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor,classe) values(b,trilha,pessoas[3],usuarios[1],'principal');
  exception when unique_violation then ok:=true; end; assert ok, 'índice principal';

  -- Organograma.
  select c->'liderancas' into lids from jsonb_array_elements(mapa->'eixos') e, jsonb_array_elements(e->'componentes') c where (c->>'componente_id')::uuid=trilha;
  assert lids=jsonb_build_array(
    jsonb_build_object('nome','Pessoa fictícia CO6 04','classe','principal'),
    jsonb_build_object('nome','Pessoa fictícia CO6 02','classe','compartilhada'),
    jsonb_build_object('nome','Pessoa fictícia CO6 03','classe','compartilhada')), 'organograma trilha: '||lids::text;
  select c->'liderancas' into lids from jsonb_array_elements(mapa->'eixos') e, jsonb_array_elements(e->'componentes') c where (c->>'componente_id')::uuid=connect;
  assert lids=jsonb_build_array(jsonb_build_object('nome','Pessoa fictícia CO6 05','classe',null)), 'organograma connect: '||lids::text;
  select c->'liderancas' into lids from jsonb_array_elements(mapa->'eixos') e, jsonb_array_elements(e->'componentes') c where (c->>'componente_id')::uuid=batismo;
  assert lids=jsonb_build_array(jsonb_build_object('nome','Pessoa fictícia CO6 10','classe',null)), 'organograma batismo: '||lids::text;
  assert (select count(*) from jsonb_array_elements(mapa->'eixos') e, jsonb_array_elements(e->'componentes') c)=27, '27 componentes ativos (Worship Vocal e Instrumental, Dança e Teatro; legado fora)';
  assert (select count(distinct c->>'componente_id') from jsonb_array_elements(mapa->'eixos') e, jsonb_array_elements(e->'componentes') c)=27, 'IDs únicos';
  assert jsonb_array_length(mapa->'eixos')=6, '6 eixos';
  assert mapa::text not like '%CO6 09%' and mapa::text not like '%CO6 12%' and mapa::text not like '%CO6 06%'
    and mapa::text not like '%CO6 07%' and mapa::text not like '%CO6 08%', 'organograma sem encerrados, operacionais, integrantes ou outro campus';

  -- Agenda "Somente lideranças": positivos 2,3,4,5,10; negativos 6,7,8,9,11,12; 8 positivo no Rio; modo Genesiano negativo.
  foreach n in array array[2,3,4,5,6,7,8,9,10,11,12] loop
    execute 'set local role authenticated';
    perform set_config('request.jwt.claims',claims[n],true);
    -- Sem elegibilidade ao Modo Gestão a sessão permanece Genesiana.
    begin perform public.alternar_modo_sessao(gen_random_uuid(),false); exception when insufficient_privilege then null; end;
    execute 'reset role';
    assert genesis_private.agenda_lideranca_campus(b)=(n in (2,3,4,5,10)), 'agenda lideranca pessoa '||n;
    if n=8 then assert genesis_private.agenda_lideranca_campus(r), 'líder do Rio no Rio'; end if;
    if n in (2,5,7,11) then
      execute 'set local role authenticated';
      ag:=public.agenda_consultar(b,hoje-1,hoje+1);
      execute 'reset role';
      assert (ag::text like '%Reunião fictícia CO6 lideranças%')=(n in (2,5)), 'agenda_consultar pessoa '||n;
    end if;
  end loop;
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),true);
  execute 'reset role';
  assert not genesis_private.agenda_lideranca_campus(b), 'modo Genesiano não lista lideranças';
  -- Encerrar remove o acesso.
  update genesis_private.ministerio_liderancas set fim_em=statement_timestamp() where pessoa_id=pessoas[3] and fim_em is null;
  update genesis_private.connect_equipe set fim_em=statement_timestamp() where pessoa_id=pessoas[5] and fim_em is null;
  foreach n in array array[3,5] loop
    execute 'set local role authenticated';
    perform set_config('request.jwt.claims',claims[n],true);
    -- Sem elegibilidade ao Modo Gestão a sessão permanece Genesiana.
    begin perform public.alternar_modo_sessao(gen_random_uuid(),false); exception when insufficient_privilege then null; end;
    execute 'reset role';
    assert not genesis_private.agenda_lideranca_campus(b), 'revogação remove acesso pessoa '||n;
  end loop;
  -- Elegibilidade ao Modo Gestão: líder ministerial sim; designação encerrada, vínculo encerrado e sem designação não.
  foreach n in array array[4,9,11,12] loop
    perform set_config('request.jwt.claims',claims[n],true);
    assert (genesis_private.sessao_elegivel_para_modo() is not null)=(n=4), 'elegibilidade ao modo pessoa '||n;
  end loop;
  -- Permissões: anon e authenticated não executam o resolvedor; anon não designa.
  assert not has_function_privilege('anon','public.ministerio_lideranca_definir(uuid,uuid,uuid,uuid,boolean,text)','execute'), 'anon sem designar';
  assert not has_function_privilege('authenticated','genesis_private.designacoes_vigentes(uuid)','execute'), 'resolvedor privado';
  assert not has_function_privilege('anon','genesis_private.lideranca_componente_vigente(uuid,uuid,uuid)','execute'), 'resolvedor privado anon';
end
$test$;
select 'co0006_liderancas ok' as resultado;
rollback;