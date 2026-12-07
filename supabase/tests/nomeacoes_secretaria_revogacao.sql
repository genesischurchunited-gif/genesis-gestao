-- DIR-NOMEACOES-GESTAO-20261207 · COMPLEMENTO SECRETARIA RC42 (aceite focal, ARQUITETURA.txt 5d4f9d4). Fichas fictícias. ROLLBACK.
-- Os gatilhos de revogação são adiados para o fim da transação; aqui "set constraints all immediate" simula o commit.
begin;
set local plpgsql.check_asserts=on;
create function pg_temp.entrar(conta text, totp boolean default false) returns void language plpgsql as $$
declare uid uuid; s uuid:=gen_random_uuid(); agora bigint:=extract(epoch from statement_timestamp())::bigint-60;
begin
  execute 'reset role';
  select id into strict uid from auth.users where email=conta;
  insert into auth.sessions(id,user_id) values(s,uid);
  perform set_config('request.jwt.claims',jsonb_build_object('sub',uid,'role','authenticated','session_id',s,
    'aal',case when totp then 'aal2' else 'aal1' end,
    'amr',case when totp then jsonb_build_array(jsonb_build_object('method','totp','timestamp',agora)) else '[]'::jsonb end)::text,true);
  execute 'set local role authenticated';
  begin perform public.alternar_modo_sessao(gen_random_uuid(),false); exception when others then null; end;
end $$;
create function pg_temp.erro(cmd text) returns text language plpgsql as $$
begin execute cmd; return 'ok'; exception when others then return sqlstate; end $$;
create function pg_temp.commit_simulado() returns void language plpgsql as $$
begin execute 'reset role'; set constraints all immediate; set constraints all deferred; end $$;
create temp table ids as select
  (select campus_id from public.campus where codigo='bahia') b,
  (select campus_id from public.campus where ativo and codigo<>'bahia' order by codigo limit 1) outro,
  (select eixo_id from public.eixos where codigo='adoracao') adoracao,
  (select componente_id from public.componentes_institucionais where codigo='worship_vocal') vocal,
  (select componente_id from public.componentes_institucionais where codigo='secretaria') secretaria,
  (select registro_id from genesis_private.registros_ficticios where chave='operador') operador,
  (select count(*) from genesis_private.nomeacao_permissoes n where not genesis_private.registro_ficticio('public.pessoas',n.pessoa_id)) perm_reais,
  (select count(*) from genesis_private.ministerio_liderancas l where not genesis_private.registro_ficticio('public.pessoas',l.pessoa_id)) lid_reais,
  (select count(*) from genesis_private.atribuicoes_acesso) atrib;
create temp table f as select substr(chave,8) nome, registro_id id from genesis_private.registros_ficticios where chave like 'pessoa:%' and chave not like '%:%:%';
create function pg_temp.p(n text) returns uuid language sql as $$ select id from f where nome=n $$;
grant select on ids, f to authenticated;
-- Perfis fictícios: Lucas = Gestor da Bahia; Mariana = Master; Ana = Pastor local;
-- Pedro = vínculo ministerial ativo na Secretaria; Ed = liderança compartilhada da Secretaria, sem vínculo.
insert into genesis_private.atribuicoes_acesso(usuario_id,campus_id,escopo,papel,concedido_por_usuario_id)
  select u.usuario_id,(select b from ids),'campus','admin_campus',(select operador from ids) from genesis_private.usuarios u where u.pessoa_id=pg_temp.p('Lucas Teste') and u.ativo;
insert into genesis_private.atribuicoes_acesso(usuario_id,campus_id,escopo,papel,concedido_por_usuario_id)
  select u.usuario_id,null,'global','united_gestao',(select operador from ids) from genesis_private.usuarios u where u.pessoa_id=pg_temp.p('Mariana Teste') and u.ativo;
insert into genesis_private.campus_responsaveis(campus_id,pessoa_id,funcao,autor) values((select b from ids),pg_temp.p('Ana Teste'),'pastor_responsavel',(select operador from ids));
insert into genesis_private.ministerio_vinculos(campus_id,componente_id,pessoa_id,autor,concordancia_registrada,alinhamento_pastoral)
  values((select b from ids),(select secretaria from ids),pg_temp.p('Pedro Teste'),(select operador from ids),true,true);
insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor,classe)
  values((select b from ids),(select secretaria from ids),pg_temp.p('Ed Teste'),(select operador from ids),'compartilhada');
select (select count(*) from genesis_private.atribuicoes_acesso) atrib_base into temp atrib_base;

