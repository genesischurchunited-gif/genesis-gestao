-- DIR-NOMEACOES-GESTAO-20261207 · quarto perfil (Secretaria com permissão específica). Fichas fictícias. ROLLBACK.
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
create temp table ids as select
  (select campus_id from public.campus where codigo='bahia') b,
  (select campus_id from public.campus where ativo and codigo<>'bahia' order by codigo limit 1) outro,
  (select eixo_id from public.eixos where codigo='adoracao') adoracao,
  (select componente_id from public.componentes_institucionais where codigo='worship_vocal') vocal,
  (select componente_id from public.componentes_institucionais where codigo='secretaria') secretaria,
  (select registro_id from genesis_private.registros_ficticios where chave='operador') operador,
  (select count(*) from genesis_private.nomeacao_permissoes n where not genesis_private.registro_ficticio('public.pessoas',n.pessoa_id)) perm_reais,
  (select count(*) from genesis_private.atribuicoes_acesso) atrib,
  (select count(*) from genesis_private.ministerio_liderancas l where not genesis_private.registro_ficticio('public.pessoas',l.pessoa_id)) lid_reais;
create temp table f as select substr(chave,8) nome, registro_id id from genesis_private.registros_ficticios where chave like 'pessoa:%' and chave not like '%:%:%';
create function pg_temp.p(n text) returns uuid language sql as $$ select id from f where nome=n $$;
grant select on ids, f to authenticated;
-- Perfis fictícios (só nesta transação): Lucas = Gestor da Bahia; Mariana = Master; Ana = Pastor local;
-- Pedro = integrante da Secretaria da Bahia (vínculo ministerial), sem atribuição administrativa.
insert into genesis_private.atribuicoes_acesso(usuario_id,campus_id,escopo,papel,concedido_por_usuario_id)
  select u.usuario_id,(select b from ids),'campus','admin_campus',(select operador from ids) from genesis_private.usuarios u where u.pessoa_id=pg_temp.p('Lucas Teste') and u.ativo;
insert into genesis_private.atribuicoes_acesso(usuario_id,campus_id,escopo,papel,concedido_por_usuario_id)
  select u.usuario_id,null,'global','united_gestao',(select operador from ids) from genesis_private.usuarios u where u.pessoa_id=pg_temp.p('Mariana Teste') and u.ativo;
insert into genesis_private.campus_responsaveis(campus_id,pessoa_id,funcao,autor) values((select b from ids),pg_temp.p('Ana Teste'),'pastor_responsavel',(select operador from ids));
insert into genesis_private.ministerio_vinculos(campus_id,componente_id,pessoa_id,autor,concordancia_registrada,alinhamento_pastoral)
  values((select b from ids),(select secretaria from ids),pg_temp.p('Pedro Teste'),(select operador from ids),true,true);
select (select count(*) from genesis_private.atribuicoes_acesso) atrib_base into temp atrib_base;
grant select on atrib_base to authenticated;

