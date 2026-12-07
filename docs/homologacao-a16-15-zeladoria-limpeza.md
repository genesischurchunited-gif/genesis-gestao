# Homologação · A16-15 · Limpeza ordinária (0.5.8-rc.50)

Ordem: A16-15 (Zeladoria · Limpeza), na sequência autorizada da frente Zeladoria. Ambiente: Homologa (`parpcubvauslnoxszdis`). Sem dados reais. Produção intocada (DEC-014).

## Migração (homologação)

| Versão | Nome | md5 do comando aplicado |
| --- | --- | --- |
| `20261207215944` | `zeladoria_a16_15_limpeza` | `b85e5d48f6abed752fcefd294f44567b` |

Esquema auditado antes. As Escalas institucionais (`escala_designacoes`) exigem componente, função e vínculo ministerial; o A16-15 proíbe escala de serviço da Zeladoria e vínculo obrigatório. Por isso a limpeza reaproveita a **Agenda**: cada programação de equipe é uma série em `agenda_atividades` (tipo "Limpeza", visibilidade "gestão") e a alteração de uma data usa `agenda_revisoes_ocorrencia`, o mesmo mecanismo da Agenda. Novas tabelas: equipes, ambientes da equipe (cadastro de Igrejas), integrantes com vigência, líder funcional com vigência e séries da equipe.

## Requisitos

| Item | Entrega | Situação |
| --- | --- | --- |
| Equipes aproximadamente fixas | Criar, renomear e encerrar (com motivo) equipe; nome único entre as ativas do campus; ambientes do cadastro de Igrejas. | 🟢 |
| Composição editável | Adicionar e remover integrante. Vigência registrada; a saída vale para as próximas limpezas e o passado mantém a composição da época. Sem duplicidade. | 🟢 |
| Quem participa | Qualquer Genesiano com vínculo ativo no campus, inclusive sem batismo ou Trilha. Sem vínculo ministerial, sem escala de serviço. | 🟢 |
| Proteção de menores | Pessoa com nascimento informado e menos de 18 anos não é incluída nesta etapa (sinalizada na busca). | 🟡 — decisão conservadora; ver ponto 1 para a Arquitetura. |
| Líder funcional | Escolhido entre os integrantes; troca e retirada com histórico; sair da equipe encerra a liderança. | 🟢 |
| Datas, horários e recorrência | Programação na Agenda (única, diária, semanal, quinzenal, mensal ou a cada N dias; última data opcional). Reprogramar encerra a série anterior na véspera da nova data, sem reescrever o passado. | 🟢 |
| Edição de ocorrência | Novo horário ou cancelamento de uma única data futura, com motivo. Passado bloqueado. | 🟢 |
| Exibição | Liderança, supervisão e Obreiro: aba **Limpeza** (próximas seis semanas). Participante: "Minha escala de limpeza" no Início Genesiano, em qualquer modo, com aviso de quem é o líder. | 🟢 |
| Extrato WhatsApp | Texto com datas, horários, equipe, ambientes, líder e participantes; compartilhamento manual (menu do aparelho, WhatsApp ou cópia). | 🟢 |
| Sem autoescala nem quantitativos | Nenhum mínimo, periodicidade ou critério imposto. | 🟢 |
| Escopo | Liderança da Zeladoria e Master organizam (Modo Gestão); supervisão e Obreiro consultam; outro campus recusado. | 🟢 |

## Onde clicar

| Perfil | Caminho |
| --- | --- |
| Liderança da Zeladoria ou Master | Zeladoria → **Limpeza** → Nova equipe; Gerenciar (integrantes, líder, programação, ambientes, encerrar); Próximas limpezas → Alterar; Extrato para WhatsApp |
| Obreiro, pastor responsável, eixo Administração | Zeladoria → Limpeza (consulta e extrato) |
| Participante | Início Genesiano → Minha escala de limpeza |

