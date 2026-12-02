-- Adendo de 02/12/2026, seção 29. Cada impacto é vinculado a uma versão da regra.
create table genesis_private.impactos_processos (
  impacto_id uuid primary key default gen_random_uuid(),
  regra_codigo text not null,
  processo text not null,
  alteracao text not null,
  documento text not null,
  versao_anterior text not null,
  nova_versao text not null,
  responsavel_revisao text not null,
  data_alteracao date not null,
  situacao text not null default 'necessita_revisao'
    check (situacao in ('atualizado','necessita_revisao','em_revisao','atualizado_apos_alteracao')),
  revisado_em timestamptz,
  evidencia_revisao text,
  unique (regra_codigo, processo, nova_versao),
  check (
    (situacao in ('atualizado','atualizado_apos_alteracao')) =
    (revisado_em is not null and nullif(btrim(evidencia_revisao),'') is not null)
  )
);
alter table genesis_private.impactos_processos enable row level security;
revoke all on table genesis_private.impactos_processos from public, anon, authenticated, service_role;

insert into genesis_private.impactos_processos (
  regra_codigo, processo, alteracao, documento, versao_anterior, nova_versao,
  responsavel_revisao, data_alteracao
) values
  ('PESSOAS-TOTP','Acolhimento e Cadastro Único','A aprovação de autocadastros passou a exigir segundo fator.',
   'Fluxo de Acolhimento e Integração','0.5.0-rc.1','0.5.0-rc.2','A designar',date '2026-12-02'),
  ('ACESSOS-TOTP','Administração de acessos','Concessão, revogação e consulta de auditoria passaram a exigir segundo fator.',
   'Procedimento de gestão de acessos','0.5.0-rc.1','0.5.0-rc.2','A designar',date '2026-12-02'),
  ('PESSOAS-VINCULO-TOTP','Vida eclesiástica','Transferência entre campus e alteração de situação de terceiros passaram a exigir segundo fator.',
   'Procedimento de movimentação de Genesianos','0.5.0-rc.1','0.5.0-rc.2','A designar',date '2026-12-02'),
  ('MINISTERIOS-IDADES','Serviço ministerial','O catálogo passou a exibir as idades mínimas aprovadas para servir.',
   'O Serviço em Gênesis','0.5.0-rc.1','0.5.0-rc.2','A designar',date '2026-12-02');

create function public.impactos_processos() returns jsonb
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
revoke all on function public.impactos_processos() from public, anon, authenticated, service_role;
grant execute on function public.impactos_processos() to authenticated;
