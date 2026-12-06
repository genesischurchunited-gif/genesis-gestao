# Homologação · Adendo 15 · Etapa 05 · Trilha e Gabinete · 0.5.8-rc.8

Requisitos: A15-15 (Trilha), A15-16 (Gabinete Pastoral) e A15-17 (requisitos para servir). Ambiente: Supabase de homologação `parpcubvauslnoxszdis`. Produção (`qhofpjdqbirwbpdiffnk`) **não alterada**.

## Situação

| Requisito | Situação | Motivo de não estar 🟢 |
| --- | --- | --- |
| A15-15 · Trilha | 🟡 Parcial | Banco integrado e testado. Interface testada só com API simulada. Falta o teste ponta a ponta da interface contra o banco. |
| A15-16 · Gabinete | 🟡 Parcial | Falta definir a secretaria (terceiro perfil de agendamento) e a assinatura do Termo por responsável legal de menor. O texto oficial do Termo do Genesiano não está publicado. |
| A15-17 · Servir | 🟡 Parcial | A integração com `voluntario_elegivel` (A12) e os lembretes de 30 dias aguardam decisão. A revogação de exceção existe só por RPC. |

## O que foi reutilizado (sem duplicar módulos)

| Estrutura existente | Uso na Etapa 05 |
| --- | --- |
| Motor de Cursos (`cursos`, `curso_edicoes`, `curso_aulas.chave`, `curso_presencas`) | Turmas, aulas, inscrições, presença e reposição da Trilha. A contagem usa a chave curricular das aulas. |
| Liderança ministerial (`ministerio_liderancas`, componente `trilha`) | Liderança da Trilha |
| Termo do Genesiano (`termos_lgpd` com finalidade `genesiano` + `aceites_lgpd`) | Assinatura ao final das aulas, antes do Gabinete |
| Agenda (tipo `atendimento`, `agenda_compromissos`) | Gabinete como atividade de gestão e compromisso no calendário do pastor |
| `pastoral_trilha` (Etapa 03) | Contatos encaminhados à Trilha aparecem no painel |
| `exigir_totp_recente`, `iniciar`, `auditar` | 2FA, idempotência e auditoria por hash |

## Migração

| Versão | Conteúdo | MD5 (statements = arquivo) |
| --- | --- | --- |
| `20261205133702_adendo15_trilha_gabinete` | 6 tabelas em `genesis_private` (deny-all RLS), 9 helpers privados, gatilho de presença e 15 RPCs públicas (só `authenticated`) | `029cacef35116d636d508a3b95c825f4` |

Aplicada uma única vez. Não houve correção posterior.

## Regras implementadas

| Regra | Implementação |
| --- | --- |
| Três aulas em qualquer ordem e turma, sem dupla contagem | `trilha_aulas` retorna os números distintos (1, 2, 3) pelas chaves do currículo. Também conta presenças como contato do Connect já vinculado ao cadastro. |
| Currículo | Definido uma vez pela liderança da Trilha, a partir de uma turma com exatamente três aulas. A ordem das aulas define os números. |
| Turma montada do zero | Equivalência explícita, aula por aula, com histórico `aula_equivalencia`. Uma aula por número em cada turma. A equivalência reabre a verificação de pendências. |
| Pendência de Gabinete | Aberta automaticamente pelo gatilho na presença que completa a terceira aula. Uma por pessoa, ou por contato ainda sem cadastro. |
| Painel | Inscritos nas turmas da Trilha, contatos encaminhados e pendências, com resumo por fase. Mostra telefone e situação, nunca o parecer. |
| Pastores do Gabinete | Designados pela liderança da Trilha ou pelo admin do campus. Sem autodesignação; só genesiano do campus. |
| Agendamento | A liderança agenda para qualquer pastor designado; o pastor agenda só para si. Data futura e duração de até 8 h. Atividade "Gabinete Pastoral" com visibilidade de gestão e sem o nome do atendido; compromisso no calendário do pastor. Controle de versão (40001). |
| Reagendamento e cancelamento | O reagendamento transfere o compromisso. O cancelamento devolve a pendência a "aberto" e cancela a atividade. Nenhum dos dois conclui o Gabinete. |
| Realização | Só pelo pastor do agendamento. Exige o Termo do Genesiano assinado (A01 §18). |
| Parecer | Opcional. Só o pastor autor lê. Histórico e painel não trazem o conteúdo. |
| Termo do Genesiano | Assinatura própria ao final das três aulas, ou antes com exceção de Trilha. Usa o termo `genesiano` publicado vigente. Menor é recusado. |
| Autorizações excepcionais (A01 §17) | Admin do campus ou gestão United com 2FA recente, justificativa de 10 a 1000 caracteres, sem autoconcessão, revogáveis com motivo. Não marcam requisito como cumprido. O Termo nunca é dispensado. A dispensa de Gabinete mantém aviso permanente. |
| Requisitos para servir | Checklist separado (situação, batismo, Termo, Trilha, Gabinete, idade mínima, responsável de menor, GC como alerta). Não cria vínculo nem escala. |

## Interpretações técnicas para validação do diretor

