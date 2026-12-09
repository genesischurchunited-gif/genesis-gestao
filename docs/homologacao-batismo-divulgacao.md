# Homologação · Divulgação da turma da Escola do Batismo (DIR-BATISMO-DIVULGACAO-FINAL-20261209)

Versão 0.5.8-rc.71 · Homologa (`homologacao-adendo-15`) · Supabase de homologação · dados fictícios · R$ 0. Requisitos A15-18, A15-19 e A15-21. Complementa DIR-BATISMO-FECHAMENTO-20261209 (rc.68). Nenhuma comunicação real.

## 1. Decisões do Diretor e implementação

| Decisão | Implementação |
| --- | --- |
| (1) Menor: comunicação só aos responsáveis legais cadastrados, nunca direto | `batismo_destinatario`: maior recebe; menor (nascimento há menos de 18 anos) só pelo `cadastro_pessoal.responsavel_pessoa_id`; sem responsável, nenhum aviso (contado em "sem canal"). |
| (2) Remarcação ou cancelamento sempre geram novo aviso aos inscritos | Gatilhos em `curso_edicoes` (situação → cancelada), `agenda_atividades` (data/horário da aula) e `agenda_revisoes_ocorrencia`. Mesma regra de menor. Um aviso por turma e transação, atualizado com o conteúdo final. A divulgação continua única. |
| (3) Conteúdo padrão: data, horário, campus, local detalhado e ministrante | `batismo_turma_conteudo`: primeira aula ativa programada (data, horário, `curso_aulas.local`), campus e ministrante (professor da primeira aula; sem professor, coordenação). Sem algum item, `batismo_turma_divulgar` recusa e lista o que falta. |

Regras preservadas da proposta delimitada pela Arquitetura: divulga só a liderança do Batismo no campus; público = Genesianos com ficha aprovada no campus e situação conhecida "não batizado" (batismo anterior e não informado ficam fora) e pastores do campus; sem inscrição automática; sem disparo externo; publicação única por turma (`batismo_turma_divulgacao_unica`); histórico em `batismo_turma_avisos`; auditoria da divulgação.

## 2. Interfaces

- Escola do Batismo · aba **Turmas** (liderança): conteúdo do aviso, pendências, histórico de avisos (destinatários e "sem canal") e "Divulgar turma".
- Meus cursos · **Avisos da Escola do Batismo** (`batismo_avisos_meus`, inclusive em Modo Genesiano): texto completo e "Marcar como lido".

## 3. Testes

| Teste | Resultado |
| --- | --- |
| `supabase/tests/batismo_divulgacao.sql` (novo): permissão e campus, conteúdo incompleto, idempotência, publicação única, público exato, menor pelo responsável, menor sem responsável, sem inscrição automática, remarcação dupla na mesma transação, cancelamento, turma cancelada não divulga, leitura própria | 🟢 TESTE_OK |
| `batismo_fechamento.sql` (regressão; corrigido um parêntese excedente na linha 54 que impedia a execução do arquivo versionado) | 🟢 TESTE_OK |
| Gatilhos em curso genérico (remarcação e cancelamento pela RPC de Cursos não geram aviso) | 🟢 TESTE_OK |
| Navegador `navegador-estabilizacao` (API simulada; sem o bloco de autocadastro do Engenheiro 02) | 🟢 44 OK |
| Reversão ensaiada com rollback | 🟢 REVERSAO_OK, estado intacto |

Não reexecutados: `adendo15_cursos` completo e `adendo15_batismo` (funções de inscrição, presença e aprovação não mudaram).

## 4. Lacunas registradas (não executadas por inferência)

- **Comunicação:** nenhuma demanda automática em `comunicacao_demandas`; a integração depende de norma vigente (solicitante, eixo e prazo).
- **Contato sem Cadastro Único:** não tem canal interno; aparece em "sem canal".
- **Remoção de aula** (sem mudança de data) não gera aviso; só data/horário e cancelamento da turma.
- **Indicadores anuais (verificação de fontes):** batizados = `batismo_candidatos.realizado_em` (situação batizado) — fonte existe; pessoa formada = conclusão do currículo aplicável (`batismo_progresso`), mas a data efetiva da conclusão não é persistida (só o registro da última presença exigida); turmas iniciadas = **não há fonte persistida de início efetivo** (a primeira data programada não prova início; `curso_aula_iniciada` usa horário programado). Alternativas para decisão do Diretor: (a) primeira presença registrada na turma como prova de início; (b) campo próprio de início efetivo. Nenhuma implementada.

## 5. Reversão

`supabase/homologacao/reverter-batismo-divulgacao.sql`: remove gatilhos e funções, devolve `batismo_contexto` à versão da 20261209175724 e **renomeia** o histórico para `batismo_turma_avisos_revertido` (não apaga). Alertas já entregues permanecem; o tipo `batismo_turma` continua aceito. Migrações: 20261209220353, 20261209220519, 20261209220644.
