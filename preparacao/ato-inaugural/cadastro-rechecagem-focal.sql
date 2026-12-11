BEGIN;
DROP TRIGGER preservar_titular ON genesis_private.usuarios;
CREATE TRIGGER preservar_titular AFTER INSERT OR DELETE OR TRUNCATE ON genesis_private.usuarios
FOR EACH STATEMENT EXECUTE FUNCTION pa_v02.rechecar_titular();
-- Comparar a linha final captura inclusive mudanças feitas por triggers BEFORE.
CREATE TRIGGER preservar_titular_update AFTER UPDATE ON genesis_private.usuarios
FOR EACH ROW WHEN (OLD.ativo IS DISTINCT FROM NEW.ativo
    OR OLD.auth_user_id IS DISTINCT FROM NEW.auth_user_id
    OR OLD.usuario_id IS DISTINCT FROM NEW.usuario_id)
EXECUTE FUNCTION pa_v02.rechecar_titular();
COMMIT;
