-- Worship B1 · vínculo ministerial e funções atribuídas (A05 §§21–24, A01 §15; deliberação 6; W03, W21). Dados fictícios; ROLLBACK.
begin;
set local plpgsql.check_asserts=on;
do $test$
declare
  b uuid; r uuid; vocal uuid; instr uuid; legado uuid;
  conta uuid; sessao uuid; pessoa uuid; usuario uuid; pessoas uuid[]:='{}'; us uuid[]:='{}'; claims text[]:='{}';
  f_voz uuid; f_teclado uuid; f_violao uuid; f_inativa uuid; eq jsonb; ctx jsonb; id1 uuid; id2 uuid; ok boolean; opx uuid;
begin
  select campus_id into strict b from public.campus where codigo='bahia';
  select campus_id into strict r from public.campus where codigo='rio';
  select componente_id into strict vocal from public.componentes_institucionais where codigo='worship_vocal';
  select componente_id into strict instr from public.componentes_institucionais where codigo='worship_instrumental';
  select componente_id into strict legado from public.componentes_institucionais where codigo='worship';
  -- 1 admin; 2 líder principal Vocal; 3 líder compartilhado Vocal; 4 líder principal Instrumental;
  -- 5 integrante batizado; 6 não batizado; 7 genesiano do Rio; 8 sem designação; 9 segundo integrante batizado.
  for i in 1..9 loop
    conta:=gen_random_uuid(); sessao:=gen_random_uuid();
    insert into auth.users(id,email,email_confirmed_at) values(conta,'wb1-'||conta||'@example.invalid',now());
    insert into auth.sessions(id,user_id) values(sessao,conta);
    insert into public.pessoas(nome) values('Pessoa fictícia WB1 '||i) returning pessoa_id into pessoa;
    insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,pessoa) returning usuario_id into usuario;
    insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pessoa,case when i=7 then r else b end,now()-interval '30 days');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
      values(pessoa,'genesiano',usuario,case when i=7 then r else b end,1);
    if i<>6 then insert into genesis_private.batismos(pessoa_id,data_batismo,igreja,forma,reconhecido_por_usuario_id,campus_contexto_id)
      values(pessoa,'2010-01-01','Igreja fictícia','imersao',usuario,b); end if;
    pessoas:=array_append(pessoas,pessoa); us:=array_append(us,usuario);
    claims:=array_append(claims,jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao)::text);
  end loop;
  insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,campus_id,papel,concedido_por_usuario_id) values(us[1],'campus',b,'admin_campus',us[1]);
  -- Isolamento: o Homologa pode ter liderança principal real vigente; encerrada só nesta transação (ROLLBACK desfaz).
  update genesis_private.ministerio_liderancas set fim_em=statement_timestamp() where campus_id=b and componente_id in (vocal,instr) and fim_em is null;
  insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor,classe) values
    (b,vocal,pessoas[2],us[1],'principal'),(b,vocal,pessoas[3],us[1],'compartilhada'),(b,instr,pessoas[4],us[1],'principal');
  insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(vocal,'Voz fictícia') returning funcao_id into f_voz;
  insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(instr,'Teclado fictício') returning funcao_id into f_teclado;
  insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(instr,'Violão fictício') returning funcao_id into f_violao;
  insert into genesis_private.funcoes_ministeriais(componente_id,nome,ativo) values(instr,'Função inativa fictícia',false) returning funcao_id into f_inativa;

  execute 'set local role authenticated';
  -- Líder principal Vocal vincula com concordância e alinhamento; sem eles, recusa.
  perform set_config('request.jwt.claims',claims[2],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  ok:=false; begin perform public.ministerio_vinculo_definir(gen_random_uuid(),b,vocal,pessoas[5],true,true,false);
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'exige alinhamento pastoral';
  ok:=false; begin perform public.ministerio_vinculo_definir(gen_random_uuid(),b,vocal,pessoas[5],true,null,true);
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'exige concordância';
  opx:=gen_random_uuid();
  id1:=public.ministerio_vinculo_definir(opx,b,vocal,pessoas[5],true,true,true);
  assert public.ministerio_vinculo_definir(opx,b,vocal,pessoas[5],true,true,true)=id1, 'idempotente';
  ok:=false; begin perform public.ministerio_vinculo_definir(gen_random_uuid(),b,vocal,pessoas[5],true,true,true);
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'vínculo duplicado recusado';
  -- A05 §24: não batizado não recebe vínculo. Outro campus: recusado. Autovinculação: recusada.
  ok:=false; begin perform public.ministerio_vinculo_definir(gen_random_uuid(),b,vocal,pessoas[6],true,true,true);
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'batismo obrigatório';
  ok:=false; begin perform public.ministerio_vinculo_definir(gen_random_uuid(),b,vocal,pessoas[7],true,true,true);
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'outro campus recusado';
  ok:=false; begin perform public.ministerio_vinculo_definir(gen_random_uuid(),b,vocal,pessoas[2],true,true,true);
  exception when insufficient_privilege then ok:=true; end; assert ok, 'autovinculação recusada';
  -- Sem competência cruzada: líder Vocal não vincula no Instrumental nem atribui instrumento.
  ok:=false; begin perform public.ministerio_vinculo_definir(gen_random_uuid(),b,instr,pessoas[5],true,true,true);
  exception when insufficient_privilege then ok:=true; end; assert ok, 'sem edição cruzada';
  -- Função: só do próprio ministério, só com vínculo.
  perform public.ministerio_funcao_atribuir(gen_random_uuid(),b,vocal,pessoas[5],f_voz,true);
  ok:=false; begin perform public.ministerio_funcao_atribuir(gen_random_uuid(),b,vocal,pessoas[5],f_teclado,true);
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'função de outro ministério recusada';
  ok:=false; begin perform public.ministerio_funcao_atribuir(gen_random_uuid(),b,vocal,pessoas[9],f_voz,true);
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'função sem vínculo recusada';
  -- Legado fora de novas operações.
  ok:=false; begin perform public.ministerio_vinculo_definir(gen_random_uuid(),b,legado,pessoas[5],true,true,true);
  exception when insufficient_privilege or invalid_parameter_value then ok:=true; end; assert ok, 'legado recusado';
  eq:=public.ministerio_equipe(b,vocal);
  assert (eq->>'pode_gerir')::boolean, 'principal gere';
  assert jsonb_array_length(eq->'integrantes')=1 and eq#>>'{integrantes,0,funcoes,0,nome}'='Voz fictícia', 'equipe com função';
  assert exists(select 1 from jsonb_array_elements(eq->'candidatos') c where (c->>'pessoa_id')::uuid=pessoas[6] and not (c->>'batismo')::boolean), 'candidato sem batismo sinalizado';
  assert not exists(select 1 from jsonb_array_elements(eq->'candidatos') c where (c->>'pessoa_id')::uuid in (pessoas[2],pessoas[5],pessoas[7])), 'candidatos sem si mesmo, vinculados ou outro campus';
  assert eq::text not like '%batismos%' and eq::text not like '%Igreja fictícia%', 'sem dados de batismo além do indicador';

  -- Liderança compartilhada: consulta, não vincula (atribuições não definidas para vinculação).
  perform set_config('request.jwt.claims',claims[3],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  eq:=public.ministerio_equipe(b,vocal);
  assert not (eq->>'pode_gerir')::boolean and jsonb_array_length(eq->'candidatos')=0 and jsonb_array_length(eq->'historico')=0, 'compartilhada só consulta';
  ok:=false; begin perform public.ministerio_vinculo_definir(gen_random_uuid(),b,vocal,pessoas[9],true,true,true);
  exception when insufficient_privilege then ok:=true; end; assert ok, 'compartilhada não vincula';
  ok:=false; begin perform public.ministerio_equipe(b,instr); exception when insufficient_privilege then ok:=true; end; assert ok, 'sem leitura de outro ministério';

  -- Deliberações 6 e 7: o mesmo integrante no Instrumental com dois instrumentos, sem alterar o Vocal.
  perform set_config('request.jwt.claims',claims[4],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  id2:=public.ministerio_vinculo_definir(gen_random_uuid(),b,instr,pessoas[5],true,true,true);
  assert id2<>id1, 'vínculos independentes por ministério';
  perform public.ministerio_funcao_atribuir(gen_random_uuid(),b,instr,pessoas[5],f_teclado,true);
  perform public.ministerio_funcao_atribuir(gen_random_uuid(),b,instr,pessoas[5],f_violao,true);
  ok:=false; begin perform public.ministerio_funcao_atribuir(gen_random_uuid(),b,instr,pessoas[5],f_violao,true);
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'função duplicada recusada';
  ok:=false; begin perform public.ministerio_funcao_atribuir(gen_random_uuid(),b,instr,pessoas[5],f_inativa,true);
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'função inativa recusada';
  eq:=public.ministerio_equipe(b,instr);
  assert jsonb_array_length(eq#>'{integrantes,0,funcoes}')=2, 'múltiplos instrumentos';
  ctx:=public.ministerio_equipes_contexto(b);
  assert jsonb_array_length(ctx)=1 and (ctx->0->>'componente_id')::uuid=instr, 'contexto só do próprio ministério';
  -- Retirar função preserva vínculo; encerrar vínculo exige motivo e encerra funções.
  perform public.ministerio_funcao_atribuir(gen_random_uuid(),b,instr,pessoas[5],f_violao,false);
  ok:=false; begin perform public.ministerio_vinculo_definir(gen_random_uuid(),b,instr,pessoas[5],false);
  exception when invalid_parameter_value then ok:=true; end; assert ok, 'encerramento exige motivo';
  perform public.ministerio_vinculo_definir(gen_random_uuid(),b,instr,pessoas[5],false,null,null,'Encerramento fictício de teste');
  eq:=public.ministerio_equipe(b,instr);
  assert jsonb_array_length(eq->'integrantes')=0 and jsonb_array_length(eq->'historico')=1, 'histórico do encerramento';

  -- Sem designação: nada.
  perform set_config('request.jwt.claims',claims[8],true);
  ok:=false; begin perform public.ministerio_equipe(b,vocal); exception when insufficient_privilege then ok:=true; end; assert ok, 'sem designação sem leitura';
  assert jsonb_array_length(public.ministerio_equipes_contexto(b))=0, 'contexto vazio';
  ok:=false; begin perform public.ministerio_funcao_atribuir(gen_random_uuid(),b,vocal,pessoas[5],f_voz,false);
  exception when insufficient_privilege then ok:=true; end; assert ok, 'sem designação não atribui';

  -- Admin do campus (curso_designador) gere qualquer ministério ativo.
  perform set_config('request.jwt.claims',claims[1],true); perform public.alternar_modo_sessao(gen_random_uuid(),false);
  perform public.ministerio_vinculo_definir(gen_random_uuid(),b,instr,pessoas[9],true,true,true);
  execute 'reset role';

  -- Histórico e auditoria: nada apagado; Vocal intacto após saída do Instrumental.
  assert (select count(*) from genesis_private.ministerio_vinculos where pessoa_id=pessoas[5])=2, 'dois vínculos no histórico';
  assert (select count(*) from genesis_private.ministerio_vinculo_funcoes f join genesis_private.ministerio_vinculos v using(vinculo_id)
    where v.pessoa_id=pessoas[5] and v.componente_id=instr and f.fim_em is not null)=2, 'funções encerradas com o vínculo';
  assert (select count(*) from genesis_private.ministerio_vinculo_funcoes f join genesis_private.ministerio_vinculos v using(vinculo_id)
    where v.pessoa_id=pessoas[5] and v.componente_id=vocal and f.fim_em is null)=1, 'Vocal intacto';
  assert (select count(*) from genesis_private.eventos_auditoria where acao in ('ministerio_vinculo_definir','ministerio_funcao_atribuir')
    and ator_usuario_id=any(us))=8, 'auditoria';
  -- Permissões: tabelas e auxiliares privados; anon sem RPC.
  assert not has_table_privilege('authenticated','genesis_private.ministerio_vinculos','select'), 'tabela privada';
  assert not has_function_privilege('authenticated','genesis_private.ministerio_gestor_equipe(uuid,uuid)','execute'), 'auxiliar privado';
  assert not has_function_privilege('anon','public.ministerio_equipe(uuid,uuid)','execute'), 'anon sem equipe';
  assert not has_function_privilege('anon','public.ministerio_vinculo_definir(uuid,uuid,uuid,uuid,boolean,boolean,boolean,text)','execute'), 'anon sem vincular';
  raise notice 'Worship B1 vínculos e funções: OK';
end
$test$;
rollback;
