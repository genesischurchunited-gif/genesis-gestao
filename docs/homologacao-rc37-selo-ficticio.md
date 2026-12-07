# 0.5.8-rc.37 · Selo TESTE/FICTÍCIO em Equipes e Escala

Ordem: DIR-PILOTO-WORSHIP-DADOS-TESTE-E-MIGRACAO-20261206 (etapa c da rodada de 07/12 02h13). Ambiente: Homologa oficial e Supabase de homologação. Produção não alterada.

## Entrega

| Item | Implementação | Situação (DEC-012) |
| --- | --- | --- |
| Marca estruturada independente do nome | `genesis_private.registros_ficticios` + RPC `public.pessoas_ficticias(campus)` (migração `20261207051706`, já aplicada só em homologação; sem nova migração nesta versão). | 🟢 aplicada no hom |
| Selo visível em Equipes ministeriais | Selo "TESTE · FICTÍCIO" e borda tracejada no integrante; sufixo "· TESTE/FICTÍCIO" na seleção para vínculo. | 🟢 simulado |
| Selo visível na Escala do culto | Selo na designação; sufixo na seleção de integrante e na lista de pendentes; extrato do WhatsApp marca o nome com `[TESTE]`. | 🟢 simulado |
| Falha da consulta não derruba a tela | Erro ou resposta inválida produz conjunto vazio (sem selo). | 🟢 simulado |
| Cenário 5+5 Bahia populado | Roteiro `supabase/homologacao/cenario-worship-ficticio-bahia.sql` pronto. Não executado: o teste com exclusão exige confirmação no conector. | 🔴 pendente |
| Elegibilidade das fichas fictícias à escala (A05 §20) | Sem Termo do Genesiano publicado no hom. Não criei termo falso. | 🔴 decisão da Arquitetura |

## Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `tests/equipes-ministeriais.mjs`: selo pelo ID (p2 sim, p1 não), sufixo na seleção, chamada com o campus, falha da consulta sem selo (iPhone 13, 320, 390, 1440) | Simulado | OK |
| `tests/escala-ministerial.mjs`: selo na designação marcada e não na outra, sufixo nos pendentes, `[TESTE]` no extrato (iPhone 13, 320, 390, 1440) | Simulado | OK |
| Regressão das 18 suítes de navegador (com `GENESIS_TEST_CHROMIUM=/opt/pw-browsers/chromium`) | Simulado | 17 OK; `estabilizacao-052` falha igual na base rc.36 (`.gn-map-axis` sem resposta no contêiner), sem relação com esta versão |

## Reversão

Reverter o commit desta versão (arquivos de interface e testes). Banco: nada a reverter nesta versão. A reversão da marca estruturada consta no registro da migração `20261207051706`.
