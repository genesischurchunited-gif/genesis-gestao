-- DRAFT: AUTHORIZATION AND SOURCE MAP STILL REQUIRED. NO PUBLIC RPC. DO NOT APPLY REMOTELY.
-- CANDIDATA DE NÚCLEO ISOLADO. Não é migração Homologa.
-- Executar somente pelo roteiro run-local.sh numa instância descartável.
-- Sem conexão a Auth, fichas, RPCs ou tabelas institucionais. A integração
-- com as fontes canônicas de autoridade e sessão ainda exige revisão.
begin;
create schema pa_v02;
revoke all on schema pa_v02 from public;
create table pa_v02.state (id boolean primary key default true check(id), revision bigint not null default 0, enabled boolean not null default true);
insert into pa_v02.state values(true,0,true);
create view pa_v02.person as select usuario_id id, ativo active from genesis_private.usuarios;
revoke all on pa_v02.person from public;
create table pa_v02.scope (
 id text primary key, kind text not null check(kind in ('united','campus','component')),
 campus uuid references public.campus(campus_id), component uuid references public.componentes_institucionais(componente_id),
 check ((kind='united' and campus is null and component is null) or
        (kind='campus' and campus is not null and component is null) or
        (kind='component' and campus is not null and component is not null))
);
create table pa_v02.profile (
 id text primary key, kind text not null check(kind in ('master','gestor','consulta','delegable','ministerial','legacy')),
 owner_scope text not null references pa_v02.scope, version bigint not null default 1
);
create table pa_v02.action (
 id text primary key, write_action boolean not null, critical boolean not null, source text not null check(length(trim(source))>0)
);
create table pa_v02.model_item (
 profile text not null references pa_v02.profile, version bigint not null, action text not null references pa_v02.action,
 primary key(profile,version,action)
);
create table pa_v02.assignment (
 id uuid primary key, person uuid not null references genesis_private.usuarios(usuario_id), profile text not null references pa_v02.profile,
 scope text not null references pa_v02.scope, source text not null check(length(trim(source))>0),
 begins timestamptz not null, ends timestamptz, revoked timestamptz,
 check(ends is null or ends>begins)
);
-- Não inferir delegação de operação, do cargo ou de rótulo legado.
-- Estas autoridades são insumos do adaptador confiável, não opções do cliente.
create table pa_v02.authority (
 id bigint generated always as identity primary key, actor uuid not null references genesis_private.usuarios(usuario_id),
 verb text not null check(verb in ('view','add','revoke','model')),
 profile text not null references pa_v02.profile, scope text not null references pa_v02.scope,
 action text references pa_v02.action, origin_assignment uuid not null references pa_v02.assignment, critical boolean not null default false,
 begins timestamptz not null, ends timestamptz, revoked timestamptz, source text not null
);
-- Vínculo explícito de uma operação/escopo a outro alvo; sem wildcard de campus.
create table pa_v02.coverage (
 action text references pa_v02.action, origin_scope text references pa_v02.scope, target_scope text references pa_v02.scope,
 source text not null, primary key(action,origin_scope,target_scope)
);
create table pa_v02.journal (
 actor uuid not null references genesis_private.usuarios(usuario_id), op uuid not null, command jsonb not null,
 justification text not null, before_state jsonb not null, after_state jsonb not null,
 revision bigint not null, at timestamptz not null default clock_timestamp(),
 primary key(actor,op)
);
do $$
declare t text;
begin
 for t in select tablename from pg_tables where schemaname='pa_v02' loop
   execute format('alter table pa_v02.%I enable row level security',t);
   execute format('revoke all on pa_v02.%I from public',t);
 end loop;
end $$;
-- Projeção privada de custódia, vazia até a integração autorizada. Sem sessão do observador.
create view pa_v02.origem_master_verificada as
 select null::uuid assignment_id, null::uuid titular, null::text evidencia,
        null::timestamptz inicio, null::timestamptz fim, null::timestamptz revogada
 where false;
