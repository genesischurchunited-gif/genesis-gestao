create table genesis_private.kids_nucleos (
  nucleo_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  nome text not null check (char_length(btrim(nome)) between 1 and 80),
  idade_minima smallint not null check (idade_minima between 0 and 17),
  idade_maxima smallint not null check (idade_maxima between idade_minima and 17),
  limite_por_ministro smallint check (limite_por_ministro > 0),
  ativo boolean not null default true,
  versao integer not null default 1 check (versao > 0)
);
create unique index kids_nucleos_nome on genesis_private.kids_nucleos(campus_id,lower(nome));
alter table genesis_private.kids_nucleos enable row level security;
revoke all on genesis_private.kids_nucleos from public,anon,authenticated,service_role;

create function public.kids_nucleos(campus uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
  if campus is null or not genesis_private.permite('gestao',campus) then
    raise exception 'Configuração de núcleos indisponível para este campus' using errcode='42501';
  end if;
  return (
    select coalesce(jsonb_agg(to_jsonb(n) - 'campus_id' order by n.idade_minima,n.nome),'[]')
    from genesis_private.kids_nucleos n where n.campus_id=campus
  );
end;
$$;

create function public.kids_salvar_nucleo(op uuid,campus uuid,alvo uuid,versao_esperada integer,
  nome text,idade_minima integer,idade_maxima integer,limite_por_ministro integer,ativo boolean)
returns uuid language plpgsql security definer set search_path='' as $$
declare registro uuid;
  nome_limpo text:=btrim(nome);
  cmd jsonb:=jsonb_build_array(campus,alvo,versao_esperada,nome_limpo,idade_minima,idade_maxima,limite_por_ministro,ativo);
begin
  if campus is null or not genesis_private.permite('gestao',campus) then
    raise exception 'Configuração de núcleos indisponível para este campus' using errcode='42501';
  end if;
  if nome_limpo is null or char_length(nome_limpo) not between 1 and 80
    or idade_minima is null or idade_maxima is null or idade_minima not between 0 and 17
    or idade_maxima not between idade_minima and 17 or ativo is null
    or (limite_por_ministro is not null and limite_por_ministro not between 1 and 32767)
    or ((alvo is null)<>(versao_esperada is null)) then
    raise exception 'Confira nome, faixa etária e limite do núcleo' using errcode='22023';
  end if;
  registro:=genesis_private.iniciar('kids_salvar_nucleo',op,cmd);
  if registro is not null then return registro; end if;

  -- Serializa validação de faixas e edição dentro do mesmo campus.
  perform 1 from public.campus c where c.campus_id=campus and c.ativo for update;
  if not found or not genesis_private.permite('gestao',campus) then
    raise exception 'Configuração de núcleos indisponível para este campus' using errcode='42501';
  end if;
  if alvo is not null and not exists(
    select 1 from genesis_private.kids_nucleos n where n.nucleo_id=alvo and n.campus_id=campus
  ) then raise exception 'Núcleo indisponível para este campus' using errcode='42501'; end if;
  if ativo and exists(
    select 1 from genesis_private.kids_nucleos n
    where n.campus_id=campus and n.ativo and n.nucleo_id is distinct from alvo
      and n.idade_minima<=kids_salvar_nucleo.idade_maxima
      and n.idade_maxima>=kids_salvar_nucleo.idade_minima
  ) then raise exception 'A faixa etária coincide com a de outro núcleo ativo' using errcode='23514'; end if;

  if alvo is null then
    insert into genesis_private.kids_nucleos(campus_id,nome,idade_minima,idade_maxima,limite_por_ministro,ativo)
    values(campus,nome_limpo,idade_minima,idade_maxima,limite_por_ministro,ativo) returning nucleo_id into registro;
  else
    update genesis_private.kids_nucleos n
    set nome=nome_limpo,idade_minima=kids_salvar_nucleo.idade_minima,idade_maxima=kids_salvar_nucleo.idade_maxima,
        limite_por_ministro=kids_salvar_nucleo.limite_por_ministro,ativo=kids_salvar_nucleo.ativo,versao=n.versao+1
    where n.nucleo_id=alvo and n.campus_id=campus and n.versao=versao_esperada returning n.nucleo_id into registro;
    if not found then raise exception 'O núcleo foi atualizado. Reabra a configuração.' using errcode='40001'; end if;
  end if;
  perform genesis_private.auditar('kids_salvar_nucleo',op,cmd,'kids_nucleo',registro,campus,null);
  return registro;
end;
$$;

revoke all on function public.kids_nucleos(uuid),
  public.kids_salvar_nucleo(uuid,uuid,uuid,integer,text,integer,integer,integer,boolean)
  from public,anon,authenticated,service_role;
grant execute on function public.kids_nucleos(uuid),
  public.kids_salvar_nucleo(uuid,uuid,uuid,integer,text,integer,integer,integer,boolean) to authenticated;

insert into genesis_private.impactos_processos
  (regra_codigo,processo,alteracao,documento,versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values ('kids-configurar-nucleos','Legacy Kids','Configuração auditada de faixas etárias e limites por ministro, por campus.',
  'Adendo 11 — complemento Legacy Kids','0.5.0-rc.16','0.5.0-rc.17','A designar',date '2026-12-03');
