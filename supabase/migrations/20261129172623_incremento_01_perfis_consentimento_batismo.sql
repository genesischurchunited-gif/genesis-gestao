-- Incremento 01: catálogo funcional e estruturas restritas de vida eclesiástica.
-- Não substitui tabelas, funções, RLS ou concessões preexistentes.
do $$
begin
  if (select count(*) from public.campus) <> 4 or
     (select count(*) from public.eixos) <> 6 or
     (select count(*) from public.componentes_institucionais) <> 24 then
    raise exception 'Catálogo institucional divergente: interromper migração';
  end if;
  if not exists (select 1 from public.campus where codigo='buenos_aires' and pais='AR' and nome='Gênesis Buenos Aires') then
    raise exception 'Campus Argentina não corresponde à referência auditada';
  end if;
end $$;

update public.campus set nome='Gênesis Argentina' where codigo='buenos_aires' and pais='AR';
-- Código e UUID legados preservados para não quebrar referências.

create table genesis_private.perfis_funcionais (
  codigo text primary key check (codigo ~ '^[a-z][a-z_]*$'),
  nome text not null unique check (btrim(nome)<>''),
  ordem smallint not null unique check (ordem between 1 and 10)
);
comment on table genesis_private.perfis_funcionais is 'Catálogo dos dez perfis funcionais do rascunho v1; não concede privilégios e não substitui atribuicoes_acesso.';
insert into genesis_private.perfis_funcionais (codigo,nome,ordem) values
('administrador_global','Administrador Global',1),
('administrador_campus','Administrador de Campus',2),
('gestor_pastoral','Gestor Pastoral',3),
('lider_eixo','Líder de Eixo',4),
('lider_ministerio','Líder de Ministério',5),
('lider_gc','Líder de GC',6),
('operador','Operador (liderado)',7),
('visualizador','Visualizador',8),
('auditor','Auditor',9),
('participante','Participante',10);

create table genesis_private.termos_lgpd (
  termo_id uuid primary key default gen_random_uuid(),
  versao text not null check (btrim(versao)<>''),
  idioma text not null check (idioma in ('pt','es','en')),
  conteudo text not null check (btrim(conteudo)<>''),
  publicado_em timestamptz,
  criado_em timestamptz not null default now(),
  unique (versao,idioma),
  check (publicado_em is null or publicado_em>=criado_em)
);
comment on table genesis_private.termos_lgpd is 'Versões dos termos de consentimento. Nenhum termo institucional aprovado é presumido ou publicado nesta migração.';

create table genesis_private.aceites_lgpd (
  aceite_id uuid primary key default gen_random_uuid(),
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  termo_id uuid not null references genesis_private.termos_lgpd(termo_id),
  aceito_por_pessoa_id uuid not null references public.pessoas(pessoa_id),
  qualidade_aceitante text not null check (qualidade_aceitante in ('propria_pessoa','responsavel_legal')),
  forma text not null check (forma in ('digital','papel')),
  aceito_em timestamptz not null,
  registrado_em timestamptz not null default now(),
  registrado_por_usuario_id uuid not null references genesis_private.usuarios(usuario_id),
  revogado_em timestamptz,
  revogado_por_pessoa_id uuid references public.pessoas(pessoa_id),
  check ((qualidade_aceitante='propria_pessoa' and aceito_por_pessoa_id=pessoa_id) or
         (qualidade_aceitante='responsavel_legal' and aceito_por_pessoa_id<>pessoa_id)),
  check (aceito_em<=registrado_em),
  check ((revogado_em is null)=(revogado_por_pessoa_id is null)),
  check (revogado_em is null or revogado_em>=aceito_em)
);
create index aceites_lgpd_pessoa_idx on genesis_private.aceites_lgpd(pessoa_id,aceito_em desc);
create index aceites_lgpd_termo_idx on genesis_private.aceites_lgpd(termo_id);
create index aceites_lgpd_aceitante_idx on genesis_private.aceites_lgpd(aceito_por_pessoa_id);
create index aceites_lgpd_registrador_idx on genesis_private.aceites_lgpd(registrado_por_usuario_id);
create index aceites_lgpd_revogador_idx on genesis_private.aceites_lgpd(revogado_por_pessoa_id);
comment on table genesis_private.aceites_lgpd is 'Registro de consentimento e revogação; validação de responsável legal e publicação do termo exigem operações futuras autorizadas.';

create table genesis_private.batismos (
  batismo_id uuid primary key default gen_random_uuid(),
  pessoa_id uuid not null references public.pessoas(pessoa_id),
  data_batismo date not null,
  igreja text not null check (btrim(igreja)<>''),
  forma text not null check (forma in ('imersao','aspersao')),
  reconhecido_por_usuario_id uuid not null references genesis_private.usuarios(usuario_id),
  reconhecido_em timestamptz not null default now(),
  campus_contexto_id uuid references public.campus(campus_id),
  check (data_batismo <= (reconhecido_em at time zone 'UTC')::date)
);
create index batismos_pessoa_idx on genesis_private.batismos(pessoa_id);
create index batismos_reconhecedor_idx on genesis_private.batismos(reconhecido_por_usuario_id);
create index batismos_campus_idx on genesis_private.batismos(campus_contexto_id);
comment on table genesis_private.batismos is 'Registros reconhecidos pela igreja. Não altera situação eclesiástica automaticamente nesta etapa.';

alter table genesis_private.perfis_funcionais enable row level security;
alter table genesis_private.termos_lgpd enable row level security;
alter table genesis_private.aceites_lgpd enable row level security;
alter table genesis_private.batismos enable row level security;
revoke all on table genesis_private.perfis_funcionais, genesis_private.termos_lgpd,
  genesis_private.aceites_lgpd, genesis_private.batismos from public, anon, authenticated, service_role;
-- Nenhuma política de cliente: acesso negado por padrão até implementação de RPCs auditadas.
;
