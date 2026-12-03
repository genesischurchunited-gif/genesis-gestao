begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; tipo uuid; eixo uuid; eixo_org uuid; comp uuid; funcao uuid;
  contas uuid[]:='{}'; sessoes uuid[]:='{}'; pessoas uuid[]:='{}'; usuarios uuid[]:='{}';
  conta uuid; sessao uuid; pessoa uuid; usuario uuid; ag uuid; dia date:=current_date+3;
  vis text; instante text; campus_ativo uuid; dados jsonb; op uuid;
begin
  select campus_id,organizacao_id into strict b,eixo_org from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  select eixo_id into eixo from public.eixos where organizacao_id=eixo_org order by ordem limit 1;
  select componente_id into strict comp from public.componentes_institucionais where codigo='midia';
  for i in 1..4 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid(); campus_ativo:=case when i=4 then r else b end;
    insert into auth.users(id,email,email_confirmed_at) values(conta,'ad14-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia A14 '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,campus_ativo,now()-interval '90 days');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
    values(pessoa,'genesiano',usuario,campus_ativo,1);
    contas:=array_append(contas,conta); sessoes:=array_append(sessoes,sessao);
    pessoas:=array_append(pessoas,pessoa); usuarios:=array_append(usuarios,usuario);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,papel,concedido_por_usuario_id)
  values(usuarios[1],'global','united_gestao',usuarios[1]);
  insert into genesis_private.comunicacao_equipe(campus_id,pessoa_id,papel,inicio)
  values(b,pessoas[3],'lider',now()-interval '1 day'),(r,pessoas[4],'lider',now()-interval '1 day');
  insert into genesis_private.agenda_tipos(campus_id,nome) values(b,'Atividade fictícia A14') returning tipo_id into tipo;
  insert into genesis_private.funcoes_ministeriais(componente_id,nome,ativo) values(comp,'Projeção fictícia A14',true) returning funcao_id into funcao;
  insert into genesis_private.escala_necessidades(ocorrencia_id,campus_id,funcao_id,versao,vagas,autor)
  values(gen_random_uuid(),b,funcao,1,2,usuarios[1]);
  assert not has_function_privilege('anon','public.comunicacao_necessidades_agenda(uuid)','execute');
  assert not has_function_privilege('authenticated','genesis_private.agenda_lideranca_campus(uuid)','execute');
  perform set_config('request.jwt.claims',jsonb_build_object('sub',contas[1],'role','authenticated','aal','aal1','session_id',sessoes[1])::text,true);
  execute 'set local role authenticated';
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  foreach vis in array array['publica','campus','liderancas','gestao'] loop
    dados:=jsonb_build_object('titulo','A14 Evidência '||vis,'descricao','Descrição fictícia','tipo_id',tipo,
      'inicio',dia::text||'T10:00','fim',dia::text||'T11:00','modalidade','presencial','estado','confirmada',
      'frequencia','semanal','limite_quantidade',2,'visibilidade',vis);
    ag:=public.agenda_criar_atividade(gen_random_uuid(),b,dados);
  end loop;
  assert public.agenda_consultar(b,dia,dia)::text like '%A14 Evidência gestao%';
  assert public.comunicacao_necessidades_agenda(b)::text like '%Projeção fictícia A14%';
  perform set_config('request.jwt.claims',jsonb_build_object('sub',contas[2],'role','authenticated','aal','aal1','session_id',sessoes[2])::text,true);
  dados:=public.agenda_consultar(b,dia,dia);
  assert dados::text like '%A14 Evidência publica%' and dados::text like '%A14 Evidência campus%';
  assert dados::text not like '%A14 Evidência liderancas%' and dados::text not like '%A14 Evidência gestao%';
  begin
    perform public.comunicacao_necessidades_agenda(b);
    raise exception 'Conta comum consultou necessidades internas';
  exception when insufficient_privilege then null; end;
  perform set_config('request.jwt.claims',jsonb_build_object('sub',contas[3],'role','authenticated','aal','aal1','session_id',sessoes[3])::text,true);
  assert public.agenda_consultar(b,dia,dia)::text not like '%A14 Evidência liderancas%';
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  dados:=public.agenda_consultar(b,dia,dia);
  assert dados::text like '%A14 Evidência liderancas%' and dados::text not like '%A14 Evidência gestao%';
  assert public.comunicacao_necessidades_agenda(b)::text like '%Projeção fictícia A14%';
  perform set_config('request.jwt.claims',jsonb_build_object('sub',contas[4],'role','authenticated','aal','aal1','session_id',sessoes[4])::text,true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin
    perform public.agenda_consultar(b,dia,dia);
    raise exception 'Conta de outro campus consultou agenda interna';
  exception when insufficient_privilege then null; end;
  begin
    perform public.comunicacao_necessidades_agenda(b);
    raise exception 'Conta de outro campus consultou necessidades';
  exception when insufficient_privilege then null; end;
  execute 'reset role';
  perform set_config('request.jwt.claims','{}',true);
  execute 'set local role anon';
  dados:=public.agenda_publica(dia,dia+14);
  assert (select count(*) from jsonb_array_elements(dados) x where x->>'titulo'='A14 Evidência publica')=2;
  assert dados::text not like '%A14 Evidência campus%' and dados::text not like '%A14 Evidência liderancas%'
    and dados::text not like '%A14 Evidência gestao%';
  execute 'reset role';
end
$test$;
select 'Visibilidade por perfil, recorrência pública e isolamento de campus confirmados' as teste;
rollback;
