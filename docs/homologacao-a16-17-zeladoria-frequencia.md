# Homologação · A16-17 · Líder funcional e frequência da limpeza (0.5.8-rc.52)

Ordem: A16-17 (Zeladoria · Limpeza), na sequência autorizada da frente Zeladoria. O A16-16 ficou com o Work 2 (rc.51). Ambiente: Homologa (`parpcubvauslnoxszdis`). Sem dados reais. Produção intocada (DEC-014).

## Migração (homologação)

| Versão | Nome | md5 do arquivo e do comando aplicado |
| --- | --- | --- |
| `20261208031024` | `zeladoria_a16_17_frequencia` | `28a8b21b9f74abd7ab245c64fbe2cf56` |

Esquema auditado antes. Reaproveita o A16-15: equipes, integrantes com vigência, líder da equipe e as séries da Agenda. Duas tabelas novas: líder por ocorrência (histórico; a designação mais recente vale) e frequência por ocorrência e pessoa (correção substitui o registro anterior, que fica no histórico). Alertas usam `alertas_internos` com o tipo novo `zeladoria_limpeza_ausencias`. O pastor do eixo vem do eixo do componente Zeladoria no catálogo (hoje, Administração), local do campus ou United.

## Requisitos

| Item | Entrega | Situação |
| --- | --- | --- |
| Líder funcional sem vínculo com a Zeladoria | Qualquer integrante pode ser líder da equipe (A16-15) ou líder de uma data específica. | 🟢 |
| Atribuição por equipe e por ocorrência, editável pela liderança | Liderança da Zeladoria ou Master define o líder de uma data entre os integrantes daquela data ou devolve a data ao líder da equipe. Escala, extrato e Início mostram o líder da data. | 🟢 |
| Líder registra presença, ausência justificada e não justificada | Somente o líder daquela data, somente da própria equipe, somente em limpeza realizada (iniciada e não cancelada). Justificativa opcional, até 300 caracteres. | 🟢 |
| Liderança da Zeladoria supervisiona | Consulta todas as limpezas realizadas (60 dias), resumo, sequências abertas e histórico. Pode corrigir o registro. Supervisão (pastor responsável, eixo Administração, Gestor) consulta e não registra. | 🟡 — correção pela liderança é ponto 1 para a Arquitetura. |
| Duas ausências seguidas não justificadas alertam | Alerta interno à liderança da Zeladoria e ao pastor do eixo, um por par de ocorrências e pessoa. | 🟢 |
| Canceladas e sem registro não contam | Cancelada não aceita registro. Data sem registro para a pessoa não conta nem interrompe. Presença ou justificativa interrompem. | 🟢 |
| Sem duplicidade e com histórico | Um registro vigente por data e pessoa; correções preservadas; alerta não se repete ao reabrir o mesmo par. | 🟢 |
| Sem punição automática | Nenhum efeito sobre equipe, vínculos ou frequência ministerial. | 🟢 |
| Área do líder funcional | Início Genesiano → "Frequência das limpezas que você lidera" (limpezas realizadas nos últimos 60 dias). | 🟢 |

## Onde clicar

| Perfil | Caminho |
| --- | --- |
| Liderança da Zeladoria ou Master | Zeladoria → Limpeza → Próximas limpezas → **Líder da data**; Frequência · últimos 60 dias → **Frequência** (consultar ou corrigir); Ausências não justificadas seguidas |
| Pastor responsável, eixo Administração, Gestor | Zeladoria → Limpeza → Frequência · últimos 60 dias (consulta) |
| Líder da data | Início Genesiano → Frequência das limpezas que você lidera → Registrar frequência |

## Evidências (DEC-012)

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/zeladoria_a16_17_frequencia.sql`: integrante comum, pessoa fora da equipe e Obreiro não consultam nem registram; líder da equipe consulta a composição da data; data futura, pessoa fora da composição, situação inválida, pessoa repetida e data fora da série recusadas; registro idempotente; justificativa interrompe a sequência; data sem registro não conta nem interrompe; segunda ausência não justificada gera um alerta por destinatário (liderança da Zeladoria e pastor do eixo), com o par de datas; Obreiro, pastor responsável e integrantes não recebem; correção preserva histórico; reabrir o mesmo par não duplica o alerta; líder comum não designa; liderança designa líder da data entre os integrantes daquela data; escala mostra o líder da data; resumo e sequência aberta; correção pela liderança encerra a sequência; líder designado registra só aquela data e o líder da equipe perde aquela data; escala pessoal mostra "líder desta limpeza"; retorno ao líder da equipe; outro campus recusado; supervisão consulta e não registra; sem escala de serviço nem vínculo ministerial; auditoria; tabelas e funções fechadas | Integrado no Homologa, dados fictícios, desfeito ao fim | 🟢 TESTE_OK |
| Ensaio da reversão `supabase/homologacao/reverter-zeladoria-a16-17.sql` com alerta fictício | Integrado em transação desfeita | 🟢 — tabelas, funções, alertas do tipo e registro da migração removidos; área Limpeza e escala pessoal restauradas à rc.50. Homologa conferido intacto depois. |
| `tests/zeladoria-z1.mjs` (Frequência · últimos 60 dias, sequências, registro com justificativa, correções anteriores, líder da data, data futura sem registro; Obreiro sem frequência; Início do líder com registro; iPhone 13, 320 px, 1440 px) | Simulado | 🟢 |
| Demais suítes | Simulado/estático | 21 🟢 · 1 🔴 já conhecido (`estabilizacao-052`) |
| Alerta exibido na área de avisos do destinatário em navegador | Gravação conferida no servidor; sem teste de navegador próprio | ⚪ |
| Concorrência (dois registros simultâneos na mesma data) | Não executado; trava por equipe e índice único vigente | ⚪ |

## Pontos para a Arquitetura

1. **Correção pela liderança:** a liderança da Zeladoria (e o Master) também pode registrar ou corrigir a frequência, para não bloquear datas sem líder. Confirmar ou restringir ao líder da data.
2. **Sequência:** contada por pessoa dentro da mesma equipe. Pessoa em duas equipes tem sequências separadas. Confirmar.
3. **Destinatários:** pastor do eixo = liderança do eixo do componente Zeladoria (Administração), do campus ou United. O pastor responsável local não recebe. Confirmar.
4. **Prazo:** não há prazo para registrar ou corrigir frequência de data passada. Confirmar se deve haver limite.

## Reversão

- `supabase/homologacao/reverter-zeladoria-a16-17.sql` (remove frequências, designações por data e alertas do tipo; restaura `zeladoria_limpeza` e `zeladoria_limpeza_minha` da rc.50; apaga o registro da migração).
- Interface: voltar ao estado da rc.51 (`58234b8`).

## Encaminhamentos

- **Codex:** revisar a migração `20261208031024` (sequência, dedupe do alerta, autorização do líder da data), o teste integrado, a aba Limpeza (`public/zeladoria.js`) e o Início (`public/app.js`).
- **Work:** vistoria com contas fictícias: definir líder de uma data, registrar e corrigir frequência como líder, gerar duas ausências seguidas e conferir o alerta da liderança e do pastor do eixo, conferir a consulta da supervisão.
- **Arquitetura:** responder os quatro pontos acima.
- **Instruções operacionais (CI08):** definir o líder de uma data; registrar a frequência pelo Início; corrigir pela Zeladoria; ler as ausências seguidas; o que acontece com datas sem registro.
