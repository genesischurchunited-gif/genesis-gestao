-- A15-03/04/05/07/08/09/22 · Formulário público, ciência, biblioteca, indicadores e exportação. Dados fictícios, rollback.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; conta uuid; sessao uuid; pessoa uuid; usuario uuid; campus_alvo uuid; aviso uuid;
  pessoas uuid[]:='{}'; usuarios uuid[]:='{}'; claims text[]:='{}'; contato uuid; modelo uuid; resultado jsonb; ficha jsonb;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  -- Superfície pública: somente leitura de configuração e envio.
  assert has_function_privilege('anon','public.connect_publico_enviar(text,jsonb)','execute');
  assert has_function_privilege('anon','public.connect_publico_config(text)','execute');
  assert not has_function_privilege('anon','public.connect_painel(uuid)','execute');
  assert not has_function_privilege('anon','public.connect_exportar(uuid,date,date)','execute');
  assert not has_table_privilege('anon','genesis_private.connect_publico_limites','select');

  for i in 1..4 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid(); campus_alvo:=case when i=4 then r else b end;
    insert into auth.users(id,email,email_confirmed_at) values(conta,'connect-publico-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia Público '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,campus_alvo,now()-interval '1 day');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,campus_alvo,1);
    pessoas:=array_append(pessoas,pessoa); usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id)
    values(usuarios[1],'campus',b,'visualizador',usuarios[1]),(usuarios[2],'campus',b,'visualizador',usuarios[1]),
      (usuarios[3],'campus',b,'visualizador',usuarios[1]),(usuarios[4],'campus',r,'visualizador',usuarios[1]);
  insert into genesis_private.connect_equipe(campus_id,pessoa_id,papel,autor) values
    (b,pessoas[1],'lider',usuarios[1]),(b,pessoas[2],'integrante',usuarios[1]),(r,pessoas[4],'lider',usuarios[1]);
  -- Isola o teste de configurações e avisos reais da homologação.
  delete from genesis_private.connect_publico where campus_id in (b,r);
  update genesis_private.termos_lgpd set publicado_em=null where finalidade='connect_cadastro_inicial';
  insert into genesis_private.termos_lgpd(versao,idioma,conteudo,publicado_em,criado_em,finalidade)
    values('teste-connect-'||gen_random_uuid(),'pt','Aviso fictício de teste.',now()-interval '1 minute',now()-interval '2 minutes','connect_cadastro_inicial')
    returning termo_id into aviso;

  -- Antes da ativação, o envio público é recusado.
  execute 'set local role anon';
  perform set_config('request.jwt.claims','{"role":"anon"}',true);
  perform set_config('request.headers','{"cf-connecting-ip":"203.0.113.10"}',true);
  assert (public.connect_publico_config('bahia')->>'ativo')::boolean=false;
  ficha:=jsonb_build_object('nome','Visitante Fictício Teste','sexo','masculino','nascimento','1990-05-01','telefone','(75) 98888-7777',
    'cidade','Feira de Santana','bairro','Centro','primeira_visita',true,'classificacao','visitante','intencao','integrar',
    'origem','recepcao','aviso',aviso,'ciente',true);
  begin
    perform public.connect_publico_enviar('bahia',ficha);
    raise exception 'Envio aceito com formulário inativo';
  exception when insufficient_privilege then null; end;
  begin
    perform public.connect_painel(b);
    raise exception 'Anônimo acessou o painel';
  exception when insufficient_privilege then null; end;

  -- Integrante não ativa; líder ativa somente com aviso publicado.
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin
    perform public.connect_publico_definir(gen_random_uuid(),b,true);
    raise exception 'Integrante ativou o formulário';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[1],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  perform public.connect_publico_definir(gen_random_uuid(),b,true);
  -- CDX-05: o Instagram vem só do Cadastro Base (redes ativas); sem rede ativa, nada é exibido.
  execute 'reset role';
  delete from genesis_private.campus_redes where campus_id=b and plataforma='instagram';
  assert public.connect_publico_config('bahia')->>'instagram' is null, 'sem reserva do Connect';
  insert into genesis_private.campus_redes(campus_id,plataforma,url,atualizado_por)
    values(b,'instagram','https://www.instagram.com/conta_ficticia/',usuarios[1]);
  execute 'set local role authenticated';

  execute 'set local role anon';
  perform set_config('request.jwt.claims','{"role":"anon"}',true);
  resultado:=public.connect_publico_config('bahia');
  assert (resultado->>'ativo')::boolean and resultado->'aviso'->>'id'=aviso::text and not (resultado ? 'contatos');
  assert resultado->>'instagram'='https://www.instagram.com/conta_ficticia/', 'Instagram do Cadastro Base';
  -- Validações: aviso divergente, campo obrigatório, menor sem ciência do responsável.
  begin perform public.connect_publico_enviar('bahia',ficha||'{"ciente":false}'); raise exception 'Sem ciência';
  exception when invalid_parameter_value then null; end;
  begin perform public.connect_publico_enviar('bahia',ficha-'telefone'); raise exception 'Sem telefone';
  exception when invalid_parameter_value then null; end;
  begin perform public.connect_publico_enviar('bahia',ficha||jsonb_build_object('nascimento',to_char(now()-interval '15 years','YYYY-MM-DD'),'nome','Menor Fictício Teste'));
    raise exception 'Menor sem responsável';
  exception when invalid_parameter_value then null; end;
  -- Robô (campo invisível) recebe resposta neutra e nada é gravado.
  assert public.connect_publico_enviar('bahia',ficha||'{"site":"spam"}')='{"recebido": true}'::jsonb;
  -- Novo e retorno: mesma resposta; um único contato, dois acolhimentos.
  assert public.connect_publico_enviar('bahia',ficha)='{"recebido": true}'::jsonb;
  assert public.connect_publico_enviar('bahia',ficha||'{"origem":"sala_pastoral","classificacao":"novo_convertido"}')='{"recebido": true}'::jsonb;
  perform public.connect_publico_enviar('bahia',ficha||jsonb_build_object('nascimento',to_char(now()-interval '15 years','YYYY-MM-DD'),
    'nome','Menor Fictício Teste','responsavel_ciente',true));
  execute 'reset role';
  select c.contato_id into strict contato from genesis_private.connect_contatos c where c.campus_id=b and c.nome='Visitante Fictício Teste';
  assert (select classificacao from genesis_private.connect_contatos where contato_id=contato)='visitante';
  assert (select count(*) from genesis_private.connect_historico h where h.contato_id=contato and h.tipo='acolhimento' and h.autor is null
    and h.dados->>'autoatendimento'='true' and h.dados->>'aviso'=aviso::text)=2;
  assert (select count(*) from genesis_private.connect_contatos c where c.campus_id=b and c.nome in ('Visitante Fictício Teste','Menor Fictício Teste'))=2;
  assert not exists(select 1 from genesis_private.connect_contatos c where c.pessoa_id is not null and c.contato_id=contato);
  -- Limite por rede: 6 por hora. Já foram 3 envios válidos; o robô e os envios recusados não permanecem contados.
  execute 'set local role anon';
  perform public.connect_publico_enviar('bahia',ficha);
  perform public.connect_publico_enviar('bahia',ficha);
  perform public.connect_publico_enviar('bahia',ficha);
  begin
    perform public.connect_publico_enviar('bahia',ficha);
    raise exception 'Limite por rede não aplicado';
  exception when program_limit_exceeded then null; end;
  perform set_config('request.headers','{"cf-connecting-ip":"203.0.113.11"}',true);
  perform public.connect_publico_enviar('bahia',ficha);
  execute 'reset role';
  assert not exists(select 1 from genesis_private.connect_publico_limites l where position('203.0.113' in encode(l.chave,'escape'))>0);

  -- Painel: alertas calculados no servidor e origem; integrante vê só seus contatos.
  update genesis_private.connect_contatos set iniciado_em=now()-interval '30 hours' where contato_id=contato;
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true);
  resultado:=(select x from jsonb_array_elements(public.connect_painel(b)->'contatos') x where x->>'contato_id'=contato::text);
  assert (resultado->>'primeiro_contato_atrasado')::boolean and resultado->>'origem'='recepcao';
  assert (select bool_or((x->>'menor')::boolean) from jsonb_array_elements(public.connect_painel(b)->'contatos') x);
  perform public.connect_atribuir(gen_random_uuid(),b,array[contato],pessoas[2]);
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  resultado:=public.connect_painel(b)->'contatos';
  assert jsonb_array_length(resultado)=1;
  -- Motivo "outro" exige detalhe; encerramento pelo integrante gera ciência pendente para a liderança.
  begin
    perform public.connect_acompanhar(gen_random_uuid(),b,contato,(resultado->0->>'versao')::integer,'encerramento','{"motivo":"outro"}');
    raise exception 'Outro sem detalhe';
  exception when invalid_parameter_value then null; end;
  perform public.connect_acompanhar(gen_random_uuid(),b,contato,(resultado->0->>'versao')::integer,'encerramento',
    '{"motivo":"outro","detalhe":"Mudou-se de cidade (fictício)"}');
  resultado:=public.connect_painel(b)->'contatos'->0;
  assert (resultado->>'ciencia_pendente')::boolean and resultado->>'detalhe_motivo' like 'Mudou-se%';
  begin
    perform public.connect_acompanhar(gen_random_uuid(),b,contato,(resultado->>'versao')::integer,'ciencia','{}');
    raise exception 'Integrante registrou ciência';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[1],true);
  resultado:=(select x from jsonb_array_elements(public.connect_painel(b)->'contatos') x where x->>'contato_id'=contato::text);
  perform public.connect_acompanhar(gen_random_uuid(),b,contato,(resultado->>'versao')::integer,'ciencia','{}');
  resultado:=(select x from jsonb_array_elements(public.connect_painel(b)->'contatos') x where x->>'contato_id'=contato::text);
  assert not (resultado->>'ciencia_pendente')::boolean;

  -- Biblioteca: liderança cria/edita modelo local; integrante só lê; global United não editável pelo campus.
  modelo:=public.connect_modelo_salvar(gen_random_uuid(),b,null,'{"categoria":"visitante","tipo":"mensagem","titulo":"Boas-vindas fictícia","conteudo":"Olá, {nome}!"}');
  perform public.connect_modelo_salvar(gen_random_uuid(),b,modelo,'{"categoria":"visitante","tipo":"mensagem","titulo":"Boas-vindas fictícia 2","conteudo":"Olá, {nome}!","versao":1}');
  begin
    perform public.connect_modelo_salvar(gen_random_uuid(),b,modelo,'{"categoria":"visitante","tipo":"mensagem","titulo":"Conflito","conteudo":"x","versao":1}');
    raise exception 'Conflito de versão não detectado';
  exception when serialization_failure then null; end;
  execute 'reset role';
  insert into genesis_private.connect_modelos(campus_id,categoria,tipo,titulo,conteudo,atualizado_por)
    values(null,'geral','orientacao','Orientação global fictícia','Texto global.',usuarios[1]) returning modelo_id into modelo;
  execute 'set local role authenticated';
  begin
    perform public.connect_modelo_salvar(gen_random_uuid(),b,modelo,'{"categoria":"geral","tipo":"orientacao","titulo":"Alterada","conteudo":"x","versao":1}');
    raise exception 'Campus alterou modelo global';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[2],true);
  assert jsonb_array_length(public.connect_modelos(b)->'modelos')>=2;
  begin
    perform public.connect_modelo_salvar(gen_random_uuid(),b,null,'{"categoria":"geral","tipo":"orientacao","titulo":"Integrante","conteudo":"x"}');
    raise exception 'Integrante editou biblioteca';
  exception when insufficient_privilege then null; end;
  begin
    perform public.connect_indicadores(b,current_date-30,current_date);
    raise exception 'Integrante consultou indicadores';
  exception when insufficient_privilege then null; end;

  -- Indicadores agregados para liderança; exportação nominal exige 2FA (aal1 recusado).
  perform set_config('request.jwt.claims',claims[1],true);
  resultado:=public.connect_indicadores(b,current_date-30,current_date+1);
  assert (resultado->>'total')::integer>=2 and (resultado->'por_origem'->>'recepcao')::integer>=1;
  begin
    perform public.connect_exportar(b,current_date-30,current_date+1);
    raise exception 'Exportação sem 2FA';
  exception when others then
    if sqlerrm='Exportação sem 2FA' then raise; end if;
  end;
  -- Outro campus não acessa.
  perform set_config('request.jwt.claims',claims[4],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin
    perform public.connect_indicadores(b,current_date-30,current_date);
    raise exception 'Outro campus consultou indicadores';
  exception when insufficient_privilege then null; end;
  assert (select count(*) from jsonb_array_elements(public.connect_painel(r)->'contatos') x where x->>'nome'='Visitante Fictício Teste')=0;
  execute 'reset role';
end
$test$;
select 'Connect público: ativação, aviso, validações, menor, robô, deduplicação, limite, alertas, ciência, biblioteca, indicadores e 2FA verificados' as resultado;
rollback;
