# Homologação · Adendo 15 · Etapa 06 · Escola do Batismo · 0.5.8-rc.9

Requisitos: A15-18 (participação e situação de batismo), A15-19 (currículo, reposição e equivalência) e A15-20 (celebração, confirmação e menores). Ambiente: Supabase de homologação `parpcubvauslnoxszdis`. Produção (`qhofpjdqbirwbpdiffnk`) **não alterada**. Nenhuma publicação.

## Situação

| Requisito | Situação | Motivo de não estar 🟢 |
| --- | --- | --- |
| A15-18 · Batismo | 🟡 Parcial | Banco integrado e testado. Interface testada só com API simulada. A inscrição de contato pela tela pede o identificador do contato. Não há busca de contatos do Connect para a liderança do Batismo. |
| A15-19 · Currículo | 🟡 Parcial | Banco integrado e testado. Duas interpretações aguardam validação: currículo por curso e versão preservada na candidatura. Falta o teste ponta a ponta da interface. |
| A15-20 · Celebração | 🟡 Parcial | A regra de menores e a validação do responsável pela Secretaria (A01 §20) estão pendentes. Só um responsável legal é suportado. Falta o teste ponta a ponta da interface. |

## O que foi reutilizado (sem duplicar módulos)

| Estrutura existente | Uso na Etapa 06 |
| --- | --- |
| Motor de Cursos (`cursos` do componente `batismo`, `curso_edicoes`, `curso_aulas.chave`, `curso_inscricoes`, `curso_presencas`) | Turmas, aulas, inscrições, presença e reposição. A contagem usa a chave curricular. |
| Liderança ministerial (`ministerio_liderancas`, componente `batismo`) | Liderança da Escola do Batismo |
| Agenda (tipo `celebracao`, `agenda_compromissos`) | Celebração como atividade do campus e compromisso no calendário de cada pastor |
| Equipe Pastoral (`pastoral_equipe`, papel `pastor`) | Pastores que podem realizar a celebração |
| `genesis_private.batismos` | Registro reconhecido do batismo. Já é lido por `servir_requisitos` (Etapa 05). |
| `cadastro_pessoal.responsavel_pessoa_id` | Responsável legal do menor |
| `connect_contatos.pessoa_id` | Transporte ao Cadastro Único quando o contato ganha cadastro |
| `iniciar`, `auditar` | Idempotência e auditoria por hash |

## Migração

| Versão | Conteúdo | MD5 (statements = arquivo) |
| --- | --- | --- |
| `20261205160001_adendo15_batismo` | 8 tabelas em `genesis_private` (deny-all RLS), 9 helpers privados, gatilho `batismo_transporte_cadastro` em `connect_contatos` e 16 RPCs públicas (só `authenticated`) | `c98c61db6b785555873cfa6f25e8b566` |

Aplicada uma única vez. Não houve correção posterior.

## Regras implementadas