revoke all on pa_v02.origem_master_verificada from public;
create function pa_v02.live(a pa_v02.assignment, at_time timestamptz) returns boolean
language sql stable set search_path='' as $$
 select a.revoked is null and a.begins<=at_time and (a.ends is null or a.ends>at_time)
 and exists(select 1 from pa_v02.person p where p.id=a.person and p.active)
 and exists(select 1 from pa_v02.scope s where s.id=a.scope and (s.kind='united' or exists(select 1 from public.campus c where c.campus_id=s.campus and c.ativo)) and (s.component is null or exists(select 1 from public.componentes_institucionais c where c.componente_id=s.component and c.ativo)))
$$;
create function pa_v02.authorized(who uuid, v text, p text, s text, act text, at_time timestamptz) returns boolean
language sql stable set search_path='' as $$
 select exists (select 1 from pa_v02.authority a join pa_v02.person pe on pe.id=a.actor
 where a.actor=who and pe.active and a.verb=v and a.profile=p and a.scope=s
 and exists(select 1 from pa_v02.assignment src where src.id=a.origin_assignment and src.person=who and pa_v02.live(src,at_time))
 and a.action is not distinct from act and a.revoked is null and a.begins<=at_time
 and (a.ends is null or a.ends>at_time))
$$;
create function pa_v02.master_united(who uuid, at_time timestamptz) returns boolean
language sql stable set search_path='' as $$
 select exists(select 1 from pa_v02.assignment a join pa_v02.profile p on p.id=a.profile
 join pa_v02.scope s on s.id=a.scope where a.person=who and p.kind='master' and s.kind='united'
 and pa_v02.live(a,at_time))
$$;
-- OP04: local Master only in the exact campus of the Gestor assignment.
create function pa_v02.master_local(who uuid, campus_id uuid, at_time timestamptz) returns boolean
language sql stable set search_path='' as $$
 select exists(select 1 from pa_v02.assignment a join pa_v02.profile p on p.id=a.profile
 join pa_v02.scope s on s.id=a.scope where a.person=who and p.kind='master'
 and s.kind='campus' and s.campus=campus_id and pa_v02.live(a,at_time))
$$;
create function pa_v02.rights(who uuid, at_time timestamptz) returns table(action text, target text)
language sql stable set search_path='' as $$
 select distinct i.action,c.target_scope from pa_v02.assignment a
 join pa_v02.profile p on p.id=a.profile
 join pa_v02.model_item i on i.profile=p.id and i.version=p.version
 join pa_v02.action ac on ac.id=i.action
 join pa_v02.coverage c on c.action=i.action and c.origin_scope=a.scope
 where a.person=who and pa_v02.live(a,at_time) and p.kind<>'legacy'
 and not(p.kind='consulta' and ac.write_action)
$$;
-- Projeção de vínculos autorizados para a ficha; não lista pessoas ou fontes fora da competência.
create function pa_v02.visible(who uuid, subject uuid, at_time timestamptz) returns jsonb
language sql stable set search_path='' as $$
 select coalesce(jsonb_agg(to_jsonb(a) order by a.id),'[]'::jsonb)
 from pa_v02.assignment a where a.person=subject and pa_v02.live(a,at_time)
 and pa_v02.authorized(who,'view',a.profile,a.scope,null,at_time)
$$;
-- Núcleo proprietário, chamado SOMENTE por adaptador que autentique a sessão,
-- modo e TOTP real. Os booleanos abaixo são fronteira interna, não RPC pública.
-- Lote serializado; o erro aborta todas as mudanças. Prévia usa a mesma função
-- numa subtransação revertida, sem persistir mudanças ou journaling.
create function pa_v02.mutate(who uuid, session_ok boolean, management_mode boolean, totp_ok boolean,
 expected bigint, operation uuid, reason text, commands jsonb)
