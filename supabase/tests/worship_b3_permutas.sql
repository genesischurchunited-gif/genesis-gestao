-- Worship B3 · permutas (A09 §14; W11). Dados fictícios; ROLLBACK.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; fuso text; hoje date; vocal uuid; instr uuid; legado uuid; tipo uuid; termo uuid;
  conta uuid; sessao uuid; pessoa uuid; usuario uuid; pessoas uuid[]:='{}'; us uuid[]:='{}'; claims text[]:='{}';
  f_voz uuid; f_teclado uuid; ocA uuid; ocB uuid; ocC uuid; dA date; dC date;
  dA5 uuid; dC4 uuid; dB9 uuid; dI4 uuid; pm1 uuid; pm2 uuid; pm3 uuid; dC5 uuid; j jsonb; ok boolean; opx uuid; msg text; exc uuid;
begin
  select campus_id,fuso_iana into strict b,fuso from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  hoje:=(statement_timestamp() at time zone fuso)::date; dA:=hoje+1; dC:=hoje+2;
  select componente_id into strict vocal from public.componentes_institucionais where codigo='worship_vocal';
  select componente_id into strict instr from public.componentes_institucionais where codigo='worship_instrumental';
  select componente_id into strict legado from public.componentes_institucionais where codigo='worship';
  insert into genesis_private.termos_lgpd(versao,idioma,conteudo,publicado_em,finalidade)
    values('teste-wb3-'||gen_random_uuid(),'pt','Texto fictício de teste do Termo do Genesiano.',now(),'genesiano') returning termo_id into termo;
  -- 1 admin; 2 líder Vocal; 3 líder Instrumental; 4 elegível nos dois; 5 elegível Vocal; 6 elegível Vocal com indisponibilidade;
  -- 7 Genesiano sem papel; 8 menor; 9 elegível Vocal.
  for i in 1..9 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'wb3-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia WB3 '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,b,now()-interval '30 days');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,b,1);
    insert into genesis_private.batismos(pessoa_id,data_batismo,igreja,forma,reconhecido_por_usuario_id,campus_contexto_id)
      values(pessoa,'2010-01-01','Igreja fictícia','imersao',usuario,b);
    insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,registrado_por)
      values(pessoa,case when i=8 then current_date-interval '15 years' else '1990-01-01' end,usuario);
    if i in (4,5,6,8,9) then
      insert into genesis_private.aceites_lgpd(pessoa_id,termo_id,aceito_por_pessoa_id,qualidade_aceitante,forma,aceito_em,registrado_por_usuario_id)
        values(pessoa,termo,pessoa,'propria_pessoa','digital',now()-interval '1 minute',usuario);
      insert into genesis_private.trilha_excecoes(campus_id,pessoa_id,tipo,justificativa,concedida_por) values
        (b,pessoa,'trilha','Excepcionalidade fictícia de teste',usuario),(b,pessoa,'gabinete','Excepcionalidade fictícia de teste',usuario);
    end if;
    pessoas:=array_append(pessoas,pessoa); us:=array_append(us,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id) values(us[1],'campus',b,'admin_campus',us[1]);
  -- Isolamento: o Homologa pode ter liderança principal real vigente; encerrada só nesta transação (ROLLBACK desfaz).
  update genesis_private.ministerio_liderancas set fim_em=statement_timestamp() where campus_id=b and componente_id in (vocal,instr) and fim_em is null;
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor,classe) values
    (b,vocal,pessoas[2],us[1],'principal'),(b,instr,pessoas[3],us[1],'principal');
  insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(vocal,'Voz fictícia WB3') returning funcao_id into f_voz;
  insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(instr,'Teclado fictício WB3') returning funcao_id into f_teclado;
  insert into genesis_private.disponibilidade_ministerial(pessoa_id,campus_id,tipo,inicio,fim)
    values(pessoas[6],b,'indisponivel',dA+time '18:00',dA+time '23:00');
  insert into genesis_private.agenda_tipos(campus_id,nome) values(b,'Tipo fictício WB3') returning tipo_id into tipo;
  insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,fuso,frequencia,estado,visibilidade,autor) values
    (b,tipo,'Culto fictício WB3 A','','presencial',dA+time '19:00',dA+time '21:00',fuso,'unica','confirmada','campus',us[1]),
    (b,tipo,'Culto fictício WB3 B','','presencial',dA+time '20:00',dA+time '22:00',fuso,'unica','confirmada','campus',us[1]),
    (b,tipo,'Culto fictício WB3 C','','presencial',dC+time '19:00',dC+time '21:00',fuso,'unica','confirmada','campus',us[1]);

  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  select (x->>'id')::uuid into strict ocA from jsonb_array_elements(public.agenda_consultar(b,dA,dA)->'ocorrencias') x where x->>'titulo'='Culto fictício WB3 A';
  select (x->>'id')::uuid into strict ocB from jsonb_array_elements(public.agenda_consultar(b,dA,dA)->'ocorrencias') x where x->>'titulo'='Culto fictício WB3 B';
  select (x->>'id')::uuid into strict ocC from jsonb_array_elements(public.agenda_consultar(b,dC,dC)->'ocorrencias') x where x->>'titulo'='Culto fictício WB3 C';

  -- Vínculos e funções pelo B1 (líder de cada ministério).
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  foreach pessoa in array array[pessoas[4],pessoas[5],pessoas[6],pessoas[8],pessoas[9]] loop
    perform public.ministerio_vinculo_definir(gen_random_uuid(),b,vocal,pessoa,true,true,true);
    perform public.ministerio_funcao_atribuir(gen_random_uuid(),b,vocal,pessoa,f_voz,true);
  end loop;
  perform set_config('request.jwt.claims',claims[3],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  perform public.ministerio_vinculo_definir(gen_random_uuid(),b,instr,pessoas[4],true,true,true);
  perform public.ministerio_funcao_atribuir(gen_random_uuid(),b,instr,pessoas[4],f_teclado,true);
  execute 'reset role';
  execute 'set local role authenticated';

  -- Escalas publicadas: 4 Vocal em C e teclado em A; 5 Vocal em A; 9 Vocal em B (B sobrepõe A).
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  dC4:=public.escala_designar(gen_random_uuid(),b,ocC,dC,vocal,f_voz,pessoas[4]);
  dA5:=public.escala_designar(gen_random_uuid(),b,ocA,dA,vocal,f_voz,pessoas[5]);
  dB9:=public.escala_designar(gen_random_uuid(),b,ocB,dA,vocal,f_voz,pessoas[9]);
  perform public.escala_publicar(gen_random_uuid(),b,ocA,dA,vocal);
  perform public.escala_publicar(gen_random_uuid(),b,ocB,dA,vocal);
  perform public.escala_publicar(gen_random_uuid(),b,ocC,dC,vocal);
  perform set_config('request.jwt.claims',claims[3],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  dI4:=public.escala_designar(gen_random_uuid(),b,ocA,dA,instr,f_teclado,pessoas[4]);
  perform public.escala_publicar(gen_random_uuid(),b,ocA,dA,instr);

  -- Opções já validadas nos dois sentidos: B fica fora (o teclado de 4 em A conflita); A entra (mesmo culto, outra função).
  perform set_config('request.jwt.claims',claims[4],true);
  j:=public.escala_permuta_opcoes(dC4);
  assert jsonb_array_length(j)=1 and (j->0->>'designacao_id')::uuid=dA5, 'opções: '||j::text;
  ok:=false; begin perform public.escala_permuta_opcoes(dA5);
  exception when insufficient_privilege then ok:=true; end; assert ok, 'opções só da própria designação';
  -- Solicitação; idempotência; duplicidade; conflito recusado com rótulo.
  opx:=gen_random_uuid();
  pm1:=public.escala_permuta_solicitar(opx,dC4,dA5);
  assert public.escala_permuta_solicitar(opx,dC4,dA5)=pm1, 'idempotente';
  ok:=false; begin perform public.escala_permuta_solicitar(gen_random_uuid(),dC4,dA5);
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'pendente duplicada';
  msg:=null; begin perform public.escala_permuta_solicitar(gen_random_uuid(),dC4,dB9);
  exception when invalid_parameter_value then msg:=sqlerrm; end;
  assert msg like 'Permuta não permitida para você: Conflito de horário%', 'conflito: '||coalesce(msg,'nenhum');
  ok:=false; begin perform public.escala_permuta_solicitar(gen_random_uuid(),dI4,dA5);
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'outro sem vínculo no Instrumental: recusado';
  -- Outra solicitação pendente sobre a mesma designação de 5 (será invalidada).
  perform set_config('request.jwt.claims',claims[9],true);
  pm2:=public.escala_permuta_solicitar(gen_random_uuid(),dB9,dA5);
  -- Original preservada até a efetivação; só o destinatário responde.
  perform set_config('request.jwt.claims',claims[4],true);
  assert exists(select 1 from jsonb_array_elements(public.minha_escala()) x where x->>'titulo' like '%WB3 C%'), 'original preservada';
  ok:=false; begin perform public.escala_permuta_responder(gen_random_uuid(),pm1,true);
  exception when insufficient_privilege then ok:=true; end; assert ok, 'solicitante não responde';
  perform set_config('request.jwt.claims',claims[7],true);
  ok:=false; begin perform public.escala_permuta_responder(gen_random_uuid(),pm1,true);
  exception when insufficient_privilege then ok:=true; end; assert ok, 'terceiro não responde';
  assert jsonb_array_length(public.minhas_permutas())=0, 'terceiro sem permutas';
  -- Destinatário vê as recebidas e aceita: troca atômica, sem aprovação da liderança.
  perform set_config('request.jwt.claims',claims[5],true);
  j:=public.minhas_permutas();
  assert jsonb_array_length(j)=2 and (j->0->>'recebida')::boolean and j->0->>'estado'='pendente', 'recebidas';
  perform public.escala_permuta_responder(gen_random_uuid(),pm1,true);
  ok:=false; begin perform public.escala_permuta_responder(gen_random_uuid(),pm1,true);
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'já encerrada';
  assert exists(select 1 from jsonb_array_elements(public.minha_escala()) x where x->>'titulo' like '%WB3 C%' and x->>'resposta'='confirmada'), '5 assume C';
  perform set_config('request.jwt.claims',claims[4],true);
  assert not exists(select 1 from jsonb_array_elements(public.minha_escala()) x where x->>'titulo' like '%WB3 C%'), '4 sai de C';
  assert (select count(*) from jsonb_array_elements(public.minha_escala()) x where x->>'titulo' like '%WB3 A%')=2, '4 com voz e teclado em A';
  execute 'reset role';
  assert (select count(*) from genesis_private.escala_designacoes where designacao_id in (dC4,dA5) and removida_em is not null and motivo_remocao='Permuta efetivada')=2, 'originais preservadas no histórico';
  assert (select estado from genesis_private.escala_permutas where permuta_id=pm2)='invalidada', 'pendente concorrente invalidada';
  select nova_destinatario into strict dC5 from genesis_private.escala_permutas where permuta_id=pm1;
  execute 'set local role authenticated';
  -- A liderança vê a escala atualizada.
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  j:=public.escala_culto(b,ocC,dC);
  assert j#>>'{ministerios,0,designacoes,0,nome}'='Pessoa fictícia WB3 5' and j#>>'{ministerios,0,estado}'='publicada', 'liderança vê a troca';

  -- Recusa e cancelamento.
  perform set_config('request.jwt.claims',claims[9],true);
  pm3:=public.escala_permuta_solicitar(gen_random_uuid(),dB9,dC5);
  perform set_config('request.jwt.claims',claims[5],true);
  perform public.escala_permuta_responder(gen_random_uuid(),pm3,false);
  perform set_config('request.jwt.claims',claims[9],true);
  pm3:=public.escala_permuta_solicitar(gen_random_uuid(),dB9,dC5);
  perform public.escala_permuta_cancelar(gen_random_uuid(),pm3);
  ok:=false; begin perform public.escala_permuta_cancelar(gen_random_uuid(),pm3);
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'cancelada uma vez';
  -- Revalidação na aceitação: requisito perdido bloqueia sem troca parcial.
  pm3:=public.escala_permuta_solicitar(gen_random_uuid(),dB9,dC5);
  execute 'reset role';
  select excecao_id into strict exc from genesis_private.trilha_excecoes t where t.pessoa_id=pessoas[5] and t.tipo='trilha';
  update genesis_private.trilha_excecoes set revogada_em=now(),revogada_por=us[1],motivo_revogacao='Revogação fictícia' where excecao_id=exc;
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[5],true);
  msg:=null; begin perform public.escala_permuta_responder(gen_random_uuid(),pm3,true);
  exception when invalid_parameter_value then msg:=sqlerrm; end;
  assert msg like 'Permuta não pode ser efetivada para você: Pendente: Trilha%', 'revalida: '||coalesce(msg,'nenhum');
  execute 'reset role';
  assert (select estado from genesis_private.escala_permutas where permuta_id=pm3)='pendente'
    and (select removida_em from genesis_private.escala_designacoes where designacao_id=dB9) is null, 'sem troca parcial';
  update genesis_private.trilha_excecoes set revogada_em=null,revogada_por=null,motivo_revogacao=null where excecao_id=exc;
  execute 'set local role authenticated';
  -- Escala alterada pela liderança depois da solicitação.
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  perform public.escala_remover(gen_random_uuid(),b,dB9,'Ajuste fictício');
  perform set_config('request.jwt.claims',claims[5],true);
  msg:=null; begin perform public.escala_permuta_responder(gen_random_uuid(),pm3,true);
  exception when invalid_parameter_value then msg:=sqlerrm; end;
  assert msg like 'A escala mudou%', 'escala mudou';

  execute 'reset role';
  assert (select count(*) from genesis_private.eventos_auditoria where acao like 'escala\_permuta\_%' and ator_usuario_id=any(us))=8, 'auditoria: '||
    (select count(*) from genesis_private.eventos_auditoria where acao like 'escala\_permuta\_%' and ator_usuario_id=any(us));
  assert not has_function_privilege('anon','public.escala_permuta_solicitar(uuid,uuid,uuid)','execute')
    and not has_function_privilege('anon','public.minhas_permutas()','execute')
    and not has_function_privilege('authenticated','genesis_private.escala_permuta_impedimento(uuid,uuid,uuid)','execute')
    and not has_table_privilege('authenticated','genesis_private.escala_permutas','select'), 'permissões';
  raise notice 'worship_b3_permutas: OK';
end $test$;
rollback;
