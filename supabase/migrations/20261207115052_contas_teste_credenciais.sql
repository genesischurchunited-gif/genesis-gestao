-- DIR-WORSHIP-DESBLOQUEIO-PILOTO-20261207, item 3 · contas temporárias de teste do Homologa. Somente homologação.
-- Canal seguro escolhido pelo diretor: as senhas são geradas no banco e ficam só nesta tabela privada (RLS, sem privilégios para
-- anon/authenticated), lida pelo dono no SQL Editor do painel. Nunca no GitHub, na Central ou no chat. Cada linha e a conta
-- correspondente ficam marcadas em registros_ficticios e são removidas pela exclusão seletiva.
create table genesis_private.contas_teste_credenciais (
  auth_user_id uuid primary key references auth.users(id) on delete cascade,
  email text not null unique,
  papel_teste text not null check (char_length(papel_teste) between 3 and 120),
  senha text not null,
  criado_em timestamptz not null default statement_timestamp()
);
comment on table genesis_private.contas_teste_credenciais is 'Credenciais de contas TEMPORÁRIAS DE TESTE do Homologa. Ler só pelo painel; nunca copiar para Git, Central ou chat. Apagar com as contas.';
alter table genesis_private.contas_teste_credenciais enable row level security;
revoke all on genesis_private.contas_teste_credenciais from public, anon, authenticated;
