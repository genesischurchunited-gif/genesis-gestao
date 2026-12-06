# 0.5.8-rc.18 · Pacote Menu/GC/Autocadastro · Parte A (painel do GC e inclusão sem concordância)

Fonte: `docs/adendos/complemento-menu-gc-autocadastro-v1.md` e matriz `complemento-menu-gc-autocadastro-matriz-v1.md` (DIR-DELIBERACOES-07). Ambiente: homologação (`parpcubvauslnoxszdis`). Produção não alterada.

## Entrega

| ID | Mudança | Situação |
| --- | --- | --- |
| GC01 | Indicadores antes dos filtros; linha de período compacta; filtros recolhidos com botão "Filtros" (`aria-expanded`, `aria-controls`). | 🟢 |
| GC02 | "Aplicar filtros" valida o período e consulta; "Limpar" restaura o padrão; resumo do recorte; estado vazio "Nenhum GC corresponde aos filtros." Mesma RPC e mesmo escopo. | 🟢 |
| GC03 | Painel "Relação de GCs" com nota da regra existente (12+ sobre a referência, visitantes fora, sem bloqueio). Regra de cálculo não alterada. | 🟡 nota exibida; regra herdada, sem teste novo 16/17 nesta entrega |
| GC04 | Inclusão sem campo textual: a tela envia `concordancia:null`; o banco grava NULL (nenhum aceite fabricado). Migração `20261206105907_gc_inclusao_sem_concordancia`. | 🟢 |
| GC05 | Único vínculo formal, visita ≠ vínculo, campus, auditoria e guardas preservados; multiplicação, frequência e cobrança sem alteração. | 🟢 |

## Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/gc_inclusao_sem_concordancia.sql` | Integrado (homologação, transação com ROLLBACK, dados fictícios) | OK |
| `tests/navegador-estabilizacao.mjs` bloco GC01–GC05 (390 px) | Navegador com API simulada | OK |
| 8 suítes de navegador padrão | Navegador com API simulada | OK |
| `tests/estabilizacao-052.mjs` | Navegador | Falha em `.gn-map-axis`, igual na base sem as mudanças (pré-existente) |

MD5 do arquivo da migração = `statements[1]` aplicado: `545ee86f8f0ad51d25d3bc2879e2f6e3`.

## Reversão

1. Interface: reverter o commit desta entrega (volta o campo obrigatório).
2. Banco: `update genesis_private.gc_participacoes set concordancia='Registro anterior à exigência' where concordancia is null;` (decisão do diretor sobre o texto), recriar `gc_vincular` da migração anterior e restaurar `not null` e o check original.
