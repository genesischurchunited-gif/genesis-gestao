# Batismo · fonte do início efetivo da turma · recomendação à Arquitetura

Encaminhamento SOL-ENG01-ENCAMINHAMENTO-PENDENCIAS-20261209 e SOL-ENG01-FILA-CONTINUA-20261209. **Proposta, não implementada.** A regra aprovada não muda: "turmas iniciadas" contam por ID único da turma e início efetivo comprovado, nunca pela data de cadastro nem pela primeira data programada. Nenhuma migração foi criada.

## 1. Fato verificado no esquema (migrações do repositório)

| Tabela | O que guarda | Serve como prova de início? |
| --- | --- | --- |
| `curso_edicoes` (turma) | `situacao` planejada/aberta/fechada/concluida/cancelada, `criado_em` | Não. Nenhum campo de início. `criado_em` é cadastro. |
| `curso_aulas` | aula da turma, ligada a uma atividade única da Agenda (`atividade_id`), `removida_em` | Não sozinha. A data da Agenda é programada. |
| `curso_presencas` | presença por aula e inscrição, `reposicao`, `registrado_por`, `registrado_em` | Sim, é o único fato persistido de que houve aula com pessoa presente. **Mas a presença pode ser apagada** (`delete` na correção de presença). A auditoria registra a ação. |

Hoje o painel do Batismo mostra "turmas iniciadas" como indisponível (rc.71).

## 2. Opções

| Critério | A · Primeira presença válida | B · Registro próprio de início | C · Híbrida: registro próprio preenchido pela primeira presença |
| --- | --- | --- | --- |
| Definição | Turma iniciada = existe presença não-reposição em aula não removida. Data = dia da aula na Agenda (fuso do campus), não `registrado_em`. | Campo na turma (`iniciada_em`, `iniciada_por`), marcado pela liderança. | Ao registrar a primeira presença válida, o servidor grava `iniciada_em` = dia da aula, uma única vez. Correção só pela liderança, com motivo e histórico. |
| Migração | Não (só leitura). | Sim. | Sim. |
| Passo operacional novo | Nenhum. | Sim: a liderança precisa lembrar de marcar. | Nenhum. |
| Estabilidade do histórico | **Frágil:** apagar a única presença "desinicia" a turma e muda o indicador de anos passados. | Estável. | Estável: apagar presença não apaga o início. |
| Turmas antigas | Retroativo automático. | Sem dado: ficam indisponíveis, ou exigem preenchimento manual. | Preenchimento retroativo a partir das presenças existentes, marcado como "derivado de presença". |
| Cancelada depois de iniciar | Continua iniciada enquanto houver presença. | Continua iniciada. | Continua iniciada. |
| Cancelada antes de iniciar | Não conta. | Não conta. | Não conta. |
| Risco | Presença lançada no dia errado ou apagada altera o fato. | Esquecimento e marcação sem aula real. | Presença lançada por engano inicia a turma; a correção com motivo resolve e fica no histórico. |

## 3. Recomendação

**Opção C.** Ela mantém a prova factual da opção A (houve aula com presença) sem a fragilidade de recalcular o passado, e não cria passo novo para a liderança. O início fica gravado uma vez, com origem (`presenca` ou `retroativo_presenca`) e autor. Correção só pela liderança do Batismo no campus, com motivo e auditoria. A data é o dia da aula na Agenda, no fuso do campus. Reposição não inicia turma.

Se a Arquitetura preferir não ter migração agora, a opção A é aceitável **com aviso no painel** de que remover presenças altera o histórico.

## 4. O que a Engenharia precisa para executar

1. Escolha da opção (A, B ou C) pela Arquitetura, com aceite do Diretor se for mudança de comportamento.
2. Para C: confirmação de que o preenchimento retroativo derivado das presenças existentes é aceito como prova.
3. Liberação da ordem no Homologa. Estimativa: uma migração, um teste SQL, ajuste do card "Turmas iniciadas" e reversão.
