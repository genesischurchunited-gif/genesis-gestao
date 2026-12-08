-- DIR-ARQ-NAVEGACAO-EQUIPES-20261207 · Master adiciona integrante em Equipes ministeriais; catálogo de Adoração & Presença.
-- Dados fictícios, rollback.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; conta uuid; sessao uuid; usuario uuid; usuarios uuid[]:='{}'; c text[]:='{}'; p uuid[]:='{}'; x uuid;
  danca uuid; teatro uuid; vocal uuid; ctx jsonb; eq jsonb; vid uuid; op uuid;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  select componente_id into strict danca from public.componentes_institucionais where codigo='danca' and ativo;
  select componente_id into strict teatro from public.componentes_institucionais where codigo='teatro' and ativo;
  select componente_id into strict vocal from public.componentes_institucionais where codigo='worship_vocal' and ativo;
  -- Catálogo: seis ministérios independentes em Adoração & Presença.
  assert (select array_agg(c.codigo order by c.codigo) from public.componentes_institucionais c join public.eixos e using(eixo_id)
    where e.codigo='adoracao' and c.ativo)=array['arte','danca','intercessao','teatro','worship_instrumental','worship_vocal'], 'seis ministérios';
  assert (select count(*) from public.componentes_institucionais where codigo='worship' and not ativo)=1, 'legado preservado';
  -- 1 Master (united_gestao global, pessoa vinculada no Rio); 2 Genesiano batizado; 3 Genesiano sem batismo;
  -- 4 Genesiano comum; 5 liderança compartilhada do Worship Vocal; 6 batizado de outro campus
  for k in 1..6 loop
    insert into public.pessoas(nome) values('Pessoa fictícia ZNAV '||k) returning pessoa_id into x;
    p:=array_append(p,x);
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(x,case when k in (1,6) then r else b end,now()-interval '1 day');
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'znav-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,x) returning usuario_id into usuario;
    usuarios:=array_append(usuarios,usuario);
    c:=array_append(c,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(x,'genesiano',usuarios[1],case when k in (1,6) then r else b end,1);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id) values(usuarios[1],'global',null,'united_gestao',usuarios[1]);
  insert into genesis_private.batismos(pessoa_id,data_batismo,igreja,forma,reconhecido_por_usuario_id,campus_contexto_id)
    values(p[2],'2010-01-01','Igreja fictícia (TESTE)','imersao',usuarios[1],b),(p[6],'2010-01-01','Igreja fictícia (TESTE)','imersao',usuarios[1],r);
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,inicio_em,autor,classe) values(b,vocal,p[5],now()-interval '1 day',usuarios[1],'compartilhada');

  execute 'set local role authenticated';
  -- Master no Modo Genesiano: sem Equipes (a sessão começa no Genesiano).
  perform set_config('request.jwt.claims',c[1],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),true);
  assert jsonb_array_length(public.ministerio_equipes_contexto(b))=0, 'Genesiano sem equipes';
  -- Master no Modo Gestão: todos os ministérios ativos do campus, inclusive Dança e Teatro, com gestão.
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  ctx:=public.ministerio_equipes_contexto(b);
  assert (select count(*) from jsonb_array_elements(ctx) y where (y->>'pode_gerir')::boolean)=jsonb_array_length(ctx), 'Master gere todos';
  assert (select count(*) from jsonb_array_elements(ctx) y where (y->>'componente_id')::uuid in (danca,teatro,vocal))=3, 'Dança, Teatro e Vocal listados';
  assert (select count(*) from jsonb_array_elements(ctx) y where y->>'nome'='Genesis Worship')=0, 'legado fora';
  eq:=public.ministerio_equipe(b,danca);
  assert (eq->>'pode_gerir')::boolean, 'pode_gerir';
  assert (select count(*) from jsonb_array_elements(eq->'candidatos') y where (y->>'pessoa_id')::uuid=p[2] and (y->>'batismo')::boolean)=1, 'candidato batizado';
  assert (select count(*) from jsonb_array_elements(eq->'candidatos') y where (y->>'pessoa_id')::uuid=p[6])=0, 'outro campus fora';
  -- Adicionar integrante (vínculo ministerial) com alinhamento e concordância.
  begin perform public.ministerio_vinculo_definir(gen_random_uuid(),b,danca,p[2],true,false,true); raise exception 'sem concordância';
  exception when invalid_parameter_value then null; end;
  begin perform public.ministerio_vinculo_definir(gen_random_uuid(),b,danca,p[3],true,true,true); raise exception 'sem batismo';
  exception when invalid_parameter_value then null; end;
  begin perform public.ministerio_vinculo_definir(gen_random_uuid(),b,danca,p[6],true,true,true); raise exception 'outro campus';
  exception when invalid_parameter_value then null; end;
  op:=gen_random_uuid();
  vid:=public.ministerio_vinculo_definir(op,b,danca,p[2],true,true,true);
  assert public.ministerio_vinculo_definir(op,b,danca,p[2],true,true,true)=vid, 'idempotente';
  begin perform public.ministerio_vinculo_definir(gen_random_uuid(),b,danca,p[2],true,true,true); raise exception 'duplicado';
  exception when invalid_parameter_value then null; end;
  eq:=public.ministerio_equipe(b,danca);
  assert (select count(*) from jsonb_array_elements(eq->'integrantes') y where (y->>'pessoa_id')::uuid=p[2])=1, 'integrante listado';
  -- Master também no outro campus do escopo global.
  assert (public.ministerio_equipe(r,teatro)->>'pode_gerir')::boolean, 'Master global no Rio';

  -- Genesiano comum: nada.
  perform set_config('request.jwt.claims',c[4],true);
  begin perform public.alternar_modo_sessao(gen_random_uuid(),false); raise exception 'Genesiano comum entrou no Modo Gestão';
  exception when insufficient_privilege then null; end;
  assert jsonb_array_length(public.ministerio_equipes_contexto(b))=0, 'Genesiano comum sem equipes';
  begin perform public.ministerio_vinculo_definir(gen_random_uuid(),b,danca,p[3],true,true,true); raise exception 'Genesiano vinculou';
  exception when insufficient_privilege then null; end;
  -- Liderança compartilhada do Worship Vocal: consulta só o próprio ministério e não gere outro.
  perform set_config('request.jwt.claims',c[5],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  ctx:=public.ministerio_equipes_contexto(b);
  assert jsonb_array_length(ctx)=1 and (ctx->0->>'componente_id')::uuid=vocal, 'líder vê só o próprio';
  begin perform public.ministerio_equipe(b,danca); raise exception 'líder viu Dança'; exception when insufficient_privilege then null; end;
  begin perform public.ministerio_vinculo_definir(gen_random_uuid(),b,danca,p[2],false,null,null,'Motivo fictício'); raise exception 'líder encerrou em Dança';
  exception when insufficient_privilege then null; end;

  execute 'reset role';
  assert (select count(*) from genesis_private.eventos_auditoria where acao='ministerio_vinculo_definir' and registro_id=vid)>=1, 'auditoria';
  raise exception 'TESTE_OK NAVEGACAO-EQUIPES';
end $test$;
rollback;