returns jsonb language plpgsql set search_path='' as $$
declare st pa_v02.state%rowtype; cmd jsonb; a pa_v02.assignment%rowtype;
 p pa_v02.profile%rowtype; s pa_v02.scope%rowtype; old pa_v02.journal%rowtype;
 subject uuid; pid text; sid text; v_verb text; act text; target_id uuid;
 tm timestamptz := clock_timestamp(); pre jsonb; post jsonb; affected jsonb;
 needs_totp boolean; prev_version bigint; new_version bigint; items jsonb;
begin
 if session_ok is distinct from true or management_mode is distinct from true
 or not exists(select 1 from pa_v02.person where id=who and active)
 then raise exception 'sessão/modo' using errcode='42501'; end if;
 if operation is null or length(trim(coalesce(reason,'')))=0 or jsonb_typeof(commands) is distinct from 'array'
 or jsonb_array_length(commands)=0 or jsonb_array_length(commands)>100
 then raise exception 'comando/justificativa' using errcode='22023'; end if;
 select * into st from pa_v02.state where id for update;
 if not st.enabled then raise exception 'mutação desativada' using errcode='42501'; end if;
 select * into old from pa_v02.journal j where j.actor=who and j.op=operation;
 if found then
   if old.command<>commands or old.justification<>reason then raise exception 'operação divergente' using errcode='23505'; end if;
   -- Replay não reaplica escrita, nem devolve dados de uma autoridade anterior.
   return jsonb_build_object('replay',true,'revision',old.revision);
 end if;
 if expected is distinct from st.revision then raise exception 'revisão obsoleta' using errcode='40001'; end if;
 -- Registro interno completo apenas para sujeitos afetados; não devolvido ao cliente.
 affected := '[]'::jsonb;
 for cmd in select value from jsonb_array_elements(commands) loop
  v_verb:=cmd->>'verb';
  if v_verb='add' then
   subject:=(cmd->>'person')::uuid; pid:=cmd->>'profile'; sid:=cmd->>'scope';
   affected:=affected||jsonb_build_array(subject);
  elsif v_verb='revoke' then
   select * into strict a from pa_v02.assignment where id=(cmd->>'id')::uuid;
   subject:=a.person; affected:=affected||jsonb_build_array(subject);
  elsif v_verb='model' then
   affected:=affected||coalesce((select jsonb_agg(distinct x.person) from pa_v02.assignment x where x.profile=cmd->>'profile' and pa_v02.live(x,tm)),'[]'::jsonb);
  else raise exception 'operação desconhecida' using errcode='42501'; end if;
 end loop;
 pre:=(select coalesce(jsonb_agg(jsonb_build_object('person',pe.id,'rights',(select coalesce(jsonb_agg(to_jsonb(r) order by r.action,r.target),'[]'::jsonb) from pa_v02.rights(pe.id,tm) r)) order by pe.id),'[]'::jsonb)
       from pa_v02.person pe where affected @> jsonb_build_array(pe.id));
 for cmd in select value from jsonb_array_elements(commands) loop
  v_verb:=cmd->>'verb';
  if v_verb='add' then
   subject:=(cmd->>'person')::uuid; pid:=cmd->>'profile'; sid:=cmd->>'scope'; target_id:=(cmd->>'id')::uuid;
  elsif v_verb='revoke' then
   select * into strict a from pa_v02.assignment where id=(cmd->>'id')::uuid;
   subject:=a.person; pid:=a.profile; sid:=a.scope;
   if not pa_v02.live(a,tm) then raise exception 'vínculo não vigente' using errcode='42501'; end if;
  else
   pid:=cmd->>'profile'; subject:=null;
   select owner_scope into strict sid from pa_v02.profile where id=pid;
  end if;
  select * into strict p from pa_v02.profile where id=pid;
  select * into strict s from pa_v02.scope where id=sid;
  if p.kind='legacy' or subject=who then raise exception 'legado/autoelevação' using errcode='42501'; end if;
  if not pa_v02.authorized(who,v_verb,pid,sid,null,tm) then raise exception 'competência' using errcode='42501'; end if;
  if p.kind='gestor' and v_verb='revoke'
     and not (pa_v02.master_united(who,tm) or (s.kind='campus' and pa_v02.master_local(who,s.campus,tm)))
  then raise exception 'revogação Gestor: Master United ou Master local do mesmo campus' using errcode='42501'; end if;
  if p.kind in ('master','gestor') and s.kind not in ('united','campus') then raise exception 'escopo institucional inválido' using errcode='42501'; end if;
  if p.kind='master' and (v_verb='model' or not pa_v02.master_united(who,tm)) then raise exception 'Master protegido' using errcode='42501'; end if;
  if p.kind='gestor' and v_verb='model' then raise exception 'Gestor protegido' using errcode='42501'; end if;
  if p.kind='gestor' and s.kind='united' and not pa_v02.master_united(who,tm) then raise exception 'Gestor United protegido' using errcode='42501'; end if;
  needs_totp:=p.kind in ('master','gestor') or v_verb='model' or exists(select 1 from pa_v02.model_item mi join pa_v02.action ac on ac.id=mi.action where mi.profile=pid and mi.version=p.version and ac.critical) or exists(select 1 from pa_v02.authority au where au.actor=who and au.verb=v_verb and au.profile=pid and au.scope=sid and au.critical and au.revoked is null and au.begins<=tm and (au.ends is null or au.ends>tm));
  if needs_totp and totp_ok is distinct from true then raise exception 'TOTP recente' using errcode='42501', detail='PA_V02_TOTP_REQUIRED'; end if;
  if v_verb='add' then
   if not exists(select 1 from pa_v02.person where id=subject and active) then raise exception 'ficha inválida' using errcode='42501'; end if;
   -- Não programar expiração de Master United neste núcleo até implementar prova de sucessão.
   if p.kind='master' and s.kind='united' and (cmd->>'ends') is not null then raise exception 'vigência Master United requer prova de sucessão' using errcode='42501'; end if;
   if exists(select 1 from pa_v02.assignment x where x.person=subject and x.profile=pid and x.scope=sid and x.revoked is null and (x.ends is null or x.ends>tm)) then raise exception 'vínculo duplicado' using errcode='23505'; end if;
   insert into pa_v02.assignment values(target_id,subject,pid,sid,'operacao:'||operation::text,coalesce((cmd->>'begins')::timestamptz,tm),(cmd->>'ends')::timestamptz,null);
  elsif v_verb='revoke' then
   update pa_v02.assignment set revoked=tm where id=a.id;
  else
   if p.kind not in ('consulta','delegable') then raise exception 'modelo protegido' using errcode='42501'; end if;
   if exists(select 1 from pa_v02.assignment x where x.person=who and x.profile=pid and x.revoked is null and (x.ends is null or x.ends>tm)) then raise exception 'autoelevação indireta' using errcode='42501'; end if;
   if (cmd->>'version')::bigint is distinct from p.version then raise exception 'versão modelo obsoleta' using errcode='40001'; end if;
   items:=cmd->'actions'; if jsonb_typeof(items) is distinct from 'array' then raise exception 'itens inválidos' using errcode='22023'; end if;
   -- Autoridade específica para cada ação adicionada OU retirada.
   for act in select action from pa_v02.model_item where profile=pid and version=p.version union select jsonb_array_elements_text(items) loop
    if exists(select 1 from pa_v02.assignment x where x.profile=pid and pa_v02.live(x,tm) and not pa_v02.authorized(who,'model',pid,x.scope,act,tm)) or not pa_v02.authorized(who,'model',pid,sid,act,tm) or not exists(select 1 from pa_v02.action ac where ac.id=act and not(p.kind='consulta' and ac.write_action))
    then raise exception 'ação não delegável' using errcode='42501'; end if;
   end loop;
   prev_version:=p.version; new_version:=prev_version+1;
   insert into pa_v02.model_item select pid,new_version,value from jsonb_array_elements_text(items);
   update pa_v02.profile set version=new_version where id=pid;
  end if;
 end loop;
 if not exists (
   select 1
   from pa_v02.assignment x
   join pa_v02.profile pp on pp.id=x.profile and pp.owner_scope=x.scope
   join pa_v02.scope ss on ss.id=x.scope
   join pa_v02.canonical_origin o on o.assignment_id=x.id
   join pa_v02.origem_master_verificada v
     on v.assignment_id=o.assignment_id and v.titular=x.person and v.evidencia=o.evidence_ref
   where pp.kind='master' and ss.kind='united'
     and ss.campus is null and ss.component is null and pa_v02.live(x,tm)
     and x.ends is null and v.inicio<=tm and v.fim is null and v.revogada is null
 )
 then raise exception 'último Master United' using errcode='42501'; end if;
 post:=(select coalesce(jsonb_agg(jsonb_build_object('person',pe.id,'rights',(select coalesce(jsonb_agg(to_jsonb(r) order by r.action,r.target),'[]'::jsonb) from pa_v02.rights(pe.id,tm) r)) order by pe.id),'[]'::jsonb)
        from pa_v02.person pe where affected @> jsonb_build_array(pe.id));
 update pa_v02.state set revision=revision+1 where id;
 insert into pa_v02.journal(actor,op,command,justification,before_state,after_state,revision) values(who,operation,commands,reason,pre,post,st.revision+1);
 -- Não devolver identificadores de outras pessoas atingidas por mudança de modelo.
 return jsonb_build_object('revision',st.revision+1,'affected_count',jsonb_array_length(pre),'changed_count',
 (select count(*) from jsonb_array_elements(pre) x join jsonb_array_elements(post) y on x->'person'=y->'person' where x->'rights'<>y->'rights'));
