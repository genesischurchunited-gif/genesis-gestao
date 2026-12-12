-- RC78 f5a5420. Pacote inativo para revisão privada.
BEGIN;
PREPARE pa_preflight_auth AS SELECT genesis_private.ator(),genesis_private.sessao_elegivel_para_modo(),genesis_private.modo_genesiano_ativo(),genesis_private.exigir_totp_recente(),auth.uid();
DEALLOCATE pa_preflight_auth;
PREPARE pa_preflight_catalogo AS SELECT id,user_id,not_after FROM auth.sessions LIMIT 0;
DEALLOCATE pa_preflight_catalogo;
-- Candidata estrutural privada e inativa. Aplicação não liberada.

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

CREATE TABLE pa_v02.state (
 id boolean PRIMARY KEY CHECK(id), revision bigint NOT NULL DEFAULT 0,
 enabled boolean NOT NULL DEFAULT false
);
INSERT INTO pa_v02.state(id) VALUES(true);
CREATE VIEW pa_v02.person AS SELECT usuario_id id, ativo active FROM genesis_private.usuarios;
create function pa_v02.bound_session() returns table(actor uuid, session_id uuid)
language plpgsql set search_path='' as $$
begin
 actor:=genesis_private.ator();
 session_id:=genesis_private.sessao_elegivel_para_modo();
 if actor is null or session_id is null or genesis_private.modo_genesiano_ativo() is distinct from false
 or not exists(select 1 from auth.sessions s where s.id=session_id and s.user_id=auth.uid()
  and (s.not_after is null or s.not_after>statement_timestamp()))
 or not exists(select 1 from pa_v02.person p where p.id=actor and p.active)
 then raise exception 'sessão/modo' using errcode='42501'; end if;
 return next;
end $$;
-- Camada privada de leitura e integridade. Requer candidata-estrutural.sql.
-- Sem produtor de prova, seed, concessão ou RPC pública.

CREATE TABLE pa_v02.prova_titular (
    assignment_id uuid PRIMARY KEY REFERENCES pa_v02.assignment,
    pessoa_usuario uuid NOT NULL REFERENCES genesis_private.usuarios(usuario_id),
    sujeito_auth uuid NOT NULL,
    referencia text NOT NULL,
    inicio timestamptz NOT NULL,
    fim timestamptz,
    revogada timestamptz
);
CREATE TABLE pa_v02.controle_titular (
    singleton boolean PRIMARY KEY CHECK (singleton),
    iniciado boolean NOT NULL
);
INSERT INTO pa_v02.controle_titular VALUES (true,false);
REVOKE ALL ON pa_v02.prova_titular, pa_v02.controle_titular FROM PUBLIC, anon, authenticated, service_role;
CREATE VIEW pa_v02.titular_vigente AS
SELECT a.id AS assignment_id, a.person AS usuario_id, u.auth_user_id,
       a.ends AS fim_atribuicao, t.fim AS fim_prova
FROM pa_v02.assignment a
JOIN pa_v02.profile p ON p.id=a.profile AND p.owner_scope=a.scope AND p.kind='master'
JOIN pa_v02.scope s ON s.id=a.scope AND s.kind='united'
JOIN pa_v02.canonical_origin o ON o.assignment_id=a.id
JOIN pa_v02.prova_titular t ON t.assignment_id=a.id AND t.referencia=o.evidence_ref AND t.pessoa_usuario=a.person
JOIN genesis_private.usuarios u ON u.usuario_id=a.person AND u.ativo AND u.auth_user_id=t.sujeito_auth
WHERE a.begins<=statement_timestamp() AND t.inicio<=statement_timestamp()
  AND a.revoked IS NULL AND t.revogada IS NULL
  AND (a.ends IS NULL OR a.ends>statement_timestamp())
  AND (t.fim IS NULL OR t.fim>statement_timestamp());