| Regra | Implementação |
| --- | --- |
| Participação sem Trilha nem cadastro definitivo | A candidatura aceita pessoa com vínculo no campus ou contato do Connect do campus. Não exige Trilha, Termo nem Gabinete. |
| "Não informado" ≠ "não batizado" | Sem declaração, a situação é `nao_informado`. Com declaração `nao_batizado`, a pessoa aparece no painel em fase própria. |
| Batismo anterior | Exige igreja, data (não futura) e forma. Gera o registro em `batismos` quando há cadastro. Recusa nova candidatura: não se impõe novo batismo. |
| Fases do painel | Informado não batizado, interessado, em preparação, aulas concluídas, celebração agendada e batizado. Resumo por fase. |
| Currículo versionado | Nova versão a partir de uma turma do campus: todas as aulas ativas são obrigatórias. Não há número fixo de aulas. Cada candidatura mantém a própria versão. A troca de versão fica no histórico, com controle de versão (40001). |
| Reposição | Conta a presença em qualquer turma do curso, pela chave curricular. Inclui presenças como contato já vinculado. |
| Equivalência | Mapeamento explícito, aula por aula, por versão de currículo. É registrado em `curso_historico` e auditado. Não aceita duplicidade. |
| Celebração | Atividade "Celebração de Batismo" na Agenda do campus (tipo Celebração, visibilidade campus). Data futura, duração de até 12 h. Só pastores da Equipe Pastoral do campus. Compromisso no calendário de cada pastor. Alteração com controle de versão. |
| Cancelamento | Exige motivo. Desassocia os candidatos e cancela a atividade e os compromissos. Recusado se houver batismo confirmado. |
| Agendamento antecipado | O candidato pode ser associado à celebração antes de concluir as aulas. |
| Confirmação | Individual, pela liderança da Escola do Batismo, sem aprovação pastoral extra. O servidor exige: celebração iniciada, pastor da celebração, todas as aulas do currículo aplicável e data de nascimento registrada. Idempotente. Registra data, local e pastor. |
| Menores | Exigem avaliação favorável (texto visível só à liderança) e autorização eletrônica do responsável legal registrado no cadastro do menor. A revogação bloqueia a confirmação. O próprio menor e terceiros não autorizam. |
| Transporte ao Cadastro Único | Quando o contato recebe `pessoa_id` (inclusive pela `vinculacao` do Connect), o batismo confirmado ou o batismo anterior informado vira registro em `batismos`. |
| Situação eclesiástica | Não é alterada. O batismo não promove a membro. |
| Visão própria | "Meu batismo" em Meus cursos: situação, fase, progresso e celebração, sem a avaliação. O responsável legal autoriza ou revoga na mesma página. |

## Interpretações técnicas para validação do diretor

| Ponto | Implementação provisória |
| --- | --- |
| Responsável legal | `cadastro_pessoal.responsavel_pessoa_id`. Não há validação pela Secretaria nem vários responsáveis (A01 §20). **Pendente.** |
| Menor sem cadastro (só contato do Connect) | A confirmação fica bloqueada até haver cadastro com responsável. |
| Data de nascimento | Obrigatória no cadastro e no contato. A confirmação ainda bloqueia se a idade for desconhecida (verificação defensiva). |
| Maioridade | 18 anos |
| Pastores da celebração | Equipe Pastoral do campus com papel `pastor` |
| Admin do campus | Somente leitura do painel. As ações são da liderança da Escola do Batismo. |
| Currículo | Global por curso, porque o curso não tem campus. Cada versão é criada a partir de uma turma do campus. |
| Igreja e forma do batismo confirmado | "Gênesis Church · <campus>" e imersão |
| Inscrição de contato pela tela | Por identificador do contato. Não foi criada busca de contatos do Connect fora da equipe do Connect, para não ampliar o acesso a dados pessoais sem decisão. |

## Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/adendo15_batismo.sql` | **Integrado**: SQL real em homologação, transação com ROLLBACK, dados fictícios | Aprovado na 1ª execução |
| `supabase/tests/adendo15_batismo_vinculacao.sql` | **Integrado**: transporte pelo caminho real `connect_acompanhar` `vinculacao` | Aprovado na 1ª execução |
| `adendo15_cursos.sql`, `adendo15_trilha_gabinete.sql`, `adendo15_connect_*.sql` | Regressão | Não reexecutados. A migração só cria objetos novos e um gatilho `AFTER UPDATE OF pessoa_id` em `connect_contatos`. Esse caminho foi coberto pelo teste de vinculação. Nenhuma função ou tabela existente foi alterada. |
| `tests/navegador-estabilizacao.mjs` (novas seções Escola do Batismo, Meu batismo e autorização do responsável) | Chromium, **API simulada**, config fictícia | Aprovado, inclusive em 320 e 390 px sem rolagem horizontal. O teste revelou um defeito na seleção de curso único; foi corrigido antes da entrega. |
| `config-ambientes`, `connect-etapa02`, `login-toque`, `browser-voluntario`, `meu-cadastro-053` | Regressão | Aprovados |
| `estabilizacao-052` | Regressão | Falha conhecida e legada (`.gn-map-axis`). Falha igual sem as alterações desta entrega. |
| Verificação pós-teste | Consulta | Resíduo 0: pessoas, contas, contatos, tabelas do Batismo, `batismos`, cursos e atividades. `anon` não executa nenhuma RPC nova. |
| Advisor de segurança | Supabase | Sem exposição a `anon`. Mantém o padrão do projeto: RLS deny-all (INFO) e RPCs `security definer` para `authenticated`. |

