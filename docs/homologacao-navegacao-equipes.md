# Homologação · DIR-ARQ-NAVEGACAO-EQUIPES · Equipes e Eixos (0.5.8-rc.54)

Ordem: DIR-ARQ-NAVEGACAO-EQUIPES-20261207 (delta liberado pela Sol em SOL-RC52-TRIAGEM-EQUIPES-20261208), com o delta de catálogo e navegação do DIR-FECHAMENTO-ADORACAO-PRESENCA-20261207 §1. Ambiente: Homologa (`parpcubvauslnoxszdis`). Sem dados reais. Produção intocada (DEC-014). Base: rc.53 (`4a52254`).

## Diagnóstico

| Relato do Diretor | Causa comprovada | Correção |
| --- | --- | --- |
| Equipes ministeriais sem ação "Adicionar integrante" | O servidor já permite ao Master (pessoa vinculada, Modo Gestão) vincular em todos os ministérios do escopo (teste integrado abaixo). A ação existia com o nome "Vincular integrante", no fim da página. | Botão **Adicionar integrante** no topo da equipe (só para quem gere), que leva ao mesmo formulário; painel e botão renomeados para "Adicionar integrante". Mesmas regras: Genesiano batizado do campus, alinhamento pastoral e concordância. Sem cadastro paralelo nem nomeação de liderança. |
| Adoração & Presença só com "Visão geral" | O menu Gestão escondia componentes sem área implantada. Worship Vocal e Instrumental não apontavam para a área existente. Dança e Teatro não estavam no catálogo. | Menu lista todos os componentes ativos do catálogo: com área e acesso, link; sem área, nome sem ação ("ainda não implantada"). Vocal e Instrumental abrem Equipes ministeriais. Dança e Teatro incluídos no catálogo. Ordem aprovada: Worship Vocal, Worship Instrumental, Arte Profética, Dança, Teatro, Intercessão. |
| Experiência & Produção incompleto | Mesmo filtro: Gourmet e Store ficavam ocultos. | Corrigido pela mesma regra. Mídia continua um único item exibido como "Comunicação" (sem fusão). |
| Ausência de Liderança Ministerial | A Visão geral do eixo não mostrava a liderança por componente. | Cada cartão mostra "Liderança ministerial", pela mesma consulta autorizada do Mapa institucional (`mapa_institucional`). Na visão United, não exibe. |

GC permanece no grupo próprio. Nenhum módulo novo foi implementado.

## Migração (homologação)

| Versão | Nome | md5 do arquivo e do comando aplicado |
| --- | --- | --- |
| `20261208034145` | `catalogo_adoracao_danca_teatro` | `de382c6075d339a9a063406c74e9430e` |

Insere Dança (`8a24f816-dd65-4dbd-b6da-632823fd86d1`) e Teatro (`249b3975-e043-4216-a1c3-96edbef06bac`) em Adoração & Presença, idempotente, e confere seis ministérios ativos. O componente legado `worship` (inativo) foi preservado. `tipo` e `idade_minima_servico` ficam nulos (sem inferência).

## Evidências (DEC-012)

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/navegacao_equipes_master.sql`: seis ministérios e legado preservado; Master no Modo Genesiano sem equipes; no Modo Gestão gere todos, inclusive Dança, Teatro e Vocal; legado fora; candidato batizado listado e outro campus fora; vínculo recusado sem concordância, sem batismo e de outro campus; operação idempotente e duplicidade recusada; integrante listado; Master global também no Rio; Genesiano comum sem Modo Gestão, sem equipes e sem vínculo; liderança compartilhada do Vocal vê só o Vocal e não consulta nem encerra em Dança; auditoria | Integrado no Homologa, dados fictícios, desfeito ao fim | 🟢 TESTE_OK |
| Ensaio da reversão `supabase/homologacao/reverter-catalogo-adoracao-danca-teatro.sql` | Integrado em transação desfeita | 🟢 REVERSAO_OK |
| `tests/equipes-ministeriais.mjs` (atalho no topo com foco no formulário; "Adicionar integrante"; leitor sem a ação) | Simulado | 🟢 |
| `tests/navegador-estabilizacao.mjs` (componente sem área aparece como texto sem link; links existentes preservados) | Simulado | 🟢 |
| Demais suítes | Simulado/estático | 21 🟢 · 1 🔴 já conhecido (`estabilizacao-052`) |
| Sessão autenticada real do Master no Homologa | Não executado por Claude (sem credencial no Git nem no chat) | ⚪ — vistoria do Diretor/Work |

## Pontos para a Arquitetura

1. Dança e Teatro sem `tipo` e sem idade mínima de serviço no catálogo. Idade: **resolvida** por DIR-DANCA-TEATRO-IDADE-20261208 (sem idade mínima própria; nulo intencional; liderança avalia; menor só com autorização do responsável). `tipo`: **resolvido** na rc.55 (migração `20261208151622`, `ministerio` nos seis ministérios ativos do eixo). Ver seção rc.55 abaixo.
2. Worship Vocal e Instrumental abrem Equipes ministeriais sem pré-selecionar o ministério. Confirmar se basta.
3. Catálogo: Adoração & Presença com seis ministérios ativos; total de componentes ativos passa a 25 + legado inativo (26 registros com GC). O dicionário institucional (§3, 24 componentes) precisa de atualização documental e conferência com a produção antes de qualquer promoção.
4. Teatro, Intercessão e ensaios seletivos (DIR-FECHAMENTO-ADORACAO-PRESENCA §2–§6) não foram implementados nesta entrega.

## Reversão

- `supabase/homologacao/reverter-catalogo-adoracao-danca-teatro.sql` (remove Dança, Teatro e o registro da migração; recusa se houver vínculos).
- Interface: voltar ao estado da rc.53 (`4a52254`).

## Encaminhamentos

- **Codex:** revisar a migração `20261208034145`, o teste integrado, o menu Gestão e a Visão geral do eixo (`public/app.js`) e o atalho em `public/equipes.js`.
- **Work:** vistoria com contas fictícias: Master no Modo Gestão adiciona integrante em Dança; liderança compartilhada vê só o próprio ministério; menu de cada eixo com todos os componentes; liderança ministerial na Visão geral.
- **Arquitetura:** responder os quatro pontos acima.
- **Instruções operacionais (CI08):** onde adicionar integrante; requisitos (batismo, alinhamento, concordância); significado de "ainda não implantada"; onde ver a liderança ministerial do eixo.


## Complemento rc.55 · natureza e idade (08/12/2026)

| Item | Resultado |
| --- | --- |
| Decisões | DIR-FECHAMENTO-ADORACAO-PRESENCA-20261207 §1 (seis ministérios); DIR-DANCA-TEATRO-IDADE-20261208 (sem idade mínima própria) |
| Migração | `20261208151622_catalogo_adoracao_natureza_ministerio.sql`: `tipo='ministerio'` nos seis componentes ativos do eixo que estavam sem tipo; idade intocada; legado `worship` intocado |
| Interface | Idade nula aparece como "Sem idade mínima específica" (Estrutura, eixo e Mapa) |
| Teste integrado | `supabase/tests/catalogo_adoracao_natureza.sql` 🟢 TESTE_OK (somente leitura) |
| Regressão integrada | `navegacao_equipes_master.sql` 🟢 TESTE_OK (fictícios, desfeito) |
| Reversão | `supabase/homologacao/reverter-catalogo-adoracao-natureza.sql`; ensaio 🟢 (6 linhas, desfeito) |
| Navegador | 21 🟢; `estabilizacao-052` 🔴 conhecido; sessão real ⚪ |
