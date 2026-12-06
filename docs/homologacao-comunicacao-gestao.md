# Correção · Comunicação para a Gestão sem pessoa vinculada

**Data:** 06/12/2026 · **Responsável:** Claude (Engenharia) · **Ambiente:** Supabase de homologação `parpcubvauslnoxszdis`. Produção não alterada nem publicada.

**Origem:** DIAG-COMUNICACAO-HOMOLOGA-20261206 e DIAG-COMUNICACAO-MASTER-20261206 (Sol), DIR-CODEX-COMUNICACAO-RC7-20261206 (Codex). A Gestão/Master via Comunicação no menu, mas a abertura do painel falhava com "Painel indisponível" (42501) no Homologa oficial (rc.7).

## Causa

- `comunicacao_contexto` lista o campus para quem tem gestão (`permite('gestao')`), sem exigir pessoa vinculada.
- `comunicacao_painel` e `comunicacao_necessidades_agenda` recusavam antes de avaliar a gestão quando o usuário interno não tinha pessoa vinculada.
- Leitura agregada do banco de homologação, sem dados pessoais: a única conta de gestão global com e-mail pessoal não tem pessoa vinculada. A correspondência com a sessão do diretor é provável, não comprovada.

## Correção (migração `20261206042756_comunicacao_gestao_sem_pessoa`)

- Retirada somente a exigência de pessoa da primeira barreira das duas funções.
- Mantidos: sessão válida, Modo Genesiano, campus ativo, mapa consultável e a autorização (líder, gestão ou eixo). Privilégios inalterados (`anon` sem execução).
- Sem pessoa, não há papel de líder, eixo nem "minhas demandas". A gestão vê a equipe e as configurações, como na regra existente.
- Inalterados: indicadores (só líder ou eixo) e abertura de demanda (exige pessoa).
- Nenhuma tela mudou. A correção vale para todas as versões servidas no Homologa, porque o banco é compartilhado.

MD5: arquivo sem a quebra final = banco = `00987ef1f06a9fffb4f55a2ca4c3149d`.

## Testes (integrados, dados fictícios, ROLLBACK)

| Teste | Resultado |
| --- | --- |
| Reprodução antes da correção: gestão sem pessoa vê o campus e recebe 42501 | ✅ Defeito reproduzido |
| `supabase/tests/comunicacao_gestao_sem_pessoa.sql`, com a correção em transação e depois de aplicada | ✅ Aprovado |
| `supabase/tests/adendo14_agenda_e_comunicacao.sql` (regressão de visibilidade e campus) | ✅ Aprovado |

O teste novo cobre: gestão sem pessoa abre o painel e as necessidades da Agenda; gestão com pessoa inalterada; sem atribuição (com e sem pessoa) recusado no contexto, no painel e nas necessidades; campus nulo e inativo recusados; indicadores seguem restritos; sessão inválida e ausência de sessão recusadas.

**Não executado:** abertura na interface do Homologa com conta real ou Master fictícia (a conta Master fictícia está bloqueada por haver cadastros reais no Homologa); Safari iOS.

## Reversão

Reaplicar as definições anteriores das duas funções, com `pessoa is null or` na primeira barreira (texto em `pg_get_functiondef` anterior, registrado nesta frente). Não há alteração de dados.
