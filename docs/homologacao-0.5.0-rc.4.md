# Gênesis | Gestão · Homologação 0.5.0-rc.4

02/12/2026 · [Ambiente de homologação](https://homologacao-0-5.genesis-gestao.pages.dev/)

Em **Configurações → Segurança da conta**, o usuário pode configurar um autenticador de reserva. A interface verifica o autenticador existente antes de cadastrar a reserva. Uma conta com dois fatores verificados recebe a confirmação de que já pode usar a reserva.

O teste em navegador com API simulada verificou o código incorreto, a confirmação do fator existente, a verificação do novo fator e a prevenção de novo cadastro quando a conta já tem dois fatores. Um teste independente contra o Supabase Auth de homologação verificou dois fatores TOTP distintos na mesma conta e autenticou uma nova sessão usando o fator de reserva. A conta fictícia foi removida.

A migração `20261202174148_alerta_autenticador_reserva.sql` registra o impacto dessa alteração no procedimento de segundo fator. Ao reverter a interface, preservar o alerta e os fatores já cadastrados.

Permanecem pendentes o teste de entrega da notificação de segurança por e-mail a destinatário externo, a recuperação administrativa e as operações protegidas cujo fluxo ainda não existe. As demais pendências da rc.3 seguem registradas. A infraestrutura de homologação continua a R$ 0.