do $t$ declare i record; x jsonb; base bigint; pedro uuid; ed uuid; n int; begin
  select * into i from ids; select atrib_base into base from atrib_base; pedro:=pg_temp.p('Pedro Teste'); ed:=pg_temp.p('Ed Teste');
  assert i.secretaria is not null, 'componente secretaria no catálogo';

  -- (1) Vínculo ativo e liderança vigente: elegíveis separadamente; ambos sem permissão negados
  assert genesis_private.secretaria_do_campus(pedro,i.b), 'vínculo ativo elegível';
  assert genesis_private.secretaria_do_campus(ed,i.b), 'liderança vigente elegível';
  assert not genesis_private.secretaria_do_campus(pedro,i.outro), 'outro campus não elegível';
  perform pg_temp.entrar('teste.pedro@example.com',true);
  assert not (public.nomeacoes_contexto(i.adoracao,i.b)->>'pode_nomear')::boolean, 'vínculo sem permissão não nomeia';
  perform pg_temp.entrar('teste.lider-instrumental@example.com',true);
  assert not (public.nomeacoes_contexto(i.adoracao,i.b)->>'pode_nomear')::boolean, 'liderança sem permissão não nomeia';
  assert pg_temp.erro(format('select public.secretaria_nomeacao_definir(gen_random_uuid(),%L,%L,true)',i.b,ed))='42501', 'autoelevação negada';
  perform pg_temp.entrar('teste.lider-vocal@example.com',true);
  x:=public.nomeacoes_contexto(i.adoracao,i.b)->'secretaria'->'elegiveis';
  assert x @> jsonb_build_array(jsonb_build_object('pessoa_id',pedro,'nome','Pedro Teste'))
     and x @> jsonb_build_array(jsonb_build_object('pessoa_id',ed,'nome','Ed Teste')), 'Gestor vê as duas vias como elegíveis';

  -- (2) Concessão específica (Gestor, TOTP) permite nomear só no próprio campo
  perform pg_temp.entrar('teste.lider-vocal@example.com');
  assert pg_temp.erro(format('select public.secretaria_nomeacao_definir(gen_random_uuid(),%L,%L,true)',i.b,pedro))='42501', 'sem TOTP recente recusa';
  perform pg_temp.entrar('teste.lider-vocal@example.com',true);
  perform public.secretaria_nomeacao_definir(gen_random_uuid(),i.b,pedro,true);
  perform public.secretaria_nomeacao_definir(gen_random_uuid(),i.b,ed,true);
  perform pg_temp.entrar('teste.pedro@example.com',true);
  assert (public.nomeacoes_contexto(i.adoracao,i.b)->>'pode_nomear')::boolean, 'permitida nomeia no campus';
  perform public.ministerio_lideranca_definir(gen_random_uuid(),i.b,i.vocal,pg_temp.p('Davi Teste'),true,'compartilhada');
  assert pg_temp.erro(format('select public.eixo_lideranca_definir(gen_random_uuid(),%L,null,%L,true)',i.adoracao,pg_temp.p('Bia Teste')))='42501', 'United negado';
  assert pg_temp.erro(format('select public.ministerio_lideranca_definir(gen_random_uuid(),%L,%L,%L,true,''compartilhada'')',i.outro,i.vocal,pg_temp.p('Bia Teste')))='42501', 'outro campo negado';
  assert pg_temp.erro(format('select public.secretaria_nomeacao_definir(gen_random_uuid(),%L,%L,true)',i.b,pg_temp.p('Bia Teste')))='42501', 'Secretaria não concede';

  -- (3) Troca interna sem perda de elegibilidade não é saída (encerra e reabre o vínculo na mesma transação)
  execute 'reset role';
  update genesis_private.ministerio_vinculos set fim_em=statement_timestamp(),encerrado_por=i.operador,motivo_encerramento='troca interna'
    where pessoa_id=pedro and componente_id=i.secretaria and fim_em is null;
  insert into genesis_private.ministerio_vinculos(campus_id,componente_id,pessoa_id,autor,concordancia_registrada,alinhamento_pastoral)
    values(i.b,i.secretaria,pedro,i.operador,true,true);
  perform pg_temp.commit_simulado();
  assert exists(select 1 from genesis_private.nomeacao_permissoes where pessoa_id=pedro and revogado_em is null), 'troca interna preserva';
  -- Troca de classe da liderança (compartilhada -> principal) também preserva
  update genesis_private.ministerio_liderancas set fim_em=statement_timestamp(),encerrado_por=i.operador
    where pessoa_id=ed and componente_id=i.secretaria and fim_em is null;
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor,classe) values(i.b,i.secretaria,ed,i.operador,'principal');
  perform pg_temp.commit_simulado();
  assert exists(select 1 from genesis_private.nomeacao_permissoes where pessoa_id=ed and revogado_em is null), 'troca de classe preserva';

  -- (4) Saída revoga com data e causa; retorno continua negado; nova concessão habilita
  update genesis_private.ministerio_vinculos set fim_em=statement_timestamp(),encerrado_por=i.operador,motivo_encerramento='saída'
    where pessoa_id=pedro and componente_id=i.secretaria and fim_em is null;
  perform pg_temp.commit_simulado();
  assert exists(select 1 from genesis_private.nomeacao_permissoes where pessoa_id=pedro and revogado_em is not null and revogacao_causa='perda_elegibilidade')
     and not exists(select 1 from genesis_private.nomeacao_permissoes where pessoa_id=pedro and revogado_em is null), 'saída revoga com causa';
  insert into genesis_private.ministerio_vinculos(campus_id,componente_id,pessoa_id,autor,concordancia_registrada,alinhamento_pastoral)
    values(i.b,i.secretaria,pedro,i.operador,true,true);
  perform pg_temp.commit_simulado();
  perform pg_temp.entrar('teste.pedro@example.com',true);
  assert not (public.nomeacoes_contexto(i.adoracao,i.b)->>'pode_nomear')::boolean, 'retorno não reativa';
  assert pg_temp.erro(format('select public.ministerio_lideranca_definir(gen_random_uuid(),%L,%L,%L,true,''compartilhada'')',i.b,i.vocal,pg_temp.p('Bia Teste')))='42501', 'retorno recusado no servidor';
  perform pg_temp.entrar('teste.lider-vocal@example.com',true);
  x:=public.nomeacoes_contexto(i.adoracao,i.b)->'secretaria';
  assert x->'elegiveis' @> jsonb_build_array(jsonb_build_object('pessoa_id',pedro,'nome','Pedro Teste')), 'após retorno volta a ser só elegível';
  assert x->'historico' @> jsonb_build_array(jsonb_build_object('pessoa_id',pedro,'causa','perda_elegibilidade')), 'histórico com causa na tela do Gestor';
  perform pg_temp.entrar('teste.mariana@example.com',true);
  perform public.secretaria_nomeacao_definir(gen_random_uuid(),i.b,pedro,true);
  perform pg_temp.entrar('teste.pedro@example.com',true);
  assert (public.nomeacoes_contexto(i.adoracao,i.b)->>'pode_nomear')::boolean, 'nova concessão habilita';
  execute 'reset role';
  assert (select count(*) from genesis_private.nomeacao_permissoes where pessoa_id=pedro)=2, 'nova linha, histórico preservado';
  assert exists(select 1 from genesis_private.ministerio_liderancas where pessoa_id=pg_temp.p('Davi Teste') and componente_id=i.vocal and fim_em is null), 'nomeação legítima anterior preservada';

  -- (5) Via liderança: encerrar a última condição revoga
  update genesis_private.ministerio_liderancas set fim_em=statement_timestamp(),encerrado_por=i.operador
    where pessoa_id=ed and componente_id=i.secretaria and fim_em is null;
  perform pg_temp.commit_simulado();
  assert exists(select 1 from genesis_private.nomeacao_permissoes where pessoa_id=ed and revogacao_causa='perda_elegibilidade'), 'fim da liderança revoga';
  -- Desligamento (situação eclesiástica) também revoga
  insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
    select pedro,'desligado',i.operador,i.b,coalesce(max(sequencia),0)+1 from genesis_private.historico_situacao_eclesiastica where pessoa_id=pedro;
  perform pg_temp.commit_simulado();
  assert not exists(select 1 from genesis_private.nomeacao_permissoes where pessoa_id=pedro and revogado_em is null), 'desligamento revoga';

  -- (6) Revogação manual (Master/Gestor) registra causa 'manual'; Pastor local não revoga
  execute 'reset role';
  insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
    select pedro,'genesiano',i.operador,i.b,max(sequencia)+1 from genesis_private.historico_situacao_eclesiastica where pessoa_id=pedro;
  perform pg_temp.commit_simulado();
  assert not exists(select 1 from genesis_private.nomeacao_permissoes where pessoa_id=pedro and revogado_em is null), 'retorno à situação não reativa';
  perform pg_temp.entrar('teste.lider-vocal@example.com',true);
  perform public.secretaria_nomeacao_definir(gen_random_uuid(),i.b,pedro,true);
  perform pg_temp.entrar('teste.ana@example.com',true);
  assert pg_temp.erro(format('select public.secretaria_nomeacao_definir(gen_random_uuid(),%L,%L,false)',i.b,pedro))='42501', 'Pastor local não revoga';
  perform pg_temp.entrar('teste.lider-vocal@example.com',true);
  perform public.secretaria_nomeacao_definir(gen_random_uuid(),i.b,pedro,false);
  execute 'reset role';
  assert exists(select 1 from genesis_private.nomeacao_permissoes where pessoa_id=pedro and revogacao_causa='manual' and revogado_por is not null), 'revogação manual com autor';
  select count(*) into n from genesis_private.nomeacao_permissoes where pessoa_id=pedro;
  assert n=3, 'três concessões no histórico de Pedro';
  assert (select count(*) from genesis_private.eventos_auditoria where acao='secretaria_nomeacao_definir'
          and registro_id in (select permissao_id from genesis_private.nomeacao_permissoes where pessoa_id in (pedro,ed)))>=5, 'auditoria das concessões e revogação manual';
  assert (select count(*) from genesis_private.atribuicoes_acesso)=base, 'nenhuma atribuição administrativa criada';
  assert (select count(*) from genesis_private.nomeacao_permissoes n where not genesis_private.registro_ficticio('public.pessoas',n.pessoa_id))=i.perm_reais
     and (select count(*) from genesis_private.ministerio_liderancas l where not genesis_private.registro_ficticio('public.pessoas',l.pessoa_id))=i.lid_reais, 'nenhuma pessoa real';
end $t$;
rollback;
select 'nomeacoes_secretaria_revogacao OK' r;
