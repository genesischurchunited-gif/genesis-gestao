# Gênesis | Gestão · 0.5.5

A14-01. A abertura utiliza o campus do vínculo ativo da própria pessoa quando ele está na lista autorizada da página. Vínculo principal tem precedência sobre vínculo simultâneo. Na ausência de vínculo aplicável, vale a seleção padrão anterior. Os demais campus continuam disponíveis conforme as permissões vigentes.

## Evidências

- Supabase de homologação. [Teste SQL](../supabase/tests/adendo14_campus_vinculo.sql) passou com dados fictícios e rollback. Cobre vínculo principal e simultâneo, vínculo encerrado, isolamento da conta e manutenção da sessão inicial restrita.
- Chromium. [Suíte de regressão](../tests/navegador-estabilizacao.mjs) passou. A alternância para Gestão selecionou Bahia para Master global fictício e manteve United e Rio no seletor.
- Campus inicial é parte do A14-01. A reorganização visual mais ampla do menu, o Mapa Institucional, a Agenda e a Comunicação continuam com as respectivas situações na matriz.

- Produção. Migração Supabase `20261203223353` confirmada, com execução restrita a sessões autenticadas. HTML e JavaScript da versão publicados e comparados com os arquivos testados. O campus de vínculo da conta que relatou o problema foi confirmado no banco. O acesso no aparelho da pessoa permanece sem confirmação direta.

## Reversão

Restaurar os ativos da 0.5.4. O novo campo da resposta do Supabase é aditivo e a versão anterior o ignora. Se necessário, restaurar a definição anterior da função por migração corretiva. Nenhum cadastro ou vínculo é gravado pela função.
