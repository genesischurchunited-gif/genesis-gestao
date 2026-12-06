# Execução técnica do Claude · ponto de continuidade

Documento vivo. Uma nova sessão retoma a partir daqui sem depender do histórico da conversa.

## Referência

| Item | Valor |
| --- | --- |
| Ordem | Ordem de execução de 04/12/2026 (implementação integral dos requisitos aprovados, Etapas 01–08) |
| Branch de trabalho | `claude/genesis-gestao-execucao-r5z48m`, a partir de `integracao/adendo-15` (`8a2946f`, PR nº 7) |
| Produção | 0.5.6 · Supabase `qhofpjdqbirwbpdiffnk` · 15 migrações (última `20261203232117`). **Não alterar sem aceite expresso.** |
| Homologação | Supabase `parpcubvauslnoxszdis` · 34 migrações na abertura (última `20261204213239`) · prévia Cloudflare `homologacao-adendo-15` em 0.5.8-rc.2 |

## Etapa 01 · Estabilização (verificação de 04/12/2026)

| Verificação | Resultado |
| --- | --- |
| Reconciliação do Work (PR nº 7) | `integracao/adendo-15` contém Claude `660f80a` + Codex `73d4511` + auditoria. Um único pacote A15 no índice. Os 4 SQLs do Connect no repositório coincidem com os nomes/versões aplicados na homologação. |
| Migrações do A14 com dois arquivos | Não são duplicidade: `20261203223208/224322/224425/224812` registram a aplicação na homologação e `20261203223353/232112/232115/232117` a aplicação (revisada) na produção. Mantidos por rastreabilidade. |
| Migrações de homologação anteriores a `20261203194657` | Versionadas na branch `homologacao-0-5` (histórico divergente), promovidas por migrações consolidadas (`promocao_rc5`, `promocao_0_5_0`). Sem pendência de versionamento. |
| Isolamento de ambientes | **Corrigido.** Antes, cada branch de homologação editava `config.js` e as CSPs (risco de promover configuração errada). Agora `config.js` escolhe o projeto pelo hostname: `*.genesis-gestao.pages.dev` → homologação; domínio oficial → produção. As CSPs autorizam somente os dois projetos. |
| Advisors de segurança (homologação) | Apenas os padrões intencionais (RLS sem políticas + RPCs `security definer`). Proteção de senha vazada exige plano pago: fora do teto R$ 0. |
| Suítes de navegador | `navegador-estabilizacao`, `browser-voluntario`, `meu-cadastro-053`: OK. `estabilizacao-052` é legada e falha no seletor `.gn-map-axis`, removido na revisão do Mapa (A14); cobertura migrada para `navegador-estabilizacao`. |

## Etapas

| Etapa | Situação | Detalhe |
| --- | --- | --- |
| 01 Estabilização | Concluída nesta branch | Tabela acima |
| 02 Connect | Concluída em homologação (código), ~85% | Pendentes: papéis de escala e registro pelo pastor (A15-06), PDF e visão United (A15-09), publicação Cloudflare verificada e iPhone real |
| 03 Acolhimento e cuidado pastoral | Concluída em homologação (código), ~85% | 0.5.8-rc.4. Pendentes: validação das regras de designação e leitura do cuidado, iPhone real |
| A15-C01 Complemento 01 | Concluído em homologação (código) | 0.5.8-rc.5. Pendentes: Safari iOS real, preenchimento automático, aviso de privacidade e regra de menores (institucional) |
| 04 Motor de Cursos | Concluída em homologação (código), 🟡 | 0.5.8-rc.6. Regras integradas por SQL; interface com API simulada; falta ponta a ponta contra o banco e concorrência paralela. [Relatório](homologacao-adendo-15-rc6.md) |
| OE-02 Correções Codex | Entregue em homologação | 0.5.8-rc.7. CDX-01 a CDX-08 corrigidos; `004455` e `131013` aplicadas; 6 testes SQL integrados aprovados. Aguarda a contrarrevisão do Codex. [Relatório](homologacao-adendo-15-rc7.md) |
| 05 Trilha e Gabinete | Concluída em homologação (código), 🟡 | 0.5.8-rc.8. [Relatório](homologacao-adendo-15-rc8.md) |
| 06 Escola do Batismo | Concluída em homologação (código), 🟡 | 0.5.8-rc.9. [Relatório](homologacao-adendo-15-rc9.md) |
| 07 Jornada do Genesiano | Pendente | |
| 08 Demais adendos | Pendente | |