end $$;
create function pa_v02.preview(who uuid, sess boolean, mode_ok boolean, totp_ok boolean, expected bigint, op uuid, reason text, commands jsonb)
returns jsonb language plpgsql set search_path='' as $$
declare result jsonb;
begin
 begin
  result:=pa_v02.mutate(who,sess,mode_ok,totp_ok,expected,op,reason,commands);
  raise exception 'rollback preview' using errcode='PZ001';
 exception when sqlstate 'PZ001' then
  return result || jsonb_build_object('preview',true,'expected_revision',expected);
 end;
end $$;
revoke execute on all functions in schema pa_v02 from public;
commit;
-- CANDIDATA DE INTEGRAÇÃO INTERNA, não aplicar ao Homologa.
-- Contratos de Auth conferidos em catálogo RC78: ator(), sessao_elegivel_para_modo(),
-- modo_genesiano_ativo(), exigir_totp_recente(), auth.sessions e auth.jwt.
-- pa_v02.person.id representa usuario_id (fixture local). A migração institucional
-- deve referenciar usuarios.usuario_id diretamente, sem duplicar fichas/contas.
-- Sem seed de papéis, equivalência a legado ou RPC pública/grants.
begin;
create table pa_v02.preview_token(
 token uuid primary key default gen_random_uuid(), actor uuid not null references genesis_private.usuarios(usuario_id),
 session_id uuid not null, operation uuid not null, expected bigint not null,
 reason text not null, commands jsonb not null, expires timestamptz not null,
 consumed timestamptz, result jsonb,
 check((consumed is null)=(result is null))
);
alter table pa_v02.preview_token enable row level security;
revoke all on pa_v02.preview_token from public;
create function pa_v02.bound_session() returns table(actor uuid, session_id uuid)
language plpgsql set search_path='' as $$
begin
 actor:=genesis_private.ator();
 session_id:=genesis_private.sessao_elegivel_para_modo();
 if actor is null or session_id is null or genesis_private.modo_genesiano_ativo() is distinct from false
 or not exists(select 1 from auth.sessions s where s.id=session_id and s.user_id=auth.uid()
  and (s.not_after is null or s.not_after>statement_timestamp()))
 or not exists(select 1 from pa_v02.person p where p.id=actor and p.active)
 then raise exception 'sessão/modo' using errcode='42501'; end if;
 return next;
