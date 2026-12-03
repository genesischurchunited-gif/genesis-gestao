begin;
set local plpgsql.check_asserts=on;

do $teste$
declare
  contas uuid[]:=array[gen_random_uuid(),gen_random_uuid(),gen_random_uuid(),gen_random_uuid(),gen_random_uuid(),gen_random_uuid()];
  sessoes uuid[]:=array[gen_random_uuid(),gen_random_uuid(),gen_random_uuid(),gen_random_uuid(),gen_random_uuid(),gen_random_uuid()];
  pessoas uuid[]:='{}';
  usuarios uuid[]:='{}';
  pessoa uuid;
  usuario uuid;
  vinculo_eixo uuid;
  eixo uuid;
  ba uuid;
  rj uuid;
  site uuid;
  pedido uuid;
  operacao uuid:=gen_random_uuid();
  sessao_pessoal uuid:=gen_random_uuid();
  inicial jsonb;
  claims jsonb[]:='{}';
  i integer;
begin
  select campus_id,organizacao_id into strict ba,site from public.campus where codigo='bahia';
  select campus_id into strict rj from public.campus where codigo='rio';
  select eixo_id into eixo from public.eixos where organizacao_id=site order by ordem limit 1;
  for i in 1..6 loop
    insert into auth.users(id,email,email_confirmed_at)
      values(contas[i],'com-teste-'||contas[i]||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessoes[i],contas[i]);
    insert into public.pessoas(nome) values('Comunicação fictícia '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id)
      values(contas[i],true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em)
      values(pessoa,case when i=6 then rj else ba end,now())
      returning vinculo_id into vinculo_eixo;
    insert into genesis_private.historico_situacao_eclesiastica(
      pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,case when i=6 then rj else ba end,1);
    if i=3 then
      insert into genesis_private.liderancas_eixo(eixo_id,pessoa_id,vinculo_local_id) values(eixo,pessoa,vinculo_eixo);
    end if;
    pessoas:=array_append(pessoas,pessoa);
    usuarios:=array_append(usuarios,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',contas[i],'role','authenticated','aal','aal1','session_id',sessoes[i]));
  end loop;
  insert into auth.sessions(id,user_id) values(sessao_pessoal,contas[2]);
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,papel,concedido_por_usuario_id)
    values(usuarios[1],'global','united_gestao',usuarios[1]);
  assert not has_function_privilege('anon','public.comunicacao_indicadores(uuid,date,date,text,uuid,text)','execute');
  assert not has_function_privilege('anon','public.comunicacao_complementos(uuid,uuid,integer,text)','execute');
  perform set_config('request.jwt.claims',claims[1]::text,true);
  assert public.comunicacao_contexto()='[]'::jsonb;
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  assert public.comunicacao_equipe_definir(gen_random_uuid(),ba,pessoas[2],'lider') is not null;
  assert public.comunicacao_equipe_definir(gen_random_uuid(),ba,pessoas[4],'integrante') is not null;
  assert public.comunicacao_equipe_definir(gen_random_uuid(),ba,pessoas[5],'integrante') is not null;
  assert public.comunicacao_equipe_definir(gen_random_uuid(),rj,pessoas[6],'lider') is not null;

  perform set_config('request.jwt.claims',claims[3]::text,true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  pedido:=public.comunicacao_abrir(operacao,ba,eixo,'Pedido fictício','Descrição fictícia','Divulgação',
    'Cobertura',current_date,null);
  assert public.comunicacao_indicadores(ba,current_date-1,current_date+1)->'totais'->>'registradas'='1';
  begin
    perform public.comunicacao_complementos(gen_random_uuid(),pedido,1,'Resposta prematura');
    raise exception 'Solicitante respondeu sem pedido';
  exception when invalid_parameter_value then null; end;
  begin
    perform public.comunicacao_indicadores(rj,current_date-1,current_date+1);
    raise exception 'Solicitante consultou indicadores de outro campus';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claims',claims[2]::text,true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  perform public.comunicacao_abrir(gen_random_uuid(),ba,null,'Pedido interno fictício','Descrição fictícia','Planejamento',
    'Projeção',current_date+1,null);
  assert public.comunicacao_indicadores(ba,current_date-1,current_date+1,null,null,'Cobertura')->'totais'->>'registradas'='1';
  assert public.comunicacao_indicadores(ba,current_date-1,current_date+1,'interna')->'totais'->>'registradas'='1';
  assert public.comunicacao_indicadores(ba,current_date-1,current_date+1,null,pessoas[3])->'totais'->>'registradas'='1';
  begin
    perform public.comunicacao_indicadores(ba,current_date,current_date-1);
    raise exception 'Período invertido aceito';
  exception when invalid_parameter_value then null; end;
  perform public.comunicacao_triar(gen_random_uuid(),pedido,1,'em_producao','normal',current_date-2,'Nota interna',array[pessoas[4]]);
  operacao:=gen_random_uuid();
  assert public.comunicacao_complementos(operacao,pedido,2,'Pode enviar as referências?')=pedido;
  assert public.comunicacao_complementos(operacao,pedido,2,'Pode enviar as referências?')=pedido;
  assert public.comunicacao_indicadores(ba,current_date-1,current_date+1,null,pessoas[3])->'totais'->>'atrasadas'='1';
  assert public.comunicacao_indicadores(ba,current_date-1,current_date+1,null,pessoas[3])->'carga'->0->>'total'='1';
  perform set_config('request.jwt.claims',(claims[2]||jsonb_build_object('session_id',sessao_pessoal))::text,true);
  begin
    perform public.comunicacao_indicadores(ba,current_date-1,current_date+1);
    raise exception 'Sessão pessoal consultou indicadores de Gestão';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claims',claims[3]::text,true);
  inicial:=public.comunicacao_painel(ba)->'demandas'->0;
  assert inicial->'historico'->0->>'mensagem_solicitante'='Pode enviar as referências?';
  assert inicial->'historico'->1->>'observacao' is null;
  assert public.comunicacao_indicadores(ba,current_date-1,current_date+1)->'totais'->>'registradas'='1';
  assert public.comunicacao_indicadores(ba,current_date-1,current_date+1)->'carga'='[]'::jsonb;
  perform public.comunicacao_complementos(gen_random_uuid(),pedido,3,'Referências enviadas para a equipe.');
  assert public.comunicacao_painel(ba)#>>'{demandas,0,situacao}'='em_analise';

  perform set_config('request.jwt.claims',claims[6]::text,true);
  perform public.alternar_modo_sessao(gen_random_uuid(),false);
  begin
    perform public.comunicacao_complementos(gen_random_uuid(),pedido,4,'Fora do escopo');
    raise exception 'Liderança de outro campus registrou mensagem';
  exception when insufficient_privilege then null; end;

  perform set_config('request.jwt.claims',claims[2]::text,true);
  perform public.comunicacao_triar(gen_random_uuid(),pedido,4,'aprovada','normal',current_date-2,null,array[pessoas[4]]);
  perform public.comunicacao_triar(gen_random_uuid(),pedido,5,'concluida','normal',current_date-2,null,array[pessoas[4]]);
  inicial:=public.comunicacao_indicadores(ba,current_date-1,current_date+1,null,pessoas[3]);
  assert inicial->'totais'->>'atrasadas'='0';
  assert inicial->'totais'->>'atendidas'='1';
  assert (inicial->>'horas_medias')::numeric>=0;
  assert (select count(*)=2 from genesis_private.eventos_auditoria where registro_id=pedido and acao='comunicacao_complementos');
  assert public.comunicacao_indicadores(ba,current_date-4,current_date-3)->'totais'->>'registradas'='0';
end;
$teste$;
select 'a11_indicadores_complementos_ok' as resultado;
rollback;