| Ponto | Implementação provisória |
| --- | --- |
| Quem designa pastores do Gabinete | Liderança da Trilha ou admin do campus |
| Pastor agenda para outros pastores | Não; só para si |
| Agendar sem Termo | Permitido; o Termo é exigido na realização |
| Leitura do parecer | Só o autor |
| "Master" e "Gestor" (A01 §17) | Não há papel Master. Foram usados `admin_campus` e a gestão United. |
| Secretaria (A15-16) | Não existe esse papel no sistema. **Pendente.** |
| Termo de menor pelo responsável legal | Recusado no fluxo próprio. **Pendente** (depende da regra de menores). |
| Lembretes de 30 dias da dispensa de Gabinete (A03 §31-33) | Não implementados |
| `servir_requisitos` × `voluntario_elegivel` (A12) | Não integrados, para não alterar a regra aprovada do A12 |
| Texto oficial do Termo do Genesiano | Não publicado em homologação. Nenhum texto foi criado; o teste usa um termo fictício dentro da transação. |
| Currículo | Definido uma única vez por curso; a mudança exige nova decisão |

## Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/adendo15_trilha_gabinete.sql` | **Integrado**: SQL real em homologação, transação com ROLLBACK, dados fictícios | Aprovado na 2ª execução. A 1ª falhou por erro do próprio teste (alias de `with ordinality`); todas as asserções anteriores passaram. Nenhuma asserção foi afrouxada. |
| `supabase/tests/adendo15_cursos.sql` | Integrado (regressão do gatilho em `curso_presencas`) | Aprovado |
| `adendo15_connect_fluxos.sql` | Regressão | Não reexecutado: nenhum objeto que ele usa foi alterado. O painel só lê `connect_historico`. |
| `tests/navegador-estabilizacao.mjs` (nova seção Trilha e Minha Trilha) | Chromium, **API simulada**, config fictícia | Aprovado, inclusive 320/390 px sem rolagem horizontal |
| `config-ambientes`, `connect-etapa02`, `login-toque`, `browser-voluntario`, `meu-cadastro-053` | Regressão | Aprovados |
| Verificação pós-teste | Consulta | Resíduo 0: pessoas, contas, pendências, currículo e termos `genesiano`. `anon` não executa nenhuma RPC nova. |

**Cobertura do teste integrado:**
- Superfície: tabelas sem acesso direto; 15 RPCs sem `anon`.
- Contexto e currículo:
  - Contexto por papel: líder, pastor, sem papel, outro campus.
  - Currículo: outro campus, admin sem liderança, turma com duas aulas, idempotência, redefinição.
- Contagem e pendência:
  - Contagem fora de ordem, entre turmas e com equivalência; aula repetida não conta duas vezes.
  - Pendência automática para pessoa, para contato sem cadastro e para contato vinculado.
- Painel por fase; recusa a genesiano sem papel, a admin de outro campus e no Modo Genesiano.
- Gabinete:
  - Designação: genesiano, admin de outro campus, autodesignação, pessoa de outro campus, duplicidade.
  - Agendamento: pastor para outro pastor, data passada, pastor não designado, versão antiga, genesiano.
  - Agenda e compromissos; reagendamento; cancelamento por pastor não designado e sem motivo; volta a "aberto".
  - Realização por outro pastor, pela liderança e sem Termo.
- Termo: assinatura (sem termo publicado, termo inexistente, duplicada, menor, sem as aulas).
- Parecer: autor, liderança, outro pastor e atendido.
- Histórico completo.
- Exceções: sem 2FA, liderança com 2FA, autoconcessão, justificativa curta, outro campus, revogação.
- Requisitos para servir: pessoa concluída, menor com dispensa, líder ministerial, outro campus, sem liderança, admin do Rio.
- Auditoria.

## Interface (`public/trilha.js`)

- **Trilha e Gabinete** aparece na navegação de gestão só nos campus em que `trilha_contexto` devolve papel.
- **Acompanhamento:** indicadores por fase, filtro e ações por pessoa:
  - Agendar ou reagendar, cancelar e registrar realização com parecer opcional.
  - Ler o próprio parecer e consultar o histórico.
  - Conceder autorização excepcional (admin).
- **Currículo:** definição e equivalência.
- **Pastores do Gabinete:** designação e encerramento.
- **Requisitos para servir:** consulta.
- **Minha Trilha** em "Meus cursos": aulas, Termo, Gabinete e assinatura do Termo publicado.
- Segue os componentes existentes (Design System 2.1): `gn-panel`, `gn-module-tabs`, `gn-stats` e `gn-connect-line`.

## Reversão

1. **Interface:** reverter o commit rc.8; `trilha.js` deixa de ser carregado.
2. **Banco:** escrever uma migração inversa que remova o gatilho `trilha_presenca_gabinete`, as 15 RPCs, os helpers e as 6 tabelas, nessa ordem. Antes, exportar `gabinete_historico`, `gabinete_pareceres` e `trilha_excecoes` se houver dados. Os aceites do Termo ficam em `aceites_lgpd` e são preservados. As equivalências gravadas em `curso_aulas.chave` permanecem e não afetam o motor de Cursos.

## Encaminhamento

A candidata rc.8 segue para revisão técnica (Codex) e homologação independente. Promoção a produção somente com aceite expresso do diretor.
