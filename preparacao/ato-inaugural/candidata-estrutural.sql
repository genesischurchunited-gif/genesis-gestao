-- Candidata estrutural privada e inativa. Aplicação não liberada.
BEGIN;
CREATE SCHEMA pa_v02;
REVOKE ALL ON SCHEMA pa_v02 FROM PUBLIC, anon, authenticated, service_role;
create table pa_v02.scope (
 id text primary key, kind text not null check(kind in ('united','campus','component')),
 campus uuid references public.campus(campus_id), component uuid references public.componentes_institucionais(componente_id),
 check ((kind='united' and campus is null and component is null) or
        (kind='campus' and campus is not null and component is null) or
        (kind='component' and campus is not null and component is not null))
);

create table pa_v02.profile (
 id text primary key, kind text not null check(kind in ('master','gestor','consulta','delegable','ministerial','legacy')),
 owner_scope text not null references pa_v02.scope, version bigint not null default 1
);

create table pa_v02.assignment (
 id uuid primary key, person uuid not null references genesis_private.usuarios(usuario_id), profile text not null references pa_v02.profile,
 scope text not null references pa_v02.scope, source text not null check(length(trim(source))>0),
 begins timestamptz not null, ends timestamptz, revoked timestamptz,
 check(ends is null or ends>begins)
);

create table pa_v02.journal (
 actor uuid not null references genesis_private.usuarios(usuario_id), op uuid not null, command jsonb not null,
 justification text not null, before_state jsonb not null, after_state jsonb not null,
 revision bigint not null, at timestamptz not null default clock_timestamp(),
 primary key(actor,op)
);

create table pa_v02.canonical_origin (
 assignment_id uuid primary key references pa_v02.assignment(id),
 evidence_ref text not null check (length(trim(evidence_ref)) > 0)
);
-- Componente privado de integridade. A integração futura deve derivar os campos
-- de fontes autenticadas e persistir o recibo na mesma transação da atribuição.
-- Este componente não emite, verifica nem consome atestados e não concede cargo.
CREATE TABLE pa_v02.recibo_inaugural_homologa (
    ato text PRIMARY KEY CHECK (ato = '954415a'),
    operador_auth uuid NOT NULL,
    beneficiario_auth uuid NOT NULL,
    sessao_operador uuid NOT NULL,
    referencia_auditoria uuid NOT NULL UNIQUE,
    registrado_em timestamptz NOT NULL DEFAULT transaction_timestamp(),
    CHECK (operador_auth <> beneficiario_auth)
);
REVOKE ALL ON pa_v02.recibo_inaugural_homologa FROM PUBLIC;

ALTER TABLE pa_v02.scope ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON pa_v02.scope FROM PUBLIC, anon, authenticated, service_role;
ALTER TABLE pa_v02.profile ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON pa_v02.profile FROM PUBLIC, anon, authenticated, service_role;
ALTER TABLE pa_v02.assignment ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON pa_v02.assignment FROM PUBLIC, anon, authenticated, service_role;
ALTER TABLE pa_v02.journal ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON pa_v02.journal FROM PUBLIC, anon, authenticated, service_role;
ALTER TABLE pa_v02.canonical_origin ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON pa_v02.canonical_origin FROM PUBLIC, anon, authenticated, service_role;
ALTER TABLE pa_v02.recibo_inaugural_homologa ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON pa_v02.recibo_inaugural_homologa FROM PUBLIC, anon, authenticated, service_role;
COMMIT;