**Cobertura do teste integrado:**
- Superfície: 8 tabelas sem acesso direto; 16 RPCs sem `anon`; helper privado sem `authenticated`.
- Contexto: genesiano sem papel, líder de outro campus, admin (leitura).
- Candidatura:
  - Outro campus, admin sem liderança, idempotência, duplicidade.
  - Contato sem cadastro.
  - Candidatura anterior ao currículo.
- Situação:
  - "Não informado" × "não batizado".
  - Batismo anterior: incompleto, data futura, registro reconhecido.
  - Recusa de novo batismo e de batismo anterior com candidatura ativa.
  - Contato com batismo anterior.
- Currículo:
  - v1 e v2; candidaturas mantêm v1.
  - Mudança auditada com versão antiga (40001).
- Equivalência: admin recusado, aula do próprio currículo recusada, duplicidade.
- Progresso: reposição em outra turma e equivalência (2 de 3, depois 3 de 3).
- Celebração:
  - Participante como pastor, data passada, outro campus.
  - Agenda e compromissos; alteração com versão; cancelamento com motivo.
  - Associação recusada a celebração cancelada.
- Confirmação:
  - Recusas: antes do início, por admin, por pastor fora da celebração, com versão antiga e com aulas pendentes.
  - Idempotência.
  - Registro reconhecido; situação eclesiástica intacta.
  - Bloqueio de alteração e cancelamento após a confirmação.
- Contato:
  - Confirmação sem cadastro.
  - Transporte ao Cadastro Único do batismo confirmado e do anterior.
- Menor:
  - Recusas: sem avaliação, avaliação por admin, avaliação de adulto, sem autorização, autorização pelo próprio menor e por terceiro.
  - A liderança lê a avaliação; o painel não traz o texto.
  - Lista do responsável; autorização, revogação, bloqueio e reautorização; confirmação.
- Histórico.
- Encerramento com motivo e nova candidatura.
- Isolamento: admin de outro campus, Modo Genesiano, histórico e avaliação para outro campus.
- Meu batismo.
- Anônimo.
- Auditoria (≥ 25 eventos).

## Interface (`public/batismo.js`)

- **Escola do Batismo** aparece na navegação de gestão só nos campus em que `batismo_contexto` devolve papel. Há rota direta `#batismo`.
- **Acompanhamento:** indicadores por fase, filtro e linha por pessoa (situação de batismo, progresso por versão, contato sem cadastro, proteção de menor, celebração). Ações da liderança:
  - Nova candidatura, situação de batismo e inscrição de quem foi informado como não batizado.
  - Celebração, versão do currículo e encerramento.
  - Confirmação (após o início da celebração), avaliação de menor e histórico.
- **Celebrações:** criação, alteração e cancelamento, com escolha dos pastores da Equipe Pastoral.
- **Currículo:** novas versões e equivalências por turma.
- **Meus cursos:** "Meu batismo" e "Autorizações de batismo" do responsável legal.
- Segue os componentes existentes (Design System 2.1): `gn-panel`, `gn-module-tabs`, `gn-stats`, `gn-connect-line`.

## Reversão

1. **Interface:** reverter o commit rc.9. `batismo.js` deixa de ser carregado e `app.js` volta à rc.8.
2. **Banco:** escrever uma migração inversa, nesta ordem:
   1. Remover o gatilho `batismo_transporte_cadastro`.
   2. Remover as 16 RPCs e os 9 helpers.
   3. Remover as 8 tabelas: `batismo_historico`, `batismo_menores`, `batismo_candidatos`, `batismo_celebracao_pastores`, `batismo_celebracoes`, `batismo_declaracoes`, `batismo_equivalencias`, `batismo_curriculos`.

   Antes, exporte o histórico, as autorizações e as avaliações, se houver dados. As atividades de Agenda criadas permanecem: cancele-as pela Agenda. Os registros em `batismos` são o registro reconhecido: preserve-os, salvo decisão em contrário.

## Encaminhamento

A candidata rc.9 segue para revisão técnica (Codex) e homologação independente (Work). A promoção a produção depende de autorização expressa do diretor para a versão e o SHA específicos (DEC-014).