## Etapa 02 · Connect (0.5.8-rc.3)

| Migração (homologação) | Conteúdo | Conferência |
| --- | --- | --- |
| `20261204231851_adendo15_connect_publico_biblioteca` | Formulário público, aviso versionado, limites, ciência, biblioteca, painel com alertas, indicadores, exportação com 2FA | MD5 dos statements = arquivo |
| `20261204234348_adendo15_connect_publico_janela` | Correção: variável `janela` ambígua (erro 42702 detectado pelo teste) | MD5 = arquivo |
| `20261204234855_adendo15_connect_origem` | Origem do acolhimento = canal da primeira chegada (retornos no histórico) | MD5 = arquivo |

Teste `supabase/tests/adendo15_connect_publico.sql` (transação + ROLLBACK, dados fictícios): 1ª execução revelou o defeito 42702; 2ª revelou a regra de origem; 3ª execução aprovada. Regressão `adendo15_connect_fluxos.sql` aprovada. Resíduo: 0 linhas.

| Commit | Conteúdo |
| --- | --- |
| `448de38`, `1c1806e` | Migrações e teste SQL |
| `e6ea724` | UI: `/conhecer/`, `qr.js`, Connect (alertas, ciência, QR, biblioteca, indicadores, exportação, WhatsApp manual), testes de navegador |

Evidências e reversão: [homologacao-adendo-15-rc3.md](homologacao-adendo-15-rc3.md).

Conferência de MD5: `select md5(array_to_string(statements,E'\n')) from supabase_migrations.schema_migrations where name=...` comparado com `head -c -1 arquivo | md5sum`.

## Etapa 03 · Equipe Pastoral (0.5.8-rc.4)

| Migração (homologação) | Conteúdo | Conferência |
| --- | --- | --- |
| `20261205002705_adendo15_equipe_pastoral_cafe` | Equipe pastoral, fila, Café na Agenda, Trilha, cuidado confidencial, `connect_acolher` para pastores | MD5 = arquivo |
| `20261205002916_adendo15_pastoral_nulos` | Correção de NULL nas autorizações do cuidado (detectada pelo teste) | MD5 = arquivo |

Commits: `f28353b` (migrações e teste SQL), `1afd674` (UI e testes de navegador). Evidências e reversão: [homologacao-adendo-15-rc4.md](homologacao-adendo-15-rc4.md).

## Complemento 01 do A15 (0.5.8-rc.5)

| Migração (homologação) | Conteúdo | MD5 |
| --- | --- | --- |
| `20261205004456_a15c01_cadastro_base` | Cadastro Base, redes, canais, contribuições, histórico, alertas, pendências | `d24c5c2f…` |
| `20261205004942_a15c01_redes_url` | Correção da verificação de URL (regex > 255) | `7897dea5…` |
| `20261205005222_a15c01_alerta_titulo` | Correção de precedência no título do alerta | `9cc18e2e…` |
| `20261205005839_a15c01_connect_canais` | Connect lê Instagram e canais do Cadastro Base | `2ee09d23…` |
| `20261205010605_a15c01_redes_campus` | `campus_redes_ativas` para o início Genesiano | `34661a7f…` |

Commits: `95b721c` (banco e teste), `c6b7d52` (Cadastro Base UI), `2de76ca` (login, carregamento, início, Agenda Pública). Na promoção, consolidar `004456`+`004942` (ver relatório). Evidências e reversão: [homologacao-adendo-15-rc5.md](homologacao-adendo-15-rc5.md).

## Etapa 04 · Motor de Cursos (0.5.8-rc.6)

| Migração (homologação) | Conteúdo | MD5 |
| --- | --- | --- |
| `20261205012900_adendo15_cursos` | Liderança ministerial, catálogo, turmas, aulas na Agenda, atuações, inscrições, presenças, histórico | `e1805520…` |
| `20261205122246_adendo15_cursos_variaveis` | Correção 42P01 (variáveis locais) | `65dc8750…` |
| `20261205122804_adendo15_cursos_inscricao_propria` | Inscrição própria pela sessão | `8c28f15c…` |

