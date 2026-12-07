# Homologação · A16 Z5 · Zeladoria: inspeções, solicitações e manutenção preventiva (0.5.8-rc.47)

Ordem: DIR-DELIBERACOES-MENORES-ZELADORIA-ALERTAS-20261206 item 4 (A16 incremental). Ambiente: Homologa (`parpcubvauslnoxszdis`). Sem dados reais. Produção intocada.

## Migração (homologação)

| Versão | Nome | md5 do comando aplicado |
| --- | --- | --- |
| `20261207200536` | `zeladoria_z5_manutencao` | `fe17c7d4e2addf703aa6fba1fe830e9f` |

Esquema auditado antes: não havia manutenção no banco. Reaproveita `igrejas_espacos` (ambientes), `alertas_internos`, `iniciar` (idempotência) e `auditar`. Novas tabelas: `zeladoria_manutencoes`, `zeladoria_manutencao_eventos` (histórico imutável), `zeladoria_preventivas`.

## Requisitos

| Requisito | Entrega | Situação |
| --- | --- | --- |
| A16-12 Inspeções e solicitações | Liderança da Zeladoria e Master registram **inspeção**. Lideranças vigentes dos demais ministérios do campus registram **solicitação** e acompanham só as próprias (A10 §20). Ambiente cadastrado ou Templo, equipamento opcional, descrição objetiva, prioridade Normal, Urgente ou Crítica. Alerta à liderança da Zeladoria (sem alerta a quem registrou). Supervisão (pastor responsável, eixo Administração, Gestor, Master) consulta. Triagem, reclassificação e encaminhamento só pela liderança ou Master. Registro não equivale a aprovação financeira. | 🟡 — Obreiro não tem identificação no banco (dependência já registrada). O restante está 🟢. |
| A16-13 Fluxo e preventiva | Situações Pendente, Encaminhada, Em execução, Concluída e Cancelada. Cada mudança grava situação, prioridade, responsável, descrição, autor e data, em histórico permanente. Encaminhar exige responsável; concluir e cancelar exigem descrição, encerram e avisam o solicitante. Encerrada não reabre. Preventiva: serviço, ambiente, recorrência mensal, trimestral, semestral ou anual e primeira data. Na data, gera uma manutenção pendente e um alerta à liderança, uma vez por data; a série é ancorada na data inicial (sem deslizar no fim do mês). Sem fotos. | 🟡 — alerta avaliado ao abrir a tela (agendamento com a Central de Alertas); ocupação do ambiente na Agenda virá com A16-14. |

**Pontos para a Arquitetura confirmar:**

1. Manutenção concluída ou cancelada não reabre; um novo problema gera novo registro.
2. A comunicação ao solicitante ocorre no encerramento (concluída ou cancelada). As demais etapas ficam visíveis em "Minhas solicitações".
3. A preventiva vencida gera uma manutenção pendente (além do alerta), para entrar no fluxo e no indicador. Datas perdidas não geram registros retroativos: a série vai para a próxima data futura.
4. Liderança de outro ministério usa o Modo Gestão, como a liderança da Zeladoria.

## Onde clicar

| Perfil | Caminho |
| --- | --- |
| Liderança da Zeladoria ou Master | Zeladoria → **Manutenção** → Registrar inspeção; Detalhes → Atualizar (situação, prioridade, responsável, descrição) |
| Liderança da Zeladoria ou Master | Manutenção → Manutenção preventiva → Programar recorrência; Editar; Encerrar |
| Liderança de outro ministério | Zeladoria (Modo Gestão) → Solicitar manutenção à Zeladoria; Minhas solicitações → Detalhes |
| Supervisão e Gestor | Zeladoria → Manutenção (consulta) |

## Evidências (DEC-012)

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/zeladoria_z5_manutencao.sql`: série mensal ancorada no fim do mês; solicitante sem estoque; ambiente de outro campus, prioridade inválida e problema curto recusados; registro idempotente; solicitante não conduz nem programa; Genesiano sem liderança e liderança de outro campus barrados; inspeção crítica; encaminhar sem responsável recusado; atualização vazia recusada; concluir sem resolução recusado; encerrada não reabre; cancelamento; preventiva do dia gera uma manutenção e um alerta mesmo com duas aberturas; data passada vai para a próxima data futura sem retroativo; edição e encerramento da recorrência; solicitante vê só a própria, com resolução e quatro eventos; supervisão consulta tudo e não registra nem conduz; alerta à liderança, nenhum ao próprio autor, resolução ao solicitante; histórico imutável; funções e tabelas fechadas | Integrado no Homologa, dados fictícios, desfeito ao fim | 🟢 TESTE_OK |
| Regressão `zeladoria_z1_estoque.sql` | Análise: a mudança no contexto só acrescenta `perfil.solicitante`; o teste verifica campos isolados | ⚪ não reexecutado |
| `tests/zeladoria-z1.mjs` (Z1 a Z5: triagem e conclusão, inspeção, recorrência, encerramento; supervisão só consulta; solicitante sem triagem nem preventiva; iPhone 13, 320 px, 1440 px) | Simulado | 🟢 |
| Demais suítes | Simulado/estático | 21 🟢 · 1 🔴 já conhecido (`estabilizacao-052`) |
| Ensaio do script de reversão | Não executado | ⚪ |
| Data real de preventiva no dia seguinte e duas sessões simultâneas | Não executado; há trava de linha (`skip locked`) e unicidade por data | ⚪ |

## Reversão

- `supabase/homologacao/reverter-zeladoria-z5.sql` (mantém Z1 a Z4; restaura o contexto do Z4).
- Interface: voltar ao estado da rc.46 (`1fea39e`).

## Encaminhamentos

- **Codex:** revisão da migração `20261207200536`, do teste integrado e da aba Manutenção em `public/zeladoria.js`.
- **Work:** vistoria com contas fictícias: solicitação por líder de outro ministério, triagem, encaminhamento, conclusão com aviso, recorrência.
- **Arquitetura:** os quatro pontos acima; identificação do Obreiro.
- **Instruções operacionais (CI08):** registrar inspeção; solicitar manutenção (outros ministérios); triar e reclassificar; encaminhar; concluir ou cancelar com descrição; programar, editar e encerrar recorrência preventiva.