REVOKE ALL ON pa_v02.titular_vigente FROM PUBLIC, anon, authenticated, service_role;
CREATE FUNCTION pa_v02.rechecar_titular() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE iniciado_antes boolean; possui_duravel boolean;
BEGIN
    -- Uma escrita comum serializa transações concorrentes inclusive em snapshot fixo.
    UPDATE pa_v02.controle_titular SET iniciado=iniciado WHERE singleton
        RETURNING iniciado INTO STRICT iniciado_antes;
    SELECT EXISTS (SELECT FROM pa_v02.titular_vigente
                   WHERE fim_atribuicao IS NULL AND fim_prova IS NULL) INTO possui_duravel;
    IF iniciado_antes AND NOT possui_duravel THEN
        RAISE EXCEPTION 'último titular vigente' USING ERRCODE='23514';
    ELSIF possui_duravel AND NOT iniciado_antes THEN
        UPDATE pa_v02.controle_titular SET iniciado=true WHERE singleton;
    END IF;
    RETURN NULL;
END $$;
REVOKE ALL ON FUNCTION pa_v02.rechecar_titular() FROM PUBLIC, anon, authenticated, service_role;
CREATE TRIGGER preservar_titular AFTER INSERT OR UPDATE OR DELETE OR TRUNCATE ON genesis_private.usuarios
FOR EACH STATEMENT EXECUTE FUNCTION pa_v02.rechecar_titular();
CREATE TRIGGER preservar_titular AFTER INSERT OR UPDATE OR DELETE OR TRUNCATE ON pa_v02.assignment
FOR EACH STATEMENT EXECUTE FUNCTION pa_v02.rechecar_titular();
CREATE TRIGGER preservar_titular AFTER INSERT OR UPDATE OR DELETE OR TRUNCATE ON pa_v02.canonical_origin
FOR EACH STATEMENT EXECUTE FUNCTION pa_v02.rechecar_titular();
CREATE TRIGGER preservar_titular AFTER INSERT OR UPDATE OR DELETE OR TRUNCATE ON pa_v02.prova_titular
FOR EACH STATEMENT EXECUTE FUNCTION pa_v02.rechecar_titular();
CREATE TRIGGER preservar_titular AFTER INSERT OR UPDATE OR DELETE OR TRUNCATE ON pa_v02.profile
FOR EACH STATEMENT EXECUTE FUNCTION pa_v02.rechecar_titular();
CREATE TRIGGER preservar_titular AFTER INSERT OR UPDATE OR DELETE OR TRUNCATE ON pa_v02.scope
FOR EACH STATEMENT EXECUTE FUNCTION pa_v02.rechecar_titular();
-- Predicado privado para contexto de Perfis e pré-condição de operações OP03/04.
-- O autorizador da operação ainda verifica sessão, fator, verbo, alvo e escopo.
CREATE FUNCTION pa_v02.eh_titular_vigente(usuario uuid) RETURNS boolean
LANGUAGE sql STABLE SECURITY INVOKER SET search_path='' AS $$
    SELECT EXISTS(SELECT FROM pa_v02.titular_vigente v WHERE v.usuario_id=usuario)
$$;
REVOKE ALL ON FUNCTION pa_v02.eh_titular_vigente(uuid) FROM PUBLIC, anon, authenticated, service_role;


DROP TRIGGER preservar_titular ON genesis_private.usuarios;
CREATE TRIGGER preservar_titular AFTER INSERT OR DELETE OR TRUNCATE ON genesis_private.usuarios
FOR EACH STATEMENT EXECUTE FUNCTION pa_v02.rechecar_titular();
-- Comparar a linha final captura inclusive mudanças feitas por triggers BEFORE.
CREATE TRIGGER preservar_titular_update AFTER UPDATE ON genesis_private.usuarios
FOR EACH ROW WHEN (OLD.ativo IS DISTINCT FROM NEW.ativo
    OR OLD.auth_user_id IS DISTINCT FROM NEW.auth_user_id
    OR OLD.usuario_id IS DISTINCT FROM NEW.usuario_id)