end $$;
-- Contexto mínimo: somente atribuições visíveis por competência explícita, sem dados sensíveis.
-- A consulta de usuários paginada e os modelos completos ainda exigem integração do catálogo real.
create function pa_v02.bound_visible(subject uuid) returns jsonb
language plpgsql set search_path='' as $$
declare v_actor uuid;
begin
 select s.actor into strict v_actor from pa_v02.bound_session() s;
 return pa_v02.visible(v_actor,subject,clock_timestamp());
end $$;
-- TOTP somente quando o próprio núcleo exige; o cliente não envia sinalizador.
create function pa_v02.bound_operation(v_actor uuid, expected bigint, op uuid, reason text, commands jsonb, is_preview boolean)
returns jsonb language plpgsql set search_path='' as $$
declare result jsonb; err_detail text;
begin
 begin
  if is_preview then result:=pa_v02.preview(v_actor,true,true,false,expected,op,reason,commands);
  else result:=pa_v02.mutate(v_actor,true,true,false,expected,op,reason,commands); end if;
 exception when insufficient_privilege then
  get stacked diagnostics err_detail=PG_EXCEPTION_DETAIL;
  if err_detail is distinct from 'PA_V02_TOTP_REQUIRED' then raise; end if;
  perform genesis_private.exigir_totp_recente();
  if is_preview then result:=pa_v02.preview(v_actor,true,true,true,expected,op,reason,commands);
  else result:=pa_v02.mutate(v_actor,true,true,true,expected,op,reason,commands); end if;
 end;
 return result;
