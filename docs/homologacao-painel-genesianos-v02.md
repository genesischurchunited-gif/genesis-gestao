# Homologação · Painel de Genesianos V02 (rc.64)

Ordem: SOL-ENG01-PAINEL-GENESIANOS-V02-20261209 · Ambiente: Homologa · Somente visual · Sem migração.

Referência: `genesis-genesianos-v02.html`, objeto Git privado `57fa2948e57c5d223484cbc1d96eef575cec2f57`, hash conferido. É material demonstrativo e não foi incorporado ao repositório nem ao deploy.

## 1. O que mudou

| Elemento | Referência V02 | Produto (rc.64) |
| --- | --- | --- |
| Abas Visão geral / Relação | Sim | Sim. A Relação abre a rota existente `pessoas` e só aparece se ela estiver permitida |
| Cards do resumo (3) | Link "Ver relação filtrada" | Sem clique: não existe filtro correspondente na Relação |
| Gráfico de evolução | Série fictícia com números | Moldura com degradê e meses, **sem números**: "Série histórica pendente de aprovação" |
| Seletor de período do gráfico | Sim | Omitido, porque não há série |
| Aniversariantes | Dia em destaque | Sim, dados do RPC |
| Qualidade cadastral (3) | Cards | Cards sem clique |
| Dados | Fictícios | RPC `painel_genesianos`, sem alteração |

Preservados: os seis indicadores, os aniversariantes, a permissão (`global` + `permite('gestao')`), o pedido de campus no United e a busca da rc.63.

## 2. Evidências

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `navegador-estabilizacao.mjs`, etapa Painel V02, em 320, 390, 768 e 1440 px: seis valores, cards sem clique, gráfico sem dígitos, aniversariantes, abas, sem rolagem horizontal, sem cortes, sem null/undefined/NaN, aba que abre a Relação | Simulação (Chromium) | 🟢 |
| Capturas em 320, 390 (claro e escuro), 768 e 1440 px; textos do gráfico dentro da área | Simulação | 🟢 |
| 10 suítes de navegador de regressão | Simulação | 🟢 |
| Safari em iPhone real | Dispositivo real | ⚪ não testado: não há dispositivo neste ambiente |

O teste foi validado numa cópia que pula o bloco do autocadastro público, que já falha na base (frente do Engenheiro 02).

## 3. Lacuna à Arquitetura

Série histórica de Genesianos ativos: definir o indicador (posição no fim do mês, entradas ou movimentação), a fórmula, a fonte e a janela. O A04 §15 só prevê "Evolução mensal".

## 4. Reversão

Reverter o commit da rc.64. Não há migração nem dado envolvido.
