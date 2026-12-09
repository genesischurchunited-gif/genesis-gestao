# Homologação · Fechamento da Trilha (DIR-TRILHA-FECHAMENTO-20261209)

Versão 0.5.8-rc.70 · Homologa (`homologacao-adendo-15`) · Supabase de homologação · dados fictícios · R$ 0. Requisitos A15-12 a A15-16 e A15-21. Escopo desta entrega: os deltas de servidor independentes do visual. A implementação visual depende do HTML aprovado pelo Diretor (decisão 7 e complemento DIR-SYSTEM20-NAVEGACAO-BATISMO-TRILHA).

## 1. Diagnóstico (HEAD 684ad18, rc.69)

| Decisão | Situação encontrada | Ação |
| --- | --- | --- |
| (1) Inscrição só com ficha aprovada, sem Connect | **Lacuna.** A liderança inscrevia contato do Connect sem cadastro, e a busca de candidatos listava contatos. | `curso_inscrever` e `curso_candidatos` exigem, na Trilha, pessoa com ficha aprovada no campus. Inscrições antigas preservadas. |
| (2) Mentor designado obrigatório | **Lacuna.** Não havia conceito de mentor. | Tabela `trilha_mentorias`, RPC `trilha_mentor_definir` e pendência "sem mentor" no painel. |
| (3) Conclusão integral registrada | Parcial. A conclusão era só derivada (`trilha_situacao`), sem data própria. | Tabela `trilha_conclusoes`, preenchida por gatilho quando o Gabinete é realizado e a situação já é "concluída". |
| (4) Histórico na ficha e na Jornada, mesma fonte | Parcial. Não havia linha do tempo da Trilha. | Função única `trilha_linha_tempo`, lida pelo painel (`trilha_historico`), por Minha Trilha e pela Jornada (data da conclusão). |
| (5) Extrato WhatsApp manual | **Lacuna.** | Extrato por participante em `trilha.js`: abrir no WhatsApp ou copiar. Nenhum disparo. |
| (6) Mesmo motor e mesmos IDs de Cursos | Atendida. A Trilha usa `cursos`, `curso_edicoes`, `curso_aulas`, `curso_inscricoes` e `curso_presencas`. | Sem mudança de modelo; teste de paridade de IDs. |
| (7) Visual | Aguarda HTML aprovado. | Fora desta entrega. |

## 2. Mudança

- **Ficha aprovada** = Cadastro Único (`cadastro_pessoal`) e vínculo ativo no campus. A função `genesis_private.ficha_aprovada` é a fonte única; `batismo_ficha_aprovada` passa a chamá-la, sem mudança de regra.
- **Inscrição na Trilha.** Quem inscreve continua igual: o próprio Genesiano ou a liderança/coordenação da turma. Contato do Connect é recusado. Pessoa sem ficha ou com ficha de outro campus é recusada. A busca de candidatos da turma da Trilha lista só pessoas com ficha aprovada no campus e nenhum contato. Inscrições e presenças anteriores de contatos continuam válidas e aparecem no painel.
- **Mentor.** `trilha_mentor_definir(op,campus,pessoa,contato,mentor)`. Só a liderança da Trilha do campus designa. O mentor é Genesiano do campus e distinto do participante. O participante precisa ter inscrição na Trilha do campus. `mentor` nulo encerra a mentoria. Uma mentoria ativa por participante; a troca encerra a anterior. Cada designação e encerramento entram no histórico e na auditoria. O mentor não ganha acesso ao painel, ao histórico nem a dados pastorais.
- **Pendência sem mentor.** `trilha_situacao` devolve `mentor` e `sem_mentor` (sem mentor e Trilha não concluída). O painel traz a contagem `sem_mentor` e a lista de Genesianos do campus (só para a liderança). A falta de mentor não bloqueia inscrição, presença, Termo nem Gabinete.
- **Conclusão.** O gatilho `trilha_conclusao` (atualização de `gabinete_atendimentos` para `realizado`) grava `trilha_conclusoes` com a data do Gabinete e o atendimento, uma única vez, e o evento `concluida` no histórico. A regra de conclusão é a vigente: três aulas, Termo antes do Gabinete e Gabinete realizado. Nenhuma outra etapa é liberada. Conclusões anteriores de homologação foram registradas com a data do Gabinete.
- **Linha do tempo.** Presenças (número da aula, turma, reposição), Termo, eventos do Gabinete (sem parecer), mentoria e conclusão. `trilha_historico(campus,pessoa,contato)` tem a mesma autorização do painel. Minha Trilha devolve a própria linha do tempo. Minha Jornada mostra a data da conclusão integral e as fases atuais do Batismo (liberação por duas aprovações).
- **Interface (`trilha.js`).** Métrica "Sem mentor"; mentor ou pendência em cada pessoa; botões "Designar mentor", "Trocar mentor", "Encerrar mentoria", "Linha do tempo" e "Extrato WhatsApp". Minha Trilha mostra mentor, data da conclusão e linha do tempo. Sem redesenho: o visual aguarda o HTML aprovado.

