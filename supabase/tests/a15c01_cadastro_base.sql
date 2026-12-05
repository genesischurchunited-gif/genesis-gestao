-- A15-C01-R001 a R006 · Cadastro Base, pendências, redes, canais, contribuições sem 2FA, histórico e alertas.
-- Dados fictícios; tudo dentro de transação com ROLLBACK.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; conta uuid; sessao uuid; pessoa uuid; usuario uuid; campus_alvo uuid;
  pessoas uuid[]:='{}'; usuarios uuid[]:='{}'; claims text[]:='{}'; contas uuid[]:='{}'; sessoes uuid[]:='{}';
  base jsonb; pend jsonb; rede uuid; canal uuid; pix uuid; conta_banco uuid; v integer; pub jsonb; aal2 text; n integer;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  assert not has_table_privilege('authenticated','genesis_private.campus_contribuicoes','select');
  assert not has_function_privilege('anon','public.cadastro_contribuicao_salvar(uuid,uuid,uuid,integer,jsonb)','execute');
  assert not has_function_privilege('anon','public.contribuicoes_campus(uuid)','execute');
  assert has_function_privilege('anon','public.campus_publico(text)','execute');

  -- 1 admin do campus, 2 líder de Comunicação, 3 Tesouraria, 4 pastor responsável, 5 genesiano, 6 admin de outro campus, 7 integrante de Comunicação.
  for i in 1..7 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid(); campus_alvo:=case when i=6 then r else b end;
    insert into auth.users(id,email,email_confirmed_at) values(conta,'c01-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia C01 '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,campus_alvo,now()-interval '1 day');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,campus_alvo,1);
    pessoas:=array_append(pessoas,pessoa); usuarios:=array_append(usuarios,usuario); contas:=array_append(contas,conta); sessoes:=array_append(sessoes,sessao);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id) values
    (usuarios[1],'campus',b,'admin_campus',usuarios[1]),(usuarios[2],'campus',b,'visualizador',usuarios[1]),
    (usuarios[3],'campus',b,'visualizador',usuarios[1]),(usuarios[4],'campus',b,'visualizador',usuarios[1]),
    (usuarios[5],'campus',b,'visualizador',usuarios[1]),(usuarios[6],'campus',r,'admin_campus',usuarios[1]),
    (usuarios[7],'campus',b,'visualizador',usuarios[1]);
  insert into genesis_private.comunicacao_equipe(campus_id,pessoa_id,papel,inicio) values
    (b,pessoas[2],'lider',now()-interval '1 day'),(b,pessoas[7],'integrante',now()-interval '1 day');
  insert into genesis_private.connect_equipe(campus_id,pessoa_id,papel,autor) values(b,pessoas[2],'integrante',usuarios[1]);
  aal2:=jsonb_build_object('sub',contas[1],'role','authenticated','aal','aal2','session_id',sessoes[1],
    'amr',jsonb_build_array(jsonb_build_object('method','totp','timestamp',extract(epoch from now())::bigint-60)))::text;

  execute 'set local role authenticated';
  -- Pendências iniciais e acesso por papel.
  perform set_config('request.jwt.claims',claims[5],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.cadastro_base(b); raise exception 'Genesiano abriu o Cadastro Base';
  exception when insufficient_privilege then null; end;
  assert public.cadastro_base_contexto()='[]'::jsonb;
  perform set_config('request.jwt.claims',claims[7],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.cadastro_base(b); raise exception 'Integrante de Comunicação abriu o Cadastro Base';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[6],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.cadastro_base(b); raise exception 'Admin de outro campus abriu o Cadastro Base';
  exception when insufficient_privilege then null; end;
  assert not public.cadastro_base_contexto() @> to_jsonb(array[b]);

  -- Designação de pastor responsável e Tesouraria exige 2FA e não admite autodesignação.
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  base:=public.cadastro_base(b);
  assert (base->'permissoes'->>'admin')::boolean and (base->'permissoes'->>'financeiro')::boolean;
  assert exists(select 1 from jsonb_array_elements(base->'pendencias') x where x->>'codigo'='pastor' and x->>'nivel'='obrigatorio' and x->>'destino'='responsaveis');
  assert not exists(select 1 from jsonb_array_elements(base->'pendencias') x where x->>'codigo'='contribuicoes' and x->>'nivel'='obrigatorio'), 'nenhum requisito financeiro obrigatório';
  begin perform public.cadastro_responsavel_definir(gen_random_uuid(),b,pessoas[4],'pastor_responsavel',true); raise exception 'Designação sem 2FA';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',aal2,true);
  begin perform public.cadastro_responsavel_definir(gen_random_uuid(),b,pessoas[1],'tesouraria',true); raise exception 'Autodesignação aceita';
  exception when insufficient_privilege then null; end;
  begin perform public.cadastro_responsavel_definir(gen_random_uuid(),b,pessoas[6],'tesouraria',true); raise exception 'Pessoa de outro campus designada';
  exception when insufficient_privilege then null; end;
  perform public.cadastro_responsavel_definir(gen_random_uuid(),b,pessoas[4],'pastor_responsavel',true);
  perform public.cadastro_responsavel_definir(gen_random_uuid(),b,pessoas[3],'tesouraria',true);
  pend:=public.cadastro_base(b)->'pendencias';
  assert not exists(select 1 from jsonb_array_elements(pend) x where x->>'codigo' in ('pastor','tesouraria')), 'pendências recalculadas';

  -- Dados do campus com controle de versão.
  perform set_config('request.jwt.claims',claims[1],true);
  v:=public.cadastro_dados_salvar(gen_random_uuid(),b,null,'{"endereco":"Rua Fictícia, 100","cidade":"Feira de Santana"}');
  assert v=1;
  begin perform public.cadastro_dados_salvar(gen_random_uuid(),b,null,'{"endereco":"Outra Rua Fictícia"}'); raise exception 'Versão obsoleta aceita';
  exception when serialization_failure then null; end;

  -- Redes e canais: líder de Comunicação edita; plataforma validada; Comunicação não vê contribuições.
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  base:=public.cadastro_base(b);
  assert (base->'permissoes'->>'redes')::boolean and not (base->'permissoes'->>'financeiro')::boolean and base->'contribuicoes'='null'::jsonb;
  begin perform public.cadastro_rede_salvar(gen_random_uuid(),b,null,null,'{"plataforma":"instagram","url":"https://exemplo.invalid/x"}'); raise exception 'Host inválido aceito';
  exception when invalid_parameter_value then null; end;
  begin perform public.cadastro_rede_salvar(gen_random_uuid(),b,null,null,'{"plataforma":"site","url":"http://exemplo.invalid"}'); raise exception 'http aceito';
  exception when invalid_parameter_value then null; end;
  rede:=public.cadastro_rede_salvar(gen_random_uuid(),b,null,null,'{"plataforma":"instagram","url":"https://www.instagram.com/conta_ficticia_c01/"}');
  perform public.cadastro_rede_salvar(gen_random_uuid(),b,null,null,'{"plataforma":"youtube","url":"https://www.youtube.com/@ficticio","ativo":false}');
  canal:=public.cadastro_canal_salvar(gen_random_uuid(),b,null,null,'{"nome":"Secretaria fictícia","finalidade":"secretaria","telefone":"+55 (75) 99999-0000"}');
  perform public.cadastro_canal_salvar(gen_random_uuid(),b,null,null,'{"nome":"Connect fictício","finalidade":"connect","telefone":"5575988880000"}');
  perform public.cadastro_canal_salvar(gen_random_uuid(),b,null,null,'{"nome":"Canal inativo","finalidade":"outro","telefone":"5575977770000","ativo":false}');
  begin perform public.cadastro_canal_salvar(gen_random_uuid(),b,null,null,'{"nome":"Curto","finalidade":"connect","telefone":"123"}'); raise exception 'Telefone inválido aceito';
  exception when invalid_parameter_value then null; end;
  pub:=public.connect_modelos(b);
  assert pub->>'instagram'='https://www.instagram.com/conta_ficticia_c01/' and jsonb_array_length(pub->'canais')=1
    and pub->'canais'->0->>'nome'='Connect fictício', 'Connect lê Instagram e canais ativos de finalidade Connect';
  begin perform public.cadastro_contribuicao_salvar(gen_random_uuid(),b,null,null,'{"modalidade":"pix","finalidade":"Dízimos","titular":"Igreja Fictícia","pix_tipo":"email","pix_chave":"pix@example.invalid"}');
    raise exception 'Comunicação editou contribuição';
  exception when insufficient_privilege then null; end;
  begin perform public.cadastro_contribuicoes_historico(b); raise exception 'Comunicação leu histórico financeiro';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',claims[7],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.cadastro_rede_salvar(gen_random_uuid(),b,null,null,'{"plataforma":"site","url":"https://exemplo.invalid"}'); raise exception 'Integrante editou rede';
  exception when insufficient_privilege then null; end;

  -- Contribuições: Tesouraria cria Pix e conta sem 2FA (aal1); alertas a pastor e Tesouraria, inclusive ao autor (CDX-06).
  perform set_config('request.jwt.claims',claims[3],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  pix:=public.cadastro_contribuicao_salvar(gen_random_uuid(),b,null,null,'{"modalidade":"pix","finalidade":"Dízimos e ofertas","titular":"Igreja Fictícia","pix_tipo":"email","pix_chave":"pix@example.invalid"}');
  conta_banco:=public.cadastro_contribuicao_salvar(gen_random_uuid(),b,null,null,'{"modalidade":"conta","finalidade":"Missões","titular":"Igreja Fictícia","banco":"Banco Fictício","agencia":"0001","conta":"12345-6","tipo_conta":"corrente","divulgar":false}');
  begin perform public.cadastro_contribuicao_salvar(gen_random_uuid(),b,null,null,'{"modalidade":"conta","finalidade":"Sem banco","titular":"Igreja Fictícia"}'); raise exception 'Conta incompleta aceita';
  exception when check_violation then null; end;
  assert jsonb_array_length(public.alertas_meus())=2, 'Tesouraria autora recebe o alerta das duas criações (CDX-06)';

  -- Pastor responsável altera a chave (sem 2FA): histórico antes/depois e alerta à Tesouraria.
  perform set_config('request.jwt.claims',claims[4],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert jsonb_array_length(public.alertas_meus())=2, 'pastor alertado das duas criações';
  execute 'reset role';
  assert (select count(*) from genesis_private.alertas_internos a where a.pessoa_id=pessoas[3] and (a.dados->>'autor_destinatario')::boolean)=2;
  assert (select count(*) from genesis_private.alertas_internos a where a.pessoa_id=pessoas[4] and not (a.dados->>'autor_destinatario')::boolean)=2;
  execute 'set local role authenticated';
  perform public.cadastro_contribuicao_salvar(gen_random_uuid(),b,pix,1,'{"modalidade":"pix","finalidade":"Dízimos e ofertas","titular":"Igreja Fictícia","pix_tipo":"aleatoria","pix_chave":"chave-aleatoria-ficticia"}');
  begin perform public.cadastro_contribuicao_salvar(gen_random_uuid(),b,pix,1,'{"modalidade":"pix","finalidade":"X","titular":"Igreja Fictícia","pix_tipo":"email","pix_chave":"a@example.invalid"}'); raise exception 'Versão obsoleta aceita';
  exception when serialization_failure then null; end;
  assert (select count(*) from jsonb_array_elements(public.cadastro_contribuicoes_historico(b)))=3;
  assert exists(select 1 from jsonb_array_elements(public.cadastro_contribuicoes_historico(b)) h
    where h->>'acao'='alteracao' and h->'antes'->>'pix_chave'='pix@example.invalid' and h->'depois'->>'pix_chave'='chave-aleatoria-ficticia');
  assert jsonb_array_length(public.alertas_meus())=3, 'pastor autor da troca de chave também é alertado (CDX-06)';
  -- Alteração só de divulgação não gera alerta.
  perform public.cadastro_contribuicao_salvar(gen_random_uuid(),b,conta_banco,1,'{"modalidade":"conta","finalidade":"Missões","titular":"Igreja Fictícia","banco":"Banco Fictício","agencia":"0001","conta":"12345-6","tipo_conta":"corrente","divulgar":false}');
  perform set_config('request.jwt.claims',claims[3],true);
  assert jsonb_array_length(public.alertas_meus())=3, 'Tesouraria: duas criações e a troca de chave; divulgação não alerta';
  pub:=(select x from jsonb_array_elements(public.alertas_meus()) x where x->>'titulo' like 'Dados de contribuição alterados%');
  assert pub is not null, 'Tesouraria recebe a troca de chave';
  assert public.alerta_marcar_lido((pub->>'id')::uuid);
  assert exists(select 1 from jsonb_array_elements(public.alertas_meus()) x where x->>'id'=pub->>'id' and (x->>'lido')::boolean);

  -- Admin inativa a conta: alerta a pastor e Tesouraria; inativa e não divulgada não aparecem.
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  perform public.cadastro_contribuicao_salvar(gen_random_uuid(),b,conta_banco,2,'{"modalidade":"conta","finalidade":"Missões","titular":"Igreja Fictícia","banco":"Banco Fictício","agencia":"0001","conta":"12345-6","tipo_conta":"corrente","ativo":false}');
  execute 'reset role';
  select count(*) into n from genesis_private.alertas_internos a where a.dados->>'acao'='inativacao' and a.pessoa_id in (pessoas[3],pessoas[4]);
  assert n=2, 'inativação alerta pastor e Tesouraria';
  assert exists(select 1 from genesis_private.campus_contribuicoes_historico h where h.contribuicao_id=conta_banco and h.acao='inativacao');
  execute 'set local role authenticated';

  -- Genesiano do campus vê só contribuições ativas e divulgadas; de outro campus não vê nada.
  perform set_config('request.jwt.claims',claims[5],true);
  pub:=public.contribuicoes_campus(b);
  assert jsonb_array_length(pub)=1 and pub->0->>'pix_chave'='chave-aleatoria-ficticia';
  perform set_config('request.jwt.claims',claims[6],true);
  assert public.contribuicoes_campus(b)='[]'::jsonb;

  -- Leitura pública: somente redes e canais ativos; sem campus, nada.
  execute 'set local role anon';
  perform set_config('request.jwt.claims','{"role":"anon"}',true);
  pub:=public.campus_publico('bahia');
  assert jsonb_array_length(pub->'redes')>=1 and not exists(select 1 from jsonb_array_elements(pub->'redes') x where x->>'plataforma'='youtube');
  assert not exists(select 1 from jsonb_array_elements(pub->'canais') x where x->>'nome'='Canal inativo');
  assert exists(select 1 from jsonb_array_elements(pub->'canais') x where x->>'telefone'='5575999990000');
  assert public.campus_publico('inexistente') is null;
  assert public.connect_publico_config('bahia')->>'instagram'='https://www.instagram.com/conta_ficticia_c01/', 'Connect lê o Instagram do Cadastro Base';
  execute 'reset role';
  assert exists(select 1 from genesis_private.eventos_auditoria where acao='cadastro_contribuicao_salvar' and registro_id=pix);
  assert position('chave-aleatoria-ficticia' in (select coalesce(string_agg(to_jsonb(e)::text,''),'') from genesis_private.eventos_auditoria e where e.registro_id=pix))=0, 'auditoria guarda apenas hash';
end
$test$;
rollback;
select 'a15c01_cadastro_base ok' as resultado;
