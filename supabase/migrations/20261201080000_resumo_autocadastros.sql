create function public.resumo_autocadastros(campus_alvo uuid) returns jsonb
language plpgsql
stable security definer set search_path = ''
as $$
begin
  if not genesis_private.pessoas_admin(campus_alvo) then
    raise exception 'Operação indisponível' using errcode = '42501';
  end if;
  return (
    select jsonb_build_object(
      'pendentes', count(*) filter (where estado = 'pendente'),
      'aprovados', count(*) filter (where estado = 'aprovado'),
      'recusados', count(*) filter (where estado = 'recusado'),
      'total', count(*)
    )
    from genesis_private.autocadastros
    where campus_id = campus_alvo
  );
end;
$$;

revoke all on function public.resumo_autocadastros(uuid) from public, anon, service_role;
grant execute on function public.resumo_autocadastros(uuid) to authenticated;