end $$;
create function pa_v02.bound_preview(expected bigint, operation uuid, reason text, commands jsonb)
returns jsonb language plpgsql set search_path='' as $$
declare sess record; result jsonb; v_token uuid;
begin
 select * into strict sess from pa_v02.bound_session();
 result:=pa_v02.bound_operation(sess.actor,expected,operation,reason,commands,true);
 if result->>'preview' is distinct from 'true' or result->>'replay'='true' then raise exception 'operação já utilizada' using errcode='22023'; end if;
 insert into pa_v02.preview_token(actor,session_id,operation,expected,reason,commands,expires)
 values (sess.actor,sess.session_id,operation,expected,reason,commands,clock_timestamp()+interval '5 minutes') returning token into v_token;
 return result||jsonb_build_object('allowed',true,'operation',operation,'token',v_token);
end $$;
create function pa_v02.bound_confirm(expected bigint, operation uuid, reason text, commands jsonb, token uuid)
returns jsonb language plpgsql set search_path='' as $$
declare sess record; v pa_v02.preview_token%rowtype; outcome jsonb;
begin
 select * into strict sess from pa_v02.bound_session();
 select * into v from pa_v02.preview_token t where t.token=bound_confirm.token for update;
 if not found or v.actor<>sess.actor or v.session_id<>sess.session_id or v.operation<>bound_confirm.operation
 or v.expected is distinct from bound_confirm.expected or v.reason is distinct from bound_confirm.reason
 or v.commands is distinct from bound_confirm.commands or v.expires<=clock_timestamp()
 then raise exception 'prévia inválida' using errcode='42501'; end if;
 if v.consumed is not null then return jsonb_build_object('operation',operation,'committed',true,'replay',true,'revision',v.result->'revision'); end if;
 outcome:=pa_v02.bound_operation(sess.actor,expected,operation,reason,commands,false);
 update pa_v02.preview_token t set consumed=clock_timestamp(),result=outcome where t.token=bound_confirm.token;
 return outcome||jsonb_build_object('operation',operation,'committed',true);
end $$;
revoke execute on all functions in schema pa_v02 from public;
commit;
