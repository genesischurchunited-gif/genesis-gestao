-- A16-15 · Limpeza ordinária. Dados fictícios, rollback.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; comp uuid; conta uuid; sessao uuid; usuario uuid; usuarios uuid[]:='{}'; c text[]:='{}'; p uuid[]:='{}';
  x uuid; ctx jsonb; esp1 uuid; esp2 uuid; espr uuid; eq1 uuid; eq2 uuid; atv1 uuid; atv2 uuid; op uuid; fuso text; agora timestamp; d0 date;
  base timestamp;
begin
  select campus_id, fuso_iana into strict b, fuso from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  select componente_id into strict comp from public.componentes_institucionais where codigo='zeladoria' and ativo;
  -- 1 líder da Zeladoria L; 2 Obreiro O; 3 pastor responsável P; 4 Genesiano G1; 5 Genesiano G2; 6 Genesiano X;
  -- 7 líder da Zeladoria do Rio R; 8 Master M (vínculo no Rio); 9 menor fictício; 10 Genesiano do Rio
  for k in 1..10 loop
    insert into public.pessoas(nome) values('Pessoa fictícia ZLIMP '||k) returning pessoa_id into x;
    p:=array_append(p,x);
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(x,case when k in (7,8,10) then r else b end,now()-interval '1 day');
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'zlimp-'||conta||'@example.invalid',now());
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
  insert into genesis_private.igrejas_espacos(campus_id,nome) values(b,'Sala fictícia ZLIMP A '||gen_random_uuid()) returning espaco_id into esp1;
  insert into genesis_private.igrejas_espacos(campus_id,nome) values(b,'Sala fictícia ZLIMP B '||gen_random_uuid()) returning espaco_id into esp2;
  insert into genesis_private.igrejas_espacos(campus_id,nome) values(r,'Sala fictícia ZLIMP R '||gen_random_uuid()) returning espaco_id into espr;
  agora:=(now() at time zone fuso)::timestamp; d0:=agora::date;
  base:=(d0+1)+time '08:00';

  execute 'set local role authenticated';
  -- Sem perfil e Obreiro: não organizam.
  perform set_config('request.jwt.claims',c[6],true);
  ctx:=public.zeladoria_limpeza(b);
  assert not (ctx->'perfil'->>'gestor')::boolean and not (ctx->'perfil'->>'obreiro')::boolean and ctx->'equipes' is null, 'sem perfil';
  begin perform public.zeladoria_limpeza_equipe_salvar(gen_random_uuid(),b,null,'Equipe fictícia',null); raise exception 'Genesiano criou equipe';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',c[2],true);
  begin perform public.zeladoria_limpeza_equipe_salvar(gen_random_uuid(),b,null,'Equipe fictícia',null); raise exception 'Obreiro criou equipe';
  exception when insufficient_privilege then null; end;
  -- Liderança da Zeladoria: equipe, ambientes, integrantes, líder funcional e programação na Agenda.
  perform set_config('request.jwt.claims',c[1],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.zeladoria_limpeza_equipe_salvar(gen_random_uuid(),b,null,'a',null); raise exception 'nome curto';
  exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_limpeza_equipe_salvar(gen_random_uuid(),b,null,'Equipe fictícia A',array[espr]); raise exception 'ambiente de outro campus';
  exception when invalid_parameter_value then null; end;
  op:=gen_random_uuid();
  eq1:=public.zeladoria_limpeza_equipe_salvar(op,b,null,'Equipe fictícia A',array[esp1,esp2]);
  assert public.zeladoria_limpeza_equipe_salvar(op,b,null,'Equipe fictícia A',array[esp1,esp2])=eq1, 'idempotente';
  begin perform public.zeladoria_limpeza_equipe_salvar(gen_random_uuid(),b,null,'equipe fictícia a',null); raise exception 'nome duplicado';
  exception when unique_violation then null; end;
  ctx:=public.zeladoria_limpeza_pessoas(b,'ZLIMP');
  assert (select count(*) from jsonb_array_elements(ctx) y where (y->>'id')::uuid=p[9] and (y->>'menor')::boolean)=1, 'menor sinalizado';
  assert (select count(*) from jsonb_array_elements(ctx) y where (y->>'id')::uuid=p[10])=0, 'busca restrita ao campus';
  perform public.zeladoria_limpeza_participante(gen_random_uuid(),b,eq1,p[4],true);
  perform public.zeladoria_limpeza_participante(gen_random_uuid(),b,eq1,p[5],true);
  perform public.zeladoria_limpeza_participante(gen_random_uuid(),b,eq1,p[4],true);
  begin perform public.zeladoria_limpeza_participante(gen_random_uuid(),b,eq1,p[9],true); raise exception 'menor incluído';
  exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_limpeza_participante(gen_random_uuid(),b,eq1,p[10],true); raise exception 'pessoa de outro campus';
  exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_limpeza_lider(gen_random_uuid(),b,eq1,p[6]); raise exception 'líder fora da equipe';
  exception when invalid_parameter_value then null; end;
  perform public.zeladoria_limpeza_lider(gen_random_uuid(),b,eq1,p[4]);
  begin perform public.zeladoria_limpeza_programar(gen_random_uuid(),b,eq1,agora-interval '1 hour',agora,'semanal',null,null); raise exception 'programação no passado';
  exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_limpeza_programar(gen_random_uuid(),b,eq1,base,base+interval '2 hours','personalizada',0,null); raise exception 'intervalo inválido';
  exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_limpeza_programar(gen_random_uuid(),b,eq1,base,base+interval '2 hours','anual',null,null); raise exception 'recorrência fora da lista';
  exception when invalid_parameter_value then null; end;
  atv1:=public.zeladoria_limpeza_programar(gen_random_uuid(),b,eq1,base,base+interval '2 hours','semanal',null,null);
  ctx:=public.zeladoria_limpeza(b);
  assert jsonb_array_length(ctx->'equipes')=1 and ctx->'equipes'->0->'programacao'->>'frequencia'='semanal', 'equipe e programação';
  assert jsonb_array_length(ctx->'equipes'->0->'ambientes')=2 and jsonb_array_length(ctx->'equipes'->0->'integrantes')=2, 'ambientes e integrantes sem duplicidade';
  assert jsonb_array_length(ctx->'ocorrencias')=6, 'seis ocorrências semanais em 42 dias';
  assert ctx->'ocorrencias'->0->>'lider'='Pessoa fictícia ZLIMP 4' and jsonb_array_length(ctx->'ocorrencias'->0->'participantes')=2, 'composição e líder';
  -- Edição de ocorrência sem reescrever a série; somente futuras; motivo obrigatório.
  begin perform public.zeladoria_limpeza_ocorrencia(gen_random_uuid(),b,eq1,atv1,d0+8,null,null,true,'ok'); raise exception 'sem motivo';
  exception when invalid_parameter_value then null; end;
  begin perform public.zeladoria_limpeza_ocorrencia(gen_random_uuid(),b,eq1,atv1,d0+9,null,null,true,'Feriado fictício'); raise exception 'data fora da série';
  exception when invalid_parameter_value then null; end;
  perform public.zeladoria_limpeza_ocorrencia(gen_random_uuid(),b,eq1,atv1,d0+8,null,null,true,'Feriado fictício');
  perform public.zeladoria_limpeza_ocorrencia(gen_random_uuid(),b,eq1,atv1,d0+15,base+interval '15 days',base+interval '15 days 3 hours','false'::boolean,'Troca de horário fictícia');
  begin perform public.zeladoria_limpeza_ocorrencia(gen_random_uuid(),b,eq1,atv1,d0+8,null,null,true,'De novo fictício'); raise exception 'cancelou duas vezes';
  exception when invalid_parameter_value then null; end;
  ctx:=public.zeladoria_limpeza(b);
  assert (select count(*) from jsonb_array_elements(ctx->'ocorrencias') y where (y->>'cancelada')::boolean)=1, 'uma cancelada';
  assert (select count(*) from jsonb_array_elements(ctx->'ocorrencias') y where (y->>'alterada')::boolean and y->>'fim' like '%T11:00')=1, 'uma com novo horário';
  -- Composição editável: saída vale para o futuro; histórico preservado.
  perform public.zeladoria_limpeza_participante(gen_random_uuid(),b,eq1,p[5],false);
  begin perform public.zeladoria_limpeza_participante(gen_random_uuid(),b,eq1,p[5],false); raise exception 'removeu quem não integra';
  exception when invalid_parameter_value then null; end;
  ctx:=public.zeladoria_limpeza(b);
  assert jsonb_array_length(ctx->'ocorrencias'->0->'participantes')=1 and jsonb_array_length(ctx->'equipes'->0->'integrantes')=1, 'saída aplicada';
  -- Nova programação: a série anterior termina antes da nova data; nada anterior é reescrito.
  atv2:=public.zeladoria_limpeza_programar(gen_random_uuid(),b,eq1,base+interval '19 days',base+interval '19 days 2 hours','semanal',null,null);
  execute 'reset role';
  assert (select limite_dia from genesis_private.agenda_atividades where atividade_id=atv1)=d0+19, 'série anterior encerrada na véspera';
  assert (select visibilidade='gestao' and estado='confirmada' from genesis_private.agenda_atividades where atividade_id=atv2), 'série na Agenda';
  execute 'set local role authenticated';
  ctx:=public.zeladoria_limpeza(b);
  assert jsonb_array_length(ctx->'ocorrencias')=7 and ctx->'equipes'->0->'programacao'->>'atividade'=atv2::text, 'três da série anterior e quatro da nova';
  -- Área pessoal: participante vê as próprias; quem saiu não vê as futuras.
  perform set_config('request.jwt.claims',c[4],true);
  ctx:=public.zeladoria_limpeza_minha();
  assert jsonb_array_length(ctx->'ocorrencias')=7 and (ctx->'ocorrencias'->0->>'sou_lider')::boolean, 'minha escala e líder';
  perform set_config('request.jwt.claims',c[5],true);
  assert jsonb_array_length(public.zeladoria_limpeza_minha()->'ocorrencias')=0, 'quem saiu não vê';
  perform set_config('request.jwt.claims',c[6],true);
  assert jsonb_array_length(public.zeladoria_limpeza_minha()->'ocorrencias')=0, 'Genesiano fora da equipe';
  -- Obreiro consulta a escala; supervisão consulta e não organiza; outro campus não organiza; Master opera.
  perform set_config('request.jwt.claims',c[2],true);
  ctx:=public.zeladoria_limpeza(b);
  assert (ctx->'perfil'->>'obreiro')::boolean and jsonb_array_length(ctx->'ocorrencias')=7 and ctx->'espacos'='null'::jsonb and ctx->'encerradas'='null'::jsonb, 'Obreiro consulta';
  perform set_config('request.jwt.claims',c[3],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  ctx:=public.zeladoria_limpeza(b);
  assert (ctx->'perfil'->>'supervisor')::boolean and jsonb_array_length(ctx->'equipes')=1, 'supervisão consulta';
  begin perform public.zeladoria_limpeza_programar(gen_random_uuid(),b,eq1,base+interval '30 days',base+interval '30 days 1 hour','unica',null,null); raise exception 'supervisão programou';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',c[7],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin perform public.zeladoria_limpeza_participante(gen_random_uuid(),b,eq1,p[6],true); raise exception 'outro campus organizou';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',c[8],true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  eq2:=public.zeladoria_limpeza_equipe_salvar(gen_random_uuid(),b,null,'Equipe fictícia B',array[esp1]);
  perform public.zeladoria_limpeza_participante(gen_random_uuid(),b,eq2,p[6],true);
  perform public.zeladoria_limpeza_programar(gen_random_uuid(),b,eq2,base+interval '2 days',base+interval '2 days 1 hour','unica',null,null);
  begin perform public.zeladoria_limpeza_encerrar(gen_random_uuid(),b,eq2,'ab'); raise exception 'encerrou sem motivo';
  exception when invalid_parameter_value then null; end;
  perform public.zeladoria_limpeza_encerrar(gen_random_uuid(),b,eq2,'Equipe fictícia desfeita');
  ctx:=public.zeladoria_limpeza(b);
  assert jsonb_array_length(ctx->'equipes')=1 and (select count(*) from jsonb_array_elements(ctx->'encerradas') y where (y->>'id')::uuid=eq2)=1, 'encerrada no histórico';
  assert (select count(*) from jsonb_array_elements(ctx->'ocorrencias') y where (y->>'equipe')::uuid=eq2)=0, 'série futura cancelada';
  begin perform public.zeladoria_limpeza_participante(gen_random_uuid(),b,eq2,p[4],true); raise exception 'alterou equipe encerrada';
  exception when invalid_parameter_value then null; end;
  execute 'reset role';
  assert (select count(*) from genesis_private.zeladoria_limpeza_membros where equipe_id=eq1 and fim_em is not null and pessoa_id=p[5])=1, 'histórico da saída';
  assert (select count(*) from genesis_private.zeladoria_limpeza_membros where equipe_id=eq2 and fim_em is null)=0, 'encerramento encerra integrantes';
  assert (select count(*) from genesis_private.escala_designacoes where pessoa_id in (p[4],p[5],p[6]))=0, 'sem escala de serviço ministerial';
  assert (select count(*) from genesis_private.ministerio_vinculos where pessoa_id in (p[4],p[5],p[6]))=0, 'sem vínculo ministerial';
  assert (select count(*) from genesis_private.eventos_auditoria where acao like 'zeladoria_limpeza_%' and campus_id=b and registro_id in (eq1,eq2))>=10, 'auditoria';
  assert not has_function_privilege('anon','public.zeladoria_limpeza(uuid)','execute'), 'anon sem acesso';
  assert not has_function_privilege('authenticated','genesis_private.zeladoria_limpeza_ocorrencias(uuid,date,date)','execute'), 'função privada';
  assert not has_table_privilege('authenticated','genesis_private.zeladoria_limpeza_membros','select'), 'tabela fechada';
  raise exception 'TESTE_OK zeladoria_a16_15_limpeza';
end $test$;
rollback;
