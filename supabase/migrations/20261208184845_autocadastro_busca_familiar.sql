-- Consulta nominal para a ficha, sem criação de vínculo ou exposição de outros dados.
create table genesis_private.autocadastro_busca_familiar_limite (
  auth_id uuid primary key references auth.users(id) on delete cascade,
  janela timestamptz not null,
  consultas integer not null check (consultas > 0)
);
alter table genesis_private.autocadastro_busca_familiar_limite enable row level security;
revoke all on genesis_private.autocadastro_busca_familiar_limite from public, anon, authenticated;

create function public.autocadastro_sugerir_familiar(codigo_campo text, busca text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare
  solicitante uuid := genesis_private.curso_pessoa();
  campo uuid;
  prefixo text := lower(btrim(coalesce(busca,'')));
  total integer;
  agora timestamptz := clock_timestamp();
begin
  select c.campus_id into campo from public.campus c where c.codigo=codigo_campo and c.ativo;
  if solicitante is null or campo is null or not genesis_private.gc_genesiano(solicitante,campo)
    or not exists (select 1 from auth.users u where u.id=auth.uid() and u.email_confirmed_at is not null) then
    return jsonb_build_object('habilitada',false,'nomes','[]'::jsonb);
  end if;
  if char_length(regexp_replace(prefixo,'[^[:alpha:]]','','g'))<3 or char_length(prefixo)>160 then
    return jsonb_build_object('habilitada',true,'nomes','[]'::jsonb);
  end if;
  insert into genesis_private.autocadastro_busca_familiar_limite as l(auth_id,janela,consultas)
    values(auth.uid(),agora,1)
    on conflict(auth_id) do update
      set janela=case when l.janela<=agora-interval '1 minute' then agora else l.janela end,
          consultas=case when l.janela<=agora-interval '1 minute' then 1 else least(l.consultas+1,21) end
    returning consultas into total;
  if total>20 then
    return jsonb_build_object('habilitada',true,'aguarde',true,'nomes','[]'::jsonb);
  end if;
  return jsonb_build_object('habilitada',true,'nomes',coalesce((
    select jsonb_agg(x.nome order by lower(x.nome), x.nome) from (
      select min(p.nome) nome
      from public.pessoas p
      join genesis_private.cadastro_pessoal d on d.pessoa_id=p.pessoa_id
      where p.pessoa_id<>solicitante
        and starts_with(lower(p.nome),prefixo)
        and d.nascimento <= current_date - interval '18 years'
        and genesis_private.gc_genesiano(p.pessoa_id,campo)
      group by lower(p.nome) having count(*)=1
      order by lower(p.nome) limit 5
    ) x
  ),'[]'::jsonb));
end
$$;
revoke all on function public.autocadastro_sugerir_familiar(text,text) from public, anon;
grant execute on function public.autocadastro_sugerir_familiar(text,text) to authenticated;
