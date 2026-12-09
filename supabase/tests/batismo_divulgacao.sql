-- DIR-BATISMO-DIVULGACAO-FINAL-20261209 · teste integrado em homologação, dados fictícios, rollback por exceção.
-- Cobre: conteúdo padrão completo (data, horário, campus, local, ministrante), público (ficha aprovada + não batizado, pastores),
-- menor só pelo responsável e nunca direto, menor sem responsável sem canal, publicação única e idempotente, permissão e campus,
-- reaviso de remarcação (um por transação) e de cancelamento aos inscritos, histórico, leitura própria dos avisos.
set plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; comp uuid; fuso text; conta uuid; sessao uuid; pessoa uuid; usuario uuid; campus_alvo uuid; tipo_f uuid;
  pessoas uuid[]:='{}'; usuarios uuid[]:='{}'; claims text[]:='{}';
  curso uuid; t1 uuid; a1 uuid; atv uuid; aviso uuid; aviso2 uuid; op1 uuid:=gen_random_uuid(); ctx jsonb; tur jsonb; meus jsonb; txt text; n integer;
begin
  select campus_id,fuso_iana into strict b,fuso from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  select componente_id into strict comp from public.componentes_institucionais where codigo='batismo';
  select tipo_id into strict tipo_f from genesis_private.agenda_tipos where campus_id=b and referencia='formacao' and ativo;
  assert not has_function_privilege('anon','public.batismo_turma_divulgar(uuid,uuid,uuid)','execute');
  assert has_function_privilege('authenticated','public.batismo_turma_divulgar(uuid,uuid,uuid)','execute');
  assert not has_function_privilege('authenticated','genesis_private.batismo_turma_avisar(uuid,text)','execute');
  assert not has_table_privilege('authenticated','genesis_private.batismo_turma_avisos','select');

  -- 1 admin, 2 líder do Batismo, 3 pastor, 4 adulto não batizado, 5 menor não batizado (responsável 6), 6 responsável adulto (situação não informada),
  -- 7 batismo anterior, 8 situação não informada, 9 menor sem responsável, 10 Rio não batizado, 11 sem ficha não batizado, 12 adulto não batizado.
  for i in 1..12 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid(); campus_alvo:=case when i=10 then r else b end;
    insert into auth.users(id,email,email_confirmed_at) values(conta,'batd-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia BATD '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,campus_alvo,now()-interval '1 day');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,campus_alvo,1);
    pessoas:=array_append(pessoas,pessoa); usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,registrado_por,responsavel_pessoa_id)
    select pessoas[i], case when i in (5,9) then (current_date-interval '12 years')::date else '1990-01-01'::date end,
      usuarios[1], case when i=5 then pessoas[6] end
    from generate_series(1,12) i where i<>11;
  insert into genesis_private.batismo_declaracoes(campus_id,pessoa_id,situacao,igreja,data_batismo,forma,autor)
    select case when i=10 then r else b end, pessoas[i], case when i=7 then 'batizado_anterior' else 'nao_batizado' end,
      case when i=7 then 'Igreja fictícia' end, case when i=7 then '2000-01-01'::date end, case when i=7 then 'imersao' end, usuarios[1]
    from unnest(array[4,5,7,9,10,11,12]) i;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id)
    select usuarios[i],'campus',b,case when i=1 then 'admin_campus' else 'visualizador' end,usuarios[1] from unnest(array[1,2,3]) i;
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor) values(b,comp,pessoas[2],usuarios[1]);
  insert into genesis_private.pastoral_equipe(campus_id,pessoa_id,papel,autor) values(b,pessoas[3],'pastor',usuarios[1]);
  insert into genesis_private.cursos(componente_id,titulo,criado_por) values(comp,'Escola do Batismo fictícia BATD',usuarios[2]) returning curso_id into curso;
  insert into genesis_private.curso_edicoes(curso_id,campus_id,identificacao,limite,situacao,criado_por)
    values(curso,b,'Turma BATD',30,'aberta',usuarios[2]) returning edicao_id into t1;
  insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,fuso,frequencia,intervalo,estado,visibilidade,autor)
    values(b,tipo_f,'Aula BATD','Sala fictícia 2','presencial',date_trunc('day',now() at time zone fuso)+interval '10 days 19 hours 30 minutes',
      date_trunc('day',now() at time zone fuso)+interval '10 days 21 hours',fuso,'unica',1,'confirmada','campus',usuarios[2]) returning atividade_id into atv;
  insert into genesis_private.curso_aulas(edicao_id,ordem,titulo,local,atividade_id) values(t1,1,'Aula 1','Templo fictício · Sala 2',atv) returning aula_id into a1;
  insert into genesis_private.curso_inscricoes(edicao_id,pessoa_id,telefone,origem,criado_por)
    values(t1,pessoas[4],'75999990004','proprio',usuarios[4]),(t1,pessoas[5],'75999990005','proprio',usuarios[5]);

  execute 'set local role authenticated';
  -- Pastor (não liderança) não divulga.
  perform set_config('request.jwt.claims',claims[3],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.batismo_turma_divulgar(gen_random_uuid(),b,t1); raise exception 'Pastor divulgou'; exception when insufficient_privilege then null; end;
  -- Líder: campus errado e conteúdo incompleto (sem ministrante) são recusados.
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.batismo_turma_divulgar(gen_random_uuid(),r,t1); raise exception 'Divulgou em outro campus'; exception when insufficient_privilege then null; end;
  begin perform public.batismo_turma_divulgar(gen_random_uuid(),b,t1); raise exception 'Divulgou sem ministrante';
  exception when invalid_parameter_value then assert sqlerrm like '%ministrante%', sqlerrm; end;
  execute 'reset role';
  insert into genesis_private.curso_atuacoes(edicao_id,aula_id,pessoa_id,funcao,designado_por) values(t1,a1,pessoas[3],'professor',usuarios[2]);
  execute 'set local role authenticated';
  aviso:=public.batismo_turma_divulgar(op1,b,t1);
  assert public.batismo_turma_divulgar(op1,b,t1)=aviso, 'mesma operação é idempotente';
  begin perform public.batismo_turma_divulgar(gen_random_uuid(),b,t1); raise exception 'Divulgou duas vezes'; exception when unique_violation then null; end;
  ctx:=public.batismo_contexto(b);
  select t into tur from jsonb_array_elements(ctx->'cursos') k, jsonb_array_elements(k->'turmas') t where t->>'edicao_id'=t1::text;
  assert jsonb_array_length(tur->'avisos')=1 and tur->'divulgacao'->>'ministrante'='Pessoa fictícia BATD 3', 'contexto da liderança';
  perform set_config('request.jwt.claims',claims[3],true);
  ctx:=public.batismo_contexto(b);
  select t into tur from jsonb_array_elements(ctx->'cursos') k, jsonb_array_elements(k->'turmas') t where t->>'edicao_id'=t1::text;
  assert tur is null or not (tur ? 'divulgacao'), 'aprovador não vê a divulgação';
  execute 'reset role';

  -- Público: 4 e 12 (adultos), 6 (pelo menor 5) e pastor 3. Nunca 5 (menor), 7, 8, 9, 10, 11, nem o próprio líder.
  assert (select destinatarios from genesis_private.batismo_turma_avisos where aviso_id=aviso)=4, 'quatro destinatários';
  assert (select sem_canal from genesis_private.batismo_turma_avisos where aviso_id=aviso)=1, 'menor sem responsável';
  assert (select array_agg(a.pessoa_id order by a.pessoa_id) from genesis_private.alertas_internos a where a.dados->>'aviso'=aviso::text)
    =(select array_agg(x order by x) from unnest(array[pessoas[3],pessoas[4],pessoas[6],pessoas[12]]) x), 'destinatários exatos';
  select a.dados->>'texto' into strict txt from genesis_private.alertas_internos a where a.dados->>'aviso'=aviso::text and a.pessoa_id=pessoas[6];
  assert txt like '%'||to_char(date_trunc('day',now() at time zone fuso)+interval '10 days','DD/MM/YYYY')||' às 19:30%'
    and txt like '%Campus %' and txt like '%Templo fictício · Sala 2%' and txt like '%Ministrante: Pessoa fictícia BATD 3%', txt;
  assert not exists(select 1 from genesis_private.curso_inscricoes i where i.edicao_id=t1 and i.pessoa_id in (pessoas[6],pessoas[3])), 'sem inscrição automática';

  -- Remarcação: dois ajustes na mesma transação geram um único aviso aos inscritos (4 e responsável 6), nunca ao menor 5.
  update genesis_private.agenda_atividades set inicio_local=inicio_local+interval '1 day', fim_local=fim_local+interval '1 day' where atividade_id=atv;
  update genesis_private.agenda_atividades set inicio_local=inicio_local+interval '1 hour', fim_local=fim_local+interval '1 hour' where atividade_id=atv;
  update genesis_private.agenda_atividades set titulo=titulo||' ' where atividade_id=atv;
  select aviso_id into strict aviso2 from genesis_private.batismo_turma_avisos where edicao_id=t1 and tipo='remarcacao';
  assert (select array_agg(a.pessoa_id order by a.pessoa_id) from genesis_private.alertas_internos a where a.dados->>'aviso'=aviso2::text)
    =(select array_agg(x order by x) from unnest(array[pessoas[4],pessoas[6]]) x), 'remarcação aos inscritos e responsável';
  -- Cancelamento: novo aviso aos inscritos; a divulgação continua única e o histórico preserva tudo.
  update genesis_private.curso_edicoes set situacao='cancelada' where edicao_id=t1;
  assert (select count(*) from genesis_private.batismo_turma_avisos where edicao_id=t1)=3, 'histórico de três avisos';
  assert (select count(*) from genesis_private.batismo_turma_avisos where edicao_id=t1 and tipo='divulgacao')=1, 'publicação única';
  assert (select count(*) from genesis_private.alertas_internos a join genesis_private.batismo_turma_avisos v on v.aviso_id::text=a.dados->>'aviso'
    where v.edicao_id=t1 and v.tipo='cancelamento' and a.pessoa_id in (pessoas[4],pessoas[6]))=2, 'cancelamento aos inscritos';
  assert not exists(select 1 from genesis_private.alertas_internos a where a.tipo='batismo_turma' and a.pessoa_id in (pessoas[5],pessoas[9])), 'nada direto a menor';
  -- Turma cancelada não é divulgada de novo.
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[2],true);
  begin perform public.batismo_turma_divulgar(gen_random_uuid(),b,t1); raise exception 'Divulgou turma cancelada'; exception when invalid_parameter_value then null; end;
  -- Leitura própria: o responsável vê três avisos com texto; o menor não vê nenhum (Modo Genesiano).
  perform set_config('request.jwt.claims',claims[6],true);
  meus:=public.batismo_avisos_meus();
  assert jsonb_array_length(meus)=3 and (select array_agg(m->>'tipo' order by m->>'tipo') from jsonb_array_elements(meus) m)='{cancelamento,divulgacao,remarcacao}', meus::text;
  assert exists(select 1 from jsonb_array_elements(meus) m where m->>'tipo'='remarcacao'
    and m->>'texto' like '%'||to_char(date_trunc('day',now() at time zone fuso)+interval '11 days','DD/MM/YYYY')||' às 20:30%'), 'remarcação com horário final';
  perform set_config('request.jwt.claims',claims[5],true);
  assert jsonb_array_length(public.batismo_avisos_meus())=0, 'menor sem aviso';
  execute 'reset role';
  raise exception 'TESTE_OK batismo_divulgacao';
end $test$;
