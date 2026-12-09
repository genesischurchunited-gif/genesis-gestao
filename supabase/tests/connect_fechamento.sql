-- DIR-CONNECT-FECHAMENTO-20261209 · A15-05 a A15-09. Dados fictícios, rollback.
-- (1) distribuição só manual; (2) encerrado sem resposta após 3 tentativas consecutivas válidas (24 h), reinício após efetivo;
-- (3) retorno da própria pessoa reabre encerrado sem resposta, sem duplicar, preservando histórico e responsável;
-- (4) observação opcional; (5) observações só para a equipe Connect no recorte de campus e atribuição.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; conta uuid; sessao uuid; pessoa uuid; usuario uuid; campus_alvo uuid; aviso uuid;
  pessoas uuid[]:='{}'; usuarios uuid[]:='{}'; claims text[]:='{}';
  contato uuid; outro uuid; dados jsonb; ficha jsonb; hist jsonb; total integer; versao integer;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  assert not has_function_privilege('authenticated','genesis_private.connect_reabrir_retorno()','execute');
  assert not has_function_privilege('anon','genesis_private.connect_reabrir_retorno()','execute');

  -- (1) Nenhuma função altera o responsável além da distribuição manual (connect_atribuir).
  select count(*) into total from pg_proc p join pg_namespace n on n.oid=p.pronamespace
   where n.nspname in ('public','genesis_private') and p.prokind='f'
     and pg_get_functiondef(p.oid) ~* 'connect_contatos[^;]*set[^;]*responsavel[[:space:]]*='
     and p.proname<>'connect_atribuir';
  assert total=0, 'Outra função distribui contatos';
  -- (5) Exportação, indicadores e painéis não leem observações.
  select count(*) into total from pg_proc p join pg_namespace n on n.oid=p.pronamespace
   where n.nspname='public' and p.proname ~ '^(connect_exportar|connect_indicadores|connect_painel|pastoral_painel)'
     and pg_get_functiondef(p.oid) ilike '%observacao%';
  assert total=0, 'Observação exposta fora do detalhe';

  -- Perfis: 1 líder BA, 2 integrante BA, 3 integrante BA, 4 líder RJ, 5 sem papel Connect em BA.
  for i in 1..5 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid(); campus_alvo:=case when i=4 then r else b end;
    insert into auth.users(id,email,email_confirmed_at) values(conta,'connect-fech-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia Fechamento '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,campus_alvo,now()-interval '1 day');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,campus_alvo,1);
    pessoas:=array_append(pessoas,pessoa); usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id)
    values(usuarios[1],'campus',b,'visualizador',usuarios[1]),(usuarios[2],'campus',b,'visualizador',usuarios[1]),
      (usuarios[3],'campus',b,'visualizador',usuarios[1]),(usuarios[4],'campus',r,'visualizador',usuarios[1]),
      (usuarios[5],'campus',b,'visualizador',usuarios[1]);
  insert into genesis_private.connect_equipe(campus_id,pessoa_id,papel,autor) values
    (b,pessoas[1],'lider',usuarios[1]),(b,pessoas[2],'integrante',usuarios[1]),(b,pessoas[3],'integrante',usuarios[1]),
    (r,pessoas[4],'lider',usuarios[1]);

  -- Acolhimento: entra sem responsável (nenhuma distribuição automática).
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  dados:=jsonb_build_object('nome','Retorno Fictício Fechamento','sexo','feminino','nascimento','1995-02-10',
    'telefone','75988887777','cidade','Feira de Santana','bairro','Fictício','classificacao','visitante',
    'intencao','integrar','canal','recepcao','primeira_visita',true);
  perform public.connect_acolher(gen_random_uuid(),b,dados);
  execute 'reset role';
  select c.contato_id into strict contato from genesis_private.connect_contatos c where c.campus_id=b and c.nome='Retorno Fictício Fechamento';
  assert (select c.responsavel is null from genesis_private.connect_contatos c where c.contato_id=contato), 'Distribuição automática';

  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true);
  perform public.connect_atribuir(gen_random_uuid(),b,array[contato],pessoas[2]);
  -- Integrante não distribui.
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin
    perform public.connect_atribuir(gen_random_uuid(),b,array[contato],pessoas[3]);
    raise exception 'Integrante distribuiu';
  exception when insufficient_privilege then null; end;

  -- (4) Observação opcional: contato sem observação e contato com observação.
  execute 'reset role';
  select c.versao into strict versao from genesis_private.connect_contatos c where c.contato_id=contato;
  execute 'set local role authenticated';
  perform public.connect_acompanhar(gen_random_uuid(),b,contato,versao,'contato',jsonb_build_object('canal','ligacao','resultado','efetivo'));
  execute 'reset role';
  select c.versao into strict versao from genesis_private.connect_contatos c where c.contato_id=contato;
  execute 'set local role authenticated';
  perform public.connect_acompanhar(gen_random_uuid(),b,contato,versao,'contato',
    jsonb_build_object('canal','whatsapp','resultado','efetivo','observacao','Observação fictícia confidencial'));
  begin
    execute 'reset role';
    select c.versao into strict versao from genesis_private.connect_contatos c where c.contato_id=contato;
    execute 'set local role authenticated';
    perform public.connect_acompanhar(gen_random_uuid(),b,contato,versao,'contato',
      jsonb_build_object('canal','whatsapp','resultado','efetivo','observacao',repeat('x',501)));
    raise exception 'Observação acima do limite aceita';
  exception when invalid_parameter_value then null; end;

  -- (5) Observação visível ao responsável e à liderança; negada a integrante não atribuído, perfil sem Connect e outro campus.
  hist:=public.connect_detalhes(b,contato);
  assert exists(select 1 from jsonb_array_elements(hist) e where e->'dados'->>'observacao'='Observação fictícia confidencial');
  perform set_config('request.jwt.claims',claims[1],true);
  hist:=public.connect_detalhes(b,contato);
  assert exists(select 1 from jsonb_array_elements(hist) e where e->'dados'->>'observacao'='Observação fictícia confidencial');
  assert position('Observação fictícia' in public.connect_painel(b)::text)=0, 'Observação no painel';
  perform set_config('request.jwt.claims',claims[3],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.connect_detalhes(b,contato); raise exception 'Integrante não atribuído leu';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[5],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.connect_detalhes(b,contato); raise exception 'Perfil sem Connect leu';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[4],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.connect_detalhes(b,contato); raise exception 'Outro campus leu';
  exception when insufficient_privilege then null; end;
  execute 'reset role';

  -- (2) Três tentativas consecutivas válidas; intervalo < 24 h não conta; efetivo reinicia.
  update genesis_private.connect_contatos set iniciado_em=now()-interval '10 days' where contato_id=contato;
  update genesis_private.connect_historico set registrado_em=now()-interval '10 days' where contato_id=contato;
  -- Inserções sequenciais: cada gatilho vê a linha do tempo anterior, como no uso real.
  insert into genesis_private.connect_historico(contato_id,tipo,autor,registrado_em,dados)
    values(contato,'contato',usuarios[2],now()-interval '9 days','{"resultado":"sem_resposta"}');
  insert into genesis_private.connect_historico(contato_id,tipo,autor,registrado_em,dados)
    values(contato,'contato',usuarios[2],now()-interval '8 days','{"resultado":"sem_resposta"}');
  insert into genesis_private.connect_historico(contato_id,tipo,autor,registrado_em,dados)
    values(contato,'contato',usuarios[2],now()-interval '7 days','{"resultado":"efetivo"}');
  insert into genesis_private.connect_historico(contato_id,tipo,autor,registrado_em,dados)
    values(contato,'contato',usuarios[2],now()-interval '6 days','{"resultado":"sem_resposta"}');
  insert into genesis_private.connect_historico(contato_id,tipo,autor,registrado_em,dados)
    values(contato,'contato',usuarios[2],now()-interval '6 days'+interval '3 hours','{"resultado":"sem_resposta"}');
  insert into genesis_private.connect_historico(contato_id,tipo,autor,registrado_em,dados)
    values(contato,'contato',usuarios[2],now()-interval '5 days','{"resultado":"sem_resposta"}');
  assert (select c.encerrado_em is null from genesis_private.connect_contatos c where c.contato_id=contato), 'Encerrou antes da 3ª válida';
  insert into genesis_private.connect_historico(contato_id,tipo,autor,registrado_em,dados)
    values(contato,'contato',usuarios[2],now()-interval '4 days','{"resultado":"sem_resposta"}');
  assert (select c.motivo='sem_retorno' and c.encerrado_em is not null from genesis_private.connect_contatos c where c.contato_id=contato);
  select count(*) into total from genesis_private.connect_historico where contato_id=contato;

  -- (3) Retorno pelo acolhimento interno: reabre, não duplica, mantém responsável e histórico, zera contagem.
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true);
  perform public.connect_acolher(gen_random_uuid(),b,dados||jsonb_build_object('primeira_visita',false));
  execute 'reset role';
  assert (select count(*) from genesis_private.connect_contatos c where c.campus_id=b and c.nome='Retorno Fictício Fechamento')=1, 'Identidade duplicada';
  assert (select c.encerrado_em is null and c.motivo is null and c.responsavel=pessoas[2] and c.iniciado_em>now()-interval '1 minute'
    from genesis_private.connect_contatos c where c.contato_id=contato), 'Não reabriu corretamente';
  assert (select count(*) from genesis_private.connect_historico where contato_id=contato)=total+2, 'Histórico não preservado';
  assert exists(select 1 from genesis_private.connect_historico h where h.contato_id=contato and h.tipo='reabertura'
    and h.autor is null and h.dados->>'automatico'='true' and h.dados->>'origem'='retorno' and h.dados->>'motivo_anterior'='sem_retorno');
  -- Contagem zerada: uma nova tentativa não encerra.
  insert into genesis_private.connect_historico(contato_id,tipo,autor,dados) values(contato,'contato',usuarios[2],'{"resultado":"sem_resposta"}');
  assert (select c.encerrado_em is null from genesis_private.connect_contatos c where c.contato_id=contato), 'Contagem não zerada';
  -- Acolhimento com ciclo ativo não cria reabertura.
  execute 'set local role authenticated';
  perform public.connect_acolher(gen_random_uuid(),b,dados);
  execute 'reset role';
  assert (select count(*) from genesis_private.connect_historico h where h.contato_id=contato and h.tipo='reabertura')=1, 'Reabertura em ciclo ativo';

  -- Encerramento por outro motivo não reabre automaticamente.
  dados:=dados||jsonb_build_object('nome','Integrado Fictício Fechamento','telefone','75977776666');
  execute 'set local role authenticated';
  perform public.connect_acolher(gen_random_uuid(),b,dados);
  execute 'reset role';
  select c.contato_id into strict outro from genesis_private.connect_contatos c where c.campus_id=b and c.nome='Integrado Fictício Fechamento';
  update genesis_private.connect_contatos set encerrado_em=now(),motivo='integrado' where contato_id=outro;
  execute 'set local role authenticated';
  perform public.connect_acolher(gen_random_uuid(),b,dados);
  execute 'reset role';
  assert (select c.motivo='integrado' and c.encerrado_em is not null from genesis_private.connect_contatos c where c.contato_id=outro), 'Reabriu outro motivo';

  -- Mesma pessoa em outro campus não reabre o caso da Bahia (isolamento).
  update genesis_private.connect_contatos set encerrado_em=now(),motivo='sem_retorno' where contato_id=contato;
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[4],true);
  perform public.connect_acolher(gen_random_uuid(),r,dados||jsonb_build_object('nome','Retorno Fictício Fechamento','telefone','75988887777'));
  execute 'reset role';
  assert (select c.motivo='sem_retorno' from genesis_private.connect_contatos c where c.contato_id=contato), 'Outro campus reabriu';
  -- Identificação segura: telefone diferente é outra ficha e não reabre.
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true);
  perform public.connect_acolher(gen_random_uuid(),b,dados||jsonb_build_object('nome','Retorno Fictício Fechamento','telefone','75911112222'));
  execute 'reset role';
  assert (select c.motivo='sem_retorno' from genesis_private.connect_contatos c where c.contato_id=contato), 'Reabriu por homônimo';

  -- (3) Retorno pelo formulário público (QR Code): mesma regra.
  delete from genesis_private.connect_publico where campus_id=b;
  update genesis_private.termos_lgpd set publicado_em=null where finalidade='connect_cadastro_inicial';
  insert into genesis_private.termos_lgpd(versao,idioma,conteudo,publicado_em,criado_em,finalidade)
    values('teste-fech-'||gen_random_uuid(),'pt','Aviso fictício de teste.',now()-interval '1 minute',now()-interval '2 minutes','connect_cadastro_inicial')
    returning termo_id into aviso;
  insert into genesis_private.connect_publico(campus_id,ativo,atualizado_por) values(b,true,usuarios[1]);
  ficha:=jsonb_build_object('nome','Retorno Fictício Fechamento','sexo','feminino','nascimento','1995-02-10','telefone','(75) 98888-7777',
    'cidade','Feira de Santana','bairro','Fictício','primeira_visita',false,'classificacao','visitante','intencao','integrar',
    'origem','recepcao','aviso',aviso,'ciente',true);
  execute 'set local role anon';
  perform set_config('request.jwt.claims','{"role":"anon"}',true);
  perform set_config('request.headers','{"cf-connecting-ip":"203.0.113.77"}',true);
  assert public.connect_publico_enviar('bahia',ficha)='{"recebido": true}'::jsonb;
  execute 'reset role';
  assert (select count(*) from genesis_private.connect_contatos c where c.campus_id=b and c.nome='Retorno Fictício Fechamento' and c.telefone='75988887777')=1;
  assert (select c.encerrado_em is null and c.responsavel=pessoas[2] from genesis_private.connect_contatos c where c.contato_id=contato), 'Público não reabriu';
  assert (select count(*) from genesis_private.connect_historico h where h.contato_id=contato and h.tipo='reabertura' and h.dados->>'automatico'='true')=2;
end
$test$;
select 'Connect fechamento: distribuição manual, três tentativas, reabertura por retorno, observação opcional e restrita verificadas' as resultado;
rollback;
