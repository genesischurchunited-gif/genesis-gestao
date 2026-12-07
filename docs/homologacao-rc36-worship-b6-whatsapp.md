# 0.5.8-rc.36 · Worship B6: extrato para WhatsApp

Fontes: A10 §§7 e 12, A09 §§19–21 e matriz W19. Ordem: DIR-PILOTO-WORSHIP-VOCAL-INSTRUMENTAL (fechamento prioritário, SOL.txt ff4d3e0). Ambiente: Homologa oficial. Produção não alterada. Sem migração: o texto usa só o que `escala_culto` e `repertorio_culto` já entregam à pessoa, com o escopo do servidor.

## Entrega

| Requisito | Implementação | Situação (DEC-012) |
| --- | --- | --- |
| A10 §7 · Cabeçalho institucional, congregação e ministério | `*GÊNESIS \| <MINISTÉRIO>*` e o campus no topo. | 🟢 simulado |
| A10 §7 · Datas, horários e funções agrupadas com nomes | Título do culto, data por extenso, início e fim; "Função: Nome", agrupado por função. Só designações publicadas e não recusadas: o rascunho fica interno. | 🟢 simulado |
| A10 §7 / W19 · Destaque EM ABERTO, sem vaga falsa | `Função: *EM ABERTO*` somente nas funções que o líder marca. O quantitativo de referência não gera vaga (W19). | 🟢 simulado |
| A10 §7 · Situação parcial, definitiva ou atualizada | Seleção pelo líder, com padrão pelo estado da parte do ministério. | 🟢 simulado |
| A10 §7 · Link direto para a escala | `<origem>/#minhaescala`. O link exige login e respeita as permissões. | 🟢 simulado |
| A10 §7 / W19 · Líder compartilha só o próprio ministério | Botão "Compartilhar no WhatsApp" só nas partes com `pode_editar` (escopo do servidor). A parte do outro ministério e o rascunho não entram no texto (verificado em `escala-ministerial`). | 🟢 simulado |
| A10 §7 / W19 · Sem API paga | Compartilhamento iniciado pela pessoa: menu do aparelho (`navigator.share`), WhatsApp com a mensagem preenchida (`wa.me/?text=`) ou "Copiar texto". Nenhum disparo automático, nenhum número cadastrado. | 🟢 simulado |
| A10 §12 · Extrato do repertório | Repertório homologado numerado, medley com subitens, intérprete, tom e links http(s). Botão para quem edita o repertório. | 🟢 simulado |
| A10 §7 / W19 · Pastor autorizado compartilha a Escala Geral do Culto | Não há resolvedor de "pastor autorizado" no servidor. Não inventei a regra. | 🔴 não implementado (pendência de decisão do resolvedor) |
| A10 §7 · Período da escala e separação entre cultos | O extrato é por culto. A consolidação de vários cultos num período não existe. | 🟡 parcial |
| Padrão interativo do protótipo | Prévia editável só para leitura, situação e funções em aberto atualizam o texto na hora. | 🟡 visual não homologado pelo Work |

## Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `tests/whatsapp-worship.mjs`: texto da escala (publicadas, rascunho fora, recusada fora, EM ABERTO só marcado, situação), texto do repertório (medley, tom, link inseguro descartado), botões Compartilhar/Abrir/Copiar, `wa.me` com texto codificado, sem chamada externa (iPhone 13, 320, 390 e 1440 px) | Simulado | OK |
| `escala-ministerial`: botão só na parte editável; sem outro ministério nem rascunho no texto; integrante sem botão | Simulado | OK |
| `repertorio-worship`: botão só para a liderança com versão homologada; integrante sem botão | Simulado | OK |
| Demais 14 suítes de regressão | Simulado | OK (17/17) |
| Teste integrado | — | Não se aplica: não há mudança no banco. O fluxo autenticado na URL não foi verificado a partir do contêiner. |

## Publicação

Homologa oficial `homologacao-adendo-15` em `3de03d7`. O deploy do Cloudflare terminou com sucesso e o rodapé mostra 0.5.8-rc.36. Os hashes de `/`, `app.js`, `escala.js`, `repertorio.js`, `whatsapp.js` e `app.css` na URL oficial são iguais aos do commit.

## Reversão

Cliente: reverter os commits desta entrega (remove `public/whatsapp.js` e os botões). Banco: nada a reverter.

## Próximo

Dados fictícios marcados TESTE/FICTÍCIO no Homologa Bahia (DIR-PILOTO-WORSHIP-DADOS-TESTE-E-MIGRACAO-20261206), ensaio de reversão e relatório pelos 24 critérios.
