begin;
set local plpgsql.check_asserts=on;
do $teste$
declare
  contas uuid[]:=array[gen_random_uuid(),gen_random_uuid(),gen_random_uuid()];
  sessoes uuid[]:=array[gen_random_uuid(),gen_random_uuid(),gen_random_uuid()];
  pessoas uuid[]:='{}';
  usuarios uuid[]:='{}';
  claims jsonb[]:='{}';
  p uuid;
  u uuid;
  ba uuid;
  rio uuid;
  atividade uuid;
  ocorr uuid;
  tipo uuid;
  dia date:=current_date-3;
  retry uuid:=gen_random_uuid();
  lista jsonb;
  i integer;
begin
  select campus_id into strict ba from public.campus where codigo='bahia';
  select campus_id into strict rio from public.campus where codigo='rio';
  select t.tipo_id into strict tipo from genesis_private.agenda_tipos t where t.campus_id=ba and t.referencia='celebracao';
  for i in 1..3 loop
    insert into auth.users(id,email,email_confirmed_at) values(contas[i],'a12-'||contas[i]||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessoes[i],contas[i]);
    insert into public.pessoas(nome) values('Voluntariado fictício '||i) returning pessoa_id into p;
    insert into genesis_private.usuarios(auth_user_id,pessoa_id,ativo) values(contas[i],p,true) returning usuario_id into u;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(p,ba,now());
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(p,'genesiano_membro',u,ba,1);
    insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,registrado_por)
      values(p,(current_date-interval '30 years')::date,u);
    pessoas:=array_append(pessoas,p);
    usuarios:=array_append(usuarios,u);
    claims:=array_append(claims,jsonb_build_object('sub',contas[i],'role','authenticated','aal','aal1','session_id',sessoes[i]));
  end loop;

  assert not has_function_privilege('anon','public.voluntario_painel(uuid,date,date)','execute');
  assert not has_function_privilege('authenticated',
    'public.registrar_culto(uuid,uuid,uuid,integer,uuid,date,time,integer,integer,jsonb)','execute');
  assert not has_table_privilege('authenticated','genesis_private.voluntario_contagens','insert');

  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,papel,concedido_por_usuario_id)
  values(usuarios[1],'global','united_gestao',usuarios[1]);
  perform set_config('request.jwt.claims',claims[1]::text,true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  atividade:=public.agenda_criar_atividade(gen_random_uuid(),ba,jsonb_build_object(
    'tipo_id',tipo,'titulo','Culto fictício A12','modalidade','presencial',
    'inicio',dia||'T18:00','fim',dia||'T19:00','estado','confirmada','visibilidade','campus','frequencia','unica'));
  ocorr:=md5('agenda:'||atividade||':'||dia)::uuid;
  assert public.voluntario_escalar(gen_random_uuid(),ba,ocorr,dia,pessoas[2],array['Recepção','Altar'],null,true)=ocorr;
  assert (public.voluntario_painel(ba,dia,dia)->'servicos'->0->'contagem')='null'::jsonb;
  begin
    perform public.voluntario_contar(gen_random_uuid(),ba,ocorr,null,10,2,1,2,3,null);
    raise exception 'Gestão lançou sem designação';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claims',claims[2]::text,true);
  begin
    perform public.voluntario_contar(gen_random_uuid(),ba,ocorr,null,10,2,1,2,3,null);
    raise exception 'Modo Genesiano lançou contagem';
  exception when insufficient_privilege then null; end;
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert public.voluntario_campus() @> jsonb_build_array(ba);
  begin
    perform public.voluntario_painel(rio,dia,dia);
    raise exception 'Acesso indevido a outro campus';
  exception when insufficient_privilege then null; end;
  begin
    perform public.voluntario_contar(gen_random_uuid(),ba,ocorr,null,1,2,1,2,3,null);
    raise exception 'Visitantes acima da contagem do templo';
  exception when invalid_parameter_value then null; end;

  assert public.voluntario_contar(retry,ba,ocorr,null,0,0,0,0,0,null)=ocorr;
  assert public.voluntario_contar(retry,ba,ocorr,null,0,0,0,0,0,null)=ocorr;
  begin
    perform public.voluntario_contar(gen_random_uuid(),ba,ocorr,1,10,2,1,2,3,null);
    raise exception 'Correção sem justificativa';
  exception when invalid_parameter_value then null; end;
  assert public.voluntario_contar(gen_random_uuid(),ba,ocorr,1,10,2,1,2,3,'Conferência fictícia')=ocorr;
  begin
    perform public.voluntario_contar(gen_random_uuid(),ba,ocorr,1,10,2,1,2,3,'Versão antiga');
    raise exception 'Versão antiga sobrescreveu a contagem';
  exception when serialization_failure then null; end;
  lista:=public.voluntario_painel(ba,dia,dia);
  assert lista#>>'{servicos,0,contagem,total}'='16';
  assert lista#>>'{servicos,0,contagem,total_kids}'='6';
  assert lista#>>'{servicos,0,contagem,visitantes}'='2';
  assert lista#>'{servicos,0,historico}'='[]'::jsonb;
  perform set_config('request.jwt.claims',claims[1]::text,true);
  assert jsonb_array_length(public.voluntario_painel(ba,dia,dia)#>'{servicos,0,historico}')=2;
  assert (select count(*)=2 from genesis_private.eventos_auditoria where registro_id=ocorr and acao='voluntario_contar');
end;
$teste$;
select 'adendo12_contagem_ok' resultado;
rollback;
