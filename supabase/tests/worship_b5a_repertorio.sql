-- Worship B5a · catálogo musical e repertório (A10 §§8–13; deliberações 2 e 3; W12–W15, W18). Dados fictícios; ROLLBACK.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; fuso text; hoje date; vocal uuid; instr uuid; midia uuid; tipo uuid; termo uuid;
  conta uuid; sessao uuid; pessoa uuid; usuario uuid; pessoas uuid[]:='{}'; us uuid[]:='{}'; claims text[]:='{}';
  f_voz uuid; f_cond uuid; f_proj uuid; ocA uuid; ocU uuid; dA date; dU date; agora timestamp;
  mA uuid; mB uuid; mC uuid; mD uuid; v1 uuid; v2 uuid; v3 uuid; v4 uuid; j jsonb; ok boolean; opx uuid; msg text;
begin
  select campus_id,fuso_iana into strict b,fuso from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  agora:=(statement_timestamp() at time zone fuso); hoje:=agora::date; dA:=hoje+3;
  select componente_id into strict vocal from public.componentes_institucionais where codigo='worship_vocal';
  select componente_id into strict instr from public.componentes_institucionais where codigo='worship_instrumental';
  select componente_id into strict midia from public.componentes_institucionais where codigo='midia';
  insert into genesis_private.termos_lgpd(versao,idioma,conteudo,publicado_em,finalidade)
    values('teste-wb5-'||gen_random_uuid(),'pt','Texto fictício de teste do Termo do Genesiano.',now(),'genesiano') returning termo_id into termo;
  -- 1 admin; 2 líder principal Vocal; 3 líder Instrumental; 4 Condutor escalado; 5 integrante Vocal; 6 liderança compartilhada Vocal;
  -- 7 Genesiano sem papel; 8 integrante da Mídia (projeção).
  for i in 1..8 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'wb5-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia WB5 '||i) returning pessoa_id into pessoa;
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
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor,classe) values
    (b,vocal,pessoas[2],us[1],'principal'),(b,instr,pessoas[3],us[1],'principal'),(b,vocal,pessoas[6],us[1],'compartilhada');
  insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(vocal,'Voz fictícia WB5') returning funcao_id into f_voz;
  insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(vocal,'Condutor do Culto') returning funcao_id into f_cond;
  insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(midia,'Projeção fictícia WB5') returning funcao_id into f_proj;
  insert into genesis_private.agenda_tipos(campus_id,nome) values(b,'Tipo fictício WB5') returning tipo_id into tipo;
  insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,fuso,frequencia,estado,visibilidade,autor) values
    (b,tipo,'Culto fictício WB5 A','','presencial',dA+time '19:00',dA+time '21:00',fuso,'unica','confirmada','campus',us[1]),
    (b,tipo,'Culto fictício WB5 U','','presencial',date_trunc('minute',agora)+interval '3 hours',date_trunc('minute',agora)+interval '5 hours',fuso,'unica','confirmada','campus',us[1]);
  dU:=(date_trunc('minute',agora)+interval '3 hours')::date;

  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  select (x->>'id')::uuid into strict ocA from jsonb_array_elements(public.agenda_consultar(b,dA,dA)->'ocorrencias') x where x->>'titulo'='Culto fictício WB5 A';
  select (x->>'id')::uuid into strict ocU from jsonb_array_elements(public.agenda_consultar(b,dU,dU)->'ocorrencias') x where x->>'titulo'='Culto fictício WB5 U';
  -- Mídia: admin vincula, designa e publica a projeção.
  perform public.ministerio_vinculo_definir(gen_random_uuid(),b,midia,pessoas[8],true,true,true);
  perform public.ministerio_funcao_atribuir(gen_random_uuid(),b,midia,pessoas[8],f_proj,true);
  perform public.escala_designar(gen_random_uuid(),b,ocA,dA,midia,f_proj,pessoas[8]);
  perform public.escala_publicar(gen_random_uuid(),b,ocA,dA,midia);
  -- Vocal: Condutor e voz escalados e publicados.
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  perform public.ministerio_vinculo_definir(gen_random_uuid(),b,vocal,pessoas[4],true,true,true);
  perform public.ministerio_funcao_atribuir(gen_random_uuid(),b,vocal,pessoas[4],f_cond,true);
  perform public.ministerio_vinculo_definir(gen_random_uuid(),b,vocal,pessoas[5],true,true,true);
  perform public.ministerio_funcao_atribuir(gen_random_uuid(),b,vocal,pessoas[5],f_voz,true);
  perform public.escala_designar(gen_random_uuid(),b,ocA,dA,vocal,f_cond,pessoas[4]);
  perform public.escala_designar(gen_random_uuid(),b,ocA,dA,vocal,f_voz,pessoas[5]);
  perform public.escala_publicar(gen_random_uuid(),b,ocA,dA,vocal);

  -- W12: catálogo do campus pelo líder; duplicidade, link inválido e outro campus.
  opx:=gen_random_uuid();
  mA:=public.musica_salvar(opx,b,null,'Música fictícia A','Intérprete fictício','https://example.invalid/a','D');
  assert public.musica_salvar(opx,b,null,'Música fictícia A','Intérprete fictício','https://example.invalid/a','D')=mA, 'idempotente';
  mB:=public.musica_salvar(gen_random_uuid(),b,null,'Música fictícia B',null,null,null);
  mC:=public.musica_salvar(gen_random_uuid(),b,null,'Música fictícia C','Outro intérprete fictício',null,'Bb');
  ok:=false; begin perform public.musica_salvar(gen_random_uuid(),b,null,' música fictícia a ','intérprete fictício');
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'duplicada no campus';
  ok:=false; begin perform public.musica_salvar(gen_random_uuid(),b,null,'Música fictícia E',null,'javascript:alert(1)');
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'link só http ou https';
  ok:=false; begin perform public.musicas_catalogo(r);
  exception when insufficient_privilege then ok:=true; end; assert ok, 'catálogo de outro campus';
  assert jsonb_array_length(public.musicas_catalogo(b)->'musicas')=3 and (public.musicas_catalogo(b)->>'pode_gerir')::boolean, 'catálogo do líder';

  -- Condutor escalado (Modo Genesiano): consulta, acrescenta música, não edita nem homologa; propõe repertório.
  perform set_config('request.jwt.claims',claims[4],true);
  j:=public.musicas_catalogo(b);
  assert not (j->>'pode_gerir')::boolean and jsonb_array_length(j->'musicas')=3, 'catálogo do Condutor';
  mD:=public.musica_salvar(gen_random_uuid(),b,null,'Música fictícia D',null,'http://example.invalid/d',null);
  ok:=false; begin perform public.musica_salvar(gen_random_uuid(),b,mA,'Renomeada pelo Condutor');
  exception when insufficient_privilege then ok:=true; end; assert ok, 'Condutor não edita música';
  ok:=false; begin perform public.repertorio_salvar(gen_random_uuid(),b,ocA,dA,jsonb_build_array(jsonb_build_object('musica_id',mA)),true);
  exception when insufficient_privilege then ok:=true; end; assert ok, 'Condutor não homologa';
  -- W13/W15: tom de execução por item; medley com repetição e ordem interna.
  v1:=public.repertorio_salvar(gen_random_uuid(),b,ocA,dA,jsonb_build_array(
    jsonb_build_object('tipo','musica','musica_id',mA,'tom','E'),
    jsonb_build_object('tipo','medley','itens',jsonb_build_array(jsonb_build_object('musica_id',mB),jsonb_build_object('musica_id',mC,'tom','C'),jsonb_build_object('musica_id',mB)))));
  ok:=false; begin perform public.repertorio_salvar(gen_random_uuid(),b,ocA,dA,jsonb_build_array(jsonb_build_object('tipo','medley','itens',jsonb_build_array(jsonb_build_object('musica_id',mB)))));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'medley com uma música';
  ok:=false; begin perform public.repertorio_salvar(gen_random_uuid(),b,ocA,dA,jsonb_build_array(jsonb_build_object('musica_id',mA,'tom','tom muito comprido')));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'tom com até 12 caracteres';
  ok:=false; begin perform public.repertorio_salvar(gen_random_uuid(),b,ocU,dU,jsonb_build_array(jsonb_build_object('musica_id',mA)));
  exception when insufficient_privilege then ok:=true; end; assert ok, 'Condutor só no culto em que está escalado';
  j:=public.repertorio_culto(b,ocA,dA);
  assert (j->>'pode_editar')::boolean and not (j->>'pode_homologar')::boolean and j->'homologada'='null'::jsonb and (j#>>'{proposta,versao}')::int=1, 'proposta do Condutor';

  -- Integrante: sem homologada ainda; não vê proposta. Terceiro: sem acesso.
  perform set_config('request.jwt.claims',claims[5],true);
  j:=public.repertorio_culto(b,ocA,dA);
  assert j->'homologada'='null'::jsonb and j->'proposta'='null'::jsonb and not (j->>'pode_editar')::boolean, 'integrante sem proposta';
  perform set_config('request.jwt.claims',claims[7],true);
  ok:=false; begin perform public.repertorio_culto(b,ocA,dA);
  exception when insufficient_privilege then ok:=true; end; assert ok, 'terceiro sem repertório';
  -- W14: Instrumental e liderança compartilhada não homologam.
  perform set_config('request.jwt.claims',claims[3],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  ok:=false; begin perform public.repertorio_homologar(gen_random_uuid(),b,v1);
  exception when insufficient_privilege then ok:=true; end; assert ok, 'Instrumental não homologa';
  assert public.repertorio_culto(b,ocA,dA)->'proposta'='null'::jsonb, 'Instrumental lê, não edita';
  perform set_config('request.jwt.claims',claims[6],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  ok:=false; begin perform public.repertorio_homologar(gen_random_uuid(),b,v1);
  exception when insufficient_privilege then ok:=true; end; assert ok, 'compartilhada não homologa';
  -- Líder principal Vocal homologa.
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.repertorio_homologar(gen_random_uuid(),b,v1);
  ok:=false; begin perform public.repertorio_homologar(gen_random_uuid(),b,v1);
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'já homologada';
  perform set_config('request.jwt.claims',claims[5],true);
  j:=public.repertorio_culto(b,ocA,dA);
  assert (j#>>'{homologada,versao}')::int=1 and j#>>'{homologada,itens,0,tom}'='E' and j#>>'{homologada,itens,0,tom_original}'='D'
    and jsonb_array_length(j#>'{homologada,itens,1,itens}')=3 and j#>>'{homologada,itens,1,itens,2,nome}'='Música fictícia B'
    and j#>>'{homologada,itens,1,itens,1,tom}'='C', 'versão homologada com ordem, medley e tons';
  perform set_config('request.jwt.claims',claims[8],true);
  assert (public.repertorio_culto(b,ocA,dA)#>>'{homologada,versao}')::int=1, 'projeção da Mídia lê a homologada';

  -- Nova proposta não substitui a homologada até nova homologação; só a última proposta é homologável.
  perform set_config('request.jwt.claims',claims[4],true);
  v2:=public.repertorio_salvar(gen_random_uuid(),b,ocA,dA,jsonb_build_array(jsonb_build_object('musica_id',mD)));
  perform set_config('request.jwt.claims',claims[5],true);
  assert (public.repertorio_culto(b,ocA,dA)#>>'{homologada,versao}')::int=1, 'homologada anterior vigente';
  perform set_config('request.jwt.claims',claims[4],true);
  v3:=public.repertorio_salvar(gen_random_uuid(),b,ocA,dA,jsonb_build_array(jsonb_build_object('musica_id',mD),jsonb_build_object('musica_id',mA)));
  perform set_config('request.jwt.claims',claims[2],true);
  ok:=false; begin perform public.repertorio_homologar(gen_random_uuid(),b,v2);
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'só a última proposta';
  perform public.repertorio_homologar(gen_random_uuid(),b,v3);
  -- Líder salva já homologando.
  v4:=public.repertorio_salvar(gen_random_uuid(),b,ocA,dA,jsonb_build_array(jsonb_build_object('musica_id',mC)),true);
  j:=public.repertorio_culto(b,ocA,dA);
  assert (j#>>'{homologada,versao}')::int=4 and j->'proposta'='null'::jsonb and jsonb_array_length(j->'historico')=4, 'histórico de versões';
  assert not (j->>'urgente')::boolean, 'sem urgência a 3 dias';
  -- Edição e retirada no catálogo preservam o histórico das versões.
  perform public.musica_salvar(gen_random_uuid(),b,mA,'Música fictícia A renomeada','Intérprete fictício','https://example.invalid/a','D',true);
  perform public.musica_salvar(gen_random_uuid(),b,mB,'Música fictícia B',null,null,null,false);
  execute 'reset role';
  assert (select itens#>>'{0,nome}' from genesis_private.repertorio_versoes where versao_id=v1)='Música fictícia A', 'histórico preserva nome antigo';
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[4],true);
  assert jsonb_array_length(public.musicas_catalogo(b)->'musicas')=3, 'retirada some para o Condutor';
  ok:=false; begin perform public.repertorio_salvar(gen_random_uuid(),b,ocA,dA,jsonb_build_array(jsonb_build_object('musica_id',mB)));
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'música retirada não entra';
  -- A10 §13: culto em até 24 horas sem homologada é urgente (não bloqueia).
  perform set_config('request.jwt.claims',claims[2],true);
  assert (public.repertorio_culto(b,ocU,dU)->>'urgente')::boolean, 'urgente';
  perform public.repertorio_salvar(gen_random_uuid(),b,ocU,dU,jsonb_build_array(jsonb_build_object('musica_id',mA)),true);
  assert not (public.repertorio_culto(b,ocU,dU)->>'urgente')::boolean, 'urgência resolvida';

  execute 'reset role';
  assert (select count(*) from genesis_private.eventos_auditoria where acao in ('musica_salvar','repertorio_salvar','repertorio_homologar') and ator_usuario_id=any(us))=13,
    'auditoria: '||(select count(*) from genesis_private.eventos_auditoria where acao in ('musica_salvar','repertorio_salvar','repertorio_homologar') and ator_usuario_id=any(us));
  assert not has_function_privilege('anon','public.repertorio_culto(uuid,uuid,date)','execute')
    and not has_function_privilege('anon','public.musicas_catalogo(uuid)','execute')
    and not has_function_privilege('authenticated','genesis_private.repertorio_itens(uuid,jsonb)','execute')
    and not has_table_privilege('authenticated','genesis_private.musicas','select')
    and not has_table_privilege('authenticated','genesis_private.repertorio_versoes','select'), 'permissões';
  raise notice 'worship_b5a_repertorio: OK';
end $test$;
rollback;
