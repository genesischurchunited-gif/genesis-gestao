# Publicação 0.5.6 · Adendo 14 · 03/12/2026

Clayton conferiu a candidata em homologação e autorizou expressamente a publicação. Foram promovidos os ativos avaliados, com a configuração de produção preservada. A seleção do campus pelo vínculo, da 0.5.5, continua aplicável.

- A14-01 a A14-04. Menu Gestão/Eixos, organograma com exportação A4 paisagem, Agenda com quatro níveis de visibilidade e navegação por abas na Comunicação. Escalas apresenta as necessidades de serviço da Agenda e Biblioteca apresenta as referências das demandas. Os fluxos ministeriais completos correspondentes seguem no escopo registrado.
- A14-05. [Evidências da candidata](homologacao-adendo-14.md). O Supabase de homologação confirmou login, alternância, campus, catálogo de 6 eixos e 24 componentes e permissões. O Chromium cobriu a interface responsiva, e o responsável aprovou a candidata após conferi-la. O teste específico em Safari/iOS físico não foi documentado como executado pelo agente.
- Ensaio no banco de produção em transação revertida. Validou o DDL, a resposta da Agenda pública, a execução da consulta da Comunicação apenas por sessão autenticada na camada de grants e o registro dos três alertas. As restrições por perfil e campus também foram exercitadas com dados fictícios em homologação.
- A entrega utiliza Supabase, GitHub e Cloudflare Pages já existentes, sem custo adicional.

## Reversão

Se necessário, restaurar os ativos da [implantação 0.5.5](https://github.com/genesischurchunited-gif/genesis-gestao/commit/e73b42d52cb36d528f3300835d0742aa51c4a978) pelo histórico do Cloudflare Pages ou por um commit que restaure os caminhos publicados. O frontend anterior continua compatível com o esquema ampliado. Preservar os níveis de visibilidade gravados na versão nova e os alertas institucionais. Qualquer reversão das funções deve ser planejada separadamente e só pode restringir o esquema após verificar que não há registros que dependam das novas visibilidades.

## Verificação após publicação

- Cloudflare Pages serviu a versão 0.5.6 em https://genesis-gestao.pages.dev/.
- Supabase de produção registrou as três migrações nos identificadores `20261203232112`, `20261203232115` e `20261203232117`. Foram confirmados três alertas, o retorno da Agenda pública e a restrição de execução anônima na consulta interna da Comunicação.
- [Commit dos ativos publicados](https://github.com/genesischurchunited-gif/genesis-gestao/commit/6c24d7b8d90b450dc1d7262d4a0587470056ae6a).
