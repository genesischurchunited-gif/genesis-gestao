-- Reverte a interface de revisão, preservando os registros e as evidências.
begin;
drop function if exists public.registrar_revisao_processo(uuid, uuid, integer, text, boolean, text);
create or replace function public.impactos_processos() returns jsonb
language sql stable security definer set search_path = ''
as $$
  select coalesce(jsonb_agg(to_jsonb(i) order by i.data_alteracao desc, i.processo), '[]'::jsonb)
  from (
    select regra_codigo, processo, alteracao, documento, versao_anterior, nova_versao,
      responsavel_revisao, data_alteracao, situacao, revisado_em
    from genesis_private.impactos_processos
    where genesis_private.permite('gestao',null)
    order by data_alteracao desc, processo
    limit 100
  ) i
$$;
commit;
