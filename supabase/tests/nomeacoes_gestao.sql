-- DIR-NOMEACOES-GESTAO-20261207 · teste integrado com fichas fictícias. ROLLBACK.
begin;
set local plpgsql.check_asserts=on;
create function pg_temp.entrar(conta text) returns void language plpgsql as $$
declare uid uuid; s uuid:=gen_random_uuid();
begin
  execute 'reset role';
  select id into strict uid from auth.users where email=conta;
  insert into auth.sessions(id,user_id) values(s,uid);
  perform set_config('request.jwt.claims',jsonb_build_object('sub',uid,'role','authenticated','aal','aal1','session_id',s)::text,true);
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
  (select componente_id from public.componentes_institucionais where codigo='worship_instrumental') instr,
  (select registro_id from genesis_private.registros_ficticios where chave='operador') operador,
  (select count(*) from genesis_private.ministerio_liderancas l where not genesis_private.registro_ficticio('public.pessoas',l.pessoa_id)) lid_reais,
  (select count(*) from genesis_private.liderancas_eixo l where not genesis_private.registro_ficticio('public.pessoas',l.pessoa_id)) eixo_reais;
create temp table f as select substr(chave,8) nome, registro_id id from genesis_private.registros_ficticios where chave like 'pessoa:%';
create function pg_temp.p(n text) returns uuid language sql as $$ select id from f where nome=n $$;
grant select on ids, f to authenticated;
-- Perfis fictícios (só nesta transação): Lucas = Gestor da Bahia; Mariana = Master; Ana = Pastor local; Ed = pastor de eixo.
insert into genesis_private.atribuicoes_acesso(usuario_id,campus_id,escopo,papel,concedido_por_usuario_id)
  select u.usuario_id,(select b from ids),'campus','admin_campus',(select operador from ids) from genesis_private.usuarios u where u.pessoa_id=pg_temp.p('Lucas Teste') and u.ativo;
insert into genesis_private.atribuicoes_acesso(usuario_id,campus_id,escopo,papel,concedido_por_usuario_id)
  select u.usuario_id,null,'global','united_gestao',(select operador from ids) from genesis_private.usuarios u where u.pessoa_id=pg_temp.p('Mariana Teste') and u.ativo;
insert into genesis_private.campus_responsaveis(campus_id,pessoa_id,funcao,autor) values((select b from ids),pg_temp.p('Ana Teste'),'pastor_responsavel',(select operador from ids));
insert into genesis_private.liderancas_eixo(eixo_id,pessoa_id,vinculo_local_id)
  select (select adoracao from ids),v.pessoa_id,v.vinculo_id from genesis_private.vinculos_pessoa_campus v where v.pessoa_id=pg_temp.p('Ed Teste') and v.campus_id=(select b from ids) and v.fim_em is null;

