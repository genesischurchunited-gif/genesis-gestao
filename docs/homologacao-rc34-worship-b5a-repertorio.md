# 0.5.8-rc.34 · Worship B5a: catálogo musical e repertório

Fontes: A10 §§8–13, Complemento Worship integrado v1.0 (deliberações 2 e 3) e matriz W12–W15 e W18. Ambiente: Homologa oficial e Supabase de homologação `parpcubvauslnoxszdis`. Produção não alterada. Somente dados fictícios, com ROLLBACK.

## Entrega

| Requisito | Implementação | Situação (DEC-012) |
| --- | --- | --- |
| W12 · Catálogo musical por campus | `musicas_catalogo` e `musica_salvar`. Nome, intérprete, link externo (só `http` ou `https`) e tom original opcional. Sem duplicidade no campus (nome e intérprete, sem diferença de caixa ou espaços). Outro campus: acesso negado. Vocal e Instrumental usam o mesmo catálogo. | 🟢 integrado · 🟢 simulado |
| A10 §9 · Competências | A liderança do Vocal edita, retira e reativa músicas. O Condutor do Culto escalado consulta e acrescenta músicas, sem editar nem retirar. A função é identificada pelo nome "Condutor do Culto" (A10 §9). | 🟢 integrado |
| A10 §8 · Histórico preservado | Cada versão do repertório guarda uma cópia dos dados da música. Editar ou retirar uma música não altera versões salvas. Música retirada não entra em novas versões. | 🟢 integrado |
| A10 §10 · Repertório por ocorrência da Agenda | `repertorio_salvar`. Um repertório por ocorrência, com versões numeradas. A liderança monta com antecedência (seletor de 60 dias). O Condutor só edita o culto em que está escalado com publicação. | 🟢 integrado · 🟢 simulado |
| A10 §10 · Pesquisar, adicionar, cadastrar e retirar | Pesquisa no catálogo (sem acento), inclusão, cadastro de música nova sem sair do editor e retirada do item. | 🟢 simulado |
| A10 §10 · Reorganizar por arraste | Ordem por botões subir e descer (alvos de 44 px), para itens e para o medley inteiro. Não há arraste. | 🟡 parcial · arraste não implementado |
| W13 · Tom de execução | Tom por item, inclusive dentro do medley, até 12 caracteres. O tom original fica preservado na cópia. Sem aprovação adicional (deliberação 3). | 🟢 integrado · 🟢 simulado |
| W14 · Homologação | `repertorio_homologar` e `repertorio_salvar(..., homologar)`. Homologa só a liderança principal vigente do Worship Vocal, no Modo Gestão. O Instrumental e o Condutor não homologam. Só a última proposta pode ser homologada. A homologada anterior continua valendo até nova homologação. | 🟢 integrado |
| Deliberação 2 · Liderança compartilhada | A competência equivalente da liderança compartilhada ainda não tem registro autorizado. Por segurança, a compartilhada não homologa nesta entrega. | 🟡 parcial · depende de definição |
| W15 · Medley | Caixa "Medley" no item. Ao marcar, o item expande, aceita mais músicas, repetições (inclusive voltar à primeira) e ordem interna. Mínimo de duas músicas, máximo de 30; até 60 itens por repertório. A hierarquia aparece em todas as vistas. | 🟢 integrado · 🟢 simulado |
| W18 / A10 §12 · Projeção e escalados | Quem tem designação publicada no Vocal, no Instrumental ou na Mídia vê só a versão homologada (botão "Repertório" em Minha escala). Proposta e histórico só para quem edita. Não há lançamento duplicado pela Mídia. | 🟢 integrado · 🟢 simulado |
| W18 / A10 §13 · Urgência 24 h | `repertorio_culto` marca urgente quando faltam 24 horas ou menos e não há homologada, ou há proposta pendente. Selo na tela. Não bloqueia o culto nem homologa sozinho. | 🟢 integrado · 🟢 simulado |
| A10 §§12–13 · Notificação e destaque no painel inicial | Dependem da Central de Alertas, que ainda não existe. Não se usa e-mail operacional (A13 §9). | 🔴 não implementado |
| A10 §12 · Extrato para WhatsApp | Fica para o B6. | 🔴 não implementado |

