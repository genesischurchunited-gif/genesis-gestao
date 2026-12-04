create or replace function public.contexto_ficha_pessoas()
returns jsonb
language sql stable security definer set search_path = ''
as $function$
  select jsonb_build_object(
    'admin', coalesce((
      select jsonb_agg(c.campus_id) from public.campus c
      where genesis_private.pessoas_admin(c.campus_id)
    ), '[]'::jsonb),
    'pessoa', genesis_private.ator() is not null,
    'campus_vinculo', (
      select v.campus_id
      from genesis_private.usuarios u
      join genesis_private.vinculos_pessoa_campus v on v.pessoa_id = u.pessoa_id
      join public.campus c on c.campus_id = v.campus_id and c.ativo
      where u.usuario_id = genesis_private.ator()
        and v.inicio_em <= statement_timestamp()
        and (v.fim_em is null or v.fim_em > statement_timestamp())
      order by (v.autorizacao_simultanea is not null), v.inicio_em, v.vinculo_id
      limit 1
    )
  )
$function$;
