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
