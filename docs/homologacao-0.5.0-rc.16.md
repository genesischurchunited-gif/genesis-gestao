# Gênesis | Gestão · 0.5.0-rc.16

## Comunicação

A Visão geral e a fila de Demandas seguem os recortes correspondentes de `docs/prototipos/07-comunicacao.html`. A fila possui ação de nova solicitação, filtro para os registros carregados, cartões e acesso à gestão de cada demanda. A Visão geral usa filtros de período, origem, solicitante e tipo. Campus permanece no seletor institucional. Uma liderança local de eixo recebe seu próprio recorte e a liderança da Comunicação recebe o recorte do campus.

O painel calcula no Supabase totais de solicitações, atendidas, não atendidas, pendentes, pendentes após o prazo acordado, média de horas das concluídas e agrupamentos por origem, pessoa, tipo e carga da equipe. A coorte é definida pela criação da demanda no intervalo selecionado, usando o fuso do campus. A carga conta uma demanda para cada responsável ativo. A antecedência mínima aguarda a definição da unidade institucional de contagem.

A liderança pode pedir complemento na própria demanda. A liderança solicitante responde no mesmo histórico e devolve a demanda para análise. O texto fica visível às partes autorizadas. Anotações de triagem permanecem restritas à liderança da Comunicação. A operação é idempotente, auditada e rejeita versão desatualizada.

## Evidências

- Migração `20261203162718_adendo11_comunicacao_indicadores_complementos_rc16.sql` aplicada no banco de homologação. Acrescenta o texto compartilhado ao histórico existente, duas RPCs autenticadas e o alerta de revisão de processo `comunicacao-complementos-indicadores`.
- Teste transacional `supabase/tests/adendo11_comunicacao_rc16.sql` passou com dados fictícios revertidos. Cobertura de filtros, cálculos, prazo acordado, isolamento de campus, Modo Genesiano, acesso à nota interna, complementos, idempotência e auditoria.
- O teste transacional da rc.15 voltou a passar. O teste `tests/browser-rc16.mjs` passou no Chromium a 390, 768 e 1440 px, com respostas de API simuladas. O ensaio autenticado com conta de teste no Cloudflare está pendente.

## Reversão e escopo

É possível restaurar a rc.15 no Cloudflare e preservar os dados. Para reverter também o acesso pelo banco, revogar a execução das duas RPCs novas e restaurar a projeção de `comunicacao_painel` da rc.15. Manter a coluna de mensagens para preservar o histórico. A entrega usa os mesmos serviços, sem custo adicional.

A escala compartilhada, os demais recortes de layout, a integração com Eventos, a biblioteca, a antecedência e os fluxos de aprovação delegada e validação de conteúdo seguem em aberto.
