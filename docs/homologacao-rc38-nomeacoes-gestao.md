# Homologação 0.5.8-rc.38 · Nomeações na Gestão (DIR-NOMEACOES-GESTAO-20261207)

Ordem: `SOL.txt` da Central Operacional, com os complementos PERFIS e LIDERADOS. Ambiente: Homologa (`parpcubvauslnoxszdis`, https://homologacao-adendo-15.genesis-gestao.pages.dev/). Nenhuma pessoa real nomeada; produção intocada.

## 1. Regra implementada

| Operação | Quem pode | Escopo | Servidor |
| --- | --- | --- | --- |
| Nomear / encerrar / reclassificar liderança de ministério | Master (`united_gestao`), Gestor (`admin_campus`), Pastor local (`campus_responsaveis.pastor_responsavel`) | Campus do perfil (Master: qualquer campus) | `ministerio_lideranca_definir` → `lideranca_nomeador` |
| Nomear / encerrar pastor(a) de eixo no campus | Master, Gestor, Pastor local | Campus do perfil; a pessoa precisa de vínculo ativo no campus | `eixo_lideranca_definir` (campus informado) |
| Nomear / encerrar pastor(a) de eixo United | Somente Master | Gênesis United; um por eixo | `eixo_lideranca_definir` (campus nulo) |
| Vincular liderados ao ministério | Pastor(a) de eixo, líder principal, Master, Gestor | Ministério e campus próprios | `ministerio_vinculo_definir` (inalterado) |
| Secretaria autorizada | ⚪ pendente | — | Sem regra de identificação; nenhum acesso pelo rótulo |

Mantidos: autonomeação bloqueada, Modo Genesiano bloqueia, sessão válida com AAL, validação de ficha existente com vínculo ativo, histórico (encerramento não apaga), auditoria (`eventos_auditoria`), nenhuma atribuição administrativa alterada.

**Divergência registrada.** A matriz CO-0006 (nota 1) permitia à liderança local do eixo (pastor de eixo) designar liderança ministerial. O complemento LIDERADOS determina que só os quatro perfis nomeiam. A rc.38 aplica o complemento: pastor de eixo mantém o vínculo de liderados e perde a nomeação de líder. Arquitetura confirma ou ajusta.

**Pastor local no Modo Gestão.** `sessao_elegivel_para_modo` passa a aceitar o pastor responsável vigente do campus. Elegibilidade não concede leitura; cada operação conserva a própria guarda.

## 2. Onde testar

1. Entrar no Homologa com conta de Master, Gestor ou Pastor local, no **Modo Gestão**.
2. Escolher o campus no seletor do topo.
3. Menu **Estrutura institucional** → **Abrir visão do eixo** (ou o eixo direto no menu).
4. Painel **Nomear liderança**: blocos **Pastor(a) de eixo** e **Liderança de ministério**. Selecionar ficha existente, ministério e classe → confirmar.
5. Painel **Liderados** → **Abrir Equipes ministeriais** para o vínculo de integrantes.
6. Para pastor(a) de eixo United: seletor em **Gênesis United** (só Master).

## 3. Evidências

| Requisito | Teste | Tipo | Situação |
| --- | --- | --- | --- |
| Migração `20261207124310_nomeacoes_gestao` (MD5 `792e9be27a60e41ff7b332d8385226d7`) | MD5 do arquivo = MD5 registrado no Homologa | Integrado | 🟢 |
| Gestor nomeia no campus; não nomeia United; recusado fora do campus | `supabase/tests/nomeacoes_gestao.sql` (ROLLBACK) | Integrado | 🟢 |
| Pastor local entra no Modo Gestão e nomeia líder e pastor de eixo local; recusado no United e fora do campus | idem | Integrado | 🟢 |
| Master nomeia pastor United; um por eixo; nomeia no campus | idem | Integrado | 🟢 |
| Pastor de eixo: sem tela de nomeação, não nomeia líder nem pastor; vincula liderado | idem | Integrado | 🟢 |
| Sem permissão (integrante): recusado | idem | Integrado | 🟢 |
| Autonomeação e Modo Genesiano bloqueados | idem | Integrado | 🟢 |
| Auditoria e histórico preservados; nenhuma pessoa real nomeada | idem | Integrado | 🟢 |
| Regressão das designações CO-0006 (admin, reclassificação, idempotência, organograma, Agenda, elegibilidade) | `co0006_liderancas.sql` (ROLLBACK) | Integrado | 🟢 |
| Painel "Nomear liderança": validação, confirmação, cancelar, recusa do servidor, encerrar, visão United; 320/390/1440/iPhone 13 | `tests/nomeacoes-gestao.mjs` | Simulado (Chromium) | 🟢 |
| Suítes de navegador existentes | 18 de 19 OK | Simulado | 🟢 |
| `tests/estabilizacao-052.mjs` | Falha também na rc.37 (antes desta mudança), em `.gn-map-axis` | Simulado | 🔴 pré-existente |
| Clique real pela URL com conta autorizada | — | — | ⚪ Work |
| Secretaria autorizada | — | — | ⚪ aguarda Arquitetura |

## 4. Reversão

- Banco: migração corretiva que restaura `ministerio_lideranca_definir`, `cursos_contexto` e `sessao_elegivel_para_modo` às versões de `20261206153049` / `20261205202556` e remove `eixo_lideranca_definir`, `nomeacoes_contexto` e `genesis_private.lideranca_nomeador`. Nomeações de teste feitas pela tela continuam no histórico.
- Cliente: `git revert` do commit da rc.38 e nova publicação no Homologa.
