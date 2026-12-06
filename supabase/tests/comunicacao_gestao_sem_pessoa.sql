-- DIAG-COMUNICACAO-MASTER-20261206: gestão sem pessoa vinculada abre o painel de Comunicação; restrições mantidas.
-- Dados fictícios; transação com ROLLBACK.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; inativo uuid; conta uuid; sessao uuid; pessoa uuid; usuario uuid; claims text[]:='{}'; usuarios uuid[]:='{}'; r jsonb; ok boolean; conta_gestao uuid;
begin
  select campus_id into strict b from public.campus where codigo='bahia' and ativo;
  select campus_id into inativo from public.campus where not ativo limit 1;
  -- 1 gestão United sem pessoa; 2 gestão United com pessoa; 3 sem atribuição e sem pessoa; 4 genesiano com pessoa, sem atribuição.
  for i in 1..4 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid(); pessoa:=null;
    insert into auth.users(id,email,email_confirmed_at) values(conta,'com-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    if i in (2,4) then
      insert into public.pessoas(nome) values('Pessoa fictícia COM '||i) returning pessoa_id into pessoa;
      insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,b,now()-interval '30 days');
    end if;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    usuarios:=array_append(usuarios,usuario); if i=1 then conta_gestao:=conta; end if;
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,papel,concedido_por_usuario_id)
    values(usuarios[1],'global','united_gestao',usuarios[1]),(usuarios[2],'global','united_gestao',usuarios[1]);
  execute 'set local role authenticated';

  -- Gestão sem pessoa: o contexto lista o campus e o painel abre, sem "minhas demandas" e sem papel de líder.
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert public.comunicacao_contexto() ? b::text, 'contexto lista o campus para a gestão';
  r:=public.comunicacao_painel(b);
  assert (r->>'gestao')::boolean and not (r->>'lider')::boolean and r->'pessoa'='null'::jsonb, 'painel abre para gestão sem pessoa';
  assert jsonb_array_length(r->'eixos')=0 and jsonb_typeof(r->'equipe')='array', 'sem eixos; equipe visível à gestão';
  assert not exists(select 1 from jsonb_array_elements(r->'demandas') d where d->>'solicitante' is null), 'sem demandas de pessoa nula';
  perform public.comunicacao_necessidades_agenda(b);
  ok:=false; begin perform public.comunicacao_painel(null); exception when insufficient_privilege then ok:=true; end; assert ok, 'campus nulo recusado';
  if inativo is not null then
    ok:=false; begin perform public.comunicacao_painel(inativo); exception when insufficient_privilege then ok:=true; end; assert ok, 'campus inativo recusado';
  end if;
  -- Indicadores: regra aprovada inalterada (líder ou eixo).
  ok:=false; begin perform public.comunicacao_indicadores(b,current_date-30,current_date); exception when insufficient_privilege then ok:=true; end;
  assert ok, 'indicadores seguem restritos a líder ou eixo (regra aprovada)';

  -- Gestão com pessoa: inalterado.
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  r:=public.comunicacao_painel(b);
  assert (r->>'gestao')::boolean and r->>'pessoa' is not null, 'gestão com pessoa';

  -- Sem atribuição, com ou sem pessoa: recusado.
  for i in 3..4 loop
    perform set_config('request.jwt.claims',claims[i],true);
    assert not (public.comunicacao_contexto() ? b::text), 'contexto sem campus para não autorizado';
    ok:=false; begin perform public.comunicacao_painel(b); exception when insufficient_privilege then ok:=true; end; assert ok, 'painel recusado '||i;
    ok:=false; begin perform public.comunicacao_necessidades_agenda(b); exception when insufficient_privilege then ok:=true; end; assert ok, 'necessidades recusadas '||i;
  end loop;

  -- Sessão inválida: gestão sem sessão registrada é recusada.
  perform set_config('request.jwt.claims',jsonb_build_object('sub',conta_gestao,'role','authenticated','aal','aal1','session_id',gen_random_uuid())::text,true);
  ok:=false; begin perform public.comunicacao_painel(b); exception when insufficient_privilege then ok:=true; end; assert ok, 'sessão inválida recusada';
  perform set_config('request.jwt.claims','{}',true);
  ok:=false; begin perform public.comunicacao_painel(b); exception when insufficient_privilege then ok:=true; end; assert ok, 'sem sessão recusado';
  execute 'reset role';
end
$test$;
select 'comunicacao_gestao_sem_pessoa ok' as resultado;
rollback;
