# Homologação · Adendo 15 · Etapa 04 · Motor de Cursos · 0.5.8-rc.6

Escopo: A15-12 (catálogo, turmas, aulas na Agenda), A15-13 (inscrições, celular, vagas, presença por aula) e A15-14 (quatro funções, designação e atuação efetiva, histórico).

Ambiente: Supabase de homologação `parpcubvauslnoxszdis`. Produção (`qhofpjdqbirwbpdiffnk`) **não alterada**.

## Migrações (homologação)

| Versão | Conteúdo | MD5 (statements = arquivo) |
| --- | --- | --- |
| `20261205012900_adendo15_cursos` | Tabelas `ministerio_liderancas`, `cursos`, `curso_edicoes`, `curso_aulas`, `curso_atuacoes`, `curso_inscricoes`, `curso_presencas` e `curso_historico` (deny-all); helpers privados; 18 RPCs autenticadas | `e18055204456ea1be14db05f83cc8f0f` |
| `20261205122246_adendo15_cursos_variaveis` | Correção 42P01: variáveis locais renomeadas em `curso_salvar`, `curso_aula_salvar` e `curso_atuacao_definir`. O teste detectou o defeito | `65dc8750504c59224cef18ea07e84dd6` |
| `20261205122804_adendo15_cursos_inscricao_propria` | `curso_inscrever_proprio`: inscrição própria com a pessoa da sessão, sem enviar o identificador ao navegador. As regras continuam em `curso_inscrever` | `8c28f15c4cafb82499c5294a4827111f` |

Para conferir, compare `md5(array_to_string(statements,E'\n'))` em `supabase_migrations.schema_migrations` com o `md5sum` do arquivo. Há 17 migrações na homologação desde 04/12, todas versionadas nesta branch.

**Promoção a produção:** consolide `012900` e `122246` numa única migração com as funções corrigidas. Não reaplique as versões de homologação.

## Interface

| Arquivo | Conteúdo |
| --- | --- |
| `public/cursos.js` (novo) | **Gestão:** cursos e turmas, lideranças ministeriais e minhas turmas.<br>**Detalhe da turma:** situação, dados, QR e link, aulas, atuações (confirmação após o início), inscrições com busca de 3 letras, presença por aula iniciada, reposição e histórico. |
| `public/cursos.js` · "Meus cursos" | Turmas abertas e inscrição própria, com celular exigido quando o cadastro não tem um. Inclui link `?turma=` e QR, presença própria e histórico de atuação. |
| `public/app.js` | Página `cursos` só nos campus em que `cursos_contexto` devolve conteúdo. "Meus cursos" fica no menu do usuário, no início Genesiano e na navegação Genesiana. |
| `public/index.html` | Versão 0.5.8-rc.6 |

## Testes executados

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/adendo15_cursos.sql` | **Integrado**: SQL real em homologação, transação com ROLLBACK, dados fictícios, 2 campi e 9 perfis (admin Bahia, líder da Trilha, coordenador, professor e monitor, 2 genesianos, admin Rio, genesiano Rio, adjunto) mais um contato do Connect | Aprovado, com a inscrição própria por `curso_inscrever_proprio` e a origem própria × liderança. Resíduo: 0 linhas. |
| `tests/navegador-estabilizacao.mjs` | Chromium com **API simulada**, 320 e 390 px | Aprovado 4 de 4 execuções. Cobre: catálogo, turma sugerida e importada, QR, aula com início sem término recusada, aula incluída, confirmação de atuação, presença, inscrição pela liderança, fechamento com versão, encerramento de liderança e Meus cursos pelo link com celular obrigatório. |
| `tests/navegador-estabilizacao.mjs` (sincronização) | Correção do teste | Corrida corrigida no teste. `login.js` ignora a troca de modo enquanto a anterior não termina, e o teste clicava antes disso. Ele agora espera o fim do carregamento. Falhava também na versão base (1 de 3). Nenhuma asserção foi afrouxada. |
| `connect-etapa02`, `login-toque`, `browser-voluntario`, `meu-cadastro-053` | Regressão | Aprovados |
| `estabilizacao-052` | Regressão | Falha conhecida e legada (seletor removido), sem relação com esta entrega |
| Advisors de segurança | Supabase | Só padrões intencionais. Nenhuma RPC de Cursos é executável por `anon`. |

## Limitações (não marcadas como concluídas)

| Item | Situação |
| --- | --- |
| Interface contra o banco real | Não houve teste ponta a ponta. A interface foi validada com API simulada e as regras pelo SQL integrado. Por isso A15-12, A15-13 e A15-14 ficam 🟡. |
| Concorrência paralela de inscrições | O bloqueio `FOR UPDATE` na turma foi verificado por desenho e por teste sequencial. Duas sessões simultâneas não foram executadas. |
| Prévia Cloudflare | Não acessível a partir do contêiner |
| Produção | Nada aplicado |

## Decisões técnicas a validar (sem regra institucional explícita)

| Ponto | Implementação atual |
| --- | --- |
| Quem designa a liderança ministerial | `admin_campus` ou líder do eixo no campus (A01). Sem TOTP. Ninguém designa a si mesmo. |
| Escopo do catálogo | O catálogo é global por ministério e editável por líder do ministério em qualquer campus. As turmas são por campus. |
| Designação de coordenador e adjunto | Somente a liderança ministerial. A coordenação designa professor e monitor. |
| Contatos do Connect | Só podem ser inscritos em turma "aberta a contatos do Connect" |
| Reposição | Só no mesmo campus e só quando o curso permite |
| Link público de inscrição | Não implementado: depende do aviso de privacidade (A01 §30) e da regra de menores |
| Medalhas e pontuação | Não implementadas: regra não aprovada |
| Equivalência curricular entre cursos | Não implementada. A chave curricular só se preserva na importação dentro do mesmo curso. |

## Reversão

1. **Interface:** reverta o commit `dbff1ca`. Os assets voltam à rc.5 e Cursos e Meus cursos saem da navegação.
2. **Banco (homologação):** crie uma migração corretiva que revogue de `authenticated` as funções `ministerio_lideranca_definir`, `cursos_contexto`, `curso_*` e `cursos_meus`. As tabelas e o histórico permanecem para auditoria. A remoção física só ocorre com decisão expressa.
