-- Ordem de Execução nº 02 · CDX-01 (autorização de connect_publico_definir), CDX-03 (sequência do Cadastro Base)
-- e CDX-05 (fonte única do Instagram). Dados fictícios; tudo dentro de transação com ROLLBACK.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; conta uuid; sessao uuid; pessoa uuid; usuario uuid; campus_alvo uuid; rede uuid;
  pessoas uuid[]:='{}'; usuarios uuid[]:='{}'; claims text[]:='{}'; resultado jsonb; papel_teste text;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';

  -- Superfície: assinatura antiga (com Instagram) removida; anon não executa; coluna duplicada removida.
  assert to_regprocedure('public.connect_publico_definir(uuid,uuid,boolean,text)') is null, 'assinatura com Instagram removida';
  assert not has_function_privilege('anon','public.connect_publico_definir(uuid,uuid,boolean)','execute');
  assert has_function_privilege('authenticated','public.connect_publico_definir(uuid,uuid,boolean)','execute');
  assert not exists(select 1 from information_schema.columns where table_schema='genesis_private' and table_name='connect_publico' and column_name='instagram');

  -- 1 líder Connect, 2 auxiliar, 3 integrante, 4 genesiano sem papel, 5 admin Bahia, 6 admin Rio, 7 líder Connect Rio.
  for i in 1..7 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid(); campus_alvo:=case when i in (6,7) then r else b end;
    insert into auth.users(id,email,email_confirmed_at) values(conta,'oe02-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia OE02 '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,campus_alvo,now()-interval '1 day');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,campus_alvo,1);
    pessoas:=array_append(pessoas,pessoa); usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id) values
    (usuarios[1],'campus',b,'visualizador',usuarios[5]),(usuarios[2],'campus',b,'visualizador',usuarios[5]),
    (usuarios[3],'campus',b,'visualizador',usuarios[5]),(usuarios[4],'campus',b,'visualizador',usuarios[5]),
    (usuarios[5],'campus',b,'admin_campus',usuarios[5]),(usuarios[6],'campus',r,'admin_campus',usuarios[6]),
    (usuarios[7],'campus',r,'visualizador',usuarios[6]);
  insert into genesis_private.connect_equipe(campus_id,pessoa_id,papel,autor) values
    (b,pessoas[1],'lider',usuarios[5]),(b,pessoas[2],'auxiliar',usuarios[5]),(b,pessoas[3],'integrante',usuarios[5]),
    (r,pessoas[7],'lider',usuarios[6]);
  delete from genesis_private.connect_publico where campus_id in (b,r);
  delete from genesis_private.campus_redes where campus_id=b and plataforma='instagram';

  -- CDX-01 · negativos: cada perfil sem autorização é recusado com 42501 e nada é gravado.
  execute 'set local role authenticated';
  foreach papel_teste in array array['2:auxiliar','3:integrante','4:genesiano sem papel (antes passava: condição NULL)','6:admin de outro campus','7:líder de outro campus'] loop
    perform set_config('request.jwt.claims',claims[split_part(papel_teste,':',1)::int],true);
    perform public.alternar_modo_sessao(gen_random_uuid(),false);
    begin
      perform public.connect_publico_definir(gen_random_uuid(),b,false);
      raise exception 'Configuração aceita para %',split_part(papel_teste,':',2);
    exception when insufficient_privilege then null; end;
  end loop;
  -- Líder no Modo Genesiano não administra.
  perform set_config('request.jwt.claims',claims[1],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),true);
  begin perform public.connect_publico_definir(gen_random_uuid(),b,false); raise exception 'Configuração aceita no Modo Genesiano';
  exception when insufficient_privilege then null; end;
  -- Campus nulo e campus inexistente.
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.connect_publico_definir(gen_random_uuid(),null,false); raise exception 'Campus nulo aceito';
  exception when insufficient_privilege then null; end;
  begin perform public.connect_publico_definir(gen_random_uuid(),gen_random_uuid(),false); raise exception 'Campus inexistente aceito';
  exception when insufficient_privilege then null; end;
  execute 'reset role';
  assert not exists(select 1 from genesis_private.connect_publico where campus_id=b), 'nenhuma gravação pelos perfis recusados';

  -- Anônimo não executa.
  execute 'set local role anon';
  perform set_config('request.jwt.claims','{"role":"anon"}',true);
  begin perform public.connect_publico_definir(gen_random_uuid(),b,false); raise exception 'Anônimo configurou';
  exception when insufficient_privilege then null; end;

  -- Positivos: líder do campus e admin do campus.
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true);
  assert public.connect_publico_definir(gen_random_uuid(),b,false)=b;
  perform set_config('request.jwt.claims',claims[5],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert public.connect_publico_definir(gen_random_uuid(),b,false)=b;
  -- O líder do Rio administra somente o Rio.
  perform set_config('request.jwt.claims',claims[7],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert public.connect_publico_definir(gen_random_uuid(),r,false)=r;

  -- CDX-05 · fonte única: Instagram ativo do Cadastro Base aparece em todas as interfaces; inativado, some de todas.
  execute 'reset role';
  insert into genesis_private.campus_redes(campus_id,plataforma,url,atualizado_por)
    values(b,'instagram','https://www.instagram.com/conta_ficticia_oe02/',usuarios[5]) returning rede_id into rede;
  assert genesis_private.base_instagram(b)='https://www.instagram.com/conta_ficticia_oe02/';
  assert public.connect_publico_config('bahia')->>'instagram'='https://www.instagram.com/conta_ficticia_oe02/';
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true);
  assert public.connect_painel(b)->'publico'->>'instagram'='https://www.instagram.com/conta_ficticia_oe02/';
  assert public.connect_modelos(b)->>'instagram'='https://www.instagram.com/conta_ficticia_oe02/';
  execute 'reset role';
  update genesis_private.campus_redes set ativo=false,versao=versao+1 where rede_id=rede;
  assert genesis_private.base_instagram(b) is null, 'inativado: sem retorno a valor antigo';
  assert public.connect_publico_config('bahia')->>'instagram' is null, 'formulário público sem Instagram';
  assert not exists(select 1 from jsonb_array_elements(public.campus_publico('bahia')->'redes') x where x->>'plataforma'='instagram'), 'Agenda/página pública sem Instagram';
  execute 'set local role authenticated';
  assert public.connect_painel(b)->'publico'->>'instagram' is null, 'painel sem Instagram';
  assert public.connect_modelos(b)->>'instagram' is null, 'biblioteca e mensagens sem Instagram';
  assert not exists(select 1 from jsonb_array_elements(public.campus_redes_ativas(b)) x where x->>'plataforma'='instagram'), 'redes ativas sem Instagram';
  execute 'reset role';
end
$test$;

-- CDX-03 · sequência: a verificação de URL com repetição {4,300} (004456) falha ao validar qualquer linha.
-- Simulação em tabelas temporárias: com o preparo (004455) não há linha a copiar e a cópia passa.
create temporary table t_redes(url text check (url ~ '^https://[^[:space:]]{4,300}$')) on commit drop;
create temporary table t_connect(campus int primary key, instagram text) on commit drop;
create temporary table t_transicao(campus int primary key, instagram text) on commit drop;
insert into t_connect values(1,'https://www.instagram.com/conta_ficticia/');
do $seq$
begin
  -- Sem preparo: a cópia é recusada (regex inválida).
  begin
    insert into t_redes select instagram from t_connect where instagram is not null;
    raise exception 'Cópia sem preparo deveria falhar';
  exception when invalid_regular_expression then null; end;
  -- Preparo (004455): move para a transição e limpa a origem.
  insert into t_transicao select campus,instagram from t_connect where instagram is not null;
  update t_connect set instagram=null where instagram is not null;
  -- 004456: cópia sem linhas; não avalia a verificação.
  insert into t_redes select instagram from t_connect where instagram is not null;
  assert (select count(*) from t_redes)=0 and (select count(*) from t_transicao)=1, 'valor preservado na transição';
end
$seq$;
select 'oe02_correcoes_codex ok' as resultado;
rollback;