Testes: `supabase/tests/adendo15_cursos.sql` (integrado, ROLLBACK, resíduo 0) e `tests/navegador-estabilizacao.mjs` (API simulada, 4/4). Detalhes, limitações e reversão em [homologacao-adendo-15-rc6.md](homologacao-adendo-15-rc6.md).

## Etapa 05 · Trilha e Gabinete (0.5.8-rc.8)

| Migração (homologação) | Conteúdo | MD5 |
| --- | --- | --- |
| `20261205133702_adendo15_trilha_gabinete` | Currículo, pastores, pendências, histórico e parecer do Gabinete, exceções, gatilho de presença, 15 RPCs | `029cacef…` |

Testes: `supabase/tests/adendo15_trilha_gabinete.sql` (integrado, ROLLBACK, resíduo 0), regressão `adendo15_cursos.sql` e `tests/navegador-estabilizacao.mjs` (API simulada). A15-15/16/17 em 🟡. Detalhes, interpretações a validar e reversão em [homologacao-adendo-15-rc8.md](homologacao-adendo-15-rc8.md).

## Etapa 06 · Escola do Batismo (0.5.8-rc.9)

| Migração (homologação) | Conteúdo | MD5 |
| --- | --- | --- |
| `20261205160001_adendo15_batismo` | Currículos versionados, equivalências, declarações, celebrações e pastores, candidaturas, menores, histórico, gatilho de transporte ao cadastro, 16 RPCs | `c98c61db…` |

Testes: `supabase/tests/adendo15_batismo.sql` e `adendo15_batismo_vinculacao.sql` (integrados, ROLLBACK, resíduo 0) e `tests/navegador-estabilizacao.mjs` (API simulada). A15-18/19/20 em 🟡. Detalhes, interpretações a validar e reversão em [homologacao-adendo-15-rc9.md](homologacao-adendo-15-rc9.md).

## CO-0006 · Designações institucionais (0.5.8-rc.10)

| Migração (homologação) | Conteúdo | MD5 |
| --- | --- | --- |
| `20261205202136_co0006_liderancas` | Classe principal/compartilhada, índice de um principal vigente, resolvedor comum, designação com classe, Agenda, organograma, contexto de Cursos | `55edba7f…` |
| `20261205202556_co0006_modo_lideranca_ministerial` | Liderança ministerial elegível ao Modo Gestão | `4765e10a…` |

Testes: `supabase/tests/co0006_liderancas.sql` (integrado, ROLLBACK), regressões `adendo15_cursos.sql` e `adendo14_agenda_e_comunicacao.sql`, e `tests/navegador-estabilizacao.mjs` (API simulada, inclui a corrida do retorno Gestão/Genesiano). Documentos: [dicionário](dicionario-institucional.md), [matriz](matriz-competencias.md), [relatório](homologacao-adendo-15-rc10.md).

## Etapa 07 · Jornada (0.5.8-rc.11)

| Migração (homologação) | Conteúdo | MD5 |
| --- | --- | --- |
| `20261205204736_adendo15_jornada` | Editor com tipo e componentes por caminho; versão de referência com 10 caminhos; alerta de revisão; `jornada_minha` | `ea2d7eaa…` |

Testes: `supabase/tests/adendo15_jornada.sql` (integrado, ROLLBACK), regressão `co0006_liderancas.sql` e `tests/navegador-estabilizacao.mjs` (API simulada, 320/390/1440 px). A15-21 em 🟡. Detalhes e reversão em [homologacao-adendo-15-rc11.md](homologacao-adendo-15-rc11.md).

## CO-0007 · Adequações visuais (entregue em homologação)

V02 (percurso gráfico da Jornada) entregue em 0.5.8-rc.12. V01 (organograma), V03 (gráficos da visão geral), V04 (ferramentas da Agenda e calendário gregoriano) e V05 (Espaços em lista) entregues em 0.5.8-rc.13. Só interface, sem migração. Testes de navegador com API simulada e capturas antes/depois em `docs/evidencias/co0007/`. Relatório: [homologacao-co0007.md](homologacao-co0007.md).

## Correção da Comunicação (06/12/2026)

