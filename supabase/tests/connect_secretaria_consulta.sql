-- DIR-CONNECT-SECRETARIA-CONSULTA-20261209 · A15-05/A15-07. Dados fictícios, rollback por exceção final.
-- Secretaria autorizada do campus consulta contatos e histórico (com observações) somente leitura, no próprio campus.
-- Negados: outro campus, perfil sem autorização e todas as chamadas diretas de escrita. Líder e integrante mantêm o recorte.
set plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; comp uuid; conta uuid; sessao uuid; pessoa uuid; usuario uuid; campus_alvo uuid;
  pessoas uuid[]:='{}'; usuarios uuid[]:='{}'; claims text[]:='{}';
  ca uuid; cb uuid; v integer; painel jsonb; hist jsonb; dados jsonb; linha jsonb; grupo uuid;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  select componente_id into strict comp from public.componentes_institucionais where codigo='secretaria' and ativo;

  -- 1 líder BA, 2 integrante BA (responsável por A), 3 Secretaria BA sem papel Connect, 4 Secretaria RJ,
  -- 5 sem papel nem Secretaria BA, 6 integrante BA e Secretaria BA (sem contato atribuído).
  for i in 1..6 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid(); campus_alvo:=case when i=4 then r else b end;
    insert into auth.users(id,email,email_confirmed_at) values(conta,'connect-sec-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia ConnSec '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,campus_alvo,now()-interval '1 day');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,campus_alvo,1);
    pessoas:=array_append(pessoas,pessoa); usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id)
    select usuarios[i],'campus',case when i=4 then r else b end,'visualizador',usuarios[1] from generate_series(1,6) i;
  insert into genesis_private.connect_equipe(campus_id,pessoa_id,papel,autor) values
    (b,pessoas[1],'lider',usuarios[1]),(b,pessoas[2],'integrante',usuarios[1]),(b,pessoas[6],'integrante',usuarios[1]);
  insert into genesis_private.ministerio_vinculos(campus_id,componente_id,pessoa_id,autor,concordancia_registrada,alinhamento_pastoral) values
    (b,comp,pessoas[3],usuarios[1],true,true),(r,comp,pessoas[4],usuarios[1],true,true),(b,comp,pessoas[6],usuarios[1],true,true);
  assert genesis_private.secretaria_do_campus(pessoas[3],b) and not genesis_private.secretaria_do_campus(pessoas[3],r);
  assert genesis_private.secretaria_do_campus(pessoas[4],r) and not genesis_private.secretaria_do_campus(pessoas[4],b);
  assert not genesis_private.secretaria_do_campus(pessoas[5],b);

  -- Líder acolhe dois contatos, atribui A ao integrante 2; integrante registra contato com observação.
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  dados:=jsonb_build_object('sexo','feminino','nascimento','1995-02-10','telefone','75988880001','cidade','Feira de Santana','bairro','Fictício',
    'classificacao','visitante','intencao','integrar','canal','recepcao','primeira_visita',true);
  perform public.connect_acolher(gen_random_uuid(),b,dados||jsonb_build_object('nome','Contato Fictício ConnSec A'));
  perform public.connect_acolher(gen_random_uuid(),b,dados||jsonb_build_object('nome','Contato Fictício ConnSec B','telefone','75988880002'));
  execute 'reset role';
  select contato_id into strict ca from genesis_private.connect_contatos where campus_id=b and nome='Contato Fictício ConnSec A';
  select contato_id into strict cb from genesis_private.connect_contatos where campus_id=b and nome='Contato Fictício ConnSec B';
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true);
  perform public.connect_atribuir(gen_random_uuid(),b,array[ca],pessoas[2]);
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  select (x->>'versao')::integer into strict v from jsonb_array_elements(public.connect_painel(b)->'contatos') x where x->>'contato_id'=ca::text;
  perform public.connect_acompanhar(gen_random_uuid(),b,ca,v,'contato',
    jsonb_build_object('canal','whatsapp','resultado','efetivo','observacao','Observação fictícia ConnSec'));

  -- Líder: recorte completo, nada em leitura; integrante 2: só A, editável.
  perform set_config('request.jwt.claims',claims[1],true);
  painel:=public.connect_painel(b);
  assert jsonb_array_length(painel->'contatos')>=2 and not (painel->>'secretaria')::boolean;
  assert not exists(select 1 from jsonb_array_elements(painel->'contatos') x where (x->>'leitura')::boolean), 'líder em leitura';
  perform set_config('request.jwt.claims',claims[2],true);
  painel:=public.connect_painel(b);
  assert jsonb_array_length(painel->'contatos')=1 and painel->'contatos'->0->>'contato_id'=ca::text, 'recorte do integrante';
  assert not (painel->'contatos'->0->>'leitura')::boolean and painel->'contatos'->0->>'telefone' is not null;
  begin perform public.connect_detalhes(b,cb); raise exception 'Integrante viu contato alheio'; exception when insufficient_privilege then null; end;

  -- Secretaria BA: vê o campus todo, em leitura, sem telefone, sem equipe; consulta histórico com observação.
  perform set_config('request.jwt.claims',claims[3],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert public.connect_contexto() @> to_jsonb(array[b]) and not public.connect_contexto() @> to_jsonb(array[r]), 'contexto da Secretaria';
  painel:=public.connect_painel(b);
  assert (painel->>'secretaria')::boolean and painel->>'papel' is null and jsonb_array_length(painel->'equipe')=0;
  assert exists(select 1 from jsonb_array_elements(painel->'contatos') x where x->>'contato_id'=ca::text)
     and exists(select 1 from jsonb_array_elements(painel->'contatos') x where x->>'contato_id'=cb::text), 'Secretaria vê o campus';
  assert not exists(select 1 from jsonb_array_elements(painel->'contatos') x where not (x->>'leitura')::boolean or x->>'telefone' is not null), 'Secretaria só leitura e sem telefone';
  select x into strict linha from jsonb_array_elements(painel->'contatos') x where x->>'contato_id'=ca::text;
  assert linha->>'responsavel_nome'='Pessoa fictícia ConnSec 2', 'nome do responsável';
  hist:=public.connect_detalhes(b,ca);
  assert exists(select 1 from jsonb_array_elements(hist) h where h->>'tipo'='contato' and h->'dados'->>'observacao'='Observação fictícia ConnSec'), 'histórico com observação';
  -- Secretaria BA: nenhuma escrita direta.
  v:=(linha->>'versao')::integer;
  begin perform public.connect_acompanhar(gen_random_uuid(),b,ca,v,'contato',jsonb_build_object('canal','whatsapp','resultado','sem_resposta'));
    raise exception 'Secretaria registrou tentativa'; exception when insufficient_privilege then null; end;
  begin perform public.connect_acompanhar(gen_random_uuid(),b,ca,v,'revisao',jsonb_build_object('classificacao','visitante','intencao','visitando'));
    raise exception 'Secretaria editou'; exception when insufficient_privilege then null; end;
  begin perform public.connect_acompanhar(gen_random_uuid(),b,ca,v,'encerramento',jsonb_build_object('motivo','integrado'));
    raise exception 'Secretaria encerrou'; exception when insufficient_privilege then null; end;
  begin perform public.connect_atribuir(gen_random_uuid(),b,array[cb],pessoas[3]);
    raise exception 'Secretaria distribuiu'; exception when insufficient_privilege then null; end;
  begin perform public.connect_acolher(gen_random_uuid(),b,dados||jsonb_build_object('nome','Contato Fictício ConnSec C'));
    raise exception 'Secretaria cadastrou'; exception when insufficient_privilege then null; end;
  begin perform public.connect_exportar(b,current_date-30,current_date);
    raise exception 'Secretaria exportou'; exception when insufficient_privilege then null; end;
  begin perform public.connect_indicadores(b,current_date-30,current_date,null,null);
    raise exception 'Secretaria viu indicadores'; exception when insufficient_privilege then null; end;
  begin perform public.connect_modelos(b); raise exception 'Secretaria abriu biblioteca'; exception when insufficient_privilege then null; end;
  begin perform public.connect_gc_opcoes(b,ca); raise exception 'Secretaria abriu encaminhamento'; exception when insufficient_privilege then null; end;
  begin perform public.pastoral_cuidado_solicitar(gen_random_uuid(),b,ca,'Motivo fictício');
    raise exception 'Secretaria encaminhou ao cuidado pastoral'; exception when insufficient_privilege then null; end;
  -- Secretaria BA não consulta outro campus.
  begin perform public.connect_painel(r); raise exception 'Secretaria BA abriu RJ'; exception when insufficient_privilege then null; end;

  -- Secretaria RJ não vê BA; perfil sem autorização não entra.
  perform set_config('request.jwt.claims',claims[4],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.connect_painel(b); raise exception 'Secretaria RJ abriu BA'; exception when insufficient_privilege then null; end;
  begin perform public.connect_detalhes(b,ca); raise exception 'Secretaria RJ leu BA'; exception when insufficient_privilege then null; end;
  perform public.connect_painel(r);
  perform set_config('request.jwt.claims',claims[5],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert not public.connect_contexto() @> to_jsonb(array[b]);
  begin perform public.connect_painel(b); raise exception 'Sem perfil abriu'; exception when insufficient_privilege then null; end;
  begin perform public.connect_detalhes(b,ca); raise exception 'Sem perfil leu'; exception when insufficient_privilege then null; end;

  -- Integrante + Secretaria: lê todo o campus, mas só A não é seu; escrita continua restrita ao próprio contato.
  perform set_config('request.jwt.claims',claims[6],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  painel:=public.connect_painel(b);
  assert painel->>'papel'='integrante' and (painel->>'secretaria')::boolean and jsonb_array_length(painel->'equipe')=0;
  assert not exists(select 1 from jsonb_array_elements(painel->'contatos') x where not (x->>'leitura')::boolean), 'nenhum contato próprio';
  assert jsonb_array_length(public.connect_detalhes(b,ca))>=3;
  begin perform public.connect_acompanhar(gen_random_uuid(),b,ca,v,'contato',jsonb_build_object('canal','whatsapp','resultado','sem_resposta'));
    raise exception 'Integrante+Secretaria escreveu em contato alheio'; exception when insufficient_privilege then null; end;
  -- Ao receber B, B passa a editável e mantém a escrita do integrante.
  perform set_config('request.jwt.claims',claims[1],true);
  perform public.connect_atribuir(gen_random_uuid(),b,array[cb],pessoas[6]);
  perform set_config('request.jwt.claims',claims[6],true);
  select x into strict linha from jsonb_array_elements(public.connect_painel(b)->'contatos') x where x->>'contato_id'=cb::text;
  assert not (linha->>'leitura')::boolean and linha->>'telefone'='75988880002';
  perform public.connect_acompanhar(gen_random_uuid(),b,cb,(linha->>'versao')::integer,'contato',jsonb_build_object('canal','ligacao','resultado','sem_resposta'));

  -- Regressão: integrante 2 continua só com A; líder encerra e reabre A.
  perform set_config('request.jwt.claims',claims[2],true);
  assert jsonb_array_length(public.connect_painel(b)->'contatos')=1;
  perform set_config('request.jwt.claims',claims[1],true);
  select (x->>'versao')::integer into strict v from jsonb_array_elements(public.connect_painel(b)->'contatos') x where x->>'contato_id'=ca::text;
  perform public.connect_acompanhar(gen_random_uuid(),b,ca,v,'encerramento',jsonb_build_object('motivo','integrado'));
  select (x->>'versao')::integer into strict v from jsonb_array_elements(public.connect_painel(b)->'contatos') x where x->>'contato_id'=ca::text;
  perform public.connect_acompanhar(gen_random_uuid(),b,ca,v,'reabertura','{}');
  -- Secretaria vê o encerramento e a reabertura no histórico.
  perform set_config('request.jwt.claims',claims[3],true);
  hist:=public.connect_detalhes(b,ca);
  assert exists(select 1 from jsonb_array_elements(hist) h where h->>'tipo'='encerramento') and exists(select 1 from jsonb_array_elements(hist) h where h->>'tipo'='reabertura');
  execute 'reset role';
  raise exception 'TESTE_OK connect_secretaria_consulta';
end
$test$;
