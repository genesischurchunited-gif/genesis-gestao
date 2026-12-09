-- Reversão de 20261209233330_painel_genesianos_serie_cadastro_direto (rc.74): restaura painel_genesianos_serie da rc.73
-- (cadastro direto à parte em sem_data_comprovada). Função só leitura: não altera dados. Permissões preservadas pelo create or replace.
begin;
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
delete from supabase_migrations.schema_migrations where version='20261209233330';
commit;
-- Interface: reverter public/app.js, tests/navegador-estabilizacao.mjs e as referências de versão ao commit da rc.73.
