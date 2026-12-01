create table genesis_private.liderancas_eixo (
  lideranca_id uuid primary key default gen_random_uuid(),
  eixo_id uuid not null references public.eixos (eixo_id),
  pessoa_id uuid not null references public.pessoas (pessoa_id),
  vinculo_local_id uuid references genesis_private.vinculos_pessoa_campus (vinculo_id),
  inicio_em timestamptz not null default now(),
  fim_em timestamptz,
  check (fim_em is null or fim_em > inicio_em)
);

create unique index liderancas_eixo_global_aberta
  on genesis_private.liderancas_eixo (eixo_id)
  where vinculo_local_id is null and fim_em is null;

create unique index liderancas_eixo_local_aberta
  on genesis_private.liderancas_eixo (eixo_id, vinculo_local_id, pessoa_id)
  where vinculo_local_id is not null and fim_em is null;

alter table genesis_private.liderancas_eixo enable row level security;
revoke all on genesis_private.liderancas_eixo from public, anon, authenticated, service_role;

create function genesis_private.validar_lideranca_eixo() returns trigger
language plpgsql set search_path = ''
as $$
begin
  if new.vinculo_local_id is not null and not exists (
    select 1
    from genesis_private.vinculos_pessoa_campus v
    join public.campus c using (campus_id)
    join public.eixos e on e.organizacao_id = c.organizacao_id
    where v.vinculo_id = new.vinculo_local_id and v.pessoa_id = new.pessoa_id
      and e.eixo_id = new.eixo_id
  ) then
    raise exception 'Vínculo local incompatível com a liderança' using errcode = '23514';
  end if;
  return new;
end;
$$;

revoke all on function genesis_private.validar_lideranca_eixo() from public, anon, authenticated, service_role;

create trigger validar_lideranca_eixo
  before insert or update on genesis_private.liderancas_eixo
  for each row execute function genesis_private.validar_lideranca_eixo();

create function public.liderancas_eixo(eixo_alvo uuid, campus_alvo uuid) returns jsonb
language plpgsql
stable security definer set search_path = ''
as $$
begin
  if campus_alvo is null then
    if not genesis_private.permite('gestao', null) then
      raise exception 'Operação indisponível' using errcode = '42501';
    end if;
  elsif not genesis_private.permite('ler', campus_alvo) then
    raise exception 'Operação indisponível' using errcode = '42501';
  end if;

  return coalesce((
    select jsonb_agg(
      jsonb_build_object('nome', p.nome, 'campus', c.nome, 'global', l.vinculo_local_id is null)
      order by c.nome nulls first, p.nome
    )
    from genesis_private.liderancas_eixo l
    join public.eixos e on e.eixo_id = l.eixo_id
    join public.pessoas p on p.pessoa_id = l.pessoa_id
    left join genesis_private.vinculos_pessoa_campus v on v.vinculo_id = l.vinculo_local_id
      and v.pessoa_id = l.pessoa_id and v.inicio_em <= statement_timestamp()
      and (v.fim_em is null or v.fim_em > statement_timestamp())
    left join public.campus c on c.campus_id = v.campus_id and c.organizacao_id = e.organizacao_id
    where e.eixo_id = eixo_alvo and l.inicio_em <= statement_timestamp()
      and (l.fim_em is null or l.fim_em > statement_timestamp())
      and genesis_private.ler_pessoa(p.pessoa_id)
      and (
        l.vinculo_local_id is null
        or (c.campus_id is not null and (campus_alvo is null or campus_alvo = c.campus_id)
            and genesis_private.permite('ler', c.campus_id))
      )
  ), '[]'::jsonb);
end;
$$;

revoke all on function public.liderancas_eixo(uuid, uuid) from public, anon, service_role;
grant execute on function public.liderancas_eixo(uuid, uuid) to authenticated;
