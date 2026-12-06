begin;
-- GC11–GC17: gc_estrutura devolve pastor_id/supervisor_id; escopo e competência preservados. Dados fictícios; ROLLBACK.
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; conta uuid; sessao uuid; usuario uuid; us uuid[]:='{}'; claims text[]:='{}';
  pes uuid[]:='{}'; x uuid; s1 uuid; s2 uuid; c1 uuid; c2 uuid; g1 uuid; g2 uuid; g3 uuid; est jsonb; sup jsonb;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  for k in 1..3 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'org-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into genesis_private.usuarios(auth_user_id,ativo) values(conta,true) returning usuario_id into usuario;
    us:=array_append(us,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  -- p1 pastor e supervisor (GC10), p2 supervisor, p3 coordenador, p4 líder de g1 (conta 2), p5 líder de g2.
  for i in 1..5 loop
    insert into public.pessoas(nome) values('Pessoa fictícia ORG '||i) returning pessoa_id into x;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(x,b,now()-interval '1 day');
    insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,registrado_por) values(x,date '1980-01-01',us[1]);
    pes:=array_append(pes,x);
  end loop;
  update genesis_private.usuarios set pessoa_id=pes[4] where usuario_id=us[2];
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id)
    values(us[1],'global',null,'united_gestao',us[1]);
  for i in 1..5 loop
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pes[i],'genesiano',us[1],b,1);
  end loop;
  insert into genesis_private.gc_supervisoes(campus_id,nome,pastor,supervisor) values(b,'Sup ORG A',pes[1],pes[1]) returning id into s1;
  insert into genesis_private.gc_supervisoes(campus_id,nome,pastor,supervisor) values(b,'Sup ORG B',pes[1],pes[2]) returning id into s2;
  insert into genesis_private.gc_coordenacoes(campus_id,supervisao,nome,coordenador) values(b,s1,'Coord ORG 1',pes[3]) returning id into c1;
  insert into genesis_private.gc_coordenacoes(campus_id,supervisao,nome,coordenador) values(b,s2,'Coord ORG 2',pes[3]) returning id into c2;
  insert into genesis_private.gcs(campus_id,nome,bairro,dia_semana,horario,endereco) values(b,'GC ORG 1','Centro',3,'19:30','Rua fictícia 1') returning gc_id into g1;
  insert into genesis_private.gcs(campus_id,nome,bairro,dia_semana,horario) values(b,'GC ORG 2','Centro',4,'19:30') returning gc_id into g2;
  insert into genesis_private.gcs(campus_id,nome,bairro,dia_semana,horario) values(b,'GC ORG órfão','Centro',5,'19:30') returning gc_id into g3;
  insert into genesis_private.gc_estrutura_grupos(gc_id,coordenacao) values(g1,c1),(g2,c2);
  insert into genesis_private.gc_liderancas(gc_id,pessoa_id) values(g1,pes[4]),(g2,pes[5]);

  execute 'set local role authenticated';
  -- Gestão: tudo do campus, com IDs de papel; mesma ficha nos dois papéis de Sup A; duas supervisões do mesmo pastor.
  perform set_config('request.jwt.claims',claims[1],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  est:=public.gc_estrutura(b);
  select v into sup from jsonb_array_elements(est->'supervisoes') v where v->>'id'=s1::text;
  assert sup->>'pastor_id'=pes[1]::text and sup->>'supervisor_id'=pes[1]::text, 'GC10 mesma ficha';
  assert (select count(*) from jsonb_array_elements(est->'supervisoes') v where v->>'pastor_id'=pes[1]::text)=2, 'mesmo pastor, duas supervisões';
  assert exists(select 1 from jsonb_array_elements(est->'grupos') v where v->>'id'=g3::text and v->'coordenacao'='null'::jsonb), 'órfão sem pai inventado';
  assert not (est::text like '%Rua fictícia%'), 'sem endereço';
  -- Líder de g1: só o próprio ramo (Sup A, Coord 1, GC 1), sem órfão nem Sup B.
  perform set_config('request.jwt.claims',claims[2],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  est:=public.gc_estrutura(b);
  assert not (est->>'admin')::boolean;
  assert (select array_agg(v->>'id') from jsonb_array_elements(est->'supervisoes') v)=array[s1::text], 'líder: só Sup A';
  assert (select array_agg(v->>'id') from jsonb_array_elements(est->'coordenacoes') v)=array[c1::text], 'líder: só Coord 1';
  assert (select array_agg(v->>'id') from jsonb_array_elements(est->'grupos') v)=array[g1::text], 'líder: só GC 1';
  -- Campus alheio (chamada direta à API): nada.
  est:=public.gc_estrutura(r);
  assert jsonb_array_length(est->'supervisoes')=0 and jsonb_array_length(est->'grupos')=0 and not (est->>'admin')::boolean, 'campus alheio';
  -- Revogação: liderança encerrada → nada.
  execute 'reset role';
  update genesis_private.gc_liderancas set fim=now() where gc_id=g1;
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',claims[2],true);
  est:=public.gc_estrutura(b);
  assert jsonb_array_length(est->'grupos')=0 and jsonb_array_length(est->'supervisoes')=0, 'revogação';
  -- Conta sem atribuição: nada.
  perform set_config('request.jwt.claims',claims[3],true);
  est:=public.gc_estrutura(b);
  assert jsonb_array_length(est->'grupos')=0 and jsonb_array_length(est->'supervisoes')=0, 'sem atribuição';
  execute 'reset role';
end $test$;
select 'gc_organograma ok' resultado;
rollback;
