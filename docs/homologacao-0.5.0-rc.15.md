# Gênesis | Gestão · 0.5.0-rc.15

## Escopo

A Central de Demandas da Comunicação abre solicitações internas e de lideranças locais de eixo. O painel de Gestão respeita o seletor institucional de campus. A liderança explicitamente atribuída pode acompanhar a fila, registrar triagem e prazo acordado, escolher responsáveis, aprovar e concluir sem anexos. O solicitante acompanha suas próprias demandas e o histórico de situações. Os responsáveis encontram seus avisos de atribuição no menu do usuário.

A Gestão United cadastra a equipe da Central usando fichas ativas já existentes. Essa atribuição vale para o campus selecionado. A atribuição de Gestão United por si só permite configurar a equipe, sem conceder acesso à fila. O primeiro cadastro de liderança deve usar uma ficha de teste de outra pessoa, pois o sistema impede autoatribuição.

## Banco e testes

- Migração `20261203161324_adendo11_comunicacao_demandas_rc15.sql`. Cria quatro tabelas privadas com RLS, seis RPCs autenticadas e registro de impacto de processo. Reutiliza cadastro único, competências locais de eixo, sessão de Gestão e auditoria institucional.
- `supabase/tests/adendo11_comunicacao_demandas.sql` executado em homologação com cadastros e sessões fictícias em transação revertida. Valida abertura, atribuições múltiplas, prazo original e acordado, conclusão, vistas pessoais, isolamento Bahia/Rio, acesso direto, sessão pessoal simultânea, idempotência, controle de versão concorrente e RLS.
- `tests/browser-rc15.mjs` validou abertura, triagem, campus e sessão pessoal no Chromium a 390, 768 e 1440 px. Os testes de interface simularam a API. O teste SQL exercitou separadamente as RPCs reais.
- Regressões da rc.14 no navegador e da matriz de 2FA e ciclo mensal no Supabase passaram. Nenhum e-mail ou WhatsApp externo foi disparado em teste.

## Processos e reversão

O impacto `comunicacao-demandas` registra revisão pendente do fluxo da Central. Para reverter a interface, restaurar a implantação anterior do Cloudflare Pages. As tabelas privadas novas podem ser preservadas, com as operações bloqueadas por revogação das seis RPCs da rc.15. Qualquer reversão de banco deve preservar os históricos e restaurar a função de elegibilidade de sessão da rc.14 após revisão. A implantação usa o banco de homologação e a hospedagem existentes, sem recurso pago adicional.

## Dependências pendentes

Antecedência mínima, aprovação técnica delegada, validação do conteúdo pelo solicitante, complementos, eventos, painel de indicadores, biblioteca e integração do protótipo operacional de Escalas permanecem abertos. Ainda é necessário ampliar as origens para lideranças pastorais, ministeriais e temporárias pelos respectivos vínculos oficiais. Os avisos internos da rc.15 são acessíveis no menu do usuário, sem integração com a Central geral de Notificações. O HTML aprovado continua sendo a referência para o leiaute de Escalas.
