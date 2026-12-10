-- Worship B5b · ensaios (A10 §§14–15 e 17; deliberação 8; W16–W17). Dados fictícios; ROLLBACK.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; fuso text; hoje date; vocal uuid; instr uuid; tipo uuid; termo uuid; e1 uuid;
  conta uuid; sessao uuid; pessoa uuid; usuario uuid; pessoas uuid[]:='{}'; us uuid[]:='{}'; claims text[]:='{}';
  f_voz uuid; f_cond uuid; f_tec uuid; ocA uuid; ocU uuid; dA date; dU date; agora timestamp;
  enJ uuid; enR uuid; enP uuid; enQ uuid; enC uuid; ativ uuid; j jsonb; ok boolean; opx uuid; n int;
  ini text; fim text;
begin
  select campus_id,fuso_iana into strict b,fuso from public.campus where codigo='bahia';
  agora:=(statement_timestamp() at time zone fuso); hoje:=agora::date; dA:=hoje+3;
  select componente_id into strict vocal from public.componentes_institucionais where codigo='worship_vocal';
  select componente_id into strict instr from public.componentes_institucionais where codigo='worship_instrumental';
  insert into genesis_private.termos_lgpd(versao,idioma,conteudo,publicado_em,finalidade)
    values('teste-wb5b-'||gen_random_uuid(),'pt','Texto fictício de teste do Termo do Genesiano.',now(),'genesiano') returning termo_id into termo;
  -- 1 admin; 2 líder Vocal; 3 líder Instrumental; 4 Condutor; 5 Vocal e Instrumental no mesmo culto; 6 Instrumental escalado;
  -- 7 Genesiano sem papel; 8 Instrumental vinculado e não escalado.
  for i in 1..8 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'wb5b-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia WB5B '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,b,now()-interval '30 days');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,b,1);
    insert into genesis_private.batismos(pessoa_id,data_batismo,igreja,forma,reconhecido_por_usuario_id,campus_contexto_id)
      values(pessoa,'2010-01-01','Igreja fictícia','imersao',usuario,b);
    insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,registrado_por) values(pessoa,'1990-01-01',usuario);
    insert into genesis_private.aceites_lgpd(pessoa_id,termo_id,aceito_por_pessoa_id,qualidade_aceitante,forma,aceito_em,registrado_por_usuario_id)
      values(pessoa,termo,pessoa,'propria_pessoa','digital',now()-interval '1 minute',usuario);
    insert into genesis_private.trilha_excecoes(campus_id,pessoa_id,tipo,justificativa,concedida_por) values
      (b,pessoa,'trilha','Excepcionalidade fictícia de teste',usuario),(b,pessoa,'gabinete','Excepcionalidade fictícia de teste',usuario);
    pessoas:=array_append(pessoas,pessoa); us:=array_append(us,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id) values(us[1],'campus',b,'admin_campus',us[1]);
  -- Isolamento: o Homologa pode ter liderança principal real vigente; encerrada só nesta transação (ROLLBACK desfaz).
  update genesis_private.ministerio_liderancas set fim_em=statement_timestamp() where campus_id=b and componente_id in (vocal,instr) and fim_em is null;
  -- Idem para vínculos preexistentes (cenário piloto fictício do Homologa): a contagem de convocados considera só os do teste.
  update genesis_private.ministerio_vinculos set fim_em=statement_timestamp(),encerrado_por=us[1],motivo_encerramento='Isolamento do teste fictício' where campus_id=b and componente_id in (vocal,instr) and fim_em is null;
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor,classe) values
    (b,vocal,pessoas[2],us[1],'principal'),(b,instr,pessoas[3],us[1],'principal');
  insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(vocal,'Voz fictícia WB5B') returning funcao_id into f_voz;
  insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(vocal,'Condutor do Culto') returning funcao_id into f_cond;
  insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(instr,'Teclado fictício WB5B') returning funcao_id into f_tec;
  insert into genesis_private.igrejas_espacos(campus_id,nome) values(b,'Sala fictícia WB5B') returning espaco_id into e1;
  insert into genesis_private.agenda_tipos(campus_id,nome) values(b,'Tipo fictício WB5B') returning tipo_id into tipo;
  insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,fuso,frequencia,estado,visibilidade,autor) values
    (b,tipo,'Culto fictício WB5B A','','presencial',dA+time '19:00',dA+time '21:00',fuso,'unica','confirmada','campus',us[1]),
    (b,tipo,'Culto fictício WB5B U','','presencial',dA+time '09:00',dA+time '11:00',fuso,'unica','confirmada','campus',us[1]);

  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  select (x->>'id')::uuid into strict ocA from jsonb_array_elements(public.agenda_consultar(b,dA,dA)->'ocorrencias') x where x->>'titulo'='Culto fictício WB5B A';
  select (x->>'id')::uuid into strict ocU from jsonb_array_elements(public.agenda_consultar(b,dA,dA)->'ocorrencias') x where x->>'titulo'='Culto fictício WB5B U';
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  for i in 4..5 loop perform public.ministerio_vinculo_definir(gen_random_uuid(),b,vocal,pessoas[i],true,true,true); end loop;
  perform public.ministerio_funcao_atribuir(gen_random_uuid(),b,vocal,pessoas[4],f_cond,true);
  perform public.ministerio_funcao_atribuir(gen_random_uuid(),b,vocal,pessoas[5],f_voz,true);
  perform public.escala_designar(gen_random_uuid(),b,ocA,dA,vocal,f_cond,pessoas[4]);
  perform public.escala_designar(gen_random_uuid(),b,ocA,dA,vocal,f_voz,pessoas[5]);
  perform public.escala_publicar(gen_random_uuid(),b,ocA,dA,vocal);
  perform set_config('request.jwt.claims',claims[3],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  foreach pessoa in array array[pessoas[5],pessoas[6],pessoas[8]] loop
    perform public.ministerio_vinculo_definir(gen_random_uuid(),b,instr,pessoa,true,true,true);
    perform public.ministerio_funcao_atribuir(gen_random_uuid(),b,instr,pessoa,f_tec,true);
  end loop;
  perform public.escala_designar(gen_random_uuid(),b,ocA,dA,instr,f_tec,pessoas[5]);
  perform public.escala_designar(gen_random_uuid(),b,ocA,dA,instr,f_tec,pessoas[6]);
  perform public.escala_publicar(gen_random_uuid(),b,ocA,dA,instr);

  -- W16: líder Vocal cadastra ensaio conjunto do culto, já homologado: um evento interno na Agenda e uma reserva.
  perform set_config('request.jwt.claims',claims[2],true);
  ini:=to_char(dA-1,'YYYY-MM-DD')||'T19:00'; fim:=to_char(dA-1,'YYYY-MM-DD')||'T21:00';
  opx:=gen_random_uuid();
  enJ:=public.ensaio_salvar(opx,b,jsonb_build_object('componentes',jsonb_build_array('worship_vocal','worship_instrumental'),'culto_ocorrencia',ocA,'culto_dia',dA,
    'inicio',ini,'fim',fim,'espaco_id',e1,'observacoes','Observação fictícia'));
  assert public.ensaio_salvar(opx,b,jsonb_build_object('componentes',jsonb_build_array('worship_vocal','worship_instrumental'),'culto_ocorrencia',ocA,'culto_dia',dA,
    'inicio',ini,'fim',fim,'espaco_id',e1,'observacoes','Observação fictícia'))=enJ, 'idempotente';
  execute 'reset role';
  select atividade_id into strict ativ from genesis_private.ensaios where ensaio_id=enJ and estado='homologado';
  assert (select visibilidade='liderancas' and estado='confirmada' and titulo='Ensaio · Worship conjunto' from genesis_private.agenda_atividades where atividade_id=ativ), 'atividade interna';
  assert (select count(*) from genesis_private.agenda_reservas where origem_id=ativ and liberado_em is null and ocorrencia_id=md5('agenda:'||ativ||':'||(dA-1))::uuid)=1, 'uma reserva';
  assert (select count(*) from genesis_private.ensaio_convocados(enJ))=3, 'convocação deduplicada';
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true);
  assert exists(select 1 from jsonb_array_elements(public.agenda_consultar(b,dA-1,dA-1)->'ocorrencias') x where x->>'titulo'='Ensaio · Worship conjunto' and x->>'visibilidade'='liderancas'), 'na Agenda';
  assert public.agenda_publica(dA-1,dA-1)::text not like '%Ensaio · Worship conjunto%', 'fora da agenda pública';

  -- Reserva concorrente no mesmo espaço e horário é recusada; validações de data e recorrência.
  perform set_config('request.jwt.claims',claims[3],true);
  ok:=false; begin perform public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('worship_instrumental'),'inicio',ini,'fim',fim,'espaco_id',e1));
  exception when exclusion_violation then ok:=true; end; assert ok, 'conflito de reserva';
  ok:=false; begin perform public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('worship_instrumental'),'culto_ocorrencia',ocA,'culto_dia',dA,
    'inicio',ini,'fim',fim,'frequencia','semanal','limite_dia',dA+14));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'culto só com ensaio único';
  ok:=false; begin perform public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('worship_instrumental'),'inicio',ini,'fim',fim,
    'frequencia','semanal','limite_dia',dA+200));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'até 26 semanas';
  ok:=false; begin perform public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('worship_instrumental'),
    'inicio',to_char(hoje-1,'YYYY-MM-DD')||'T08:00','fim',to_char(hoje-1,'YYYY-MM-DD')||'T09:00'));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'ensaio futuro';
  ok:=false; begin perform public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('worship_instrumental'),'culto_ocorrencia',ocA,'culto_dia',dA,
    'inicio',to_char(dA,'YYYY-MM-DD')||'T20:00','fim',to_char(dA,'YYYY-MM-DD')||'T21:00'));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'antes do culto';
  -- Ensaio recorrente do Instrumental, sem culto: três sextas (ou o dia escolhido) com reserva por data.
  enR:=public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('worship_instrumental'),'titulo','Instrumental semanal fictício',
    'inicio',to_char(hoje+2,'YYYY-MM-DD')||'T08:00','fim',to_char(hoje+2,'YYYY-MM-DD')||'T10:00','frequencia','semanal','limite_dia',hoje+16,'espaco_id',e1));
  execute 'reset role';
  assert (select count(*) from genesis_private.agenda_reservas r join genesis_private.ensaios e on e.atividade_id=r.origem_id where e.ensaio_id=enR)=3, 'três reservas';
  assert (select count(*) from genesis_private.ensaio_convocados(enR))=3, 'convocação por vínculo';
  execute 'set local role authenticated';
  -- Líder Instrumental não pode cadastrar ensaio só do Vocal.
  ok:=false; begin perform public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('worship_vocal'),'inicio',ini,'fim',fim));
  exception when insufficient_privilege then ok:=true; end; assert ok, 'Instrumental não cadastra só Vocal';

  -- Condutor (Modo Genesiano) propõe o ensaio do próprio culto; a liderança Vocal homologa. Instrumental não homologa.
  perform set_config('request.jwt.claims',claims[4],true);
  ok:=false; begin perform public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('worship_vocal'),'culto_ocorrencia',ocU,'culto_dia',dA,
    'inicio',to_char(dA-1,'YYYY-MM-DD')||'T15:00','fim',to_char(dA-1,'YYYY-MM-DD')||'T16:00'));
  exception when insufficient_privilege then ok:=true; end; assert ok, 'Condutor só no próprio culto';
  ok:=false; begin perform public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('worship_instrumental'),'culto_ocorrencia',ocA,'culto_dia',dA,
    'inicio',to_char(dA-1,'YYYY-MM-DD')||'T15:00','fim',to_char(dA-1,'YYYY-MM-DD')||'T16:00'));
  exception when insufficient_privilege then ok:=true; end; assert ok, 'Condutor propõe com o Vocal';
  enP:=public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('worship_vocal'),'culto_ocorrencia',ocA,'culto_dia',dA,
    'inicio',to_char(dA-1,'YYYY-MM-DD')||'T15:00','fim',to_char(dA-1,'YYYY-MM-DD')||'T16:00','espaco_id',e1));
  enQ:=public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('worship_vocal'),'culto_ocorrencia',ocA,'culto_dia',dA,
    'inicio',to_char(dA-1,'YYYY-MM-DD')||'T13:00','fim',to_char(dA-1,'YYYY-MM-DD')||'T14:00'));
  enC:=public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('worship_vocal'),'culto_ocorrencia',ocA,'culto_dia',dA,
    'inicio',to_char(dA-1,'YYYY-MM-DD')||'T11:00','fim',to_char(dA-1,'YYYY-MM-DD')||'T12:00'));
  execute 'reset role';
  assert (select estado='proposto' and atividade_id is null from genesis_private.ensaios where ensaio_id=enP), 'proposta sem Agenda';
  execute 'set local role authenticated';
  perform public.ensaio_cancelar(gen_random_uuid(),enC,'Proposta fictícia retirada');
  perform set_config('request.jwt.claims',claims[3],true);
  ok:=false; begin perform public.ensaio_homologar(gen_random_uuid(),enP,true);
  exception when insufficient_privilege then ok:=true; end; assert ok, 'Instrumental não homologa';
  perform set_config('request.jwt.claims',claims[2],true);
  j:=public.ensaios_painel(b);
  assert (j->>'pode_homologar')::boolean and exists(select 1 from jsonb_array_elements(j->'ensaios') x where (x->>'ensaio_id')::uuid=enP and (x->>'pode_homologar')::boolean), 'painel com proposta';
  perform public.ensaio_homologar(gen_random_uuid(),enP,true);
  ok:=false; begin perform public.ensaio_homologar(gen_random_uuid(),enQ,false,'');
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'recusa com motivo';
  perform public.ensaio_homologar(gen_random_uuid(),enQ,false,'Horário fictício indisponível');
  execute 'reset role';
  assert (select estado='homologado' and atividade_id is not null from genesis_private.ensaios where ensaio_id=enP), 'homologado';
  assert (select estado from genesis_private.ensaios where ensaio_id=enQ)='recusado' and (select estado from genesis_private.ensaios where ensaio_id=enC)='cancelado', 'recusa e retirada';
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[4],true);
  assert exists(select 1 from jsonb_array_elements(public.meus_ensaios()) x where (x->>'ensaio_id')::uuid=enQ and x->>'estado'='recusado' and x->>'motivo'='Horário fictício indisponível'), 'Condutor vê a recusa';

  -- W17: área pessoal com todas as datas convocadas; justificativa antecipada; terceiro sem acesso.
  perform set_config('request.jwt.claims',claims[5],true);
  j:=public.meus_ensaios();
  assert jsonb_array_length(j)=5, 'meus ensaios: '||jsonb_array_length(j);
  assert exists(select 1 from jsonb_array_elements(j) x where (x->>'ensaio_id')::uuid=enJ and x#>>'{culto,id}'=ocA::text and x->>'local'='Sala fictícia WB5B'), 'culto e local';
  ok:=false; begin perform public.ensaio_justificar(gen_random_uuid(),enJ,dA-1,'ab');
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'justificativa curta';
  perform public.ensaio_justificar(gen_random_uuid(),enJ,dA-1,'Compromisso fictício de trabalho');
  ok:=false; begin perform public.ensaio_justificar(gen_random_uuid(),enJ,dA,'Data fictícia sem ensaio');
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'só datas do ensaio';
  perform set_config('request.jwt.claims',claims[7],true);
  ok:=false; begin perform public.ensaio_justificar(gen_random_uuid(),enJ,dA-1,'Terceiro fictício');
  exception when insufficient_privilege then ok:=true; end; assert ok, 'terceiro não justifica';
  ok:=false; begin perform public.ensaios_painel(b);
  exception when insufficient_privilege then ok:=true; end; assert ok, 'terceiro sem painel';
  assert jsonb_array_length(public.meus_ensaios())=0, 'terceiro sem ensaios';
  -- A ausência justificada não mexe na escala.
  execute 'reset role';
  assert (select count(*) from genesis_private.escala_designacoes where ocorrencia_id=ocA and pessoa_id=pessoas[5] and removida_em is null)=2, 'escala intacta';
  -- Presença só a partir do dia do ensaio (simula o ensaio recorrente já começado).
  update genesis_private.ensaios set inicio_local=inicio_local-interval '2 days',fim_local=fim_local-interval '2 days' where ensaio_id=enR;
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[3],true);
  ok:=false; begin perform public.ensaio_presenca(gen_random_uuid(),enR,hoje+7,pessoas[6],'presente');
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'presença não antecipa';
  perform public.ensaio_presenca(gen_random_uuid(),enR,hoje,pessoas[6],'ausente');
  perform set_config('request.jwt.claims',claims[5],true);
  ok:=false; begin perform public.ensaio_presenca(gen_random_uuid(),enR,hoje,pessoas[6],'presente');
  exception when insufficient_privilege then ok:=true; end; assert ok, 'integrante não registra presença';
  perform set_config('request.jwt.claims',claims[3],true);
  j:=public.ensaios_painel(b);
  assert exists(select 1 from jsonb_array_elements(j->'ensaios') x, jsonb_array_elements(x->'datas') d, jsonb_array_elements(d->'pessoas') p
    where (x->>'ensaio_id')::uuid=enR and (d->>'dia')::date=hoje and p->>'presenca'='ausente'), 'painel com ausência';
  assert exists(select 1 from jsonb_array_elements(j->'ensaios') x, jsonb_array_elements(x->'datas') d, jsonb_array_elements(d->'pessoas') p
    where (x->>'ensaio_id')::uuid=enJ and p->>'justificativa'='Compromisso fictício de trabalho'), 'líder vê justificativa do ensaio conjunto';

  -- Cancelamento libera a Agenda e o espaço; outro ensaio pode ocupar o horário.
  perform set_config('request.jwt.claims',claims[7],true);
  ok:=false; begin perform public.ensaio_cancelar(gen_random_uuid(),enJ,'Terceiro fictício');
  exception when insufficient_privilege then ok:=true; end; assert ok, 'terceiro não cancela';
  perform set_config('request.jwt.claims',claims[3],true);
  perform public.ensaio_cancelar(gen_random_uuid(),enJ,'Cancelamento fictício');
  execute 'reset role';
  assert (select estado from genesis_private.agenda_atividades where atividade_id=ativ)='cancelada'
    and not exists(select 1 from genesis_private.agenda_reservas where origem_id=ativ and liberado_em is null), 'Agenda e reserva liberadas';
  execute 'set local role authenticated';
  perform public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('worship_instrumental'),'inicio',ini,'fim',fim,'espaco_id',e1));
  ok:=false; begin perform public.ensaio_cancelar(gen_random_uuid(),enJ,'Repetido fictício');
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'já encerrado';

  execute 'reset role';
  select count(*) into n from genesis_private.eventos_auditoria where acao like 'ensaio%' and ator_usuario_id=any(us);
  assert n=12, 'auditoria: '||n;
  assert not has_function_privilege('anon','public.ensaio_salvar(uuid,uuid,jsonb)','execute')
    and not has_function_privilege('anon','public.meus_ensaios()','execute')
    and not has_function_privilege('authenticated','genesis_private.ensaio_materializar(uuid)','execute')
    and not has_function_privilege('authenticated','genesis_private.ensaio_convocados(uuid)','execute')
    and not has_table_privilege('authenticated','genesis_private.ensaios','select')
    and not has_table_privilege('authenticated','genesis_private.ensaio_frequencia','select'), 'permissões';
  raise notice 'worship_b5b_ensaios: OK';
end $test$;
rollback;
