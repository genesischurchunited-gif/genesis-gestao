# 0.5.8-rc.35 · Worship B5b: ensaios

Fontes: A10 §§14, 15 e 17, Complemento Worship integrado v1.0 (deliberação 8) e matriz W16–W17. Ordem: DIR-PILOTO-WORSHIP-VOCAL-INSTRUMENTAL (fechamento prioritário, SOL.txt ff4d3e0). Ambiente: Homologa oficial e Supabase de homologação `parpcubvauslnoxszdis`. Produção não alterada. Somente dados fictícios, com ROLLBACK.

## Entrega

| Requisito | Implementação | Situação (DEC-012) |
| --- | --- | --- |
| A10 §14 · Liderança cadastra e homologa com antecedência | `ensaio_salvar`. A liderança de um dos ministérios cadastra o ensaio já homologado. Página "Ensaios do Worship" em Ministérios. | 🟢 integrado · 🟢 simulado |
| A10 §14 / deliberação 8 · Condutor propõe; liderança Vocal homologa | O Condutor escalado no culto propõe pelo botão "Propor ensaio" em Minha escala (com o Vocal; conjunto opcional). `ensaio_homologar`: só a liderança principal do Vocal aprova ou recusa (com motivo). O Instrumental não homologa. | 🟢 integrado · 🟢 simulado |
| W16 · Ensaio conjunto, um evento e uma reserva | Os dois ministérios marcados geram uma atividade na Agenda e uma reserva por data. Qualquer líder dos dois cadastra o conjunto. Ensaios separados também são possíveis. | 🟢 integrado |
| A10 §14 · Culto, data, horário, local, recorrência e observações | Culto vinculado opcional (o ensaio precisa ser antes do culto). Recorrência semanal até 26 semanas, para ensaios sem culto. Local escolhido entre os espaços do campus. | 🟢 integrado · 🟢 simulado |
| A10 §15 · Agenda única, atividade interna | O ensaio homologado entra em `agenda_atividades` com visibilidade "liderancas" e tipo "Ensaio ministerial" (criado no campus no primeiro uso). Não aparece na agenda pública. A ocupação do espaço aparece na consulta de espaços. | 🟢 integrado |
| A10 §17 · Reserva com verificação de conflito | Uma reserva por data em `agenda_reservas`, com a trava e a regra de conflito da reserva direta. Espaço não compartilhável ocupado recusa o ensaio inteiro. Montagem e desmontagem: 0 minuto. | 🟢 integrado |
| W17 · Convocação sem duplicidade | Com culto: designações publicadas e não recusadas dos ministérios do ensaio. Sem culto: vínculos ativos. Quem está nos dois ministérios conta uma vez. Os convocados veem o ensaio em "Meus ensaios" (Minha escala), com acesso ao repertório do culto. | 🟢 integrado · 🟢 simulado |
| W17 · Justificativa antecipada | `ensaio_justificar`, antes do início de cada data. A pessoa altera ou retira. | 🟢 integrado · 🟢 simulado |
| W17 · Presenças, ausências e justificativas para a liderança | `ensaio_presenca` a partir do dia do ensaio e painel por data. | 🟢 integrado · 🟢 simulado |
| W17 · Ausência não retira da escala | Nenhuma função de ensaio altera `escala_designacoes`. A ausência não aparece na escala principal. | 🟢 integrado |
| Cancelamento | `ensaio_cancelar` com motivo: cancela a atividade da Agenda e libera as reservas. Frequência e justificativas ficam no histórico. | 🟢 integrado · 🟢 simulado |
| A10 §18 · Alteração do ensaio | Não há edição: cancela-se e cadastra-se de novo. | 🟡 parcial |
| Aviso ativo de convocação | Depende da Central de Alertas. Não se usa e-mail operacional (A13 §9). | 🔴 não implementado |

## Migração

`supabase/migrations/20261206165906_worship_b5b_ensaios.sql`. A MD5 `a89e6e480b5b2dff8e9d0c08b25db511` é igual no arquivo e em `schema_migrations`. Aplicada por `apply_migration` (atômica), sem ensaio prévio separado. Cria `genesis_private.ensaios` e `genesis_private.ensaio_frequencia` (RLS ligada, sem privilégios), funções privadas e as RPCs. Não altera tabelas existentes.

## Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/worship_b5b_ensaios.sql`: ensaio conjunto homologado (atividade interna, uma reserva, convocação deduplicada, presença na Agenda, ausência na agenda pública), idempotência, conflito de reserva, validações (culto só com ensaio único, 26 semanas, futuro, antes do culto), recorrência com três reservas, Instrumental sem ensaio só Vocal, Condutor (só o próprio culto, só com Vocal, proposta sem Agenda, retirada), Instrumental sem homologação, homologação e recusa com motivo, área pessoal (5 itens), justificativa (curta, data inválida, terceiro), escala intacta, presença (não antecipa, integrante sem acesso), painel, cancelamento libera Agenda e espaço, auditoria (12) e permissões | Integrado, Supabase de homologação, ROLLBACK | OK |
| `tests/ensaios-worship.mjs`: liderança (cadastro conjunto, recorrência, presença, homologar, recusar com motivo, cancelar), conflito, Instrumental, terceiro, Meus ensaios (justificar, retirar, recusa com motivo, cancelar proposta, repertório) e proposta do Condutor (iPhone 13, 320, 390 e 1440 px) | Simulado | OK |
| `repertorio-worship`, `escala-ministerial`, `equipes-ministeriais`, `navegador-estabilizacao` (novo item do menu) e as demais 11 suítes de regressão | Simulado | OK (16/16 com `ensaios-worship`) |

## Publicação

Homologa oficial `homologacao-adendo-15` em `da5f2d7`. O deploy do Cloudflare terminou com sucesso e o rodapé mostra 0.5.8-rc.35. Os hashes de `/`, `app.js`, `escala.js`, `repertorio.js`, `ensaios.js` e `app.css` na URL oficial são iguais aos do commit. O fluxo autenticado não foi verificado a partir do contêiner, que não tem acesso ao Supabase.

## Reversão

Cliente: reverter os commits desta entrega. Banco (homologação), em transação: cancelar as atividades e liberar as reservas dos ensaios (`update genesis_private.agenda_atividades set estado='cancelada' where atividade_id in (select atividade_id from genesis_private.ensaios where atividade_id is not null); update genesis_private.agenda_reservas set liberado_em=now() where origem_id in (select atividade_id from genesis_private.ensaios) and liberado_em is null;`), depois
`drop function public.meus_ensaios(), public.ensaios_painel(uuid), public.ensaio_presenca(uuid,uuid,date,uuid,text), public.ensaio_justificar(uuid,uuid,date,text), public.ensaio_cancelar(uuid,uuid,text), public.ensaio_homologar(uuid,uuid,boolean,text), public.ensaio_salvar(uuid,uuid,jsonb), genesis_private.ensaio_materializar(uuid), genesis_private.ensaio_lider(uuid,uuid[]), genesis_private.ensaio_convocados(uuid), genesis_private.ensaio_datas(timestamp,text,date); drop table genesis_private.ensaio_frequencia, genesis_private.ensaios;`
O tipo "Ensaio ministerial" pode ficar inativo (`update genesis_private.agenda_tipos set ativo=false where referencia='ensaio'`). Exporte as tabelas antes, se houver registros.

## Próximo

B6: extrato para WhatsApp. Depois, dados fictícios marcados TESTE/FICTÍCIO no Homologa Bahia, ensaio de reversão e relatório pelos 24 critérios.
