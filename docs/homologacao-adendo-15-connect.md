# Adendo 15 · Connect interno em homologação

Candidata `0.5.8-rc.1`. Frente Codex, branch `codex/adendo-15-connect`. Base de produção 0.5.6. A frente de segurança e documentação da 0.5.7 permanece com Claude no PR 5.

| Requisito | Escopo exercitado |
| --- | --- |
| A15-01 e A15-21 | Seis eixos em uma linha com rolagem própria no celular. O resumo do processo exibido no Mapa é vertical. O PDF do organograma conserva A4 paisagem e o catálogo com seis eixos e 24 componentes. |
| A15-03 a A15-05 | Cadastro inicial interno, sem criar conta ou Cadastro Único. Registra canal, autor, hora e primeira visita. Retorno com mesmos dados de identificação no campus preserva o contato e registra novo acolhimento. |
| A15-06 a A15-08 | Equipe com líder, auxiliar e integrantes; atribuição em lote, histórico, consulta nominal limitada, registro de contato, prorrogação, encerramento e reabertura. Painel calcula pendências a partir de marcações do servidor. |
| A15-22 | Tabelas privadas com RLS, RPCs autenticadas, escopo por campus e atribuição, operação idempotente, controle de versão e auditoria. |

O teste de SQL em homologação, com dados fictícios e rollback, exercitou idempotência, retorno, redistribuição, fechamento, reabertura, Modo Genesiano e isolamento entre pessoas e campi. A suíte de navegador em Chromium com respostas controladas exercitou cadastro e histórico a 390 px, rolagem do organograma, PDF e regressões de autenticação, Agenda, Comunicação e Cadastro Único.

Migração de homologação: `20261204202802_adendo15_connect_interno.sql`. Banco de produção e seus ativos não foram alterados. Infraestrutura e custo adicional permanecem em R$ 0.

## Escopo ainda em aberto

Cadastro público com QR, aviso validado e verificação de identidade. Entrada por pastor ou presbítero sem designação Connect, celebração associada ao acolhimento, passagem para Cadastro Único na interface, atribuições pastorais, Café, encaminhamentos e notificações, biblioteca e indicadores completos. A contagem que leva a encerramento automático, as equivalências curriculares, os critérios de concessão das medalhas e as redes por campus seguem os pontos residuais do adendo. Cursos, Trilha, Gabinete, Batismo, Jornada individual e elegibilidade ainda requerem implementação e testes.

## Reversão e continuidade

Retirar a candidata do Cloudflare restaura a experiência anterior. Manter as tabelas e o histórico no Supabase. Se for necessário desabilitar o Connect no servidor, revogar a execução das RPCs do módulo por uma migração corretiva. Não excluir contatos, designações ou auditoria no rollback. Próxima etapa: encaminhamentos e equipe pastoral, em paralelo à validação do formulário externo dentro da mesma frente.
