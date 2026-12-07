# Homologação · A16-14 · Espaços, suspensões e reservas (0.5.8-rc.49)

Ordem: A16-14 (Zeladoria · Ambientes), liberada pela autorização vigente e confirmada pela Sol. Ambiente: Homologa (`parpcubvauslnoxszdis`). Sem dados reais. Produção intocada (DEC-014).

## Migrações (homologação)

| Versão | Nome | md5 do comando aplicado |
| --- | --- | --- |
| `20261207211336` | `zeladoria_a16_14_ambientes` | `47563eafab60a1d2f4f5728ac39473f2` |
| `20261207211912` | `zeladoria_a16_14_titulo_publico` | `962cb1c2f047c93830390e1359c62571` |

Esquema auditado antes. Reutiliza o cadastro de ambientes de Igrejas (`igrejas_espacos`), as reservas da Agenda (`agenda_reservas`) e a mesma trava por campus das reservas. Novas tabelas: `zeladoria_suspensoes` (período, justificativa, autor, liberação com motivo; histórico imutável) e `zeladoria_suspensao_pedidos` (pedidos do Obreiro). Novo tipo de aviso interno `zeladoria_ambiente`. A segunda migração faz a atividade de visibilidade pública mostrar o título na lista de reservas afetadas, como a de visibilidade do campus.

## Requisitos

| Item | Entrega | Situação |
| --- | --- | --- |
| Suspender ambiente | Liderança da Zeladoria (principal e compartilhada) e Master, no Modo Gestão. Justificativa obrigatória (3 a 500), início, fim opcional (sem término), período futuro ou vigente. Recusa suspensão sobreposta no mesmo ambiente. Idempotente pela operação. Auditoria. | 🟢 |
| Bloqueio de reservas | No servidor, por gatilho em `agenda_reservas`: nova reserva do ambiente no período é recusada ("Ambiente suspenso pela Zeladoria neste período…"), inclusive pelo caminho de exceção de conflito e pelo reagendamento (que libera e reinsere a reserva). Fora do período e em outro ambiente, permitido. | 🟢 |
| Reservas existentes | Não são canceladas. Aparecem como remanejamento pendente na suspensão (lista com título; atividade de gestão mostra "Atividade reservada à gestão" a quem não gere a Agenda) e na ocupação da Agenda ("Remanejamento pendente"). | 🟢 |
| Avisos internos | Suspensão: lideranças da Zeladoria, Secretaria do campus (liderança e integrantes), pastor responsável e eixo Administração; responsáveis das reservas e atividades afetadas recebem o aviso de remanejamento. Liberação: os mesmos destinatários. Sem aviso ao autor. | 🟢 |
| Liberar ambiente | Liderança da Zeladoria e Master, com motivo. Mantém o histórico (quem, quando, por quê). Liberação dupla recusada. | 🟢 |
| Obreiro | Consulta os ambientes e as suspensões, solicita suspensão com justificativa e acompanha os próprios pedidos. Não suspende, não libera, não decide. | 🟢 |
| Pedidos | A liderança atende (gera a suspensão, com os mesmos avisos) ou recusa com motivo; o Obreiro recebe aviso da decisão. Decisão dupla recusada. | 🟢 |
| Supervisão | Pastor responsável, eixo Administração e Master consultam suspensões, remanejamentos, pedidos e histórico; supervisão não suspende nem libera. | 🟢 |
| Indicação visual | Zeladoria → Ambientes (situação por ambiente); Igrejas → Espaços ("Suspenso pela Zeladoria"); Agenda → Ocupação dos espaços (aviso da suspensão e reservas marcadas) e formulário de reserva ("suspenso pela Zeladoria agora"). | 🟢 |
| Isolamento de campus | Liderança de outro campus não suspende; ambiente de outro campus recusado. | 🟢 |

## Onde clicar

| Perfil | Caminho |
| --- | --- |
| Liderança da Zeladoria ou Master (Modo Gestão) | Zeladoria → **Ambientes** → Suspender ambiente; Detalhes → Reservas a remanejar → Liberar ambiente; Pedidos → Decidir |
| Obreiro | Zeladoria → Ambientes → Solicitar suspensão; Meus pedidos de suspensão |
| Pastor responsável ou eixo Administração | Zeladoria → Ambientes (consulta) |
| Secretaria e Gestor do campus | Agenda → Ocupação dos espaços; Igrejas → Espaços |

