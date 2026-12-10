-- Teatro V01 (T01–T13 da matriz; ARQ-TEATRO-INTERCESSAO-PACOTES-V01-20261209). Dados fictícios; rollback por exceção final.
-- Apresentação vinculada (sem duplicar a Agenda) e própria; elenco elegível com histórico; menor sem autorização negado;
-- ensaio com reserva interna, conflito, local externo, convocação indevida; Dança habilitada; campus e perfis negativos;
-- concorrência por versão; idempotência; área pessoal; cancelamentos; permissões.
set plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; fuso text; hoje date; dA date; teatro uuid; danca uuid; tipo uuid; termo uuid; e1 uuid; ocA uuid;
  conta uuid; sessao uuid; pessoa uuid; usuario uuid; pessoas uuid[]:='{}'; us uuid[]:='{}'; claims text[]:='{}';
  a1 uuid; a2 uuid; en1 uuid; en2 uuid; en3 uuid; j jsonb; ok boolean; opx uuid; n int; v int; ativ uuid; antes int;
begin
  select campus_id,fuso_iana into strict b,fuso from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  hoje:=(statement_timestamp() at time zone fuso)::date; dA:=hoje+5;
  select componente_id into strict teatro from public.componentes_institucionais where codigo='teatro';
  select componente_id into strict danca from public.componentes_institucionais where codigo='danca';
  insert into genesis_private.termos_lgpd(versao,idioma,conteudo,publicado_em,finalidade)
    values('teste-teatro-'||gen_random_uuid(),'pt','Texto fictício de teste do Termo do Genesiano.',now(),'genesiano') returning termo_id into termo;
  -- 1 admin BA; 2 líder Teatro BA; 3 e 4 integrantes elegíveis; 5 integrante menor (sem autorização); 6 Genesiano sem papel;
  -- 7 líder Dança BA; 8 líder Teatro RJ; 9 integrante Dança.
  for i in 1..9 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'teatro-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia Teatro '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,case when i=8 then r else b end,now()-interval '30 days');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,case when i=8 then r else b end,1);
    insert into genesis_private.batismos(pessoa_id,data_batismo,igreja,forma,reconhecido_por_usuario_id,campus_contexto_id)
      values(pessoa,'2010-01-01','Igreja fictícia','imersao',usuario,case when i=8 then r else b end);
    insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,registrado_por) values(pessoa,case when i=5 then (hoje-interval '13 years')::date else '1990-01-01' end,usuario);
    insert into genesis_private.aceites_lgpd(pessoa_id,termo_id,aceito_por_pessoa_id,qualidade_aceitante,forma,aceito_em,registrado_por_usuario_id)
      values(pessoa,termo,pessoa,'propria_pessoa','digital',now()-interval '1 minute',usuario);
    insert into genesis_private.trilha_excecoes(campus_id,pessoa_id,tipo,justificativa,concedida_por) values
      (case when i=8 then r else b end,pessoa,'trilha','Excepcionalidade fictícia de teste',usuario),(case when i=8 then r else b end,pessoa,'gabinete','Excepcionalidade fictícia de teste',usuario);
    pessoas:=array_append(pessoas,pessoa); us:=array_append(us,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id) values(us[1],'campus',b,'admin_campus',us[1]);
  -- Isolamento: lideranças e vínculos preexistentes de Teatro e Dança encerrados só nesta transação.
  update genesis_private.ministerio_liderancas set fim_em=statement_timestamp() where componente_id in (teatro,danca) and fim_em is null;
  update genesis_private.ministerio_vinculos set fim_em=statement_timestamp(),encerrado_por=us[1],motivo_encerramento='Isolamento do teste fictício'
    where componente_id in (teatro,danca) and fim_em is null;
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor,classe) values
    (b,teatro,pessoas[2],us[1],'principal'),(b,danca,pessoas[7],us[1],'principal'),(r,teatro,pessoas[8],us[1],'principal');
  insert into genesis_private.ministerio_vinculos(campus_id,componente_id,pessoa_id,inicio_em,autor,concordancia_registrada,alinhamento_pastoral) values
    (b,teatro,pessoas[3],now()-interval '1 day',us[1],true,true),(b,teatro,pessoas[4],now()-interval '1 day',us[1],true,true),
    (b,teatro,pessoas[5],now()-interval '1 day',us[1],true,true),(b,danca,pessoas[9],now()-interval '1 day',us[1],true,true);
  insert into genesis_private.igrejas_espacos(campus_id,nome) values(b,'Sala fictícia Teatro') returning espaco_id into e1;
  insert into genesis_private.agenda_tipos(campus_id,nome) values(b,'Tipo fictício Teatro') returning tipo_id into tipo;
  insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,fuso,frequencia,estado,visibilidade,autor) values
    (b,tipo,'Celebração fictícia Teatro','','presencial',dA+time '19:00',dA+time '21:00',fuso,'unica','confirmada','campus',us[1]) returning atividade_id into ativ;

  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  select (x->>'id')::uuid into strict ocA from jsonb_array_elements(public.agenda_consultar(b,dA,dA)->'ocorrencias') x where x->>'titulo'='Celebração fictícia Teatro';
  -- Modo Gestão para quem tem papel (lideranças); integrantes e terceiro seguem no modo padrão.
  for i in 2..9 loop perform set_config('request.jwt.claims',claims[i],true);
    begin perform public.alternar_modo_sessao(gen_random_uuid(),false); exception when insufficient_privilege then null; end; end loop;

  -- T01: catálogo e liderança próprios; integrantes com pendências calculadas no servidor.
  perform set_config('request.jwt.claims',claims[2],true);
  j:=public.teatro_painel(b);
  assert (j->>'componente_id')::uuid=teatro and exists(select 1 from jsonb_array_elements(j->'lideranca') x where x->>'nome'='Pessoa fictícia Teatro 2' and x->>'classe'='principal'), 'T01 liderança';
  assert jsonb_array_length(j->'integrantes')=3, 'T01 integrantes';
  assert exists(select 1 from jsonb_array_elements(j->'integrantes') x where (x->>'pessoa_id')::uuid=pessoas[5] and x->'pendencias' ? 'Autorização do responsável legal para o serviço'), 'T01 menor com pendência';
  assert exists(select 1 from jsonb_array_elements(j->'integrantes') x where (x->>'pessoa_id')::uuid=pessoas[3] and jsonb_array_length(x->'pendencias')=0), 'T01 elegível sem pendência';
  -- T12: perfis e campus negativos.
  foreach n in array array[6,7,8,3] loop
    perform set_config('request.jwt.claims',claims[n],true);
    ok:=false; begin perform public.teatro_painel(b); exception when insufficient_privilege then ok:=true; end; assert ok, 'T12 painel negado '||n;
    ok:=false; begin perform public.apresentacao_salvar(gen_random_uuid(),b,jsonb_build_object('titulo','Indevida fictícia','inicio',to_char(dA,'YYYY-MM-DD')||'T10:00','fim',to_char(dA,'YYYY-MM-DD')||'T11:00'));
    exception when insufficient_privilege then ok:=true; end; assert ok, 'T12 cadastro negado '||n;
  end loop;

  -- T02/T03: apresentação vinculada à celebração existente, sem nova atividade na Agenda; repetição negada; idempotência.
  perform set_config('request.jwt.claims',claims[2],true);
  execute 'reset role'; select count(*) into antes from genesis_private.agenda_atividades where campus_id=b; execute 'set local role authenticated';
  opx:=gen_random_uuid();
  a1:=public.apresentacao_salvar(opx,b,jsonb_build_object('titulo','Uma história fictícia','ocorrencia_id',ocA,'ocorrencia_dia',dA));
  assert public.apresentacao_salvar(opx,b,jsonb_build_object('titulo','Uma história fictícia','ocorrencia_id',ocA,'ocorrencia_dia',dA))=a1, 'idempotente';
  execute 'reset role';
  assert (select count(*) from genesis_private.agenda_atividades where campus_id=b)=antes, 'T03 sem duplicar evento';
  assert (select ocorrencia_titulo='Celebração fictícia Teatro' and inicio_local=dA+time '19:00' and atividade_id is null from genesis_private.apresentacoes where apresentacao_id=a1), 'T03 vínculo';
  assert not exists(select 1 from genesis_private.escala_designacoes where componente_id=teatro), 'T02 sem escala recorrente';
  execute 'set local role authenticated';
  ok:=false; begin perform public.apresentacao_salvar(gen_random_uuid(),b,jsonb_build_object('titulo','Repetida fictícia','ocorrencia_id',ocA,'ocorrencia_dia',dA));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'T03 uma por atividade';
  -- Apresentação própria: ocorrência única interna na Agenda.
  a2:=public.apresentacao_salvar(gen_random_uuid(),b,jsonb_build_object('titulo','Esquete fictícia própria','inicio',to_char(dA+2,'YYYY-MM-DD')||'T16:00','fim',to_char(dA+2,'YYYY-MM-DD')||'T17:00'));
  execute 'reset role';
  assert (select x.frequencia='unica' and x.visibilidade='liderancas' and x.titulo='Apresentação · Esquete fictícia própria' from genesis_private.apresentacoes a join genesis_private.agenda_atividades x using(atividade_id) where a.apresentacao_id=a2), 'T02 própria na Agenda';
  execute 'set local role authenticated';
  ok:=false; begin perform public.apresentacao_salvar(gen_random_uuid(),b,jsonb_build_object('titulo','Passada fictícia','inicio',to_char(hoje-1,'YYYY-MM-DD')||'T16:00','fim',to_char(hoje-1,'YYYY-MM-DD')||'T17:00'));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'apresentação futura';

  -- T04/T05: elenco elegível; menor sem autorização e pessoa sem vínculo negados com a pendência informada.
  select (x->>'versao')::int into v from jsonb_array_elements(public.teatro_painel(b)->'apresentacoes') x where (x->>'apresentacao_id')::uuid=a1;
  ok:=false; begin perform public.apresentacao_elenco_definir(gen_random_uuid(),a1,array[pessoas[3],pessoas[5]],v);
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'T05 menor sem autorização';
  ok:=false; begin perform public.apresentacao_elenco_definir(gen_random_uuid(),a1,array[pessoas[6]],v);
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'T04 sem vínculo';
  perform public.apresentacao_elenco_definir(gen_random_uuid(),a1,array[pessoas[3],pessoas[4],pessoas[3]],v);
  -- T13: versão antiga é recusada (concorrência); retirada preserva histórico.
  ok:=false; begin perform public.apresentacao_elenco_definir(gen_random_uuid(),a1,array[pessoas[3]],v);
  exception when serialization_failure then ok:=true; end; assert ok, 'T13 concorrência';
  perform public.apresentacao_elenco_definir(gen_random_uuid(),a1,array[pessoas[3]],v+1);
  perform public.apresentacao_elenco_definir(gen_random_uuid(),a1,array[pessoas[3],pessoas[4]],v+2);
  execute 'reset role';
  assert (select count(*) from genesis_private.apresentacao_elenco where apresentacao_id=a1 and removido_em is null)=2, 'T04 elenco ativo';
  assert (select count(*) from genesis_private.apresentacao_elenco where apresentacao_id=a1 and pessoa_id=pessoas[4])=2
    and (select count(*) from genesis_private.apresentacao_elenco where apresentacao_id=a1 and pessoa_id=pessoas[4] and removido_em is not null)=1, 'T13 histórico do elenco';
  execute 'set local role authenticated';

  -- T06/T07: ensaio ligado à apresentação, espaço interno livre: uma reserva; convocados = elenco.
  en1:=public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('teatro'),'apresentacao_id',a1,
    'inicio',to_char(dA-1,'YYYY-MM-DD')||'T19:00','fim',to_char(dA-1,'YYYY-MM-DD')||'T21:00','espaco_id',e1));
  execute 'reset role';
  assert (select estado='homologado' and titulo='Uma história fictícia' and apresentacao_id=a1 from genesis_private.ensaios where ensaio_id=en1), 'T06 ensaio homologado';
  assert (select count(*) from genesis_private.agenda_reservas r join genesis_private.ensaios e on e.atividade_id=r.origem_id where e.ensaio_id=en1 and r.liberado_em is null)=1, 'T07 reserva única';
  assert (select count(*) from genesis_private.ensaio_convocados(en1))=2, 'T06 convocados do elenco';
  select count(*) into antes from genesis_private.ensaios where campus_id=b;
  execute 'set local role authenticated';
  -- T08: conflito impede reserva e convocação (nada é gravado); convocação indevida negada.
  ok:=false; begin perform public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('teatro'),'convocados',jsonb_build_array(pessoas[3]),
    'inicio',to_char(dA-1,'YYYY-MM-DD')||'T20:00','fim',to_char(dA-1,'YYYY-MM-DD')||'T22:00','espaco_id',e1));
  exception when exclusion_violation then ok:=true; end; assert ok, 'T08 conflito';
  execute 'reset role'; assert (select count(*) from genesis_private.ensaios where campus_id=b)=antes, 'T08 nada gravado'; execute 'set local role authenticated';
  ok:=false; begin perform public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('teatro'),'convocados',jsonb_build_array(pessoas[3],pessoas[6]),
    'inicio',to_char(dA-2,'YYYY-MM-DD')||'T19:00','fim',to_char(dA-2,'YYYY-MM-DD')||'T20:00'));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'T08 convocação indevida';
  ok:=false; begin perform public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('teatro'),'convocados',jsonb_build_array(pessoas[3]),
    'local_externo','Praça fictícia','espaco_id',e1,'inicio',to_char(dA-2,'YYYY-MM-DD')||'T19:00','fim',to_char(dA-2,'YYYY-MM-DD')||'T20:00'));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'local único';
  ok:=false; begin perform public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('teatro'),
    'inicio',to_char(dA-2,'YYYY-MM-DD')||'T19:00','fim',to_char(dA-2,'YYYY-MM-DD')||'T20:00'));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'convocados obrigatórios';
  ok:=false; begin perform public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('teatro'),'apresentacao_id',a1,
    'inicio',to_char(dA,'YYYY-MM-DD')||'T19:30','fim',to_char(dA,'YYYY-MM-DD')||'T20:00'));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'ensaio antes da apresentação';
  ok:=false; begin perform public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('teatro','danca'),'convocados',jsonb_build_array(pessoas[3]),
    'inicio',to_char(dA-2,'YYYY-MM-DD')||'T19:00','fim',to_char(dA-2,'YYYY-MM-DD')||'T20:00'));
  exception when invalid_parameter_value or insufficient_privilege then ok:=true; end; assert ok, 'T11 sem conjunto fora do Worship';
  ok:=false; begin perform public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('teatro'),'convocados',jsonb_build_array(pessoas[3]),
    'culto_ocorrencia',ocA,'culto_dia',dA,'inicio',to_char(dA-2,'YYYY-MM-DD')||'T19:00','fim',to_char(dA-2,'YYYY-MM-DD')||'T20:00'));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'Teatro não vincula culto';
  -- T09: local externo, sem reserva interna; convocação nominal.
  en2:=public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('teatro'),'titulo','Ensaio externo fictício','convocados',jsonb_build_array(pessoas[4]),
    'local_externo','Praça fictícia do bairro','inicio',to_char(dA-2,'YYYY-MM-DD')||'T19:00','fim',to_char(dA-2,'YYYY-MM-DD')||'T20:00'));
  execute 'reset role';
  assert not exists(select 1 from genesis_private.agenda_reservas r join genesis_private.ensaios e on e.atividade_id=r.origem_id where e.ensaio_id=en2), 'T09 sem reserva';
  assert (select count(*) from genesis_private.ensaio_convocados(en2))=1, 'T09 convocação nominal';
  execute 'set local role authenticated';
  -- T11: Dança habilitada para a própria liderança; Teatro não cria ensaio de Dança.
  ok:=false; begin perform public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('danca'),'convocados',jsonb_build_array(pessoas[9]),
    'inicio',to_char(dA-3,'YYYY-MM-DD')||'T19:00','fim',to_char(dA-3,'YYYY-MM-DD')||'T20:00'));
  exception when insufficient_privilege then ok:=true; end; assert ok, 'T12 Teatro não opera Dança';
  perform set_config('request.jwt.claims',claims[7],true);
  en3:=public.ensaio_salvar(gen_random_uuid(),b,jsonb_build_object('componentes',jsonb_build_array('danca'),'convocados',jsonb_build_array(pessoas[9]),
    'inicio',to_char(dA-3,'YYYY-MM-DD')||'T19:00','fim',to_char(dA-3,'YYYY-MM-DD')||'T20:00'));
  j:=public.ensaios_painel(b);
  assert exists(select 1 from jsonb_array_elements(j->'componentes') x where x->>'codigo'='danca') and not exists(select 1 from jsonb_array_elements(j->'ensaios') x where (x->>'ensaio_id')::uuid=en1), 'T11 painel Dança isolado';
  -- T12: líder Teatro RJ não lê nem cancela o ensaio da Bahia.
  perform set_config('request.jwt.claims',claims[8],true);
  ok:=false; begin perform public.ensaio_cancelar(gen_random_uuid(),en1,'Indevido fictício'); exception when insufficient_privilege then ok:=true; end; assert ok, 'T12 RJ não cancela';
  ok:=false; begin perform public.apresentacao_elenco_definir(gen_random_uuid(),a1,array[pessoas[3]],v+3); exception when insufficient_privilege then ok:=true; end; assert ok, 'T12 RJ não altera elenco';

  -- T10: agenda dos convocados, sem duplicar; apresentação na área pessoal; cancelamento some da lista.
  perform set_config('request.jwt.claims',claims[4],true);
  j:=public.meus_ensaios();
  assert (select count(*) from jsonb_array_elements(j) x where (x->>'ensaio_id')::uuid=en1)=1
    and exists(select 1 from jsonb_array_elements(j) x where (x->>'ensaio_id')::uuid=en2 and x->>'local'='Praça fictícia do bairro')
    and exists(select 1 from jsonb_array_elements(j) x where (x->>'ensaio_id')::uuid=en1 and x->>'local'='Sala fictícia Teatro' and x->>'apresentacao'='Uma história fictícia'), 'T10 meus ensaios';
  assert exists(select 1 from jsonb_array_elements(public.minhas_apresentacoes()) x where (x->>'apresentacao_id')::uuid=a1 and x->>'vinculo'='Celebração fictícia Teatro'), 'T10 minhas apresentações';
  perform set_config('request.jwt.claims',claims[6],true);
  assert jsonb_array_length(public.minhas_apresentacoes())=0 and jsonb_array_length(public.meus_ensaios())=0, 'T12 terceiro sem convocação';
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.ensaio_cancelar(gen_random_uuid(),en2,'Cancelamento fictício');
  perform set_config('request.jwt.claims',claims[4],true);
  assert not exists(select 1 from jsonb_array_elements(public.meus_ensaios()) x where (x->>'ensaio_id')::uuid=en2), 'T10 cancelado sai da agenda';

  -- Cancelamento da apresentação própria cancela a atividade interna; a vinculada preserva a atividade da igreja.
  perform set_config('request.jwt.claims',claims[2],true);
  ok:=false; begin perform public.apresentacao_cancelar(gen_random_uuid(),a2,'x'); exception when invalid_parameter_value then ok:=true; end; assert ok, 'motivo obrigatório';
  perform public.apresentacao_cancelar(gen_random_uuid(),a2,'Cancelamento fictício');
  perform public.apresentacao_cancelar(gen_random_uuid(),a1,'Cancelamento fictício da vinculada');
  ok:=false; begin perform public.apresentacao_elenco_definir(gen_random_uuid(),a1,array[pessoas[3]],v+10); exception when invalid_parameter_value or serialization_failure then ok:=true; end; assert ok, 'cancelada sem elenco novo';
  j:=public.teatro_painel(b);
  assert jsonb_array_length(j->'historico')>=8 and exists(select 1 from jsonb_array_elements(j->'historico') x where x->>'acao'='apresentacao_elenco_definir' and x->>'ator'='Pessoa fictícia Teatro 2'), 'T13 histórico';
  perform set_config('request.jwt.claims',claims[4],true);
  assert jsonb_array_length(public.minhas_apresentacoes())=0, 'apresentação cancelada sai da área pessoal';
  execute 'reset role';
  assert (select x.estado from genesis_private.apresentacoes a join genesis_private.agenda_atividades x using(atividade_id) where a.apresentacao_id=a2)='cancelada', 'atividade própria cancelada';
  assert (select estado from genesis_private.agenda_atividades where atividade_id=ativ)='confirmada', 'celebração preservada';

  -- Permissões.
  assert not has_function_privilege('anon','public.teatro_painel(uuid)','execute')
    and not has_function_privilege('anon','public.apresentacao_salvar(uuid,uuid,jsonb)','execute')
    and not has_function_privilege('anon','public.minhas_apresentacoes()','execute')
    and not has_table_privilege('authenticated','genesis_private.apresentacoes','select')
    and not has_table_privilege('authenticated','genesis_private.apresentacao_elenco','select')
    and not has_table_privilege('authenticated','genesis_private.ensaio_convocacoes','select'), 'permissões';
  raise exception 'TESTE_OK teatro_v01';
end $test$;
