-- Reversão completa somente enquanto não houver uso.
BEGIN;
LOCK TABLE genesis_private.usuarios IN SHARE ROW EXCLUSIVE MODE;
DO $check$
DECLARE t record; usada boolean;
BEGIN
 FOR t IN SELECT c.oid::regclass rel FROM pg_class c WHERE relnamespace='pa_v02'::regnamespace AND relkind='r' ORDER BY oid
 LOOP EXECUTE format('LOCK TABLE %s IN ACCESS EXCLUSIVE MODE',t.rel); END LOOP;
 IF (SELECT count(*) FROM pa_v02.state)<>1 OR EXISTS(SELECT FROM pa_v02.state WHERE enabled OR revision<>0)
 OR (SELECT count(*) FROM pa_v02.controle_titular)<>1 OR EXISTS(SELECT FROM pa_v02.controle_titular WHERE iniciado)
 THEN RAISE EXCEPTION 'estado divergente ou já utilizado'; END IF;
 FOR t IN SELECT oid::regclass rel FROM pg_class WHERE relnamespace='pa_v02'::regnamespace AND relkind='r' AND relname NOT IN ('state','controle_titular')
 LOOP EXECUTE format('SELECT EXISTS(SELECT FROM %s)',t.rel) INTO usada;
 IF usada THEN RAISE EXCEPTION 'reversão recusada: registros em %',t.rel; END IF; END LOOP;
END $check$;
DROP TRIGGER preservar_titular_update ON genesis_private.usuarios;
DROP TRIGGER preservar_titular ON genesis_private.usuarios;
DROP FUNCTION pa_v02.aplicar_ato_inaugural(),pa_v02.eh_titular_vigente(uuid),pa_v02.bound_session() RESTRICT;
DROP VIEW pa_v02.titular_vigente,pa_v02.person RESTRICT;
DROP TABLE pa_v02.mandato_inaugural,pa_v02.custodia_inaugural,pa_v02.recibo_inaugural_homologa,pa_v02.journal,pa_v02.prova_titular,pa_v02.canonical_origin RESTRICT;
DROP TABLE pa_v02.assignment RESTRICT;
DROP TABLE pa_v02.profile RESTRICT;
DROP TABLE pa_v02.scope,pa_v02.state,pa_v02.controle_titular RESTRICT;
DROP FUNCTION pa_v02.rechecar_titular() RESTRICT;
DROP SCHEMA pa_v02 RESTRICT;
COMMIT;
