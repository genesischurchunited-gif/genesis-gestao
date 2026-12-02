# Gênesis | Gestão · Homologação 0.5.0-rc.3

02/12/2026 · [Ambiente de homologação](https://homologacao-0-5.genesis-gestao.pages.dev/)

## Entregas

- O menu lateral usa a altura visível no celular. Com o menu aberto, a lista rola e o fundo da página fica parado. Fechar o menu devolve a rolagem à página na posição anterior.
- A visão geral da United alerta quando há mudanças que precisam de revisão ou estão em revisão. O painel **Revisão de processos** mostra regra, processo, documento, versões, responsável e situação. A gestão United pode indicar o responsável e registrar a conclusão com evidência. O nome informado identifica quem responderá pela revisão. O servidor registra separadamente a conta que efetivamente realizou a operação.
- O registro de impactos continua associado à versão da regra. Para evoluir a detecção, manter os vínculos entre regras, processos e documentos no controle de versão. A validação de uma mudança pode então sugerir os processos afetados. A pessoa responsável confirma a relação e registra a revisão efetiva do documento.

## Testes

| Verificação | Resultado |
| --- | --- |
| Chromium com toque emulado a 390 px | Lista longa, rolagem até o fim do menu, gesto no fundo da página e retomada na posição anterior. Teste em iPhone físico pendente. |
| Navegação a 390, 768 e 1440 px | Gestão e Eixos, campus, rota e largura. |
| Navegador com API simulada | Alerta na visão geral da United, revisão em andamento e conclusão com exibição da evidência. |
| SQL transacional no Supabase de homologação | Restrições de acesso, idempotência, concorrência, evidência obrigatória e auditoria. Contas e registros fictícios revertidos ao fim do teste. |

## Migração e reversão

Aplicada em homologação a migração `20261202173241_revisao_processos.sql`. Para reverter o fluxo, restaurar o código da revisão anterior e executar `supabase/homologacao/reverter-revisao-processos.sql`. Os registros e as evidências são preservados.

## Pendências

- Matriz completa de perfis e delegação, operações sensíveis ainda sem fluxo, autenticador de reserva e recuperação administrativa.
- Cadastro Único e Área Pessoal, Termo de Compromisso, autorização ministerial de menores e transição aos 18 anos.
- Vínculos ministeriais, elegibilidade, exceções, pausas, afastamentos, serviço entre campus e implantação de ministérios, GCs e formações.
- Mapa institucional completo, fluxo de acolhimento com documentos e sugestão automática de impactos.
- Abertura pública e produção dependem da jornada institucional aprovada, aviso oficial de privacidade, verificação de e-mails para destinatários externos e autorização específica.

Esta versão reutiliza a infraestrutura de homologação a R$ 0.
