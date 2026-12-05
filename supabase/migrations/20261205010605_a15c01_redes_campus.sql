-- A15-C01-R009 · Início Genesiano: redes ativas do campus de vínculo (somente cadastradas e ativas; nada presumido).
create or replace function public.campus_redes_ativas(campus uuid) returns jsonb
language sql stable security definer set search_path to '' as $$
  select coalesce(jsonb_agg(jsonb_build_object('plataforma',r.plataforma,'rotulo',r.rotulo,'url',r.url) order by r.plataforma),'[]'::jsonb)
  from genesis_private.campus_redes r join public.campus c using(campus_id)
  where r.campus_id=campus and r.ativo and c.ativo and genesis_private.ator() is not null
$$;
revoke all on function public.campus_redes_ativas(uuid) from public,anon;
grant execute on function public.campus_redes_ativas(uuid) to authenticated;
