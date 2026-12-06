# 0.5.8-rc.30 · Worship B4: catálogo Vocal e Instrumental

Fonte: A10 Complemento Worship integrado v1.0 §1 e deliberação 1 (Arquitetura `7f6249b`; ARQUITETURA.txt, entrada "MODELAGEM V1.0 ENTREGUE"). Ambiente: Homologa oficial e Supabase de homologação `parpcubvauslnoxszdis`. Produção não alterada. Somente dados fictícios, com ROLLBACK.

## Entrega

| Requisito | Implementação | Situação (DEC-012) |
| --- | --- | --- |
| Dois componentes distintos no eixo Adoração & Presença, com IDs estáveis e sem novo eixo | `Worship Vocal` (`worship_vocal`, `ff160b88-232a-4970-a56a-5ec810261b32`) e `Worship Instrumental` (`worship_instrumental`, `32ef9f62-8617-43ba-8fb0-b909ef2c6685`). IDs fixos na migração, para a futura promoção manter os mesmos valores. | 🟢 teste integrado |
| Preservar o legado `worship` (ID, nome e histórico), sem renomear, apagar, mover ou clonar | Nova coluna `componentes_institucionais.ativo`; o legado fica com `ativo=false`. Nenhuma linha foi movida, copiada ou apagada. Leituras históricas usam o mesmo ID. | 🟢 teste integrado |
| Legado fora de novas operações | Recusado no servidor: nova designação de liderança, reclassificação, nova função, novo curso e função em necessidade de escala. O encerramento de liderança vigente no legado continua permitido. No cliente, o catálogo carregado omite componentes inativos. | 🟢 teste integrado (servidor) · 🟡 simulado (cliente) |
| 25 componentes operacionais e seis eixos no mapa | `mapa_institucional` mostra só os ativos: 25 componentes e 6 eixos. A tabela tem 26 registros. | 🟢 teste integrado |
| Autoridade competente designa o líder de cada ministério | Caminho existente: Cursos → Lideranças ministeriais (`ministerio_lideranca_definir` → `curso_designador`: admin do campus, gestão United ou liderança local do eixo). Autodesignação, outro campus e perfil sem competência continuam recusados. Não exige 2FA, como antes (A01 §12). | 🟢 teste integrado |
| Deliberação 1: a mesma pessoa pode liderar os dois ministérios | Duas designações independentes, cada uma com seu histórico. Nenhum acesso cruzado automático. | 🟢 teste integrado |
| Idade mínima de serviço | Os dois ministérios novos herdam 12 anos do legado (decisão de idades de 02/12). A Arquitetura deve confirmar se o valor muda por ministério. | 🟡 herdado, aguarda confirmação |
| Transição e reversão ensaiadas | A transição foi testada com dados fictícios. O script de reversão `supabase/homologacao/reverter-worship-b4-20261206.sql` foi gerado, mas **o ensaio de reversão ainda não foi executado**. | 🟡 |

**Dependência real auditada.** O legado tem 1 função (nome "Lider"), nenhuma liderança, nenhum curso e nenhuma necessidade de escala no Homologa. Há 3 chaves estrangeiras para `componentes_institucionais` (funções, lideranças e cursos) e 10 funções no servidor leem o catálogo. Nenhuma tem `worship` fixo no código. O cliente também não tem `worship` fixo.

## Migração

`supabase/migrations/20261206153049_worship_b4_catalogo_vocal_instrumental.sql`. A MD5 `32a47aacee9113f8584c344f915bd266` é igual no arquivo e em `schema_migrations`. Aplicada por `apply_migration` (atômica). Não houve ensaio `begin…rollback` separado antes da aplicação. A validação foi o teste integrado logo depois.

Funções alteradas: `cadastrar_funcao_ministerial`, `ministerio_lideranca_definir`, `curso_salvar`, `cursos_contexto`, `escala_planejamento`, `mapa_institucional`. Cada uma recebeu só a verificação de componente ativo. O restante é igual à definição anterior.

## Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/worship_b4_catalogo.sql` (IDs, eixo, legado, 25/26, mesmo líder nos dois, recusas, cursos, mapa, escala, sem competência) | Integrado, Supabase de homologação, ROLLBACK | OK |
| `supabase/tests/co0006_liderancas.sql` (regressão; contagem atualizada para 25) | Integrado | OK |
| `supabase/tests/001_integridade.sql` (25 ativos, 6 eixos, RLS) | Integrado, leitura | OK |
| 12 suítes de navegador | Simulado (catálogo e APIs falsos) | OK |

Sem teste de navegador dedicado para a tela de liderança do legado. A regra é garantida no servidor.

## Publicação

Homologa oficial `homologacao-adendo-15` em `957c9e7`, deploy do Cloudflare concluído com sucesso e rodapé 0.5.8-rc.30. Os hashes de `/`, `app.js` e `cursos.js` na URL oficial são iguais aos do commit. O fluxo autenticado na URL oficial não foi verificado a partir do contêiner, que não tem acesso ao Supabase.

## Reversão

Script: `supabase/homologacao/reverter-worship-b4-20261206.sql`. Ele restaura as funções sem a verificação, reativa o legado e apaga os dois componentes novos só se não houver referência. Por último, retira a coluna. Se houver referência, o script para antes de remover a coluna. No cliente, reverter os commits desta entrega.

## Próximo

B1: vínculo ministerial e funções atribuídas (A05 §§21–22, A01 §15), genérico por componente e já utilizável com Vocal e Instrumental.
