# Homologação · Adendo 15 · Ordem de Execução nº 02 · 0.5.8-rc.7

Correções da revisão técnica do Codex de 05/12/2026. Ambiente: Supabase de homologação `parpcubvauslnoxszdis`. Produção (`qhofpjdqbirwbpdiffnk`) **não alterada**.

> O relatório do Codex não está no repositório nem nos PRs. Os achados usam a numeração CDX-01 a CDX-08, igual à dos itens 1 a 8 da Ordem de Execução nº 02.

## Situação da candidata

| Item | Situação |
| --- | --- |
| Interface rc.7 (CDX-02) | Pronta na branch e com testes aprovados |
| Preparo do Cadastro Base `20261205004455` (CDX-03) | **Aplicado** em homologação |
| Migração corretiva `20261205131013_oe02_correcoes_codex` (CDX-01, 05, 06) | **Aplicada** em homologação em 05/12/2026, às 10h10, com autorização expressa do diretor, dada exclusivamente para homologação. A primeira solicitação de confirmação expirou sem resposta; a segunda foi aprovada. |
| Testes SQL | 6 de 6 aprovados em homologação (transação com ROLLBACK, dados fictícios). Resíduo de teste: 0. |

## Correções por achado

| Achado | Prioridade | Correção | Arquivo(s) | Teste | Situação |
| --- | --- | --- | --- | --- | --- |
| CDX-01 · autorização de `connect_publico_definir` | Crítica | A autorização passa a ser positiva e explícita no servidor: `autorizado is not true` → 42501. Antes, a expressão `not (papel='lider' or admin)` resultava em NULL para quem não tinha papel no Connect, e o IF não recusava. A varredura encontrou o mesmo defeito em `curso_inscricao_cancelar` (inscrição de contato sem pessoa), corrigido igualmente. | `20261205131013_oe02_correcoes_codex.sql` | `supabase/tests/oe02_correcoes_codex.sql`: auxiliar, integrante, genesiano sem papel, admin e líder de outro campus, Modo Genesiano, campus nulo ou inexistente e anônimo, todos recusados sem gravação. Positivos: líder e admin do campus, e líder do Rio somente no Rio. `adendo15_cursos.sql`: genesiano e admin de outro campus não cancelam inscrição de contato. | 🟢 Aprovado (integrado) |
| CDX-02 · seleção de ambiente | Crítica | `config.js` usa uma lista fechada: somente `genesis-gestao.pages.dev` seleciona produção. Prévias `*.genesis-gestao.pages.dev` (um nível) usam homologação. Qualquer outro endereço recebe configuração nula e não conecta. O formulário `/conhecer/` mostra "indisponível". | `public/config.js`, `public/conhecer/conhecer.js` | `tests/config-ambientes.mjs` (11 endereços, inclusive imitações, subdomínio aninhado, localhost e IP) | 🟢 Aprovado (teste local do código) |
| CDX-03 · sequência do Cadastro Base | Alta | Nova migração `20261205004455`, anterior a `004456`. Ela move os valores de `connect_publico.instagram` para a tabela de transição `genesis_private.migracao_connect_instagram` (deny-all) e limpa a origem. Assim, a cópia de `004456`, com a verificação `{4,300}` inválida, não avalia nenhuma linha. Nenhuma migração aplicada foi alterada. | `20261205004455_a15c01_preparo_instagram.sql` | Simulação em tabelas temporárias em `oe02_correcoes_codex.sql`: sem preparo, falha; com preparo, passa e preserva o valor | 🟢 Aplicado; simulação aprovada |
| CDX-04 · migração de Cursos | Alta | `20261205012900_adendo15_cursos.sql` já estava versionada nesta branch (conferido com `git ls-tree` na remota). Ela não está em `main` nem em `integracao/adendo-15` porque a integração ainda não ocorreu. | — | MD5 `e18055204456ea1be14db05f83cc8f0f` (statements = arquivo, rc.6) | 🟢 Verificado |
| CDX-05 · Instagram duplicado | Alta | O Cadastro Base passa a ser a única fonte. Valores válidos do Connect e da transição passam para `campus_redes` quando o campus não tem Instagram; os inválidos ficam na transição para revisão manual. `base_instagram` lê só redes ativas, sem retorno ao valor antigo. `connect_publico_config` e `connect_painel` usam essa função. A coluna `connect_publico.instagram` é removida, e a interface do Connect não envia mais Instagram. | Migração corretiva, `public/connect.js` | `oe02_correcoes_codex.sql`: ativo aparece no formulário, painel, biblioteca e redes; inativado some de todos. `adendo15_connect_publico.sql` atualizado. | 🟢 Aprovado (integrado) |
| CDX-06 · alerta de contribuição | Alta | O alerta vai a todo pastor responsável e a toda Tesouraria ativos, inclusive ao autor. O campo `autor_destinatario` identifica esse caso. | Migração corretiva | `a15c01_cadastro_base.sql` atualizado: Tesouraria autora recebe 2; pastor autor recebe o da própria troca | 🟢 Aprovado (integrado) |
| CDX-07 · matriz de aceite | Média | Matriz única oficial em Excel `docs/adendos/15-matriz-aceite.xlsx`, com abas Matriz oficial, Resumo (fórmulas) e Legenda. A15-02 tinha 7 colunas e foi corrigida. As situações foram padronizadas em 🟢/🟡/🔴/⚪, com coluna Origem (A15 / C01). O CSV foi retirado e os links foram atualizados. | `15-matriz-aceite.xlsx` | Recalculado no LibreOffice: 38 linhas (22 A15 + 16 C01); 5 🟢, 27 🟡, 6 ⚪ | 🟢 |
| CDX-08 · Adendo 15 desatualizado | Média | A15-07 e §11 trazem a regra decidida das três tentativas: tentativas consecutivas; tentativas com menos de 24 h de intervalo contam como uma; reabertura zera a contagem. O §11 registra o Cadastro Base como fonte única do Instagram. DEC-013 registra as decisões da OE-02. | `15-connect-cursos-jornada.md`, `DECISOES.md` | Revisão documental | 🟢 |

