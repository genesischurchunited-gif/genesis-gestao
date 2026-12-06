# 0.5.8-rc.33 · Worship B3: permutas entre Genesianos

Fontes: A09 §14, A05 §§20, 28, 33, 45 e 50, A10 Complemento Worship integrado v1.0 e matriz W11. Ambiente: Homologa oficial e Supabase de homologação `parpcubvauslnoxszdis`. Produção não alterada. Somente dados fictícios, com ROLLBACK.

## Entrega

| Requisito (A09 §14 · W11) | Implementação | Situação (DEC-012) |
| --- | --- | --- |
| Dois Genesianos trocam as próprias designações | `escala_permuta_solicitar` e `escala_permuta_responder`. A troca vale entre designações publicadas do mesmo campus e do mesmo grupo ministerial. Vocal e Instrumental formam um grupo. | 🟢 integrado |
| Solicitação no Modo Genesiano | As funções usam a sessão da própria pessoa em qualquer modo. A tela fica em "Minha escala", com o botão "Propor permuta". | 🟢 integrado · 🟢 simulado |
| Concordância das duas pessoas | Quem pede propõe e o destinatário aceita ou recusa. Só o destinatário responde e só quem pediu cancela. | 🟢 integrado |
| Função atribuída, elegibilidade, conflitos e demais condições | Na solicitação e de novo na aceitação, o servidor confere, para cada pessoa na nova designação, os requisitos do A05 §20, a função atribuída, o conflito de horário (a designação que a pessoa deixa não conta), a indisponibilidade e a duplicidade. O erro diz de quem é a pendência e mostra só o rótulo. As opções de troca já vêm validadas nos dois sentidos. | 🟢 integrado |
| Efetivação automática, sem aprovação do líder | Na aceitação válida, a troca acontece na hora. As duas novas designações nascem publicadas e confirmadas. | 🟢 integrado |
| Designação original preservada até a efetivação | Uma solicitação pendente não altera a escala. | 🟢 integrado |
| Transacional, sem troca parcial | Retirada das duas originais (motivo "Permuta efetivada"), criação das duas novas e encerramento da permuta numa só transação. Há trava das duas pessoas em ordem fixa e `FOR UPDATE` nas duas designações. Requisito perdido ou escala alterada pela liderança recusam a troca inteira, e a solicitação continua pendente. | 🟢 integrado |
| Concorrência entre solicitações | Uma troca efetivada invalida as outras solicitações pendentes que usam as mesmas designações, com o motivo registrado. Não pode haver duas solicitações pendentes para o mesmo par. | 🟢 integrado |
| Histórico | As designações originais ficam retiradas, com motivo. A permuta registra as designações novas. Há auditoria por operação e idempotência. | 🟢 integrado |
| Avisar a liderança e as pessoas envolvidas | Os envolvidos veem em "Minha escala": permutas recebidas e enviadas, e o resultado dos últimos 30 dias. A liderança vê a escala atualizada em "Escala do culto". Não há aviso ativo: ele depende da Central de Alertas, que ainda não existe, e não se usa e-mail (A13 §9). | 🟡 parcial · aviso ativo pendente |

## Migração

`supabase/migrations/20261206161904_worship_b3_permutas.sql`. A MD5 `cfad183145ebae679a7c590ca4a5d91b` é igual no arquivo e em `schema_migrations`. Aplicada por `apply_migration` (atômica), sem ensaio prévio separado. Cria a tabela nova `genesis_private.escala_permutas`, com RLS ligada e sem privilégios. Não altera tabelas nem funções do B2.

## Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/worship_b3_permutas.sql`: opções validadas nos dois sentidos, opções só da própria designação, idempotência, solicitação pendente duplicada, conflito de horário, pendência do outro (sem vínculo), original preservada, solicitante e terceiro sem resposta, terceiro sem lista, aceitação e troca, solicitação já encerrada, histórico, invalidação de pendente concorrente, liderança vê a troca, recusa, cancelamento, revalidação sem troca parcial, escala alterada pela liderança, auditoria (8) e permissões | Integrado, Supabase de homologação, ROLLBACK | OK |
| `tests/escala-ministerial.mjs`: permutas recebidas (aceitar e recusar), enviadas (cancelar), encerradas com motivo, proposta com validação e sem opções (iPhone 13, 320, 390 e 1440 px) | Simulado | OK |
| As 12 suítes de regressão e `equipes-ministeriais` | Simulado | OK |

## Publicação

Homologa oficial `homologacao-adendo-15` em `95d083e`. O deploy do Cloudflare terminou com sucesso e o rodapé mostra 0.5.8-rc.33. Os hashes de `/`, `app.js`, `escala.js` e `app.css` na URL oficial são iguais aos do commit. O fluxo autenticado não foi verificado a partir do contêiner, que não tem acesso ao Supabase.

## Reversão

Cliente: reverter os commits desta entrega. Banco (homologação), em transação:
`drop function public.minhas_permutas(), public.escala_permuta_cancelar(uuid,uuid), public.escala_permuta_responder(uuid,uuid,boolean), public.escala_permuta_solicitar(uuid,uuid,uuid), public.escala_permuta_opcoes(uuid), genesis_private.escala_permuta_propria(uuid,uuid), genesis_private.escala_permuta_impedimento(uuid,uuid,uuid); drop table genesis_private.escala_permutas;`
As permutas já efetivadas continuam refletidas em `escala_designacoes`. Exporte a tabela antes, se houver registros. O roteiro não foi ensaiado.

## Próximo

B5: catálogo musical, repertório, tom e ensaio. Depois B6: extrato para WhatsApp.
