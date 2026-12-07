# Homologação · A16 Z5 · Alinhamento da rc.47 e Obreiro (0.5.8-rc.48)

Ordem: DIR-A16-Z5-MANUTENCAO-RC47-20261207 (alinhamento) e COMPLEMENTO OBREIRO. Ambiente: Homologa (`parpcubvauslnoxszdis`). Sem dados reais. Produção intocada (DEC-014).

## Migração (homologação)

| Versão | Nome | md5 do comando aplicado |
| --- | --- | --- |
| `20261207203715` | `zeladoria_z5_alinhamento` | `96f058a4375ee1e5b3f8091682cf8ddf` |

Esquema auditado antes. O Obreiro usa o cadastro existente de funções do campus (`campus_responsaveis`, função `obreiro`), que já guarda início, fim, autor e quem encerrou. Não usa `atribuicoes_acesso`, porque ela dá Modo Gestão e perfil administrativo. Nova coluna `zeladoria_manutencoes.manutencao_anterior_id` (reincidência).

## Requisitos e itens da ordem

| Item | Entrega | Situação |
| --- | --- | --- |
| Obreiro · atribuição | Designam e destituem: pastor responsável local, Gestor do campus e Master, cada um no seu escopo. Ninguém designa a si mesmo. Exige 2FA recente e grava auditoria. A pessoa precisa ser Genesiana com vínculo ativo no campus. Vigência com início, fim, autor e encerramento; destituição revoga na hora; histórico permanece. Não infere de título, vínculo ou escala. | 🟢 |
| Obreiro · acesso (A16-01/02) | Em qualquer modo, enquanto a atribuição vigora: consulta o estoque (sem conferência, inventário, histórico nem movimentação) e recebe o alerta de estoque mínimo. | 🟢 |
| Obreiro · manutenção (A16-12) | Vê a manutenção do campus, registra inspeção e recebe os alertas de registro e de preventiva. Não triagem, não encaminha, não programa preventiva. | 🟢 |
| A16-12 | Completo com o Obreiro. | 🟢 |
| A16-13 item 2 · reincidência | Encerrada não reabre. "Registrar reincidência" cria novo registro ligado ao anterior; o anterior não muda. | 🟢 |
| A16-13 item 4 · preventiva após intervalo sem acesso | Uma pendência representativa por série, com o texto "Pendência representativa de N datas vencidas sem registro, de X a Y". A próxima data é futura; a âncora não muda. Avaliação ao abrir a tela até a Central de Alertas. | 🟡 — agendamento depende da Central de Alertas; ocupação na Agenda vem com A16-14. |
| Item 5 · Master | Opera integralmente em qualquer campus (registrar, conduzir, programar, designar Obreiro). | 🟢 |
| Supervisão | Pastor responsável, Gestor e Master consultam; supervisão não conduz. Preservado. | 🟢 |

## Onde clicar

| Perfil | Caminho |
| --- | --- |
| Pastor responsável, Gestor ou Master | Zeladoria → **Obreiros** → Buscar → Designar; Destituir; histórico de designações encerradas |
| Obreiro | Início Genesiano → Zeladoria → Estoque (consulta) e Manutenção (Registrar inspeção; Detalhes) |
| Liderança, Obreiro ou solicitante | Manutenção → Detalhes de uma manutenção encerrada → **Registrar reincidência** |

## Evidências (DEC-012)

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/zeladoria_z5_alinhamento_obreiro.sql`: Genesiano comum, liderança de outro ministério e pastor de outro campus não designam; 2FA exigido (`GENESIS_TOTP_REQUIRED`); autodesignação recusada; pessoa de outro campus recusada e fora da busca; designação idempotente e sem duplicidade; Obreiro no Modo Genesiano vê estoque sem conferência e sem equipe, vê a manutenção do campus, registra inspeção; não conduz, não programa, não designa, nada fora do campus; encerrada não reabre; reincidência só de encerrada, com referência; Gestor destitui, revogação imediata em estoque e manutenção, histórico com encerramento, nova designação; Master de outro campus designa, destitui, registra, conduz e programa; supervisão consulta e não conduz; solicitante só vê as próprias; preventiva com 70 dias sem acesso gera uma pendência com 3 datas vencidas, âncora preservada e próxima data futura; alertas ao Obreiro (registro, preventiva, mínimo) e à liderança, nenhum ao autor; aviso único ao solicitante na conclusão; três períodos e um vigente; sem atribuição administrativa; auditoria; funções fechadas | Integrado no Homologa, dados fictícios, desfeito ao fim | 🟢 TESTE_OK |
| Regressão `zeladoria_z5_manutencao.sql` (rc.47) sobre a nova migração | Integrado, desfeito | 🟢 TESTE_OK. Uma asserção ajustada: para quem não é Obreiro, `materiais` vem como JSON nulo (antes ausente). Sem efeito na tela. |
| Ensaio da reversão (estrutura): remoção das funções do Obreiro, da coluna, das linhas `obreiro` e da restrição; recriação da assinatura de 7 parâmetros | Integrado em transação desfeita | 🟡 parcial — o ensaio usou corpos reduzidos de `registrar` e não recriou `atualizar` e `contexto`. O Homologa foi conferido intacto depois. |
| `tests/zeladoria-z1.mjs` (Z1 a Z5 e Obreiro: aba Obreiros com destituição, busca e designação; reincidência; perfil Obreiro só consulta no estoque e sem triagem; iPhone 13, 320 px, 1440 px) | Simulado | 🟢 |
| Demais suítes | Simulado/estático | 21 🟢 · 1 🔴 já conhecido (`estabilizacao-052`) |
| Regressões integradas Z1 a Z4 | Não reexecutadas; a mudança no estoque é o destinatário do alerta de mínimo, coberto acima | ⚪ |
| Data real de preventiva e duas sessões simultâneas | Não executado; há trava de linha (`skip locked`) e unicidade por data | ⚪ |

## Reversão

- `supabase/homologacao/reverter-zeladoria-z5-alinhamento.sql` (restaura as funções da rc.47 e remove o Obreiro).
- Interface: voltar ao estado da rc.47 (`fba0840`).

## Encaminhamentos

- **Codex:** revisar a migração `20261207203715`, o teste integrado e as abas Obreiros e Manutenção em `public/zeladoria.js`, além do filtro em `public/cadastro-base.js`.
- **Work:** vistoria com contas fictícias: designar e destituir Obreiro como pastor, Gestor e Master; Obreiro no Modo Genesiano (estoque e inspeção); reincidência.
- **Arquitetura:** confirmar o texto da pendência representativa e que o Obreiro vê todas as manutenções do campus (inclusive solicitações de outras lideranças).
- **Instruções operacionais (CI08):** designar e destituir Obreiro (com 2FA); o que o Obreiro vê e faz; registrar reincidência; leitura da pendência representativa da preventiva.