EXECUTE FUNCTION pa_v02.rechecar_titular();

-- Preparação privada. Requer o núcleo de Perfis, a guarda de sessão e o recibo já instalados.

-- PREPARE resolve funções, colunas e tipos sem executar o ato nem gerar evento.
PREPARE pa_preflight_auditoria(uuid,jsonb) AS
 SELECT genesis_private.auditar('master_inaugural',$1,$2,'assignment',$1,NULL,NULL);
DEALLOCATE pa_preflight_auditoria;
PREPARE pa_preflight_sessao AS SELECT actor, session_id FROM pa_v02.bound_session();
DEALLOCATE pa_preflight_sessao;
PREPARE pa_preflight_revisao AS SELECT revision FROM pa_v02.state WHERE enabled;
DEALLOCATE pa_preflight_revisao;
PREPARE pa_preflight_prova AS SELECT assignment_id FROM pa_v02.prova_titular LIMIT 0;
DEALLOCATE pa_preflight_prova;
create table pa_v02.mandato_inaugural(ato text primary key check(ato='954415a'), operadora uuid not null, titular uuid not null, vence timestamptz not null, inicio timestamptz not null, sessao uuid not null, projeto text not null, evidencia bytea not null, revogado boolean not null, impedido boolean not null);
-- Digest fornecido pela custódia segregada. A instalação não inclui documentos.
create table pa_v02.custodia_inaugural(ato text primary key, digest bytea not null check(octet_length(digest)=32));
create function pa_v02.aplicar_ato_inaugural() returns uuid language plpgsql security definer set search_path='' as $$
declare perfil_master text; escopo_united text; sess record; m pa_v02.mandato_inaugural; rid uuid:=gen_random_uuid(); alvo uuid; revisao bigint;
begin
 select * into strict sess from pa_v02.bound_session();
 perform genesis_private.exigir_totp_recente();
 select * into m from pa_v02.mandato_inaugural where ato='954415a' for update;
 if not found or m.operadora=m.titular or m.operadora is distinct from auth.uid()
 or m.sessao is distinct from sess.session_id or m.projeto<>'parpcubvauslnoxszdis'
 or m.inicio>clock_timestamp() or m.vence<=clock_timestamp() or m.revogado or m.impedido
 or octet_length(m.evidencia)<>32 or not exists (
 select from pa_v02.custodia_inaugural c where c.ato=m.ato and c.digest=sha256(convert_to(
 jsonb_build_array(m.ato,m.projeto,m.operadora,m.titular,m.sessao,extract(epoch from m.inicio),extract(epoch from m.vence),encode(m.evidencia,'hex'))::text,'UTF8')) for share) then raise insufficient_privilege; end if;
 select usuario_id into strict alvo from genesis_private.usuarios where ativo and auth_user_id=m.titular for share;
 if alvo=sess.actor then raise insufficient_privilege; end if;
 select revision into strict revisao from pa_v02.state where enabled for update;
 select referencia_auditoria into rid from pa_v02.recibo_inaugural_homologa where ato=m.ato and operador_auth=m.operadora and beneficiario_auth=m.titular and sessao_operador=m.sessao;
 if found then return rid; end if;
 if exists(select from pa_v02.recibo_inaugural_homologa where ato=m.ato) then raise insufficient_privilege; end if;
 rid:=gen_random_uuid();
 if exists(select from pa_v02.assignment a join pa_v02.profile p on p.id=a.profile join pa_v02.scope s on s.id=a.scope where p.kind='master' and s.kind='united' and a.revoked is null) then raise insufficient_privilege; end if;
 select p.id,s.id into strict perfil_master,escopo_united from pa_v02.profile p
 join pa_v02.scope s on s.id=p.owner_scope where p.kind='master' and s.kind='united';
 insert into pa_v02.assignment(id,person,profile,scope,source,begins) values(rid,alvo,perfil_master,escopo_united,m.ato,statement_timestamp());
 insert into pa_v02.canonical_origin values(rid,m.ato);
 insert into pa_v02.prova_titular values(rid,alvo,m.titular,m.ato,statement_timestamp(),null,null);
 update pa_v02.state set revision=revision+1 where id;
 insert into pa_v02.journal(actor,op,command,justification,before_state,after_state,revision)
 values(sess.actor,rid,jsonb_build_object('ato',m.ato),'Ato inaugural 954415a','{}',jsonb_build_object('assignment',rid),revisao+1);
 insert into pa_v02.recibo_inaugural_homologa(ato,operador_auth,beneficiario_auth,sessao_operador,referencia_auditoria)
 values(m.ato,m.operadora,m.titular,sess.session_id,rid);
