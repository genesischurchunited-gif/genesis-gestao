# Dicionário institucional de designações

**Versão 1.0 · 05/12/2026 · CO-0006 · candidata 0.5.8-rc.10 (homologação)**

Este dicionário registra os nomes, os IDs e o significado das designações usadas no servidor. Ele não cria regra de negócio. Onde a norma não define um ponto, o dicionário registra a pendência e o comportamento atual preservado.

Legenda: **NV** = norma existente, ainda não validada pelo diretor para este uso. **NI** = não informado no catálogo.

## 1. Fontes normativas

| Fonte | Regra usada |
| --- | --- |
| A01 §24 | "Ministério convencional será considerado implantado quando possuir líder principal e pelo menos outro integrante ativo." |
| A01 (vinculação) | Vinculação pelo "líder principal ou líder local de eixo competente"; "Permitir liderança compartilhada conforme atribuições aprovadas." |
| A05 | "Preservar as atribuições da liderança principal e da liderança compartilhada. Não restringir a elaboração exclusivamente ao líder principal." |
| A13 §2 | Gourmet e Store: líder principal e auxiliares da liderança com as mesmas atribuições operacionais e financeiras. Vale só para esses componentes. |
| A14 §3 | Visibilidades da Agenda: Pública, Todos os genesianos, Somente lideranças, Somente gestão do campus, aplicadas no servidor. |
| A14 | A sessão inicia em Modo Genesiano. |
| A15-06 | No Connect, o auxiliar distribui contatos. Isso não o torna equivalente ao líder. |
| CO-0006 (Central Operacional) | Não inferir autoridade por título. Não equiparar papel operacional a liderança. Preservar acesso legado quando a equivalência não for demonstrável. Batismo e Mídia mantêm o ID; os outros nomes são aliases. |

## 2. Escopos

| Escopo | Significado | Como o servidor reconhece |
| --- | --- | --- |
| **United** | Escopo global da organização. Não é um campus. | `atribuicoes_acesso.escopo='global'` (ex.: `united_gestao`) |
| Campus próprio | Campus com vínculo ativo da pessoa | `vinculos_pessoa_campus` sem `fim_em` e situação genesiana (`gc_genesiano`) |
| Outro campus | Qualquer campus sem vínculo ativo da pessoa | Nenhuma designação de um campus vale em outro |

### Campus (4, todos ativos)

| Código | Nome | ID |
| --- | --- | --- |
| `bahia` | Gênesis Bahia | `125dea3d-8b77-43d4-bfd8-9dd87b3119db` |
| `buenos_aires` | Gênesis Argentina — Buenos Aires | `e15e6791-c007-4700-85e0-d6dca347603a` |
| `paraguai` | Gênesis Paraguai | `44401878-48b4-4a43-ae3e-b1bf7fd3f386` |
| `rio` | Gênesis Rio de Janeiro | `a7cfbc7c-b7e8-4a2c-b621-dbc2e14dea7b` |

## 3. Eixos e componentes (6 eixos, 24 componentes, IDs únicos)

IDs conferidos em homologação. A CO-0005 confirmou que coincidem com a produção (sem alteração da produção).