## Achado adicional durante a correção

Os testes de navegador assumiam que `127.0.0.1` usava o endereço de produção. O autocadastro chegava a consultar `/auth/v1/settings` de **produção**, uma leitura pública sem gravação. Agora todos os testes de interface servem um `config.js` fictício (`https://teste.invalid`) e interceptam a consulta de Auth. A asserção falha se algum teste apontar para um Supabase real.

## Migrações

| Versão | Situação | MD5 |
| --- | --- | --- |
| `20261205004455_a15c01_preparo_instagram` | Aplicada em homologação. A versão é anterior às já aplicadas, por isso foi registrada em `supabase_migrations.schema_migrations` na mesma transação da execução, como faz `migration repair`. | `8260f9537dcedd74f92ac24d95c482a9` (statements = arquivo) |
| `20261205131013_oe02_correcoes_codex` | Aplicada em homologação. O arquivo foi normalizado sem a quebra de linha final, para igualdade exata com os statements registrados. | `e0c6589494731e6b1126e3c87a552409` (statements = arquivo) |

**Promoção a produção:** consolidar `004455` + `004456` + `004942` e a migração corretiva numa sequência única. Antes de qualquer cópia, a verificação de URL deve estar corrigida. Não reaplicar versões de homologação.

## Testes executados nesta rodada

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `tests/config-ambientes.mjs` | Unitário (`vm`) | Aprovado |
| `navegador-estabilizacao`, `connect-etapa02`, `login-toque`, `browser-voluntario`, `meu-cadastro-053` | Chromium, **API simulada**, config fictícia | Aprovados |
| `estabilizacao-052` | Regressão | Falha conhecida e legada (seletor `.gn-map-axis` removido) |
| `oe02_correcoes_codex.sql` (CDX-01, 03, 05) | **Integrado**: SQL real em homologação, ROLLBACK, dados fictícios | Aprovado |
| `a15c01_cadastro_base.sql` (CDX-06) | Integrado | Aprovado. Ajuste no teste: a checagem por posição do alerta virou checagem por existência, porque três alertas na mesma transação empatam em `criado_em`. Nenhuma asserção foi afrouxada. |
| `adendo15_connect_publico.sql` | Integrado (regressão atualizada) | Aprovado |
| `adendo15_cursos.sql` (cancelamento de inscrição de contato) | Integrado | Aprovado |
| `a15c01_redes_campus.sql`, `adendo15_connect_fluxos.sql` | Integrado (regressão) | Aprovados |
| Verificação pós-teste | Consulta | 0 usuários, 0 redes e 0 pessoas dos testes de hoje. Entre as funções alteradas, `anon` executa só `connect_publico_config`, pública por decisão. |

## Reversão

1. **Interface:** reverter o commit rc.7. O `config.js` anterior volta a mapear endereços desconhecidos para produção, por isso não é recomendado.
2. **`004455`:** os valores estão em `genesis_private.migracao_connect_instagram`. Para restaurar: `update connect_publico p set instagram=m.instagram from migracao_connect_instagram m where m.campus_id=p.campus_id`. Isso só vale antes da migração corretiva.
3. **Migração `20261205131013`:** escrever uma migração inversa que recrie a coluna `instagram`, a assinatura de 4 argumentos e as versões rc.5 de `base_instagram`, `connect_publico_config`, `connect_painel` e `cadastro_contribuicao_salvar`. Os valores de Instagram copiados permanecem em `campus_redes`.

## Encaminhamento

A candidata rc.7 (migração aplicada e testes aprovados) segue para revisão técnica (Codex) e homologação independente. A prévia do Cloudflare não é acessível a partir do contêiner.
