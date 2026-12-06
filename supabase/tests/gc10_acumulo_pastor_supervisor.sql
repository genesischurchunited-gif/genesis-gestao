-- GC10 · DIR-GC-ACUMULO-SUPERVISAO-PASTOR-20261206: mesma ficha como Pastor responsável e Supervisor. Dados fictícios, rollback.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; conta uuid; sessao uuid; usuario uuid; usuarios uuid[]:='{}'; claims text[]:='{}';
  p uuid; q uuid; semdata uuid; menor uuid; rio uuid; s1 uuid; s2 uuid; op uuid:=gen_random_uuid(); x uuid; est jsonb; e text;
  campi uuid[];
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  for k in 1..2 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'gc10-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into genesis_private.usuarios(auth_user_id,ativo) values(conta,true) returning usuario_id into usuario;
    usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  -- 1: gestão United (papel global); 2: administração de campus sem gestão.
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id)
    values(usuarios[1],'global',null,'united_gestao',usuarios[1]),(usuarios[2],'campus',b,'admin_campus',usuarios[1]);
  -- p e q: adultos na Bahia; semdata: sem data de nascimento; menor: 16 anos; rio: adulto no Rio.
  campi:=array[b,b,b,b,r];
  for i in 1..5 loop
    insert into public.pessoas(nome) values('Pessoa fictícia GC10 '||i) returning pessoa_id into x;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(x,campi[i],now()-interval '1 day');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(x,'genesiano',usuarios[1],campi[i],1);
    if i<>3 then insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,registrado_por)
      values(x,case i when 4 then current_date-interval '16 years' else date '1980-01-01' end,usuarios[1]); end if;
    case i when 1 then p:=x; when 2 then q:=x; when 3 then semdata:=x; when 4 then menor:=x; else rio:=x; end case;
  end loop;

  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[1],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  -- Mesmo ID nos dois papéis: aceito.
  s1:=public.gc_estrutura_salvar(op,b,'supervisao',jsonb_build_object('nome','Supervisão fictícia GC10','pastor',p,'pessoa',p));
  -- Repetir o mesmo salvamento (mesma operação): mesmo registro, sem duplicação.
  assert public.gc_estrutura_salvar(op,b,'supervisao',jsonb_build_object('nome','Supervisão fictícia GC10','pastor',p,'pessoa',p))=s1, 'idempotente';
  -- Reabrir: os dois papéis aparecem com a mesma ficha.
  select x2 into est from jsonb_array_elements(public.gc_estrutura(b)->'supervisoes') x2 where x2->>'id'=s1::text;
  assert est->>'pastor'='Pessoa fictícia GC10 1' and est->>'supervisor'='Pessoa fictícia GC10 1', 'dois papéis na reabertura';
  -- Pessoas distintas continuam válidas.
  s2:=public.gc_estrutura_salvar(gen_random_uuid(),b,'supervisao',jsonb_build_object('nome','Supervisão fictícia GC10 B','pastor',p,'pessoa',q));
  -- Requisitos próprios do Supervisor preservados, com causa explícita.
  begin perform public.gc_estrutura_salvar(gen_random_uuid(),b,'supervisao',jsonb_build_object('nome','S','pastor',semdata,'pessoa',semdata));
    raise exception 'Supervisor sem data aceito';
  exception when invalid_parameter_value then get stacked diagnostics e=message_text;
    assert e like 'Supervisor: registre a data de nascimento%', e; end;
  begin perform public.gc_estrutura_salvar(gen_random_uuid(),b,'supervisao',jsonb_build_object('nome','S','pastor',menor,'pessoa',menor));
    raise exception 'Supervisor menor aceito';
  exception when invalid_parameter_value then get stacked diagnostics e=message_text;
    assert e='Supervisor: a pessoa precisa ter 18 anos', e; end;
  -- Campus fora do escopo: pessoa do Rio recusada como Supervisor e como Pastor na Bahia.
  begin perform public.gc_estrutura_salvar(gen_random_uuid(),b,'supervisao',jsonb_build_object('nome','S','pastor',rio,'pessoa',rio));
    raise exception 'Pessoa de outro campus aceita';
  exception when invalid_parameter_value then null; end;
  begin perform public.gc_estrutura_salvar(gen_random_uuid(),b,'supervisao',jsonb_build_object('nome','S','pastor',rio,'pessoa',p));
    raise exception 'Pastor de outro campus aceito';
  exception when invalid_parameter_value then null; end;
  -- Perfil sem competência: recusado.
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.gc_estrutura_salvar(gen_random_uuid(),b,'supervisao',jsonb_build_object('nome','S','pastor',p,'pessoa',p));
    raise exception 'Perfil sem gestão aceito';
  exception when insufficient_privilege then null; end;
  execute 'reset role';
  -- Uma linha por supervisão, mesma ficha nos dois papéis, nenhuma pessoa duplicada; auditoria única.
  assert (select count(*) from genesis_private.gc_supervisoes where id=s1 and pastor=p and supervisor=p)=1;
  assert (select count(*) from genesis_private.gc_supervisoes where nome='Supervisão fictícia GC10')=1, 'sem duplicação';
  assert (select count(*) from public.pessoas where nome='Pessoa fictícia GC10 1')=1;
  assert (select count(*) from genesis_private.eventos_auditoria where acao='gc_estrutura_salvar' and registro_id=s1)=1, 'auditoria única';
  assert (select count(*) from genesis_private.gc_supervisoes where id=s2 and pastor=p and supervisor=q)=1;
end $test$;
select 'gc10_acumulo_pastor_supervisor ok' resultado;
rollback;