## Migrações

| Migração | MD5 (arquivo = `schema_migrations`) | Conteúdo |
| --- | --- | --- |
| `20261206163618_worship_b5a_catalogo_repertorio.sql` | `4e8dcd131b182b2ff26db0af7eae0f51` | Tabelas `genesis_private.musicas` e `genesis_private.repertorio_versoes` (RLS ligada, sem privilégios), funções auxiliares privadas e as RPCs. |
| `20261206164043_worship_b5a_homologar_parametro.sql` | `cfdbd4a9f8610ce7c14d53301aa3c146` | Correção: o parâmetro `versao` de `repertorio_homologar` era ambíguo com a coluna (erro 42702, achado pelo teste integrado). Mesma assinatura e mesmas regras. |

As duas foram aplicadas por `apply_migration` (atômica), sem ensaio prévio separado. A primeira não foi reaplicada nem alterada.

## Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/worship_b5a_repertorio.sql`: catálogo (idempotência, duplicidade, link inválido, outro campus), Condutor (consulta, inclui, não edita, não homologa, só o próprio culto), medley com repetição e tons, medley de uma música, tom longo, leitura por integrante (sem proposta), terceiro sem acesso, Instrumental e compartilhada sem homologação, homologação, versão anterior vigente, só a última proposta, salvar e homologar, histórico com nome antigo, música retirada, urgência e resolução, auditoria (13) e permissões | Integrado, Supabase de homologação, ROLLBACK | OK (após a correção) |
| `tests/repertorio-worship.mjs`: líder, Condutor, integrante, terceiro, sem homologada, erro do servidor e sem acesso; editor com pesquisa, medley, repetição, ordem, tom, cadastro de música e envio; catálogo com retirar e reativar; links externos seguros (iPhone 13, 320, 390 e 1440 px) | Simulado | OK |
| As 12 suítes de regressão, `equipes-ministeriais` e `escala-ministerial` (com o botão Repertório e o novo item do menu Ministérios) | Simulado | OK (14/14) |

## Publicação

Homologa oficial `homologacao-adendo-15` em `65c6b05`. O deploy do Cloudflare terminou com sucesso e o rodapé mostra 0.5.8-rc.34. Os hashes de `/`, `app.js`, `escala.js`, `repertorio.js` e `app.css` na URL oficial são iguais aos do commit. O fluxo autenticado não foi verificado a partir do contêiner, que não tem acesso ao Supabase.

Advisors de segurança: só os avisos padrão do projeto (RPC `SECURITY DEFINER` executável por `authenticated`; tabelas privadas com RLS e sem política). Nenhuma das RPCs novas é executável por `anon`.

## Reversão

Cliente: reverter os commits desta entrega. Banco (homologação), em transação:
`drop function public.repertorio_culto(uuid,uuid,date), public.repertorio_homologar(uuid,uuid,uuid), public.repertorio_salvar(uuid,uuid,uuid,date,jsonb,boolean), public.musica_salvar(uuid,uuid,uuid,text,text,text,text,boolean), public.musicas_catalogo(uuid), genesis_private.repertorio_itens(uuid,jsonb), genesis_private.repertorio_leitor(uuid,uuid), genesis_private.repertorio_lider(uuid), genesis_private.repertorio_condutor(uuid,uuid), genesis_private.funcao_condutor(uuid), genesis_private.repertorio_homologador(uuid); drop table genesis_private.repertorio_versoes, genesis_private.musicas;`
Exporte as tabelas antes, se houver registros. O roteiro não foi ensaiado.

## Próximo

B5b: ensaios (A10 §14, deliberação 8). Depois B6: extrato para WhatsApp.