| Eixo | Código | Nome no catálogo | Alias aceito | Tipo | Idade mínima | ID do componente |
| --- | --- | --- | --- | --- | --- | --- |
| 1 · Adoração & Presença | `arte` | Arte Profética | — | NI | 10 | `48ac98ff-e50b-4f69-a215-9506a41c5220` |
| 1 · Adoração & Presença | `worship` | Genesis Worship | — | NI | 12 | `b0ff17de-9735-4ba9-881a-864350592bc4` |
| 1 · Adoração & Presença | `intercessao` | Intercessão | — | NI | 12 | `67a595f8-a08b-4357-a5f3-89e16d0e0c41` |
| 2 · Experiência & Produção | `gourmet` | Gourmet | — | NI | 14 | `88f8efb5-c359-4bfa-9776-4c9a05e5c47b` |
| 2 · Experiência & Produção | `midia` | Mídia | **Comunicação** | NI | 12 | `af43cb09-9008-4b79-995a-f066b8b1ba1f` |
| 2 · Experiência & Produção | `store` | Store | — | NI | 16 | `65b1ee95-38e6-40fe-82b2-c2ac5e48c93c` |
| 2 · Experiência & Produção | `voluntarios` | Voluntários | — | NI | 12 | `7a904331-ff03-4ba7-adee-0e3f89a62773` |
| 3 · Conexão & Discipulado | `batismo` | Batismo | **Escola do Batismo** | ministério | 18 | `a9a11c53-ede3-4b1f-a437-cfd42ad597e4` |
| 3 · Conexão & Discipulado | `connect` | Connect | — | NI | 14 | `b2006cf0-94e3-443d-82a2-50eaecb07c50` |
| 3 · Conexão & Discipulado | `gc` | GC (Grupo de Crescimento) | — | estrutura própria | 18 | `363b4d77-5a77-4e14-8f24-5e2f8043313b` |
| 3 · Conexão & Discipulado | `trilha` | Trilha | — | NI | 18 | `7d10f155-171b-459c-9dcd-ec0427be1ac6` |
| 4 · Famílias & Gerações | `burning` | Burning | — | NI | 16 | `57ba9ccb-a351-476b-b881-ecc242d158c6` |
| 4 · Famílias & Gerações | `kids` | Legacy Kids | — | NI | 14 | `7ee2e940-dfac-4acb-b732-8a455dda4b15` |
| 4 · Famílias & Gerações | `homens` | Ministério de Homens | — | ministério | 18 | `3aef0503-8e34-4d54-be2c-02201bf8ca96` |
| 4 · Famílias & Gerações | `mulheres` | Ministério de Mulheres | — | ministério | 18 | `d1646b35-dd21-4cb0-b822-f684d4576057` |
| 4 · Famílias & Gerações | `one` | ONE \| Família | — | NI | 18 | `7967b96b-3083-4644-ae19-ea3b323573fb` |
| 4 · Famílias & Gerações | `teens` | Teens | — | NI | 16 | `df47d5e5-3f64-4715-b533-3f265a3a2c62` |
| 5 · Missões & Ação Social | `amor` | Amor em Ação | — | NI | 14 | `ac47e0f6-2405-436c-b244-7296eaf7348d` |
| 5 · Missões & Ação Social | `escola` | Escola de Missões | — | escola | 16 | `1c23bf3f-94f3-48c0-a121-eaf8339b5598` |
| 5 · Missões & Ação Social | `fe` | Fé em Ação | — | NI | 14 | `24a7b25f-b50e-4adf-a387-5c07690f94c3` |
| 5 · Missões & Ação Social | `lucas` | Ministério Lucas | — | ministério | 18 | `07ec5622-02d8-4aad-8096-e7eb38a6e086` |
| 6 · Administração & Governança | `secretaria` | Secretaria | — | NI | 18 | `b2d94a44-c97e-4b59-b211-2c3af28e2db4` |
| 6 · Administração & Governança | `tesouraria` | Tesouraria | — | NI | 18 | `e7d2d88b-f9ee-4634-80cf-9bfcd2124e15` |
| 6 · Administração & Governança | `zeladoria` | Zeladoria | — | NI | 16 | `0bf1ac73-3541-44e7-adc4-e656b60eb116` |

**Aliases.** "Escola do Batismo" é o nome do módulo do componente `batismo`. "Comunicação" é o nome do módulo do componente `midia`. Não houve renomeação nem novo ID. 18 dos 24 componentes têm `tipo` NI. O dicionário não preenche esse campo por inferência.

**Homologação (pendente de conferência documental e de produção).** O Homologa tem também `worship_vocal` e `worship_instrumental` (Worship B4) e `danca` (`8a24f816-dd65-4dbd-b6da-632823fd86d1`) e `teatro` (`249b3975-e043-4216-a1c3-96edbef06bac`), da rc.54 (DIR-FECHAMENTO-ADORACAO-PRESENCA §1). Adoração & Presença tem seis ministérios ativos; `worship` fica inativo como legado. Idade mínima de Dança e Teatro: sem regra própria (DIR-DANCA-TEATRO-IDADE-20261208). O campo nulo é intencional, não lacuna. A liderança avalia a aptidão e decide a participação. Menor só serve com autorização dos pais ou responsáveis, conforme a regra geral, sem dispensa dos demais requisitos. Natureza: ministério (DIR-FECHAMENTO-ADORACAO-PRESENCA-20261207). No Homologa, os seis ministérios ativos do eixo têm `tipo` = `ministerio` desde a rc.55 (migração `20261208151622`).

