# 0.5.8-rc.31 · Worship B1: vínculo ministerial e funções atribuídas

Fontes: A05 §§21–24, A01 §§12, 15 e 16, A10 Complemento Worship integrado v1.0 (deliberações 1, 6 e 7) e matriz W03 e W21. Ambiente: Homologa oficial e Supabase de homologação `parpcubvauslnoxszdis`. Produção não alterada. Somente dados fictícios, com ROLLBACK.

## Entrega

| Requisito | Implementação | Situação (DEC-012) |
| --- | --- | --- |
| Vínculo ativo com o ministério, sem vínculo automático (A05 §21) | `genesis_private.ministerio_vinculos`, com um vínculo vigente por pessoa, ministério e campus. Criado só por `ministerio_vinculo_definir`. Atribuir função não cria vínculo. | 🟢 integrado |
| Vinculação pelo líder principal ou pela liderança local do eixo competente, após alinhamento pastoral e concordância registrada (A01 §15) | Competência: líder principal vigente do ministério no campus, ou `curso_designador` (admin do campus, gestão United ou liderança local do eixo). Os dois registros são obrigatórios e declarados por quem vincula. Autovinculação é recusada. Não exige 2FA (A01 §12, sessão comum). | 🟢 integrado |
| Batismo reconhecido obrigatório para o vínculo (A05 §24, A01 §16) | O servidor recusa o vínculo sem batismo reconhecido. Na tela, a pessoa sem batismo não aparece no seletor, e um aviso informa quantas não podem receber vínculo. | 🟢 integrado · 🟢 simulado (tela) |
| Função formalmente atribuída, do catálogo institucional do próprio ministério, várias por pessoa (A05 §22, deliberação 6) | `ministerio_vinculo_funcoes`. Exige vínculo ativo e função ativa do mesmo ministério. Recusa função duplicada e função de outro ministério. Uma pessoa pode ter vários instrumentos. | 🟢 integrado |
| Mesma pessoa no Vocal e no Instrumental, sem edição cruzada (deliberações 1 e 7) | Vínculos independentes por ministério. O líder Vocal não vincula no Instrumental. A saída do Instrumental não altera o Vocal. | 🟢 integrado |
| Histórico preservado | Encerramento com motivo obrigatório. O encerramento do vínculo encerra as funções dele. Nada é apagado. Auditoria por operação, com idempotência. | 🟢 integrado |
| Sem acesso automático a equipes de outros ministérios (A05 §11, W21) | Leitura só para quem gere e para as lideranças vigentes do próprio ministério. Tabelas e funções auxiliares ficam privadas. `anon` não chama as RPCs. | 🟢 integrado |
| Liderança compartilhada | Consulta a equipe, mas não vincula nem atribui. A01 §15 remete às "atribuições aprovadas", que não definem vinculação para a liderança compartilhada. **Pendência para a Arquitetura.** | 🟡 conservador, aguarda definição |
| Tela no celular e no desktop | "Equipes ministeriais" fica dentro do grupo Ministérios, sem novo item no primeiro nível. Tem aba por ministério, integrantes com funções, o aviso "Sem função atribuída: ainda não pode ser escalado", atribuir e retirar função, "Ver requisitos" (reaproveita `servir_requisitos`), encerrar com motivo, vincular com as duas confirmações e histórico. Alvos de 44 px, sem rolagem horizontal. | 🟢 simulado · ⚪ não verificado com login real na URL oficial |

**Não alterado:** o resolvedor `designacoes_vigentes` não passa a contar integrantes de `ministerio_vinculos`. Isso evita mudar a elegibilidade ao Modo Gestão e o organograma sem decisão. Esse ponto entra com o B2 (escala), se for necessário.

## Migração

`supabase/migrations/20261206154143_worship_b1_vinculos_funcoes.sql`. A MD5 `a5cb3b06e349f34c970280ee4f5eba04` é igual no arquivo e em `schema_migrations`. Aplicada por `apply_migration` (atômica), sem ensaio prévio separado.

## Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/worship_b1_vinculos.sql`, com 40 verificações: confirmações obrigatórias, idempotência, duplicidade, batismo, outro campus, autovinculação, edição cruzada, funções, legado, compartilhada, leitura alheia, múltiplos instrumentos, encerramento, histórico, auditoria e permissões | Integrado, Supabase de homologação, ROLLBACK | OK |
| `tests/equipes-ministeriais.mjs` (iPhone 13, 320, 390 e 1440 px) | Simulado | OK |
| `navegador-estabilizacao` (inclui o item no grupo Ministérios) e as outras 11 suítes | Simulado | OK |

## Publicação

Homologa oficial `homologacao-adendo-15` em `5579301`, deploy do Cloudflare concluído com sucesso e rodapé 0.5.8-rc.31. Os hashes de `/`, `app.js`, `equipes.js` e `app.css` na URL oficial são iguais aos do commit. O fluxo autenticado não foi verificado a partir do contêiner, que não tem acesso ao Supabase.

## Reversão

Cliente: reverter os commits desta entrega. Banco (homologação), em transação:
`drop function public.ministerio_equipes_contexto(uuid), public.ministerio_equipe(uuid,uuid), public.ministerio_funcao_atribuir(uuid,uuid,uuid,uuid,uuid,boolean), public.ministerio_vinculo_definir(uuid,uuid,uuid,uuid,boolean,boolean,boolean,text), genesis_private.ministerio_leitor_equipe(uuid,uuid), genesis_private.ministerio_gestor_equipe(uuid,uuid); drop table genesis_private.ministerio_vinculo_funcoes, genesis_private.ministerio_vinculos;`
As tabelas são novas. Se houver registros, exporte-os antes, porque a remoção apaga esses registros.

## Próximo

B2: designação por ocorrência e função, rascunho e publicação por ministério, "Minha escala" e visão integrada do culto. A elegibilidade do A05 §20 é verificada na designação.
