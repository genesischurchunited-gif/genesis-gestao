# 0.5.8-rc.29 · Autocadastro sem "Ministérios de interesse"

Fonte: DIR-WORSHIP-ESCALA-INTEGRADA-APTIDOES-20261206 (ARQUITETURA.txt 2bfef5b), parte AUTOCADASTRO. Sem banco. Produção não alterada.

| Ordem | Entrega | Situação |
| --- | --- | --- |
| Retirar campo de interesse ministerial do autocadastro, sem substituto e sem candidatura | Campo removido do autocadastro público; a etapa passa a se chamar "Aptidões". O envio não leva mais `interesses`. Cadastro administrativo e registros existentes inalterados (nada apagado). | 🟢 simulado |
| Aptidões por seleção múltipla no "catálogo institucional existente" | **Não implementado.** Não há catálogo de aptidões, dons ou habilidades no banco de homologação, no código nem nos documentos (buscas por tabelas e textos). O campo continua como estava, para não inventar lista nem perder o dado. | 🔴 aguarda a Arquitetura indicar ou aprovar o catálogo |

## Testes

| Teste | Resultado |
| --- | --- |
| `navegador-estabilizacao`: formulário público sem o campo; envio sem `interesses` | OK |
| 11 demais suítes | OK |

## Publicação

Homologa oficial: `homologacao-adendo-15` em `b0d0865`, rodapé 0.5.8-rc.29, hash de `pessoas.js` conferido na URL oficial. Fluxo autenticado não verificado a partir do contêiner (sem acesso ao Supabase).

## Reversão

Reverter o commit desta entrega.
