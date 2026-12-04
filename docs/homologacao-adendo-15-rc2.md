# Adendo 15 · 0.5.8-rc.2

Base consolidada dos commits Claude `660f80a249d20569afea67469fdb0d6582bd9505` e Codex `73d45118a2cbbc77c884f04741d87e383454c720`. Um único pacote A15 permanece no índice. Os dois SQLs de tentativas foram recuperados do histórico da homologação, com os identificadores originais, sem reaplicação. A candidata incorpora o cliente Supabase local e a CSP revisada do Claude. Prévia isolada: https://homologacao-adendo-15.genesis-gestao.pages.dev/. A prévia antiga do PR #5 conserva sua configuração histórica e não é ambiente de teste do Connect.

Migração nova de homologação: `20261204213239_adendo15_connect_encaminhamentos_gc`. Adiciona encaminhamento do Connect ao líder ativo de um GC do mesmo campus, com pendência no painel de GCs, confirmação e devolutiva no Connect. O encaminhamento não cria vínculo e o destinatário recebe o mínimo necessário para identificar a solicitação. O Connect mostra o contador de tentativas e a indicação de encerramento automático. As RPCs exigem o Modo Gestão e aplicam os escopos do contato e do grupo. Preserva os dados do campus.

## Evidências

- [SQL de integração](../supabase/tests/adendo15_connect_fluxos.sql): executado antes e depois da migração em homologação, com rollback. Exercita rejeição entre campi, destinatário, idempotência do encaminhamento aberto, recebimento, devolutiva, reinício após contato efetivo e reabertura, intervalo de 24 horas e encerramento por três tentativas contadas.
- [Suíte Chromium](../tests/navegador-estabilizacao.mjs): interface com respostas controladas, contador, encaminhamento, devolutiva e regressões de navegação, Agenda, Comunicação e TOTP. Aceite em Safari/iOS real ainda pendente.
- [Matriz vigente](adendos/15-matriz-aceite.csv), com evidência por requisito. Escopo parcial da etapa anterior em [Connect interno](homologacao-adendo-15-connect.md).

- Cloudflare: `0.5.8-rc.2`, configuração do Supabase de homologação e hashes dos dois JavaScripts alterados conferidos. A produção respondeu na 0.5.6. [Commit publicado](https://github.com/genesischurchunited-gif/genesis-gestao/commit/2b5615066ad01eb8f1490ee192e92507dba2c4e0) · [PR #7](https://github.com/genesischurchunited-gif/genesis-gestao/pull/7).

## Reversão e pendências

Reverter os ativos da candidata preservando as tabelas e a auditoria. Se for necessário suspender o novo fluxo, revogar as RPCs por migração corretiva, sem apagar encaminhamentos. Produção depende de aceite específico. Faltam o cadastro público com seus controles, o fluxo de cuidado pastoral, Equipe Pastoral e Café, Cursos, Trilha, Gabinete, Escola do Batismo, Jornada e as demais integrações independentes. Infraestrutura existente, sem custo adicional.
