# Homologação · Fechamento da Escola do Batismo (DIR-BATISMO-FECHAMENTO-20261209)

Versão 0.5.8-rc.68 · Homologa (`homologacao-adendo-15`) · Supabase de homologação · dados fictícios · R$ 0. Etapa 06 · requisitos A15-18 a A15-21, com recortes de A15-12 e A15-13.

## 1. Diagnóstico (HEAD b332983, rc.67)

| Decisão | Situação encontrada | Ação |
| --- | --- | --- |
| (1) Ficha aprovada; Genesiano ou Secretaria | **Lacuna.** A liderança inscrevia pessoa ou contato do Connect sem cadastro. A inscrição pela turma do curso não criava candidatura nem exigia ficha. | `batismo_candidato_definir` e `curso_inscrever` (turmas do Batismo) exigem ficha aprovada e aceitam só o próprio Genesiano ou a Secretaria do campus. |
| (2) Presença validada pela liderança | Atendida pelo motor de Cursos (presença por aula, reposição, equivalência explícita). | Sem mudança; regressões. |
| (3) Duas aprovações distintas | **Lacuna.** Não havia aprovação. | Tabela `batismo_aprovacoes` e RPC `batismo_aprovar`. |
| (4) Alertas ao líder | **Lacuna.** Sem alerta do Batismo. | Gatilho `batismo_historico_alerta` grava em `alertas_internos` (Central de Alertas única). |
| (5) Decisão numa só fonte | Parcial. | `batismo_linha` passa a devolver aprovações, liberação e confirmação; Escola e `batismo_minha` leem dela. |
| (6) Seleção manual após aulas e aprovações | Parcial. Seleção não exigia aulas nem aprovação. | `batismo_candidato_atualizar` ('celebracao') e `batismo_confirmar` exigem aulas e liberação. |

## 2. Mudança

- **Ficha aprovada** = Cadastro Único (`cadastro_pessoal`) e vínculo ativo no campus (`batismo_ficha_aprovada`). Autocadastro pendente não tem pessoa e fica de fora.
- **Inscrição.** Origem `proprio` (o próprio Genesiano, também pela turma) ou `secretaria` (`secretaria_do_campus`). Contato sem cadastro é recusado. A checagem `curso_inscricoes.origem` aceita `secretaria`. A inscrição numa turma do Batismo cria a candidatura com evento `interessado`.
- **Aprovação.** `batismo_aprovar(op,campus,candidato,versao,papel)`. O papel precisa ser exercido pela pessoa no campus: Secretaria, pastor (Equipe Pastoral, papel `pastor`) ou líder da Escola. Exige candidatura ativa, versão atual e aulas concluídas. Uma aprovação por pessoa (chave candidato + pessoa). Recusa depois da liberação. Grava `aprovacao` e, na segunda pessoa, `liberado`. Auditada.
- **Acesso dos aprovadores.** Secretaria e pastor sem liderança entram na Escola com papel `aprovador`. Veem só candidaturas com aulas concluídas, sem telefone e sem a lista de não batizados. Não selecionam, não confirmam e não leem histórico.
- **Fases.** `apto` = aulas concluídas, aguardando aprovações. `liberado` = aulas e duas aprovações. `agendado` = selecionado para uma celebração.
- **Alertas.** Cada evento do histórico do Batismo gera um alerta por líder ativo da Escola do Batismo no campus. O autor não recebe alerta da própria ação. A chave de deduplicação é o `historico_id`. O título não leva texto da avaliação de menor.
- **Interface (`batismo.js`).** Painel "Registrar" com "Nova candidatura" só para a Secretaria (pessoa, sem campo de contato). Botões "Aprovar como …" por papel. Linhas de aprovações e liberação. "Celebração" só depois da liberação (ou para desassociar). "Confirmar batismo" só com liberação. Meu batismo mostra aprovações e liberação.

## 3. Testes (SHA da entrega no registro da Central)

| Teste | Ambiente | Resultado |
| --- | --- | --- |
| `supabase/tests/batismo_fechamento.sql`: ficha pendente recusada (própria, Secretaria pela turma e pela Escola); líder e terceiro não inscrevem; origem própria e Secretaria; aprovação com aulas pendentes recusada; papel não exercido, pastor do Rio, Secretaria como pastor e o próprio candidato recusados; aprovador vê só concluintes, sem telefone, e não seleciona; pessoa com dois papéis conta uma vez; versão antiga recusada; uma aprovação não libera; seleção antes da liberação recusada; terceira aprovação recusada; mesma decisão na Escola e em Meu batismo; aprovação não cria registro de batismo; seleção manual depois da liberação; alertas aos dois líderes, sem alerta da própria ação, deduplicados, só para líderes, visíveis em `alertas_meus`; auditoria | Supabase de homologação, SQL real, ROLLBACK | 🟢 |
| Regressão `adendo15_batismo.sql` (adaptada: inscrição pela Secretaria, candidatura antiga de contato preservada, duas aprovações antes da seleção) | idem | 🟢 |
| Regressão `adendo15_batismo_vinculacao.sql` | idem | 🟢 |
| Regressão `adendo15_cursos.sql` (`curso_inscrever` fora do Batismo inalterado) | idem | 🟢 |
| `tests/navegador-estabilizacao.mjs` (sem o bloco de autocadastro da frente do Engenheiro 02) | Chromium com API simulada | 🟢 |

Limites: os testes de navegador usam API simulada. Não houve vistoria com perfis fictícios autenticados nem teste em iPhone real.

## 4. Interpretações e pontos residuais

- **Interpretações registradas.** A aprovação só ocorre depois das aulas concluídas. "Pastor do campus" = Equipe Pastoral com papel `pastor`. Candidaturas antigas (inclusive de contatos) continuam válidas, sem exigência retroativa de ficha. O líder deixou de inscrever, porque a decisão nomeia só o Genesiano e a Secretaria.
- **Ficha administrativa.** A exibição da decisão na ficha pessoal da gestão depende de `public/pessoas.js`, frente do Engenheiro 02. A fonte no servidor está pronta (`batismo_linha` e `batismo_minha`). A visão própria (Meu batismo) já mostra.
- **Alertas não gerados.** Criação de celebração e registro de presença não geram evento no histórico do Batismo e, por isso, não geram alerta.
- **Acesso de aprovadores.** Secretaria e pastor só abrem a Escola se a sessão já for elegível ao Modo Gestão (atribuição de acesso ou outra liderança). Não foi criado acesso novo.
- **Fora do escopo.** Divulgação do Batismo (não autorizada) e indicadores.

## 5. Reversão

`supabase/homologacao/reverter-batismo-fechamento.sql` restaura as funções anteriores, remove gatilho, funções novas e a tabela `batismo_aprovacoes`, converte a origem `secretaria` em `lideranca` e remove os alertas do tipo `batismo`. Para a interface, reverter o commit da rc.68.