do $t$ declare i record; x jsonb; base bigint; begin select * into i from ids; select atrib_base into base from atrib_base;
  assert i.secretaria is not null, 'componente secretaria no catálogo';
  -- Antes da permissão: Secretaria não nomeia nem entra no Modo Gestão por isso
  perform pg_temp.entrar('teste.pedro@example.com');
  assert not (public.nomeacoes_contexto(i.adoracao,i.b)->>'pode_nomear')::boolean, 'Secretaria sem permissão não nomeia';
  assert pg_temp.erro(format('select public.ministerio_lideranca_definir(gen_random_uuid(),%L,%L,%L,true,''principal'')',i.b,i.vocal,pg_temp.p('Clara Teste')))='42501', 'recusado sem permissão';
  assert pg_temp.erro(format('select public.secretaria_nomeacao_definir(gen_random_uuid(),%L,%L,true)',i.b,pg_temp.p('Pedro Teste')))='42501', 'autoconcessão bloqueada';

  -- Gestor: contexto mostra bloco; conceder exige TOTP recente
  perform pg_temp.entrar('teste.lider-vocal@example.com');
  x:=public.nomeacoes_contexto(i.adoracao,i.b);
  assert x->'secretaria' is not null and x->'secretaria'->'elegiveis' @> jsonb_build_array(jsonb_build_object('pessoa_id',pg_temp.p('Pedro Teste'),'nome','Pedro Teste')), 'Gestor vê Secretaria elegível';
  assert not (x->'secretaria'->'elegiveis' @> jsonb_build_array(jsonb_build_object('pessoa_id',pg_temp.p('Clara Teste'),'nome','Clara Teste'))), 'fora da Secretaria não é elegível';
  assert pg_temp.erro(format('select public.secretaria_nomeacao_definir(gen_random_uuid(),%L,%L,true)',i.b,pg_temp.p('Pedro Teste')))='42501', 'sem TOTP recente recusa';
  perform pg_temp.entrar('teste.lider-vocal@example.com',true);
  assert pg_temp.erro(format('select public.secretaria_nomeacao_definir(gen_random_uuid(),%L,%L,true)',i.b,pg_temp.p('Clara Teste')))='22023', 'só quem integra a Secretaria';
  assert pg_temp.erro(format('select public.secretaria_nomeacao_definir(gen_random_uuid(),%L,%L,true)',i.outro,pg_temp.p('Pedro Teste')))='42501', 'Gestor fora do campus';
  perform public.secretaria_nomeacao_definir('11111111-1111-4111-8111-111111111111',i.b,pg_temp.p('Pedro Teste'),true);
  assert public.secretaria_nomeacao_definir('11111111-1111-4111-8111-111111111111',i.b,pg_temp.p('Pedro Teste'),true) is not null, 'repetição idempotente';
  assert pg_temp.erro(format('select public.secretaria_nomeacao_definir(gen_random_uuid(),%L,%L,true)',i.b,pg_temp.p('Pedro Teste')))='22023', 'sem duplicidade';
  assert jsonb_array_length(public.nomeacoes_contexto(i.adoracao,i.b)->'secretaria'->'permitidas')=1, 'permissão listada';

  -- Pastor local não concede
  perform pg_temp.entrar('teste.ana@example.com',true);
  assert public.nomeacoes_contexto(i.adoracao,i.b)->'secretaria' is null or public.nomeacoes_contexto(i.adoracao,i.b)->'secretaria'='null'::jsonb, 'Pastor local sem bloco de permissão';
  assert pg_temp.erro(format('select public.secretaria_nomeacao_definir(gen_random_uuid(),%L,%L,false)',i.b,pg_temp.p('Pedro Teste')))='42501', 'Pastor local não revoga';

  -- Secretaria com permissão: entra no Modo Gestão e nomeia no campus; não nomeia United, fora do campus, nem concede
  perform pg_temp.entrar('teste.pedro@example.com',true);
  x:=public.nomeacoes_contexto(i.adoracao,i.b);
  assert (x->>'pode_nomear')::boolean and not (x->>'pode_global')::boolean, 'Secretaria permitida nomeia no campus';
  assert x->'secretaria' is null or x->'secretaria'='null'::jsonb, 'Secretaria não vê bloco de permissão';
  perform public.ministerio_lideranca_definir(gen_random_uuid(),i.b,i.vocal,pg_temp.p('Clara Teste'),true,'compartilhada');
  perform public.eixo_lideranca_definir(gen_random_uuid(),i.adoracao,i.b,pg_temp.p('Davi Teste'),true);
  assert pg_temp.erro(format('select public.eixo_lideranca_definir(gen_random_uuid(),%L,null,%L,true)',i.adoracao,pg_temp.p('Bia Teste')))='42501', 'Secretaria não nomeia United';
  assert pg_temp.erro(format('select public.ministerio_lideranca_definir(gen_random_uuid(),%L,%L,%L,true,''compartilhada'')',i.outro,i.vocal,pg_temp.p('Bia Teste')))='42501', 'Secretaria fora do campus';
  assert pg_temp.erro(format('select public.ministerio_lideranca_definir(gen_random_uuid(),%L,%L,%L,true,''compartilhada'')',i.b,i.vocal,pg_temp.p('Pedro Teste')))='42501', 'Secretaria não se autonomeia';
  assert pg_temp.erro(format('select public.secretaria_nomeacao_definir(gen_random_uuid(),%L,%L,true)',i.b,pg_temp.p('Bia Teste')))='42501', 'Secretaria não concede permissão';
  assert pg_temp.erro(format('select public.conceder_acesso(gen_random_uuid(),%L,%L,''operador'')',gen_random_uuid(),i.b))='42501', 'Secretaria não concede acesso administrativo';
  -- Modo Genesiano bloqueia
  perform public.alternar_modo_sessao(gen_random_uuid(),true);
  assert pg_temp.erro(format('select public.ministerio_lideranca_definir(gen_random_uuid(),%L,%L,%L,true,''compartilhada'')',i.b,i.vocal,pg_temp.p('Bia Teste')))='42501', 'Modo Genesiano bloqueia Secretaria';

  -- Saída da Secretaria tira o efeito sem nova operação
  execute 'reset role';
  update genesis_private.ministerio_vinculos set fim_em=statement_timestamp(),encerrado_por=i.operador,motivo_encerramento='teste'
    where pessoa_id=pg_temp.p('Pedro Teste') and componente_id=i.secretaria and fim_em is null;
  perform pg_temp.entrar('teste.pedro@example.com',true);
  assert not (public.nomeacoes_contexto(i.adoracao,i.b)->>'pode_nomear')::boolean, 'fora da Secretaria perde o efeito';
  execute 'reset role';
  insert into genesis_private.ministerio_vinculos(campus_id,componente_id,pessoa_id,autor,concordancia_registrada,alinhamento_pastoral)
    values(i.b,i.secretaria,pg_temp.p('Pedro Teste'),i.operador,true,true);

  -- Master revoga (TOTP); Secretaria perde a nomeação; histórico preservado
  perform pg_temp.entrar('teste.mariana@example.com',true);
  assert public.nomeacoes_contexto(i.adoracao,i.b)->'secretaria' is not null, 'Master vê bloco';
  perform public.secretaria_nomeacao_definir(gen_random_uuid(),i.b,pg_temp.p('Pedro Teste'),false);
  assert pg_temp.erro(format('select public.secretaria_nomeacao_definir(gen_random_uuid(),%L,%L,false)',i.b,pg_temp.p('Pedro Teste')))='22023', 'revogar de novo recusa';
  perform pg_temp.entrar('teste.pedro@example.com',true);
  assert not (public.nomeacoes_contexto(i.adoracao,i.b)->>'pode_nomear')::boolean, 'revogada não nomeia';
  assert pg_temp.erro(format('select public.ministerio_lideranca_definir(gen_random_uuid(),%L,%L,%L,true,''compartilhada'')',i.b,i.vocal,pg_temp.p('Bia Teste')))='42501', 'revogada recusada';

  execute 'reset role';
  assert exists(select 1 from genesis_private.nomeacao_permissoes where pessoa_id=pg_temp.p('Pedro Teste') and revogado_em is not null), 'histórico preservado';
  assert (select count(*) from genesis_private.eventos_auditoria where acao='secretaria_nomeacao_definir')>=2, 'auditoria de concessão e revogação';
  assert (select count(*) from genesis_private.atribuicoes_acesso)=base, 'nenhuma atribuição administrativa criada';
  assert exists(select 1 from genesis_private.ministerio_liderancas where pessoa_id=pg_temp.p('Clara Teste') and autor=(select usuario_id from genesis_private.usuarios where pessoa_id=pg_temp.p('Pedro Teste') and ativo)), 'autoria da nomeação pela Secretaria';
  assert (select count(*) from genesis_private.nomeacao_permissoes n where not genesis_private.registro_ficticio('public.pessoas',n.pessoa_id))=i.perm_reais
     and (select count(*) from genesis_private.ministerio_liderancas l where not genesis_private.registro_ficticio('public.pessoas',l.pessoa_id))=i.lid_reais, 'nenhuma pessoa real';
end $t$;
rollback;
select 'nomeacoes_secretaria OK' r;