## 4. Natureza da designação

| Natureza | Significado | Concede liderança? |
| --- | --- | --- |
| **Liderança principal** | `ministerio_liderancas.classe='principal'`. No máximo uma vigente por componente e campus (índice único). | Sim |
| **Liderança compartilhada** | `ministerio_liderancas.classe='compartilhada'`. Mesmas atribuições de liderança que o servidor já reconhece (A05). | Sim |
| **Liderança não classificada (legado)** | `ministerio_liderancas.classe` nula, ou líder do Connect/Comunicação, cuja tabela não tem classe. | Sim. O acesso atual foi preservado; a classe fica pendente. |
| **Operacional** | Connect `auxiliar` (A15-06) | Não |
| **Integrante** | Connect e Comunicação `integrante` | Não |
| **Nenhuma** | Sem designação vigente | Não |

**Vigência.** Uma designação vale quando `inicio_em ≤ agora`, não tem `fim_em` e a pessoa tem vínculo ativo e situação genesiana no campus. Encerrar a designação ou o vínculo remove o efeito imediatamente.

**Revogação e reclassificação.** Encerrar grava `fim_em` e `encerrado_por`. Reclassificar encerra a linha vigente e abre outra, sem apagar o histórico. Toda alteração é auditada (`eventos_auditoria`, só com hash do comando).

## 5. Fontes de designação no servidor

| Tabela | Nível | Natureza | Entra no resolvedor comum? |
| --- | --- | --- | --- |
| `ministerio_liderancas` | Componente × campus | Liderança (principal / compartilhada / não classificada) | Sim |
| `connect_equipe` | Connect × campus | `lider` = liderança; `auxiliar` = operacional; `integrante` = integrante | Sim |
| `comunicacao_equipe` | Mídia × campus | `lider` = liderança; `integrante` = integrante | Sim (sem exigir `gc_genesiano`, como antes) |
| `liderancas_eixo` | Eixo (local ou global) | Liderança de eixo | Não. Continua em `liderancas_eixo` e no organograma por eixo. |
| `gc_liderancas`, `gc_coordenacoes`, `gc_supervisoes` | GC | Estrutura própria do GC | Não (continua na regra do GC) |
| `pastoral_equipe` | Equipe Pastoral | Equipe paralela, não é componente | Não |
| `atribuicoes_acesso` | Acesso administrativo | Papel de acesso, não é liderança ministerial | Não |
| `voluntario_designacoes`, `curso_atuacoes` | Escala e turma | Atuação operacional | Não |

Resolvedor comum: `genesis_private.designacoes_vigentes(campus)` e `genesis_private.lideranca_componente_vigente(pessoa, campus, componente)`. Ambos são privados (sem execução por `anon` ou `authenticated`).

## 6. Pendências (decisão do diretor)

| Item | Comportamento atual |
| --- | --- |
| Confirmar que A01 §24 impõe **um** líder principal por componente e campus (NV) | Índice único aplicado em homologação. A reversão está descrita no relatório rc.10. |
| Classificar lideranças legadas (sem classe) | Acesso preservado, exibidas sem rótulo |
| Classe para líder do Connect e da Comunicação | Não classificado. Tabelas sem coluna de classe. |
| Auxiliar do Connect em "Somente lideranças" da Agenda | Fora (A15-06: operacional) |
| Auxiliares de Gourmet e Store (A13 §2) | Fora do escopo desta frente. Serão tratados na implementação do A13. |
| Preencher `tipo` dos 18 componentes NI | Não preenchido |

## Histórico

| Versão | Data | Alteração |
| --- | --- | --- |
| 1.0 | 05/12/2026 | Primeira versão (CO-0006) |
| 1.1 | 08/12/2026 | Dança e Teatro: idade mínima nula intencional (DIR-DANCA-TEATRO-IDADE-20261208) |