## Evidências (DEC-012)

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/zeladoria_a16_15_limpeza.sql`: Genesiano e Obreiro não organizam; nome curto e ambiente de outro campus recusados; criação idempotente; nome duplicado recusado; busca sinaliza menor e não traz pessoa de outro campus; integrantes sem duplicidade; menor e pessoa de outro campus recusados; líder só entre integrantes; programação no passado, intervalo inválido e recorrência fora da lista recusados; seis ocorrências semanais em 42 dias com composição e líder; edição sem motivo, data fora da série e cancelamento duplo recusados; uma cancelada e uma com novo horário; saída do integrante aplicada ao futuro com histórico; reprogramação encerra a série anterior na véspera e soma três + quatro ocorrências; série na Agenda com visibilidade "gestão"; participante vê as próprias e é líder; quem saiu e quem não integra não veem; Obreiro consulta sem ambientes nem encerradas; supervisão consulta e não programa; outro campus recusado; Master cria, programa e encerra com motivo; série futura sai da escala; equipe encerrada não muda; nenhuma escala de serviço nem vínculo ministerial criados; auditoria; funções e tabelas fechadas | Integrado no Homologa, dados fictícios, desfeito ao fim | 🟢 TESTE_OK |
| Ensaio da reversão `supabase/homologacao/reverter-zeladoria-a16-15.sql` com equipe, série e revisão fictícias | Integrado em transação desfeita | 🟢 — tabelas, funções, série, tipo "Limpeza" e registro da migração removidos. Homologa conferido intacto depois. |
| `tests/zeladoria-z1.mjs` (aba Limpeza: lista, alterar ocorrência, extrato, gerenciar, líder, busca com menor, adicionar, reprogramar, nova equipe; Obreiro só consulta; iPhone 13, 320 px, 1440 px) | Simulado | 🟢 |
| Demais suítes | Simulado/estático | 21 🟢 · 1 🔴 já conhecido (`estabilizacao-052`) |
| "Minha escala de limpeza" no Início em navegador | Coberto no servidor; sem teste de navegador próprio | ⚪ |
| Ocorrência de limpeza vista pela Secretaria na Agenda | Não executado (visibilidade "gestão" conferida na tabela) | ⚪ |
| Concorrência (duas alterações simultâneas na mesma equipe) | Não executado; trava por equipe | ⚪ |

## Pontos para a Arquitetura

1. **Menores:** sem fluxo de responsável legal para limpeza, menores com nascimento informado ficam fora nesta etapa. Pessoa sem nascimento informado é aceita. Confirmar ou definir a regra.
2. **Visibilidade na Agenda:** as séries de limpeza entram como "Somente gestão do campus". Confirmar se devem aparecer a todos os Genesianos do campus.
3. **Ambientes:** a limpeza não reserva ambiente (inspeção e limpeza não equivalem a reserva). Confirmar.
4. **Obreiro:** consulta a escala completa (nomes dos participantes) do campus, conforme A16-01 ("visualizar escala de limpeza").

## Reversão

- `supabase/homologacao/reverter-zeladoria-a16-15.sql` (remove equipes, séries da Agenda com revisões, avisos e compromissos, tipo "Limpeza", funções e tabelas; apaga o registro da migração).
- Interface: voltar ao estado da rc.49 (`06fcb6e`).

## Encaminhamentos

- **Codex:** revisar a migração `20261207215944`, o reaproveitamento da Agenda (séries e revisões), o teste integrado, a aba Limpeza (`public/zeladoria.js`), o extrato (`public/whatsapp.js`) e o Início (`public/app.js`).
- **Work:** vistoria com contas fictícias: criar equipe, adicionar integrantes, escolher líder, programar, alterar e cancelar uma data, reprogramar, encerrar; conferir a escala no Início do participante e no perfil Obreiro.
- **Arquitetura:** responder os quatro pontos acima.
- **Instruções operacionais (CI08):** criar e organizar equipe de limpeza; programar e reprogramar; alterar ou cancelar uma data; escolher o líder da equipe; compartilhar o extrato; onde o participante vê a própria escala.
