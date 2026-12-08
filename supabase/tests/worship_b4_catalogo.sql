-- Worship B4 · catálogo Vocal/Instrumental e transição do legado (A10 Complemento Worship integrado v1.0 §1 e deliberação 1).
-- Dados fictícios; transação com ROLLBACK.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; fuso text; hoje date; legado uuid; vocal uuid; instr uuid; adoracao uuid;
  conta uuid; sessao uuid; pessoa uuid; usuario uuid; pessoas uuid[]:='{}'; us uuid[]:='{}'; claims text[]:='{}';
  mapa jsonb; ctx jsonb; plano jsonb; tipo uuid; atividade uuid; f_legado uuid; f_vocal uuid; id1 uuid; ok boolean; n int;
begin
  select campus_id,fuso_iana into strict b,fuso from public.campus where codigo='bahia';
  hoje:=(statement_timestamp() at time zone fuso)::date;
  select componente_id,eixo_id into strict legado,adoracao from public.componentes_institucionais where codigo='worship';
  select componente_id into strict vocal from public.componentes_institucionais where codigo='worship_vocal';
  select componente_id into strict instr from public.componentes_institucionais where codigo='worship_instrumental';
  -- Catálogo: IDs estáveis, mesmo eixo, legado preservado (ID, nome, idade) e fora de novas operações.
  assert vocal='ff160b88-232a-4970-a56a-5ec810261b32' and instr='32ef9f62-8617-43ba-8fb0-b909ef2c6685', 'IDs estáveis';
  assert (select count(*) from public.componentes_institucionais where eixo_id=adoracao and componente_id in (vocal,instr) and ativo)=2, 'mesmo eixo, ativos';
  assert (select nome='Genesis Worship' and not ativo from public.componentes_institucionais where componente_id=legado), 'legado preservado e inativo';
  assert (select count(*) from public.componentes_institucionais where ativo)=27, '27 componentes operacionais (rc.54: Dança e Teatro)';
  assert (select count(*) from public.componentes_institucionais)=28, 'nenhum registro apagado';
  assert (select count(*) from public.eixos)=6, 'seis eixos';
  assert (select count(*) from public.componentes_institucionais where codigo in ('worship_vocal','worship_instrumental') and idade_minima_servico=12)=2, 'idade herdada do legado';

  -- 1 admin do campus; 2 líder fictício para os dois ministérios; 3 segundo líder; 4 genesiano sem designação.
  for i in 1..4 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'wb4-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia WB4 '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,b,now()-interval '30 days');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,b,1);
    pessoas:=array_append(pessoas,pessoa); us:=array_append(us,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id) values(us[1],'campus',b,'admin_campus',us[1]);
  -- Liderança histórica fictícia no legado: continua legível e pode ser encerrada, nunca criada.
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor,inicio_em,classe)
    values(b,legado,pessoas[3],us[1],now()-interval '5 days','principal');
  select funcao_id into f_legado from genesis_private.funcoes_ministeriais where componente_id=legado limit 1;
  insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(vocal,'Função fictícia WB4') returning funcao_id into f_vocal;
  insert into genesis_private.agenda_tipos(campus_id,nome) values(b,'Tipo fictício WB4') returning tipo_id into tipo;
  insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,fuso,frequencia,estado,visibilidade,autor)
    values(b,tipo,'Culto fictício WB4','','presencial',hoje+1+time '19:00',hoje+1+time '21:00',fuso,'unica','confirmada','campus',us[1]) returning atividade_id into atividade;

  -- Isolamento: o Homologa pode ter liderança principal real vigente; encerrada só nesta transação (ROLLBACK desfaz).
  update genesis_private.ministerio_liderancas set fim_em=statement_timestamp() where campus_id=b and componente_id in (vocal,instr) and fim_em is null;
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  -- Deliberação 1: mesma pessoa lidera os dois ministérios, com designações independentes.
  id1:=public.ministerio_lideranca_definir(gen_random_uuid(),b,vocal,pessoas[2],true,'principal');
  assert public.ministerio_lideranca_definir(gen_random_uuid(),b,instr,pessoas[2],true,'principal')<>id1, 'designações independentes';
  -- Legado: nova designação recusada; encerramento do histórico permitido.
  ok:=false; begin perform public.ministerio_lideranca_definir(gen_random_uuid(),b,legado,pessoas[4],true,'compartilhada');
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'legado fora de novas designações';
  ok:=false; begin perform public.ministerio_lideranca_definir(gen_random_uuid(),b,legado,pessoas[3],true,'compartilhada');
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'legado sem reclassificação';
  -- Autodesignação continua recusada nos novos ministérios.
  ok:=false; begin perform public.ministerio_lideranca_definir(gen_random_uuid(),b,vocal,pessoas[1],true,'compartilhada');
  exception when insufficient_privilege then ok:=true; end; assert ok, 'autodesignação recusada';
  -- Cursos: legado aparece só enquanto houver liderança vigente a encerrar; novos ministérios aparecem.
  ctx:=public.cursos_contexto(b);
  assert (select count(*) from jsonb_array_elements(ctx->'componentes') c where (c->>'componente_id')::uuid in (vocal,instr) and (c->>'designa')::boolean)=2, 'novos designáveis';
  assert exists(select 1 from jsonb_array_elements(ctx->'componentes') c where (c->>'componente_id')::uuid=legado and not (c->>'ativo')::boolean), 'legado com liderança a encerrar';
  perform public.ministerio_lideranca_definir(gen_random_uuid(),b,legado,pessoas[3],false);
  ctx:=public.cursos_contexto(b);
  assert not exists(select 1 from jsonb_array_elements(ctx->'componentes') c where (c->>'componente_id')::uuid=legado), 'legado sai após encerramento';
  execute 'reset role';
  assert (select count(*) from genesis_private.ministerio_liderancas where componente_id=legado and campus_id=b)=1, 'histórico do legado preservado';
  execute 'set local role authenticated';
  -- Mapa: 27 componentes ativos, Vocal e Instrumental com o mesmo líder, sem o legado.
  mapa:=public.mapa_institucional(b);
  select count(*) into n from jsonb_array_elements(mapa->'eixos') e, jsonb_array_elements(e->'componentes') c;
  assert n=27, 'mapa com 27 componentes';
  assert not exists(select 1 from jsonb_array_elements(mapa->'eixos') e, jsonb_array_elements(e->'componentes') c where c->>'codigo'='worship'), 'mapa sem legado';
  assert (select count(*) from jsonb_array_elements(mapa->'eixos') e, jsonb_array_elements(e->'componentes') c
    where c->>'codigo' in ('worship_vocal','worship_instrumental') and jsonb_array_length(c->'liderancas')=1)=2, 'líder nos dois ministérios';
  -- Escalas: funções do legado não são oferecidas para novas necessidades; as do Vocal, sim.
  select (x->>'id')::uuid into strict atividade from jsonb_array_elements(public.agenda_consultar(b,hoje+1,hoje+1)->'ocorrencias') x
   where x::text like '%Culto fictício WB4%';
  plano:=public.escala_planejamento(b,atividade,hoje+1);
  assert exists(select 1 from jsonb_array_elements(plano->'funcoes') f where (f->>'id')::uuid=f_vocal), 'função Vocal oferecida';
  assert f_legado is null or not exists(select 1 from jsonb_array_elements(plano->'funcoes') f where (f->>'id')::uuid=f_legado), 'função legada fora';
  -- Genesiano sem designação não designa.
  perform set_config('request.jwt.claims',claims[4],true);
  ok:=false; begin perform public.ministerio_lideranca_definir(gen_random_uuid(),b,instr,pessoas[3],true,'compartilhada');
  exception when insufficient_privilege then ok:=true; end; assert ok, 'sem competência recusado';
  raise notice 'Worship B4 catálogo e transição: OK';
end
$test$;
rollback;
