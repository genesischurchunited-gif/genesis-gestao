-- Delta privado sobre 2745131. Sem exposição por RPC ou alteração de papéis.
BEGIN;
CREATE FUNCTION pa_v02.sessao_master_united() RETURNS boolean
LANGUAGE sql STABLE SECURITY INVOKER SET search_path='' AS $$
    SELECT EXISTS (
        SELECT FROM pa_v02.bound_session() sess
        JOIN pa_v02.titular_vigente titular ON titular.usuario_id = sess.actor
        JOIN pa_v02.state estado ON estado.id AND estado.enabled
        WHERE titular.auth_user_id = auth.uid()
    )
$$;
REVOKE ALL ON FUNCTION pa_v02.sessao_master_united()
    FROM PUBLIC, anon, authenticated, service_role;
COMMIT;
