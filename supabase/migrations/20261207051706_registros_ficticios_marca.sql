-- DIR-PILOTO-WORSHIP-DADOS-TESTE-E-MIGRACAO-20261206: marca estruturada TESTE/FICTÍCIO.
-- Registro central por tabela e ID (não depende do nome), usado por filtros, pela futura migração seletiva
-- (excluir tudo que estiver aqui e o que dele derivar) e pela marca visível na interface.
-- Não altera tabelas existentes nem regras de acesso. Reversão: drop das funções e da tabela (sem efeito em dados reais).
create table genesis_private.registros_ficticios (
  tabela text not null check (tabela ~ '^[a-z_]+\.[a-z_]+$'),
  registro_id uuid not null,
  cenario text not null check (length(btrim(cenario)) between 3 and 80),
  chave text not null check (length(btrim(chave)) between 1 and 120),
  criado_em timestamptz not null default statement_timestamp(),
  primary key (tabela, registro_id),
  unique (cenario, chave)
);
comment on table genesis_private.registros_ficticios is
  'Marca TESTE/FICTÍCIO: todo registro listado aqui (e seus derivados) é sintético e fica fora da migração seletiva de dados reais.';
alter table genesis_private.registros_ficticios enable row level security;
revoke all on genesis_private.registros_ficticios from public, anon, authenticated;

create function genesis_private.registro_ficticio(tabela text, registro uuid) returns boolean
language sql stable security definer set search_path='' as $$
  select exists(select 1 from genesis_private.registros_ficticios r where r.tabela=$1 and r.registro_id=$2)
$$;
revoke all on function genesis_private.registro_ficticio(text,uuid) from public, anon, authenticated;

-- Marca visível: IDs das fichas fictícias com vínculo ativo no campus. Só IDs (nada pessoal); exige sessão autenticada.
create function public.pessoas_ficticias(campus uuid) returns uuid[]
language sql stable security definer set search_path='' as $$
  select coalesce(array_agg(distinct r.registro_id),'{}'::uuid[])
  from genesis_private.registros_ficticios r
  join genesis_private.vinculos_pessoa_campus v on v.pessoa_id=r.registro_id and v.campus_id=campus and v.fim_em is null
  where r.tabela='public.pessoas' and auth.uid() is not null
$$;
revoke all on function public.pessoas_ficticias(uuid) from public, anon;
grant execute on function public.pessoas_ficticias(uuid) to authenticated;
