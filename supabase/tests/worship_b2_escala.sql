-- Worship B2 · escala por ministério (A05 §§11, 13–18, 20, 26, 33, 45–46, 50–57; deliberações 4, 5 e 7; W04–W10, W21).
-- Dados fictícios; ROLLBACK.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; fuso text; hoje date; vocal uuid; instr uuid; legado uuid; tipo uuid; termo uuid;
  conta uuid; sessao uuid; pessoa uuid; usuario uuid; pessoas uuid[]:='{}'; us uuid[]:='{}'; claims text[]:='{}';
  f_voz uuid; f_teclado uuid; ocA uuid; ocB uuid; ocC uuid; dA date; dC date;
  d1 uuid; d2 uuid; d3 uuid; d4 uuid; d5 uuid; c jsonb; m jsonb; ok boolean; opx uuid; msg text; exc uuid;
begin
  select campus_id,fuso_iana into strict b,fuso from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  hoje:=(statement_timestamp() at time zone fuso)::date; dA:=hoje+1; dC:=hoje+2;
  select componente_id into strict vocal from public.componentes_institucionais where codigo='worship_vocal';
  select componente_id into strict instr from public.componentes_institucionais where codigo='worship_instrumental';
  select componente_id into strict legado from public.componentes_institucionais where codigo='worship';
  insert into genesis_private.termos_lgpd(versao,idioma,conteudo,publicado_em,finalidade)
    values('teste-wb2-'||gen_random_uuid(),'pt','Texto fictício de teste do Termo do Genesiano.',now(),'genesiano') returning termo_id into termo;
  -- 1 admin; 2 líder Vocal; 3 líder Instrumental; 4 integrante elegível nos dois; 5 integrante Vocal sem termo e sem trilha;
  -- 6 integrante Vocal elegível com indisponibilidade; 7 Genesiano sem papel; 8 menor de 18 anos com vínculo; 9 segundo elegível Vocal.
  for i in 1..9 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'wb2-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia WB2 '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,b,now()-interval '30 days');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,b,1);
    insert into genesis_private.batismos(pessoa_id,data_batismo,igreja,forma,reconhecido_por_usuario_id,campus_contexto_id)
      values(pessoa,'2010-01-01','Igreja fictícia','imersao',usuario,b);
    insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,registrado_por)
      values(pessoa,case when i=8 then current_date-interval '15 years' else '1990-01-01' end,usuario);
    if i in (4,6,8,9) then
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
  insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(vocal,'Voz fictícia WB2') returning funcao_id into f_voz;
  insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(instr,'Teclado fictício WB2') returning funcao_id into f_teclado;
  insert into genesis_private.disponibilidade_ministerial(pessoa_id,campus_id,tipo,inicio,fim)
    values(pessoas[6],b,'indisponivel',dA+time '18:00',dA+time '23:00');
  insert into genesis_private.agenda_tipos(campus_id,nome) values(b,'Tipo fictício WB2') returning tipo_id into tipo;
  insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,fuso,frequencia,estado,visibilidade,autor) values
    (b,tipo,'Culto fictício WB2 A','','presencial',dA+time '19:00',dA+time '21:00',fuso,'unica','confirmada','campus',us[1]),
    (b,tipo,'Culto fictício WB2 B','','presencial',dA+time '20:00',dA+time '22:00',fuso,'unica','confirmada','campus',us[1]),
    (b,tipo,'Culto fictício WB2 C','','presencial',dC+time '19:00',dC+time '21:00',fuso,'unica','confirmada','campus',us[1]);

  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  select (x->>'id')::uuid into strict ocA from jsonb_array_elements(public.agenda_consultar(b,dA,dA)->'ocorrencias') x where x->>'titulo'='Culto fictício WB2 A';
  select (x->>'id')::uuid into strict ocB from jsonb_array_elements(public.agenda_consultar(b,dA,dA)->'ocorrencias') x where x->>'titulo'='Culto fictício WB2 B';
  select (x->>'id')::uuid into strict ocC from jsonb_array_elements(public.agenda_consultar(b,dC,dC)->'ocorrencias') x where x->>'titulo'='Culto fictício WB2 C';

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
  insert into genesis_private.escala_necessidades(ocorrencia_id,campus_id,funcao_id,versao,vagas,autor) values(ocA,b,f_voz,1,2,us[1]);
  execute 'set local role authenticated';

  -- Líder Vocal: designa elegível; idempotência; duplicidade.
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  opx:=gen_random_uuid();
  d1:=public.escala_designar(opx,b,ocA,dA,vocal,f_voz,pessoas[4]);
  assert public.escala_designar(opx,b,ocA,dA,vocal,f_voz,pessoas[4])=d1, 'idempotente';
  ok:=false; begin perform public.escala_designar(gen_random_uuid(),b,ocA,dA,vocal,f_voz,pessoas[4]);
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'designação duplicada recusada';
  -- A05 §20/§28: pendências com rótulo funcional.
  msg:=null; begin perform public.escala_designar(gen_random_uuid(),b,ocA,dA,vocal,f_voz,pessoas[5]);
  exception when invalid_parameter_value then msg:=sqlerrm; end;
  assert msg like 'Genesiano temporariamente não elegível%Termo do Genesiano%Trilha ou excepcionalidade vigente%', 'pendências: '||coalesce(msg,'nenhuma');
  msg:=null; begin perform public.escala_designar(gen_random_uuid(),b,ocA,dA,vocal,f_voz,pessoas[8]);
  exception when invalid_parameter_value then msg:=sqlerrm; end;
  assert msg like '%Autorização do responsável legal%', 'menor sem autorização pendente';
  msg:=null; begin perform public.escala_designar(gen_random_uuid(),b,ocA,dA,vocal,f_voz,pessoas[7]);
  exception when invalid_parameter_value then msg:=sqlerrm; end;
  assert msg like '%Vínculo ativo no ministério%', 'sem vínculo pendente';
  -- A05 §33: indisponibilidade declarada.
  msg:=null; begin perform public.escala_designar(gen_random_uuid(),b,ocA,dA,vocal,f_voz,pessoas[6]);
  exception when invalid_parameter_value then msg:=sqlerrm; end;
  assert msg like '%indisponibilidade%', 'indisponibilidade';
  -- Função de outro ministério, ministério alheio, legado e outro campus.
  ok:=false; begin perform public.escala_designar(gen_random_uuid(),b,ocA,dA,vocal,f_teclado,pessoas[4]);
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'função de outro ministério';
  ok:=false; begin perform public.escala_designar(gen_random_uuid(),b,ocA,dA,instr,f_teclado,pessoas[4]);
  exception when insufficient_privilege then ok:=true; end; assert ok, 'líder Vocal não edita Instrumental';
  ok:=false; begin perform public.escala_designar(gen_random_uuid(),b,ocA,dA,legado,f_voz,pessoas[4]);
  exception when insufficient_privilege then ok:=true; end; assert ok, 'legado fora';
  ok:=false; begin perform public.escala_designar(gen_random_uuid(),r,ocA,dA,vocal,f_voz,pessoas[4]);
  exception when insufficient_privilege then ok:=true; end; assert ok, 'outro campus';
  d4:=public.escala_designar(gen_random_uuid(),b,ocA,dA,vocal,f_voz,pessoas[9]);

  -- Líder Instrumental: mesma pessoa no mesmo culto (deliberação 7); outra ocorrência no mesmo horário conflita (A05 §45).
  perform set_config('request.jwt.claims',claims[3],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  d2:=public.escala_designar(gen_random_uuid(),b,ocA,dA,instr,f_teclado,pessoas[4]);
  msg:=null; begin perform public.escala_designar(gen_random_uuid(),b,ocB,dA,instr,f_teclado,pessoas[4]);
  exception when invalid_parameter_value then msg:=sqlerrm; end;
  assert msg like 'Conflito%', 'conflito de horário';

  -- Rascunhos não aparecem para o outro ministério (deliberação 4).
  perform set_config('request.jwt.claims',claims[2],true);
  c:=public.escala_culto(b,ocA,dA);
  assert jsonb_array_length(c->'ministerios')=1 and c#>>'{ministerios,0,componente_id}'=vocal::text, 'Vocal não vê rascunho do Instrumental';
  m:=c->'ministerios'->0;
  assert m->>'estado'='rascunho' and (m->>'pode_editar')::boolean and jsonb_array_length(m->'designacoes')=2, 'rascunho Vocal';
  assert m#>>'{vagas,0,vagas}'='2' and m#>>'{vagas,0,preenchidas}'='2', 'vagas e preenchidas';
  assert exists(select 1 from jsonb_array_elements(m->'candidatos') x where (x->>'pessoa_id')::uuid=pessoas[5] and x->'pendencias' ? 'Termo do Genesiano'), 'candidato com pendência';
  assert c::text not like '%Excepcionalidade fictícia%' and c::text not like '%Igreja fictícia%', 'sem motivos ou dados sensíveis';
  -- Publicação Vocal; republicação sem novidades recusada.
  perform public.escala_publicar(gen_random_uuid(),b,ocA,dA,vocal);
  ok:=false; begin perform public.escala_publicar(gen_random_uuid(),b,ocA,dA,vocal);
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'nada novo para publicar';
  ok:=false; begin perform public.escala_publicar(gen_random_uuid(),b,ocA,dA,instr);
  exception when insufficient_privilege then ok:=true; end; assert ok, 'Vocal não publica Instrumental';

  -- Líder Instrumental vê o Vocal publicado só para leitura e o próprio rascunho.
  perform set_config('request.jwt.claims',claims[3],true);
  c:=public.escala_culto(b,ocA,dA);
  assert jsonb_array_length(c->'ministerios')=2, 'visão integrada';
  select x into m from jsonb_array_elements(c->'ministerios') x where (x->>'componente_id')::uuid=vocal;
  assert m->>'estado'='publicada' and not (m->>'pode_editar')::boolean and jsonb_array_length(m->'candidatos')=0
    and m#>'{designacoes,0,bloqueada}'='null'::jsonb, 'Vocal publicado só leitura';
  select x into m from jsonb_array_elements(c->'ministerios') x where (x->>'componente_id')::uuid=instr;
  assert m->>'estado'='rascunho' and (m->>'pode_editar')::boolean, 'Instrumental em rascunho';

  -- Integrante: vê só partes publicadas; responde só a própria designação publicada.
  perform set_config('request.jwt.claims',claims[4],true);
  c:=public.escala_culto(b,ocA,dA);
  assert jsonb_array_length(c->'ministerios')=1 and jsonb_array_length(c#>'{ministerios,0,designacoes}')=2, 'integrante vê o publicado';
  assert jsonb_array_length(public.minha_escala())=1, 'minha escala com o publicado';
  ok:=false; begin perform public.escala_responder(gen_random_uuid(),d2,'confirmada');
  exception when insufficient_privilege then ok:=true; end; assert ok, 'rascunho sem resposta';
  ok:=false; begin perform public.escala_responder(gen_random_uuid(),d1,'talvez');
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'resposta inválida';
  perform public.escala_responder(gen_random_uuid(),d1,'confirmada');
  assert public.minha_escala()#>>'{0,resposta}'='confirmada', 'confirmada';
  perform set_config('request.jwt.claims',claims[7],true);
  ok:=false; begin perform public.escala_responder(gen_random_uuid(),d1,'recusada');
  exception when insufficient_privilege then ok:=true; end; assert ok, 'responder por outro recusado';
  ok:=false; begin perform public.escala_culto(b,ocA,dA);
  exception when insufficient_privilege then ok:=true; end; assert ok, 'sem papel não vê a escala';
  assert jsonb_array_length(public.minha_escala())=0, 'minha escala vazia';

  -- Instrumental publica; integrante recusa; a vaga recusada não bloqueia horário.
  perform set_config('request.jwt.claims',claims[3],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  perform public.escala_publicar(gen_random_uuid(),b,ocA,dA,instr);
  perform set_config('request.jwt.claims',claims[4],true);
  assert jsonb_array_length(public.minha_escala())=2, 'duas designações no mesmo culto';
  perform public.escala_responder(gen_random_uuid(),d2,'recusada');

  -- Alteração após publicação (A05 §§13, 26, 57): novo rascunho, revalidação, remoção com motivo.
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  d5:=public.escala_designar(gen_random_uuid(),b,ocC,dC,vocal,f_voz,pessoas[4]);
  perform public.escala_remover(gen_random_uuid(),b,d5,null);
  ok:=false; begin perform public.escala_remover(gen_random_uuid(),b,d1,null);
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'motivo obrigatório após publicação';
  perform public.escala_remover(gen_random_uuid(),b,d1,'Ajuste fictício de escala');
  execute 'reset role';
  select excecao_id into strict exc from genesis_private.trilha_excecoes t where t.pessoa_id=pessoas[9] and t.tipo='trilha';
  execute 'set local role authenticated';
  -- Rascunho com a pessoa 9 em C; a revogação da excepcionalidade bloqueia a publicação.
  d3:=public.escala_designar(gen_random_uuid(),b,ocC,dC,vocal,f_voz,pessoas[9]);
  execute 'reset role';
  update genesis_private.trilha_excecoes set revogada_em=now(),revogada_por=us[1],motivo_revogacao='Revogação fictícia' where excecao_id=exc;
  execute 'set local role authenticated';
  msg:=null; begin perform public.escala_publicar(gen_random_uuid(),b,ocC,dC,vocal);
  exception when invalid_parameter_value then msg:=sqlerrm; end;
  assert msg like 'Revise antes de publicar%Pessoa fictícia WB2 9%', 'revalida na publicação';
  c:=public.escala_culto(b,ocC,dC);
  assert (c#>>'{ministerios,0,designacoes,0,bloqueada}')::boolean, 'rascunho sinalizado como bloqueado';
  execute 'reset role';
  update genesis_private.trilha_excecoes set revogada_em=null,revogada_por=null,motivo_revogacao=null where excecao_id=exc;
  execute 'set local role authenticated';
  perform public.escala_publicar(gen_random_uuid(),b,ocC,dC,vocal);
  d5:=public.escala_designar(gen_random_uuid(),b,ocC,dC,vocal,f_voz,pessoas[4]);
  c:=public.escala_culto(b,ocC,dC);
  assert c#>>'{ministerios,0,estado}'='publicada_com_alteracoes', 'publicada com alterações';
  perform public.escala_publicar(gen_random_uuid(),b,ocC,dC,vocal);
  c:=public.escala_culto(b,ocA,dA);
  select x into m from jsonb_array_elements(c->'ministerios') x where (x->>'componente_id')::uuid=vocal;
  assert jsonb_array_length(m->'designacoes')=1 and m#>>'{vagas,0,preenchidas}'='1', 'removida sai da escala e da vaga';

  -- Modo Genesiano: a liderança não elabora; a pessoa escalada consulta e responde (A05 §§53–56).
  perform public.alternar_modo_sessao(gen_random_uuid(),true);
  ok:=false; begin perform public.escala_designar(gen_random_uuid(),b,ocC,dC,vocal,f_voz,pessoas[6]);
  exception when insufficient_privilege then ok:=true; end; assert ok, 'Modo Genesiano não elabora';
  perform set_config('request.jwt.claims',claims[4],true);
  assert jsonb_array_length(public.minha_escala())=2, 'minha escala após ajustes';
  execute 'reset role';
  assert (select count(*) from genesis_private.escala_publicacoes where ocorrencia_id=ocC and componente_id=vocal)=2
    and (select max(versao) from genesis_private.escala_publicacoes where ocorrencia_id=ocC and componente_id=vocal)=2, 'versões de publicação';
  assert (select count(*) from genesis_private.escala_designacoes where removida_em is not null and pessoa_id=pessoas[4])=2, 'histórico preservado';
  assert (select motivo_remocao from genesis_private.escala_designacoes where designacao_id=d1)='Ajuste fictício de escala', 'motivo registrado';
  assert (select count(*) from genesis_private.eventos_auditoria where acao like 'escala\_%' and ator_usuario_id=any(us))=14, 'auditoria: '||
    (select count(*) from genesis_private.eventos_auditoria where acao like 'escala\_%' and ator_usuario_id=any(us));
  assert not has_function_privilege('anon','public.escala_designar(uuid,uuid,uuid,date,uuid,uuid,uuid)','execute')
    and not has_function_privilege('anon','public.escala_culto(uuid,uuid,date)','execute')
    and not has_function_privilege('authenticated','genesis_private.servico_pendencias(uuid,uuid,uuid,uuid)','execute')
    and not has_table_privilege('authenticated','genesis_private.escala_designacoes','select'), 'permissões';
  raise notice 'worship_b2_escala: OK';
end $test$;
rollback;
