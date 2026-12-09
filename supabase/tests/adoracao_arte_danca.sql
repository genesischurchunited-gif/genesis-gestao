-- SOL-ENG01-ADORACAO-ARTE-DANCA-20261209 · Arte Profética e Dança utilizáveis separadamente (Equipes e Escalas existentes).
-- Liderança, equipe e escala próprias; campus positivo/negativo; idade mínima nula em Dança e autorização do responsável; regressão Worship.
-- Dados fictícios; ROLLBACK.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; fuso text; hoje date; dA date; arte uuid; danca uuid; vocal uuid; instr uuid; tipo uuid; termo uuid;
  conta uuid; sessao uuid; pessoa uuid; usuario uuid; pessoas uuid[]:='{}'; us uuid[]:='{}'; claims text[]:='{}';
  f_arte uuid; f_danca uuid; f_voz uuid; oc uuid; ctx jsonb; nomes text[]; ok boolean; d1 uuid;
begin
  select campus_id,fuso_iana into strict b,fuso from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  hoje:=(statement_timestamp() at time zone fuso)::date; dA:=hoje+1;
  select componente_id into strict arte from public.componentes_institucionais where codigo='arte' and ativo;
  select componente_id into strict danca from public.componentes_institucionais where codigo='danca' and ativo;
  select componente_id into strict vocal from public.componentes_institucionais where codigo='worship_vocal' and ativo;
  select componente_id into strict instr from public.componentes_institucionais where codigo='worship_instrumental' and ativo;
  -- Catálogo preservado: Dança sem idade mínima (nulidade intencional); Arte com 10 anos.
  assert (select idade_minima_servico from public.componentes_institucionais where componente_id=danca) is null, 'Dança sem idade mínima';
  assert (select idade_minima_servico from public.componentes_institucionais where componente_id=arte)=10, 'Arte com 10 anos';
  -- Escala: cada um é grupo próprio; Worship Vocal e Instrumental continuam no grupo worship.
  assert genesis_private.escala_grupo(arte)=arte::text and genesis_private.escala_grupo(danca)=danca::text, 'grupos próprios';
  assert genesis_private.escala_grupo(vocal)='worship' and genesis_private.escala_grupo(instr)='worship', 'grupo Worship preservado';
  insert into genesis_private.termos_lgpd(versao,idioma,conteudo,publicado_em,finalidade)
    values('teste-ad-'||gen_random_uuid(),'pt','Texto fictício de teste do Termo do Genesiano.',now(),'genesiano') returning termo_id into termo;
  -- 1 admin Bahia; 2 líder Arte; 3 líder Dança; 4 líder Vocal; 5 integrante adulto elegível; 6 menor de 8 anos;
  -- 7 líder de Arte no Rio; 8 Genesiano sem papel.
  for i in 1..8 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'ad-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia AD '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,case when i=7 then r else b end,now()-interval '30 days');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,case when i=7 then r else b end,1);
    insert into genesis_private.batismos(pessoa_id,data_batismo,igreja,forma,reconhecido_por_usuario_id,campus_contexto_id)
      values(pessoa,'2010-01-01','Igreja fictícia','imersao',usuario,case when i=7 then r else b end);
    insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,registrado_por)
      values(pessoa,case when i=6 then current_date-interval '8 years' else '1990-01-01' end,usuario);
    if i in (5,6) then
      insert into genesis_private.aceites_lgpd(pessoa_id,termo_id,aceito_por_pessoa_id,qualidade_aceitante,forma,aceito_em,registrado_por_usuario_id)
        values(pessoa,termo,pessoa,'propria_pessoa','digital',now()-interval '1 minute',usuario);
      insert into genesis_private.trilha_excecoes(campus_id,pessoa_id,tipo,justificativa,concedida_por) values
        (b,pessoa,'trilha','Excepcionalidade fictícia de teste',usuario),(b,pessoa,'gabinete','Excepcionalidade fictícia de teste',usuario);
    end if;
    pessoas:=array_append(pessoas,pessoa); us:=array_append(us,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id) values(us[1],'campus',b,'admin_campus',us[1]);
  -- Isolamento: lideranças vigentes desses ministérios na Bahia/Rio encerradas só nesta transação (ROLLBACK desfaz).
  update genesis_private.ministerio_liderancas set fim_em=statement_timestamp()
   where campus_id in (b,r) and componente_id in (arte,danca,vocal,instr) and fim_em is null;
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor,classe) values
    (b,arte,pessoas[2],us[1],'principal'),(b,danca,pessoas[3],us[1],'principal'),(b,vocal,pessoas[4],us[1],'principal'),(r,arte,pessoas[7],us[1],'principal');
  insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(arte,'Pintura fictícia AD') returning funcao_id into f_arte;
  insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(danca,'Coreografia fictícia AD') returning funcao_id into f_danca;
  insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(vocal,'Voz fictícia AD') returning funcao_id into f_voz;
  insert into genesis_private.agenda_tipos(campus_id,nome) values(b,'Tipo fictício AD') returning tipo_id into tipo;
  insert into genesis_private.agenda_atividades(campus_id,tipo_id,titulo,descricao,modalidade,inicio_local,fim_local,fuso,frequencia,estado,visibilidade,autor) values
    (b,tipo,'Culto fictício AD','','presencial',dA+time '19:00',dA+time '21:00',fuso,'unica','confirmada','campus',us[1]);

  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  select (x->>'id')::uuid into strict oc from jsonb_array_elements(public.agenda_consultar(b,dA,dA)->'ocorrencias') x where x->>'titulo'='Culto fictício AD';

  -- Equipes: cada liderança vê só o próprio ministério (destino navegável abre o ministério certo).
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  select array_agg(m->>'nome' order by m->>'nome') into nomes from jsonb_array_elements(public.ministerio_equipes_contexto(b)) m;
  assert nomes=array['Arte Profética'], 'líder de Arte vê só Arte: '||coalesce(array_to_string(nomes,','),'—');
  ok:=false; begin perform public.ministerio_equipe(b,danca); exception when insufficient_privilege then ok:=true; end; assert ok, 'líder de Arte não lê Dança';
  ok:=false; begin perform public.ministerio_vinculo_definir(gen_random_uuid(),b,danca,pessoas[5],true,true,true); exception when insufficient_privilege then ok:=true; end;
  assert ok, 'líder de Arte não vincula em Dança';
  perform public.ministerio_vinculo_definir(gen_random_uuid(),b,arte,pessoas[5],true,true,true);
  perform public.ministerio_funcao_atribuir(gen_random_uuid(),b,arte,pessoas[5],f_arte,true);
  ok:=false; begin perform public.ministerio_funcao_atribuir(gen_random_uuid(),b,arte,pessoas[5],f_danca,true); exception when others then ok:=true; end;
  assert ok, 'função de Dança não entra em Arte';
  assert (public.ministerio_equipe(b,arte)->'integrantes')::text like '%Pessoa fictícia AD 5%', 'integrante na equipe de Arte';

  perform set_config('request.jwt.claims',claims[3],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  select array_agg(m->>'nome' order by m->>'nome') into nomes from jsonb_array_elements(public.ministerio_equipes_contexto(b)) m;
  assert nomes=array['Dança'], 'líder de Dança vê só Dança: '||coalesce(array_to_string(nomes,','),'—');
  assert (public.ministerio_equipe(b,danca)->'integrantes')::text not like '%Pessoa fictícia AD 5%', 'vínculo de Arte não aparece entre integrantes de Dança';
  perform public.ministerio_vinculo_definir(gen_random_uuid(),b,danca,pessoas[5],true,true,true);
  perform public.ministerio_funcao_atribuir(gen_random_uuid(),b,danca,pessoas[5],f_danca,true);
  ok:=false; begin perform public.ministerio_equipe(b,arte); exception when insufficient_privilege then ok:=true; end; assert ok, 'líder de Dança não lê Arte';

  -- Worship (regressão): líder Vocal vê só Vocal; Arte e Dança não entram na equipe nem na escala do Worship.
  perform set_config('request.jwt.claims',claims[4],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  select array_agg(m->>'nome' order by m->>'nome') into nomes from jsonb_array_elements(public.ministerio_equipes_contexto(b)) m;
  assert nomes=array['Worship Vocal'], 'líder Vocal vê só Vocal: '||coalesce(array_to_string(nomes,','),'—');
  assert (public.ministerio_equipe(b,vocal)->'integrantes')::text not like '%Pessoa fictícia AD 5%', 'Arte/Dança fora dos integrantes do Worship';

  -- Escala: necessidades e designação por ministério; cada liderança vê e edita só o próprio.
  execute 'reset role';
  insert into genesis_private.escala_necessidades(ocorrencia_id,campus_id,funcao_id,versao,vagas,autor) values
    (oc,b,f_arte,1,1,us[1]),(oc,b,f_danca,1,1,us[1]),(oc,b,f_voz,1,1,us[1]);
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[2],true);
  select array_agg(m->>'nome' order by m->>'nome') into nomes from jsonb_array_elements(public.escala_culto(b,oc,dA)->'ministerios') m;
  assert nomes=array['Arte Profética'], 'escala do líder de Arte: '||coalesce(array_to_string(nomes,','),'—');
  d1:=public.escala_designar(gen_random_uuid(),b,oc,dA,arte,f_arte,pessoas[5]);
  ok:=false; begin perform public.escala_designar(gen_random_uuid(),b,oc,dA,danca,f_danca,pessoas[5]); exception when insufficient_privilege then ok:=true; end;
  assert ok, 'líder de Arte não escala em Dança';
  perform set_config('request.jwt.claims',claims[3],true);
  select array_agg(m->>'nome' order by m->>'nome') into nomes from jsonb_array_elements(public.escala_culto(b,oc,dA)->'ministerios') m;
  assert nomes=array['Dança'], 'escala do líder de Dança: '||coalesce(array_to_string(nomes,','),'—');
  assert (select count(*) from jsonb_array_elements(public.escala_culto(b,oc,dA)->'ministerios'->0->'designacoes'))=0, 'designação de Arte não aparece em Dança';
  perform set_config('request.jwt.claims',claims[4],true);
  select array_agg(m->>'nome' order by m->>'nome') into nomes from jsonb_array_elements(public.escala_culto(b,oc,dA)->'ministerios') m;
  assert nomes=array['Worship Vocal'], 'escala do líder Vocal: '||coalesce(array_to_string(nomes,','),'—');

  -- Campus negativo: líder de Arte do Rio e Genesiano sem papel não acessam Arte da Bahia.
  perform set_config('request.jwt.claims',claims[7],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert public.ministerio_equipes_contexto(b)='[]'::jsonb, 'Rio sem Equipes na Bahia';
  ok:=false; begin perform public.ministerio_equipe(b,arte); exception when insufficient_privilege then ok:=true; end; assert ok, 'Rio não lê Arte da Bahia';
  ok:=false; begin perform public.escala_culto(b,oc,dA); exception when insufficient_privilege then ok:=true; end; assert ok, 'Rio sem escala da Bahia';
  select array_agg(m->>'nome') into nomes from jsonb_array_elements(public.ministerio_equipes_contexto(r)) m;
  assert nomes=array['Arte Profética'], 'líder do Rio vê Arte no próprio campus';
  perform set_config('request.jwt.claims',claims[8],true);
  assert public.ministerio_equipes_contexto(b)='[]'::jsonb, 'Genesiano sem papel sem Equipes';
  ok:=false; begin perform public.ministerio_equipe(b,danca); exception when insufficient_privilege then ok:=true; end; assert ok, 'Genesiano sem papel não lê Dança';

  -- Menor: Dança sem idade mínima, mas exige autorização do responsável; Arte aplica a idade mínima de 10 anos.
  execute 'reset role';
  assert 'Autorização do responsável legal para o serviço'=any(genesis_private.servico_pendencias(b,pessoas[6],danca,null)), 'Dança: autorização do responsável';
  assert not 'Idade mínima do ministério'=any(genesis_private.servico_pendencias(b,pessoas[6],danca,null)), 'Dança: sem idade mínima';
  assert 'Idade mínima do ministério'=any(genesis_private.servico_pendencias(b,pessoas[6],arte,null)), 'Arte: idade mínima';
  assert (select count(*) from genesis_private.escala_designacoes where designacao_id=d1 and componente_id=arte)=1, 'designação gravada em Arte';
  raise exception 'TESTE_OK ADORACAO-ARTE-DANCA';
end $test$;
rollback;
