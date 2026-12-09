-- DIR-PAINEL-GENESIANOS-SERIE-MENSAL-20261209 e DIR-PAINEL-GENESIANOS-CARDS-FILTROS-20261209 · A04 §15.
-- (1) Série mensal: Genesianos ativos no fechamento do mês e novos Genesianos ingressantes, a partir do histórico persistido
--     de situação eclesiástica e de vínculos com campus. Sem reconstrução de dados; mês fora da cobertura = indisponível (null).
-- (2) Relação filtrada: identificadores das pessoas de cada um dos seis indicadores, com os mesmos critérios de painel_genesianos.
-- Mesma competência do painel e da Relação (permite('gestao', campus)). Nenhuma permissão nova.

create or replace function public.painel_genesianos_serie(campus_alvo uuid)
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare fuso text; agora timestamptz:=statement_timestamp(); inicio timestamptz;
begin
  if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then
    raise exception 'Painel indisponível para este campus' using errcode='42501';
  end if;
  select c.fuso_iana into strict fuso from public.campus c where c.campus_id=campus_alvo;
  -- Cobertura: primeiro registro de situação persistido no sistema. Antes dele não há fonte (indisponível, nunca zero).
  select min(h.registrada_em) into inicio from genesis_private.historico_situacao_eclesiastica h;
  return (
    with m as (
      select g::date mes, g at time zone fuso abre,
        least((g+interval '1 month') at time zone fuso, agora) corte,
        (g+interval '1 month') at time zone fuso > agora parcial
      from generate_series(date_trunc('month',agora at time zone fuso)-interval '11 months',
        date_trunc('month',agora at time zone fuso),interval '1 month') g
    ), primeiro as (
      -- Primeiro registro Genesiano de cada pessoa (qualquer campus): reativação e transferência não são novo ingresso.
      select distinct on (h.pessoa_id) h.pessoa_id,h.registrada_em,h.sequencia
      from genesis_private.historico_situacao_eclesiastica h
      where h.situacao_codigo in ('genesiano','genesiano_membro')
      order by h.pessoa_id,h.sequencia
    )
    select jsonb_build_object('cobertura_inicio',inicio,'referencia',agora,'fuso',fuso,'meses',jsonb_agg(jsonb_build_object(
      'mes',to_char(m.mes,'YYYY-MM'),'parcial',m.parcial,'disponivel',d.ok,'cobertura_parcial',d.ok and m.abre<inicio,
      -- Estoque no fechamento: vínculo ativo no campus e última situação registrada até o corte (mesmo conceito do painel).
      'ativos',case when d.ok then (
        select count(distinct v.pessoa_id) from genesis_private.vinculos_pessoa_campus v
        where v.campus_id=campus_alvo and v.inicio_em<=m.corte
          and (v.fim_em is null or (not m.parcial and v.fim_em>m.corte))
          and (select h.situacao_codigo from genesis_private.historico_situacao_eclesiastica h
               where h.pessoa_id=v.pessoa_id and h.registrada_em<=m.corte order by h.sequencia desc limit 1)
              in ('genesiano','genesiano_membro')) end,
      -- Ingresso comprovado: passagem registrada para Genesiano depois de situação anterior persistida.
      'novos',case when d.ok then (
        select count(*) from primeiro f where f.sequencia>1 and f.registrada_em>=m.abre and f.registrada_em<m.corte
          and exists(select 1 from genesis_private.vinculos_pessoa_campus v where v.pessoa_id=f.pessoa_id and v.campus_id=campus_alvo
            and v.inicio_em<m.corte and (v.fim_em is null or v.fim_em>f.registrada_em))) end,
      -- Cadastrados já como Genesianos: data de ingresso não comprovada (pode ser legado). Exibido à parte, nunca somado.
      'sem_data_comprovada',case when d.ok then (
        select count(*) from primeiro f where f.sequencia=1 and f.registrada_em>=m.abre and f.registrada_em<m.corte
          and exists(select 1 from genesis_private.vinculos_pessoa_campus v where v.pessoa_id=f.pessoa_id and v.campus_id=campus_alvo
            and v.inicio_em<m.corte and (v.fim_em is null or v.fim_em>f.registrada_em))) end
    ) order by m.mes))
    from m cross join lateral (select inicio is not null and m.corte>=inicio as ok) d
  );
end $function$;

create or replace function public.painel_genesianos_relacao(campus_alvo uuid, indicador text)
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare hoje date;
begin
  if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then
    raise exception 'Relação indisponível para este campus' using errcode='42501';
  end if;
  if indicador is null or indicador not in ('ativos','batizados','menores','ficha','email','escolaridade') then
    raise exception 'Indicador inválido' using errcode='22023';
  end if;
  select (statement_timestamp() at time zone c.fuso_iana)::date into strict hoje from public.campus c where c.campus_id=campus_alvo;
  -- Mesmos critérios de painel_genesianos (universo, campus e deduplicação por pessoa).
  return coalesce((
    select jsonb_agg(p.pessoa_id order by p.nome,p.pessoa_id)
    from public.listar_pessoas_campus(campus_alvo) p
    left join genesis_private.cadastro_pessoal d on d.pessoa_id=p.pessoa_id
    where p.situacao in ('genesiano','genesiano_membro') and case indicador
      when 'ativos' then true
      when 'batizados' then p.situacao='genesiano_membro'
      when 'menores' then d.nascimento>hoje-interval '18 years' and d.responsavel_pessoa_id is not null
      when 'ficha' then d.nascimento is null
      when 'email' then d.nascimento is not null and nullif(btrim(d.email_contato),'') is null
      when 'escolaridade' then d.nascimento is not null and nullif(btrim(d.escolaridade),'') is null
    end
  ),'[]'::jsonb);
end $function$;

revoke all on function public.painel_genesianos_serie(uuid) from public, anon;
revoke all on function public.painel_genesianos_relacao(uuid,text) from public, anon;
grant execute on function public.painel_genesianos_serie(uuid) to authenticated;
grant execute on function public.painel_genesianos_relacao(uuid,text) to authenticated;