Migração `20261206042756_comunicacao_gestao_sem_pessoa` aplicada em homologação: a Gestão sem pessoa vinculada abre o painel. Testes integrados aprovados. [Relatório](homologacao-comunicacao-gestao.md). Conta Master fictícia bloqueada: há cadastros reais no Homologa e não há outro projeto gratuito.

## rc.14 e recorte rc.7.1 (06/12/2026)

"null" no painel do dia da Agenda e no Connect corrigido na rc.14 (`3686bbd`). Recorte 0.5.8-rc.7.1 (rc.7 + V05 + "null") pronto em commit local `2f2d851`; envio da branch aguarda autorização. [Relatório](homologacao-rc14-null-e-recorte.md).

## Pendências: decisões do diretor × pendências técnicas

| Tipo | Item | Efeito atual |
| --- | --- | --- |
| Decisão do diretor | Aviso de privacidade do cadastro público (A01 §30) | Cadastro público e link público de inscrição em cursos não ativados em produção |
| Decisão do diretor | Regra de cadastro de menores | Idem |
| Decisão do diretor | Designações pastorais (quem designa e quem lê o cuidado confidencial) | Implementado por proposta técnica; validar |
| Decisão do diretor | Acesso aos registros confidenciais de cuidado | Restrito a responsáveis e atendente designado; validar |
| Decisão do diretor | Medalhas e pontuação de cursos | Não implementadas |
| Decisão do diretor | Equivalência curricular entre cursos; escopo de edição do catálogo; regra de designação da liderança ministerial | Implementação provisória descrita no relatório rc.6 |
| Decisão do diretor | Secretaria no Gabinete (A15-16); Termo de menor pelo responsável; texto oficial do Termo do Genesiano | Não implementados; nenhum texto criado |
| Decisão do diretor | Quem designa pastores do Gabinete; leitura do parecer; papel "Master" (A01 §17); integração com `voluntario_elegivel`; lembretes de 30 dias | Implementação provisória no relatório rc.8 |
| Decisão do diretor | Regra de menores no batismo: validação do responsável pela Secretaria e vários responsáveis (A01 §20); menor sem cadastro; currículo por curso e versão preservada; admin só leitura | Implementação provisória no relatório rc.9 |
| Decisão do diretor | CO-0006: um único líder principal por componente e campus (A01 §24); classe das lideranças legadas, do Connect e da Comunicação; `tipo` de 18 componentes | Índice aplicado em homologação; legado preservado sem classe |
| Decisão do diretor | Jornada: visão do histórico individual pela liderança; vinculação a documentos; revisão dos 3 caminhos do A01 pela Gestão United | Só a própria pessoa vê; caminhos do A01 como complementares, com alerta |
| Decisão do diretor | CO-0007 V05: capacidade dos espaços (o protótipo mostra, o cadastro não tem o campo) | Não exibida; nenhum campo criado |
| Técnica | Teste ponta a ponta da interface contra o banco de homologação | Pendente (A15-C01, Cursos, Trilha, Batismo e Jornada) |
| Técnica | Busca de contatos do Connect para a liderança do Batismo | Não criada (acesso a dados pessoais depende de decisão); inscrição por identificador |
| Técnica | Concorrência paralela de inscrições | Pendente |
| Técnica | Safari iOS real e preenchimento automático (A15-C01-R007) | Sem WebKit nem aparelho no contêiner |
| Técnica | Prévia Cloudflare | Inacessível a partir do contêiner |
| Técnica | Consolidar `004456`+`004942` e `012900`+`122246` na promoção | Registrado nos relatórios rc.5 e rc.6 |

## Próximo passo exato

1. Corrigir os achados da vistoria do Work e da revisão do Codex quando chegarem (não condicionam a Engenharia: DIR-VISTORIA-WORK-SEM-BLOQUEIO-HOMOLOGA-20261206).
2. Etapa 08 do A15, em andamento (rc.16: visão United, PDF, funções de escala do Connect). rc.17: filtros por categoria e celebração. Pendentes por definição da Arquitetura: filtros por integração, GC, Café e Trilha.

Acompanhar o Codex (rc.7 a rc.13) e o Work pela Central Operacional. Na promoção da rc.11/rc.12, verificar se há minuta pendente da `jornada-acolhimento` em produção.
