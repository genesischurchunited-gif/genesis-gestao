-- Camada privada de leitura e integridade. Requer candidata-estrutural.sql.
-- Sem produtor de prova, seed, concessão ou RPC pública.
BEGIN;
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
COMMIT;
