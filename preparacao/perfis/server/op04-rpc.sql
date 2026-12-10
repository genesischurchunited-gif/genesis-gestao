begin;
-- Interface privada para a fonte de custódia. Sem registros até integração autorizada.
create view pa_v02.op04_prova as select null::uuid assignment_id,null::text evidence_ref,
 null::uuid actor,null::uuid session_id,null::timestamptz valid_from,
 null::timestamptz valid_until,null::timestamptz revoked_at where false;
revoke all on pa_v02.op04_prova from public,anon,authenticated;
create function pa_v02.op04_alvos() returns table(id uuid,person uuid,profile text,scope text)
language sql stable set search_path='' as $$
 select t.id,t.person,t.profile,t.scope from pa_v02.bound_session() sess
 join pa_v02.assignment t on t.person<>sess.actor
 join pa_v02.profile tp on tp.id=t.profile and tp.owner_scope=t.scope and tp.kind='gestor'
 join pa_v02.scope ts on ts.id=t.scope and ts.kind in ('united','campus')
 where pa_v02.live(t,statement_timestamp())
 and pa_v02.authorized(sess.actor,'view',t.profile,t.scope,null,statement_timestamp())
 and exists(select 1 from pa_v02.assignment a join pa_v02.profile p on p.id=a.profile and p.owner_scope=a.scope
 join pa_v02.scope s on s.id=a.scope join pa_v02.canonical_origin o on o.assignment_id=a.id
 join pa_v02.op04_prova v on v.assignment_id=a.id and v.evidence_ref=o.evidence_ref
 where a.person=sess.actor and v.actor=sess.actor and v.session_id=sess.session_id and p.kind='master'
 and pa_v02.live(a,statement_timestamp()) and v.valid_from<=statement_timestamp()
 and (v.valid_until is null or v.valid_until>statement_timestamp()) and v.revoked_at is null
 and (s.kind='united' or (s.kind='campus' and ts.kind='campus' and s.campus=ts.campus)))
$$;
create function public.perfis_v02_disponivel() returns boolean language sql security definer set search_path='' as $$
 select exists(select 1 from pa_v02.op04_alvos()) $$;
create function public.perfis_v02_contexto() returns jsonb language sql security definer set search_path='' as $$
 with targets as materialized(select * from pa_v02.op04_alvos()), people as (
 select person,jsonb_build_object('id',person,'name',person::text,'campusLabel',string_agg(distinct scope,', '),
 'canEdit',true,'assignments',jsonb_agg(jsonb_build_object('id',id,'profileId',profile,'scopeId',scope,'scopeLabel',scope,'canRevoke',true) order by id)) item
 from targets group by person)
 select jsonb_build_object('allowed',exists(select 1 from targets),'revision',revision,
 'profiles','[]'::jsonb,'groups','[]'::jsonb,'people',coalesce((select jsonb_agg(item order by person) from people),'[]'::jsonb))
 from pa_v02.state where id $$;
create function pa_v02.op04_validar(commands jsonb) returns void language plpgsql set search_path='' as $$
begin
 if jsonb_typeof(commands) is distinct from 'array' or jsonb_array_length(commands)<>1 then raise insufficient_privilege; end if;
 if not exists(select 1 from pa_v02.op04_alvos() t where commands=jsonb_build_array(jsonb_build_object('verb','revoke','id',t.id))) then raise insufficient_privilege; end if;
end $$;
create function public.perfis_v02_previa(expected bigint,operation uuid,reason text,commands jsonb)
returns jsonb language plpgsql security definer set search_path='' as $$
begin perform pa_v02.op04_validar(commands);return pa_v02.bound_preview(expected,operation,reason,commands);end $$;
create function public.perfis_v02_confirmar(expected bigint,operation uuid,reason text,commands jsonb,token uuid)
returns jsonb language plpgsql security definer set search_path='' as $$
begin perform pa_v02.op04_validar(commands);return pa_v02.bound_confirm(expected,operation,reason,commands,token);end $$;
revoke all on function pa_v02.op04_alvos(),pa_v02.op04_validar(jsonb) from public,anon,authenticated;
revoke all on function public.perfis_v02_disponivel(),public.perfis_v02_contexto(),public.perfis_v02_previa(bigint,uuid,text,jsonb),public.perfis_v02_confirmar(bigint,uuid,text,jsonb,uuid) from public,anon;
grant execute on function public.perfis_v02_disponivel(),public.perfis_v02_contexto(),public.perfis_v02_previa(bigint,uuid,text,jsonb),public.perfis_v02_confirmar(bigint,uuid,text,jsonb,uuid) to authenticated;
commit;