begin;
set local plpgsql.check_asserts=on;
do $test$
declare
 conta uuid:=gen_random_uuid(); outra uuid:=gen_random_uuid(); sessao uuid:=gen_random_uuid();
 autor uuid; alvo uuid; ba uuid; rj uuid; permissao uuid; critica uuid; p uuid; claims jsonb;
begin
 assert not has_function_privilege('anon','public.escala_ciclo_mensal(uuid)','execute');
 assert genesis_private.escala_limites_ciclo(date '2026-12-20')->>'fase'='aguardando';
 assert genesis_private.escala_limites_ciclo(date '2026-12-21')->>'fase'='autoescala';
 assert genesis_private.escala_limites_ciclo(date '2026-12-24')->>'fase'='autoescala';
 assert genesis_private.escala_limites_ciclo(date '2026-12-25')->>'fase'='ajustes';
 assert genesis_private.escala_limites_ciclo(date '2026-12-27')->>'fase'='ajustes';
 assert genesis_private.escala_limites_ciclo(date '2026-12-28')->>'fase'='publicacao';
 assert genesis_private.escala_limites_ciclo(date '2026-12-29')->>'fase'='prazo_encerrado';
 assert genesis_private.escala_limites_ciclo(date '2026-12-21')->>'mes_servico'='2027-01-01';
 assert genesis_private.escala_limites_ciclo(date '2027-02-18')->>'abertura'='2027-02-18';
 assert genesis_private.escala_limites_ciclo(date '2028-02-19')->>'abertura'='2028-02-19';
 assert genesis_private.escala_limites_ciclo(date '2027-04-20')->>'publicar_ate'='2027-04-27';
 select campus_id into ba from public.campus where codigo='bahia';
 select campus_id into rj from public.campus where codigo='rio';
 insert into auth.users(id,email,email_confirmed_at)
 values(conta,'a09-autor-'||conta||'@example.invalid',now()),(outra,'a09-alvo-'||outra||'@example.invalid',now());
 insert into auth.sessions(id,user_id) values(sessao,conta);
 insert into public.pessoas(nome) values('Pessoa fictícia 2FA') returning pessoa_id into p;
 insert into genesis_private.usuarios(auth_user_id,ativo,pessoa_id) values(conta,true,p) returning usuario_id into autor;
 insert into genesis_private.usuarios(auth_user_id,ativo) values(outra,true) returning usuario_id into alvo;
 insert into genesis_private.atribuicoes_acesso(usuario_id,escopo,papel,concedido_por_usuario_id)
 values(autor,'global','united_acessos',autor),(autor,'global','united_gestao',autor);
 claims:=jsonb_build_object('sub',conta,'role','authenticated','aal','aal1','session_id',sessao);
 perform set_config('request.jwt.claims',claims::text,true);
 assert (public.contexto_modo_sessao()->>'genesiano')::boolean;
 begin
   perform public.conceder_acesso(gen_random_uuid(),alvo,ba,'visualizador');
   raise exception 'Atribuição concedida em Modo Genesiano';
 exception when insufficient_privilege then null; end;
 perform public.alternar_modo_sessao(gen_random_uuid(),false);
 assert public.escala_ciclo_mensal(ba)->>'fuso'=(select fuso_iana from public.campus where campus_id=ba);
 permissao:=public.conceder_acesso(gen_random_uuid(),alvo,ba,'visualizador');
 assert permissao is not null;
 assert public.revogar_acesso(gen_random_uuid(),permissao)=permissao;
 begin
   perform public.conceder_acesso(gen_random_uuid(),alvo,ba,'admin_campus');
   raise exception 'Permissão crítica sem 2FA';
 exception when insufficient_privilege then null; end;
 perform set_config('request.jwt.claims',(claims||jsonb_build_object('aal','aal2','amr',
   jsonb_build_array(jsonb_build_object('method','totp','timestamp',floor(extract(epoch from statement_timestamp()-interval '31 minutes'))::bigint))))::text,true);
 begin
   perform public.conceder_acesso(gen_random_uuid(),alvo,ba,'admin_campus');
   raise exception 'Permissão crítica com sessão TOTP vencida';
 exception when insufficient_privilege then null; end;
 perform set_config('request.jwt.claims',(claims||jsonb_build_object('aal','aal2','amr',
   jsonb_build_array(jsonb_build_object('method','totp','timestamp',floor(extract(epoch from statement_timestamp()-interval '1 second'))::bigint))))::text,true);
 critica:=public.conceder_acesso(gen_random_uuid(),alvo,ba,'admin_campus');
 assert critica is not null;
 perform set_config('request.jwt.claims',claims::text,true);
 begin
   perform public.revogar_acesso(gen_random_uuid(),critica);
   raise exception 'Revogação crítica sem 2FA';
 exception when insufficient_privilege then null; end;
 assert (select revogado_em is null from genesis_private.atribuicoes_acesso where atribuicao_id=critica);
 perform set_config('request.jwt.claims',(claims||jsonb_build_object('session_id',gen_random_uuid()))::text,true);
 assert not genesis_private.permite('acessos',ba);
end;
$test$;
select 'adendo09_teste_policy_e_ciclo_ok' as resultado;
rollback;