## 3. Testes (SHA da entrega no registro da Central)

| Teste | Ambiente | Resultado |
| --- | --- | --- |
| `supabase/tests/trilha_fechamento.sql`: tabelas sem acesso direto e RPCs fora do anônimo; turma de Cursos visível na Trilha pelo mesmo ID e inscrição visível em Cursos pelo mesmo ID; contato, pessoa sem ficha e ficha de outro campus recusados; candidatos sem contato e sem ficha; ficha aprovada não genesiana inscrita pela liderança; terceiro sem papel recusado; inscrição própria idempotente; aulas 2→1→3 em turmas distintas, com reposição sem nova inscrição e sem dupla contagem; pendência sem mentor; mentor de outro campus, não genesiano, o próprio participante e participante sem inscrição recusados; genesiano e líder de outro campus recusados; designação idempotente, duplicada recusada, troca e encerramento com histórico; mentor sem acesso ao painel e ao histórico; conclusão registrada uma vez com Termo e Gabinete; nenhuma candidatura do Batismo criada; Minha Trilha e histórico da liderança com a mesma linha do tempo; Jornada com a data; histórico sem parecer; anônimo recusado; auditoria | Supabase de homologação, SQL real, ROLLBACK | 🟢 |
| Regressão `adendo15_trilha_gabinete.sql` (acrescida da conclusão registrada) | idem | 🟢 |
| Regressão `adendo15_cursos.sql` (motor genérico agora testado no ministério Escola de Missões, porque a Trilha passou a exigir ficha) | idem | 🟢 |
| Regressão `batismo_fechamento.sql` (acrescida da etapa de liberação na Jornada) | idem | 🟢 |
| Regressão `adendo15_jornada.sql` | idem | 🟢 |
| Reversão `reverter-trilha-fechamento.sql`, ensaio com ROLLBACK | idem | 🟢 |
| `tests/navegador-estabilizacao.mjs` (sem o bloco de autocadastro da frente do Engenheiro 02): 44 blocos, inclusive mentor, linha do tempo e extrato sem requisição | Chromium com API simulada | 🟢 |

Limites: os testes de navegador usam API simulada. Não houve vistoria com perfis fictícios autenticados nem teste em iPhone real. `adendo15_batismo.sql` e `adendo15_batismo_vinculacao.sql` não foram reexecutados: o caminho do Batismo em `curso_inscrever` é idêntico e `batismo_ficha_aprovada` mantém a mesma regra (coberto por `batismo_fechamento.sql`). `tests/estabilizacao-052.mjs` já falha no commit base 684ad18 (rótulo "Formação"), sem relação com esta entrega.

## 4. Interpretações e pontos residuais

- **Interpretações registradas.** "Ficha aprovada" segue a mesma definição do Batismo (Cadastro Único e vínculo ativo no campus). Quem inscreve não mudou: a decisão restringe quem pode ser inscrito, não quem inscreve. Quem designa o mentor é a liderança da Trilha do campus, e o mentor precisa ser Genesiano do campus: é o mínimo para escopo e permissão, sem inventar outra regra de designação. "Obrigatório" significa pendência visível no acompanhamento, não bloqueio de inscrição nem de etapa (a decisão proíbe inventar impedimentos).
- **Dependência.** A exibição do histórico na ficha pessoal fica em `public/pessoas.js`, frente do Engenheiro 02. A fonte (`trilha_linha_tempo`) está pronta; a ficha passa a lê-la quando a frente permitir.
- **Visual.** Navegação superior, ação "Nova Trilha" com o formulário de Cursos e as três datas aguardam o HTML aprovado (decisão 7 e complemento de navegação).
- **Contatos antigos.** Inscrições e presenças de contatos anteriores continuam contando para a Trilha e podem receber mentor. Nenhuma migração de contato para pessoa foi feita.

## 5. Reversão

`supabase/homologacao/reverter-trilha-fechamento.sql`: restaura `curso_inscrever`, `curso_candidatos`, `trilha_situacao`, `trilha_painel`, `trilha_minha`, `jornada_minha` e `batismo_ficha_aprovada`; remove gatilho, RPCs, mentorias, conclusões registradas e histórico da Trilha. Exporte as tabelas antes, se for preciso preservar a evidência. Interface: reverter o commit de `public/trilha.js` e `public/app.js`.
