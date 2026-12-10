-- Delta isolado para institutional-draft.sql blob 716b6f9. Sem RPC pública.
begin;
create table pa_v02.canonical_origin (
 assignment_id uuid primary key references pa_v02.assignment(id),
 evidence_ref text not null check (length(trim(evidence_ref)) > 0)
);
alter table pa_v02.canonical_origin enable row level security;
revoke all on pa_v02.canonical_origin from public;
alter function pa_v02.authorized(uuid,text,text,text,text,timestamptz) rename to explicit_authority;
create function pa_v02.authorized(who uuid,v text,p text,s text,act text,at_time timestamptz)
returns boolean language sql stable set search_path='' as $$
 select case when v in ('add','revoke') and exists(select 1 from pa_v02.profile where id=p and kind in ('master','gestor'))
 then act is null and exists (
 select 1 from (
 select src.kind origin_kind, os.kind origin_scope, os.campus origin_campus,
 dst.kind target_kind, ts.kind target_scope, ts.campus target_campus, v verb
 from pa_v02.canonical_origin proof
 join pa_v02.assignment a on a.id=proof.assignment_id
 join pa_v02.profile src on src.id=a.profile and src.owner_scope=a.scope
 join pa_v02.scope os on os.id=a.scope
 join pa_v02.profile dst on dst.id=p and dst.owner_scope=s
 join pa_v02.scope ts on ts.id=s
 where a.person=who and pa_v02.live(a,at_time)
 ) candidates where (origin_kind = 'master' and origin_scope = 'united' and target_kind in ('master','gestor') and target_scope in ('united','campus'))
 or (target_kind = 'gestor' and target_scope = 'campus' and
 ((origin_kind = 'master' and origin_scope = 'campus' and origin_campus = target_campus)
 or (origin_kind = 'gestor' and origin_scope = 'united' and verb = 'add')))
 )
 else pa_v02.explicit_authority(who,v,p,s,act,at_time) end
$$;
revoke all on function pa_v02.authorized(uuid,text,text,text,text,timestamptz) from public;
commit;