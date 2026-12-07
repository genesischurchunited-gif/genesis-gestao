-- A16-16 · Mutirões. Sessões e dados fictícios, rollback ao final.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; comp uuid; conta uuid; sessao uuid; usuario uuid; usuarios uuid[]:='{}'; c text[]:='{}'; p uuid[]:='{}';
  esp3 uuid; x uuid; ctx jsonb; esp1 uuid; esp2 uuid; espr uuid; eq1 uuid; eq2 uuid; atv1 uuid; atv2 uuid; op uuid; fuso text; agora timestamp; d0 date;
  base timestamp;
begin
  select campus_id, fuso_iana into strict b, fuso from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  select componente_id into strict comp from public.componentes_institucionais where codigo='zeladoria' and ativo;
  -- 1 líder da Zeladoria L; 2 Obreiro O; 3 pastor responsável P; 4 Genesiano G1; 5 Genesiano G2; 6 Genesiano X;
  -- 7 líder da Zeladoria do Rio R; 8 Master M (vínculo no Rio); 9 menor fictício; 10 Genesiano do Rio
  for k in 1..10 loop
    insert into public.pessoas(nome) values('Pessoa fictícia ZMUT '||k) returning pessoa_id into x;
    p:=array_append(p,x);
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(x,case when k in (7,8,10) then r else b end,now()-interval '1 day');
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'zmut-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,x) returning usuario_id into usuario;
    usuarios:=array_append(usuarios,usuario);
    c:=array_append(c,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(x,'genesiano',usuarios[1],case when k in (7,8,10) then r else b end,1);
  end loop;
  insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,registrado_por) values(p[9],current_date-interval '12 years',usuarios[1]),(p[4],current_date-interval '30 years',usuarios[1]);
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,inicio_em,autor,classe) values
    (b,comp,p[1],now()-interval '1 day',usuarios[1],'principal'),(r,comp,p[7],now()-interval '1 day',usuarios[1],'principal');
  insert into genesis_private.campus_responsaveis(campus_id,pessoa_id,funcao,inicio_em,autor) values
    (b,p[3],'pastor_responsavel',now()-interval '1 day',usuarios[1]),(b,p[2],'obreiro',now()-interval '1 day',usuarios[1]);
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id)
    values(usuarios[8],'global',null,'united_gestao',usuarios[8]);
  insert into genesis_private.igrejas_espacos(campus_id,nome) values(b,'Sala fictícia ZMUT A '||gen_random_uuid()) returning espaco_id into esp1;
  insert into genesis_private.igrejas_espacos(campus_id,nome) values(b,'Sala fictícia ZMUT B '||gen_random_uuid()) returning espaco_id into esp2;
  insert into genesis_private.igrejas_espacos(campus_id,nome) values(r,'Sala fictícia ZMUT R '||gen_random_uuid()) returning espaco_id into espr;
  insert into genesis_private.igrejas_espacos(campus_id,nome) values(b,'Sala fictícia ZMUT C '||gen_random_uuid()) returning espaco_id into esp3;
  agora:=(now() at time zone fuso)::timestamp; d0:=agora::date;
  base:=(d0+1)+time '08:00';

  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',c[6],true);
  begin perform public.zeladoria_mutirao_salvar(gen_random_uuid(),b,null,'Mutirão fictício',base,base+interval '2 hours',array[esp1]);
    raise exception 'Genesiano criou mutirão'; exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claims',c[1],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.zeladoria_mutirao_pessoal(null); raise exception 'Consulta pessoal em Gestão aceita';
    exception when insufficient_privilege then null; end;
  begin perform public.zeladoria_mutirao_salvar(gen_random_uuid(),b,null,'Mutirão fictício',base,base+interval '2 hours',array[espr]);
    raise exception 'Ambiente de outro campus aceito'; exception when invalid_parameter_value then null; end;
  op:=gen_random_uuid();
  atv1:=public.zeladoria_mutirao_salvar(op,b,null,'Mutirão fictício',base,base+interval '2 hours',array[esp1,esp2]);
  assert public.zeladoria_mutirao_salvar(op,b,null,'Mutirão fictício',base,base+interval '2 hours',array[esp1,esp2])=atv1;
  begin perform public.zeladoria_mutirao_salvar(gen_random_uuid(),b,null,'Mutirão conflitante',base,base+interval '1 hour',array[esp1]);
    raise exception 'Conflito de ambiente aceito'; exception when invalid_parameter_value then null; end;
  atv2:=public.zeladoria_mutirao_salvar(gen_random_uuid(),b,null,'Mutirão fictício 2',base,base+interval '1 hour',
    array[esp3]);
  begin perform public.zeladoria_mutirao_presenca(gen_random_uuid(),b,atv1,p[4],true);
    raise exception 'Presença futura aceita'; exception when invalid_parameter_value then null; end;

  perform set_config('request.jwt.claims',c[10],true);
  assert public.zeladoria_mutirao_pessoal(atv1)='[]'::jsonb;
  begin perform public.zeladoria_mutirao_inscrever(gen_random_uuid(),atv1);
    raise exception 'Inscrição de outro campus aceita'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',c[9],true);
  begin perform public.zeladoria_mutirao_inscrever(gen_random_uuid(),atv1);
    raise exception 'Inscrição de menor aceita'; exception when invalid_parameter_value then null; end;
  perform set_config('request.jwt.claims',c[5],true);
  begin perform public.zeladoria_mutirao_inscrever(gen_random_uuid(),atv1);
    raise exception 'Inscrição sem maioridade confirmada aceita'; exception when invalid_parameter_value then null; end;
  perform set_config('request.jwt.claims',c[4],true);
  assert (public.zeladoria_mutirao_pessoal(atv1)->0->>'id')::uuid=atv1;
  assert public.zeladoria_mutirao_inscrever(gen_random_uuid(),atv1)=atv1;
  assert public.zeladoria_mutirao_inscrever(gen_random_uuid(),atv1)=atv1;
  assert jsonb_array_length(public.zeladoria_mutirao_pessoal())=1;
  begin perform public.zeladoria_mutirao_inscrever(gen_random_uuid(),atv2);
    raise exception 'Inscrição sobreposta aceita'; exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_mutirao_gestao(b);
    raise exception 'Genesiano obteve lista de pessoas'; exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',c[1],true);
  assert (select count(*) from jsonb_array_elements(public.zeladoria_mutirao_gestao(b)->'mutiroes') j
    where j->>'id'=atv1::text and jsonb_array_length(j->'inscritos')=1)=1;
  assert exists(select 1 from jsonb_array_elements(public.agenda_consultar(b,base::date,base::date)->'ocorrencias') j
    where j->>'titulo'='Mutirão fictício'), 'ocorrência visível na Agenda';
  perform public.zeladoria_mutirao_salvar(gen_random_uuid(),b,atv1,'Mutirão fictício reagendado',base+interval '3 hours',base+interval '4 hours',array[esp1]);
  assert (select count(*) from jsonb_array_elements(public.zeladoria_mutirao_gestao(b)->'mutiroes') j
    where j->>'id'=atv1::text and j->>'nome'='Mutirão fictício reagendado' and jsonb_array_length(j->'inscritos')=1)=1;
  perform public.zeladoria_mutirao_salvar(gen_random_uuid(),b,atv2,null,null,null,null,true);
  perform set_config('request.jwt.claims',c[4],true);
  begin perform public.zeladoria_mutirao_inscrever(gen_random_uuid(),atv2);
    raise exception 'Inscrição em ocorrência cancelada aceita'; exception when invalid_parameter_value then null; end;
  execute 'reset role';
  assert (select count(*) from genesis_private.zeladoria_mutirao_inscricoes where atividade_id=atv1)=1;
  assert exists(select 1 from genesis_private.agenda_atividades where atividade_id=atv1 and frequencia='unica');
  assert not exists(select 1 from genesis_private.escala_designacoes where pessoa_id=p[4]);
  assert not has_function_privilege('anon','public.zeladoria_mutirao_pessoal(uuid)','execute');
  assert not has_table_privilege('authenticated','genesis_private.zeladoria_mutirao_inscricoes','select');
  update genesis_private.agenda_atividades set inicio_local=agora-interval '1 hour',fim_local=agora+interval '1 hour' where atividade_id=atv1;
  execute 'set local role authenticated';
  perform set_config('request.jwt.claims',c[1],true);
  assert public.zeladoria_mutirao_presenca(gen_random_uuid(),b,atv1,p[4],true)=atv1;
  perform set_config('request.jwt.claims',c[4],true);
  assert (public.zeladoria_mutirao_pessoal(atv1)->0->>'presente')::boolean;
  execute 'reset role';
end
$test$;
select 'TESTE_OK A16-16' as resultado;

rollback;