perform genesis_private.auditar('master_inaugural',rid,jsonb_build_object('ato',m.ato),'assignment',rid,null,null);
 return rid;
end $$;
revoke all on function pa_v02.aplicar_ato_inaugural() from public;

ALTER TABLE pa_v02.mandato_inaugural ENABLE ROW LEVEL SECURITY;
ALTER TABLE pa_v02.custodia_inaugural ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON pa_v02.mandato_inaugural, pa_v02.custodia_inaugural FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON FUNCTION pa_v02.aplicar_ato_inaugural() FROM PUBLIC, anon, authenticated, service_role;

-- Enquanto inativo, não disputar o lock de controle com o cadastro legado.
CREATE OR REPLACE FUNCTION pa_v02.rechecar_titular() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE iniciado_antes boolean; possui_duravel boolean;
BEGIN
 IF NOT EXISTS (SELECT FROM pa_v02.state WHERE enabled)
    AND NOT EXISTS (SELECT FROM pa_v02.controle_titular WHERE iniciado) THEN RETURN NULL; END IF;
    -- Uma escrita comum serializa transações concorrentes inclusive em snapshot fixo.
    UPDATE pa_v02.controle_titular SET iniciado=iniciado WHERE singleton
        RETURNING iniciado INTO STRICT iniciado_antes;
    SELECT EXISTS (SELECT FROM pa_v02.titular_vigente
                   WHERE fim_atribuicao IS NULL AND fim_prova IS NULL) INTO possui_duravel;
    IF iniciado_antes AND NOT possui_duravel THEN
        RAISE EXCEPTION 'último titular vigente' USING ERRCODE='23514';
    ELSIF possui_duravel AND NOT iniciado_antes THEN
        UPDATE pa_v02.controle_titular SET iniciado=true WHERE singleton;
    END IF;
    RETURN NULL;
END $$;
REVOKE ALL ON ALL TABLES IN SCHEMA pa_v02 FROM PUBLIC, anon, authenticated, service_role;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA pa_v02 FROM PUBLIC, anon, authenticated, service_role;
DO $check$
DECLARE t record; r name;
BEGIN
 FOR t IN SELECT oid::regclass AS rel FROM pg_class WHERE relnamespace='pa_v02'::regnamespace AND relkind='r'
 LOOP EXECUTE format('ALTER TABLE %s ENABLE ROW LEVEL SECURITY',t.rel); END LOOP;
 FOREACH r IN ARRAY ARRAY['anon','authenticated','service_role'] LOOP
 IF has_schema_privilege(r,'pa_v02','USAGE,CREATE') OR EXISTS(
 SELECT FROM pg_class c WHERE c.relnamespace='pa_v02'::regnamespace AND c.relkind IN ('r','v')
 AND has_table_privilege(r,c.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER'))
 OR EXISTS(SELECT FROM pg_proc p WHERE p.pronamespace='pa_v02'::regnamespace AND has_function_privilege(r,p.oid,'EXECUTE'))
 THEN RAISE EXCEPTION 'ACL efetiva inesperada para %',r; END IF;
 END LOOP;
END $check$;
COMMIT;