## Evidências (DEC-012)

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/zeladoria_a16_14_ambientes.sql`: Genesiano sem perfil e sem pedido; Obreiro não suspende, não decide, ambiente de outro campus recusado, dois pedidos (um sem término), vê só os próprios; liderança: justificativa curta, período vazio e passado recusados, outro campus recusado, suspensão idempotente, sobreposição recusada, indicação "suspenso", duas reservas identificadas, título visível e confidencialidade da atividade de gestão; recusa sem motivo bloqueada, pedido atendido e recusado, decisão dupla recusada; liderança de outro campus recusada; supervisão consulta e não libera; Master suspende em outro campus; Agenda indica suspensão e marca as reservas; liberação sem motivo e dupla recusadas; histórico com motivo; gatilho recusa reserva no período, aceita fora dele e no ambiente liberado; nada cancelado; avisos (pastor, Secretaria, responsável da atividade, liberação, pedido à liderança, decisões ao Obreiro, pedido atendido como suspensão), nenhum ao autor nem ao Genesiano; histórico imutável (alterar e apagar recusados); auditoria; funções e tabela fechadas | Integrado no Homologa, dados fictícios, desfeito ao fim | 🟢 TESTE_OK |
| Ensaio da reversão `supabase/homologacao/reverter-zeladoria-a16-14.sql` (script completo) | Integrado em transação desfeita | 🟢 — tabelas, funções, gatilhos e registros das migrações removidos; `agenda_espacos` sem suspensões. Homologa conferido intacto depois. |
| `tests/zeladoria-z1.mjs` (aba Ambientes: situação, remanejamentos, detalhes, liberar, suspender, decidir pedido, histórico; Obreiro solicita e não determina; iPhone 13, 320 px, 1440 px) | Simulado | 🟢 |
| Demais suítes | Simulado/estático | 21 🟢 · 1 🔴 já conhecido (`estabilizacao-052`) |
| Indicação na Agenda e em Igrejas → Espaços na tela real | Coberta no servidor pelo teste integrado; sem teste de navegador próprio | ⚪ |
| Reserva pela tela da Agenda num ambiente suspenso (mensagem ao usuário) | Gatilho testado; fluxo de tela não executado | ⚪ |
| Concorrência (suspensão e reserva simultâneas) | Não executado; ambas usam a mesma trava por campus | ⚪ |

## Decisões de implementação para a Arquitetura

1. A suspensão bloqueia novas reservas sem exceção (inclusive para quem tem autoridade de exceção de conflito).
2. Reagendar uma atividade afetada para dentro do período suspenso é recusado; para fora, permitido.
3. Avisos: Gestor e Master não recebem aviso automático (consultam na Zeladoria e na Agenda).
4. Suspensão sem data de término fica vigente até a liberação.

## Reversão

- `supabase/homologacao/reverter-zeladoria-a16-14.sql` (remove avisos `zeladoria_ambiente`, funções, gatilhos e tabelas; devolve `agenda_espacos` à versão 0.5.0; apaga os registros das duas migrações).
- Interface: voltar ao estado da rc.48 (`dc6b743`).

## Encaminhamentos

- **Codex:** revisar as migrações `20261207211336` e `20261207211912`, o gatilho em `agenda_reservas`, o teste integrado, a aba Ambientes (`public/zeladoria.js`) e as indicações em `public/agenda.js` e `public/app.js`.
- **Work:** vistoria com contas fictícias: suspender e liberar como liderança e Master; Obreiro solicita; liderança atende e recusa; tentar reservar ambiente suspenso pela Agenda; conferir avisos da Secretaria e do pastor responsável.
- **Arquitetura:** confirmar as quatro decisões acima.
- **Instruções operacionais (CI08):** suspender e liberar ambiente; ler "Reservas a remanejar" e remanejar na Agenda; Obreiro solicitar suspensão; decidir pedido; entender "Suspenso pela Zeladoria" em Espaços e na Agenda.