do $t$ declare i record; x jsonb; begin select * into i from ids;
  -- Gestor
  perform pg_temp.entrar('teste.lider-vocal@example.com');
  x:=public.nomeacoes_contexto(i.adoracao,i.b);
  assert (x->>'pode_nomear')::boolean and not (x->>'pode_global')::boolean, 'Gestor nomeia no campus, não no United';
  assert not exists(select 1 from jsonb_array_elements(x->'candidatos') c where (c->>'pessoa_id')::uuid=pg_temp.p('Lucas Teste')), 'sem autoindicação na lista';
  assert jsonb_array_length(x->'componentes')>=2, 'componentes do eixo listados';
  perform public.ministerio_lideranca_definir(gen_random_uuid(),i.b,i.vocal,pg_temp.p('Clara Teste'),true,'compartilhada'); -- o cenário fictício do Worship já tem principal no Vocal
  perform public.eixo_lideranca_definir(gen_random_uuid(),i.adoracao,i.b,pg_temp.p('Davi Teste'),true);
  assert pg_temp.erro(format('select public.eixo_lideranca_definir(gen_random_uuid(),%L,null,%L,true)',i.adoracao,pg_temp.p('Bia Teste')))='42501', 'Gestor não nomeia United';
  assert pg_temp.erro(format('select public.ministerio_lideranca_definir(gen_random_uuid(),%L,%L,%L,true,''compartilhada'')',i.outro,i.vocal,pg_temp.p('Bia Teste')))='42501', 'Gestor fora do campus';
  assert pg_temp.erro(format('select public.ministerio_lideranca_definir(gen_random_uuid(),%L,%L,%L,true,''compartilhada'')',i.b,i.instr,pg_temp.p('Lucas Teste')))='42501', 'autonomeação bloqueada';
  assert pg_temp.erro(format('select public.eixo_lideranca_definir(gen_random_uuid(),%L,%L,%L,true)',i.adoracao,i.b,pg_temp.p('Lucas Teste')))='42501', 'autonomeação de eixo bloqueada';
  assert jsonb_array_length(public.nomeacoes_contexto(i.adoracao,i.b)->'pastores')=2, 'pastores visíveis após nomeação';
  -- Modo Genesiano bloqueia
  perform public.alternar_modo_sessao(gen_random_uuid(),true);
  assert pg_temp.erro(format('select public.ministerio_lideranca_definir(gen_random_uuid(),%L,%L,%L,true,''compartilhada'')',i.b,i.instr,pg_temp.p('Bia Teste')))='42501', 'Modo Genesiano bloqueia';
  assert not (public.nomeacoes_contexto(i.adoracao,i.b)->>'pode_nomear')::boolean, 'contexto fechado no Modo Genesiano';
  -- Pastor local
  perform pg_temp.entrar('teste.ana@example.com');
  assert (public.nomeacoes_contexto(i.adoracao,i.b)->>'pode_nomear')::boolean, 'Pastor local nomeia (entrou no Modo Gestão)';
  perform public.ministerio_lideranca_definir(gen_random_uuid(),i.b,i.instr,pg_temp.p('Joana Teste'),true,'compartilhada');
  perform public.eixo_lideranca_definir(gen_random_uuid(),i.adoracao,i.b,pg_temp.p('Bia Teste'),true);
  perform public.eixo_lideranca_definir(gen_random_uuid(),i.adoracao,i.b,pg_temp.p('Bia Teste'),false);
  assert pg_temp.erro(format('select public.eixo_lideranca_definir(gen_random_uuid(),%L,null,%L,true)',i.adoracao,pg_temp.p('Pedro Teste')))='42501', 'Pastor local não nomeia United';
  assert pg_temp.erro(format('select public.ministerio_lideranca_definir(gen_random_uuid(),%L,%L,%L,true,''compartilhada'')',i.outro,i.vocal,pg_temp.p('Bia Teste')))='42501', 'Pastor local fora do campus';
  -- Master
  perform pg_temp.entrar('teste.mariana@example.com');
  assert (public.nomeacoes_contexto(i.adoracao,null)->>'pode_global')::boolean, 'Master no United';
  perform public.eixo_lideranca_definir(gen_random_uuid(),i.adoracao,null,pg_temp.p('Pedro Teste'),true);
  assert pg_temp.erro(format('select public.eixo_lideranca_definir(gen_random_uuid(),%L,null,%L,true)',i.adoracao,pg_temp.p('Bia Teste')))='23505', 'um pastor United por eixo';
  perform public.ministerio_lideranca_definir(gen_random_uuid(),i.b,i.vocal,pg_temp.p('Bia Teste'),true,'compartilhada');
  -- Pastor de eixo: vincula liderado, não nomeia liderança
  perform pg_temp.entrar('teste.lider-instrumental@example.com');
  assert not (public.nomeacoes_contexto(i.adoracao,i.b)->>'pode_nomear')::boolean, 'pastor de eixo sem tela de nomeação';
  assert pg_temp.erro(format('select public.ministerio_lideranca_definir(gen_random_uuid(),%L,%L,%L,true,''compartilhada'')',i.b,i.vocal,pg_temp.p('Ana Teste')))='42501', 'pastor de eixo não nomeia líder';
  assert pg_temp.erro(format('select public.eixo_lideranca_definir(gen_random_uuid(),%L,%L,%L,true)',i.adoracao,i.b,pg_temp.p('Ana Teste')))='42501', 'pastor de eixo não nomeia pastor de eixo';
  assert pg_temp.erro(format('select public.ministerio_vinculo_definir(gen_random_uuid(),%L,%L,%L,true,true,true)',i.b,i.vocal,pg_temp.p('Clara Teste')))='ok', 'pastor de eixo vincula liderado';
  -- Sem permissão
  perform pg_temp.entrar('teste.pedro@example.com');
  assert not (public.nomeacoes_contexto(i.adoracao,i.b)->>'pode_nomear')::boolean, 'Pedro sem contexto';
  assert pg_temp.erro(format('select public.eixo_lideranca_definir(gen_random_uuid(),%L,%L,%L,true)',i.adoracao,i.b,pg_temp.p('Ana Teste')))='42501', 'Pedro não nomeia';
  execute 'reset role';
  assert (select count(*) from genesis_private.eventos_auditoria where acao='eixo_lideranca_definir')>=4, 'auditoria das nomeações de eixo';
  assert exists(select 1 from genesis_private.liderancas_eixo l where l.pessoa_id=pg_temp.p('Bia Teste') and l.fim_em is not null), 'encerramento preserva histórico';
  assert (select count(*) from genesis_private.ministerio_liderancas l where not genesis_private.registro_ficticio('public.pessoas',l.pessoa_id))=i.lid_reais
     and (select count(*) from genesis_private.liderancas_eixo l where not genesis_private.registro_ficticio('public.pessoas',l.pessoa_id))=i.eixo_reais, 'nenhuma pessoa real nomeada';
end $t$;
rollback;
select 'nomeacoes OK' r;
