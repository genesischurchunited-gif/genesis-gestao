-- Retirar somente o caminho inaugural após a concessão confirmada.
BEGIN;
DO $check$
BEGIN
 IF NOT EXISTS(SELECT FROM pa_v02.recibo_inaugural_homologa r
 JOIN pa_v02.titular_vigente v ON v.assignment_id=r.referencia_auditoria AND v.auth_user_id=r.beneficiario_auth
 JOIN pa_v02.journal j ON j.op=v.assignment_id
 JOIN genesis_private.eventos_auditoria e ON e.operacao_id=j.op AND e.ator_usuario_id=j.actor
 WHERE r.ato='954415a' AND e.registro_id=v.assignment_id AND e.acao='master_inaugural')
 THEN RAISE EXCEPTION 'Recibo, titularidade e auditoria ainda não conciliados'; END IF;
END $check$;
DROP FUNCTION public.confirmar_ato_954415a() RESTRICT;
REVOKE ALL ON FUNCTION pa_v02.aplicar_ato_inaugural() FROM PUBLIC,authenticated,anon,service_role;
COMMIT;
