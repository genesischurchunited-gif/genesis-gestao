insert into genesis_private.impactos_processos (
  regra_codigo, processo, alteracao, documento, versao_anterior, nova_versao,
  responsavel_revisao, data_alteracao
) values (
  'AUTH-TOTP-RESERVA', 'Segurança da conta',
  'A área pessoal passou a permitir a configuração de um autenticador de reserva.',
  'Procedimento de configuração e recuperação do segundo fator',
  '0.5.0-rc.3', '0.5.0-rc.4', 'A designar', date '2026-12-02'
);
