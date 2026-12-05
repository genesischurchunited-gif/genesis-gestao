-- CDX-03 (revisão Codex de 05/12/2026) · Sequência do Cadastro Base compatível com dados existentes.
-- A migração seguinte (20261205004456, já aplicada em homologação e preservada sem alteração) copia o Instagram do Connect
-- para campus_redes sob uma verificação de URL que o PostgreSQL só rejeita ao avaliar linhas (repetição > 255).
-- Em banco com Instagram preenchido, essa cópia falharia. Este preparo, ordenado antes dela, move os valores para uma
-- tabela de transição; a migração corretiva da rc.7 os valida e grava no Cadastro Base (fonte única, CDX-05).
-- Idempotente: em banco sem valores (como a homologação ao receber este preparo) não altera nada.
create table if not exists genesis_private.migracao_connect_instagram(
  campus_id uuid primary key references public.campus(campus_id),
  instagram text not null,
  atualizado_por uuid not null,
  movido_em timestamptz not null default statement_timestamp()
);
alter table genesis_private.migracao_connect_instagram enable row level security;
revoke all on genesis_private.migracao_connect_instagram from public,anon,authenticated,service_role;

insert into genesis_private.migracao_connect_instagram(campus_id,instagram,atualizado_por)
select p.campus_id,p.instagram,p.atualizado_por from genesis_private.connect_publico p
where p.instagram is not null
on conflict (campus_id) do nothing;

update genesis_private.connect_publico p set instagram=null
where p.instagram is not null and exists(select 1 from genesis_private.migracao_connect_instagram m where m.campus_id=p.campus_id);
