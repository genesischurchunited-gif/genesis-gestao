# Gênesis | Gestão · Adendo 04 em homologação

02/12/2026 · [Agenda](https://homologacao-0-5.genesis-gestao.pages.dev/#agenda)

A implementação parte da rc.5 na branch `homologacao-0-5`, commit `b6a890e4cc569eb030f5b60f6b8bf1532bfd133d`. Reutiliza o seletor, os quatro campus, a autorização efetiva de leitura por campus, as atribuições administrativas, a configuração de horários de cultos de Igrejas e a auditoria. Supabase, GitHub e Cloudflare existentes mantêm custo adicional de R$ 0.

| Área | Aderência nesta versão |
| --- | --- |
| Genesianos e interface | Nome do módulo, navegação, busca e indicadores existentes usam a nomenclatura institucional. As rotas e os registros históricos são preservados. O painel ampliado, filtros de composição, aniversários e qualidade cadastral seguem pendentes. |
| Calendário | Mensal, semanal, diário e lista, com início em lista no celular. Mantém pesquisa e período durante troca de campus. Agrega a visão United somente para campus autorizados. Exportação ICS das ocorrências autorizadas e impressão pelo navegador. |
| Atividades e celebrações | Atividades únicas ou recorrentes, oito tipos iniciais em cada campus e manutenção do catálogo local. Os horários recorrentes registrados em Igrejas são lidos na origem. Modelos de celebrações, substituição de horários herdados, ligação com público presente e integrações com os demais módulos seguem pendentes. |
| Recorrência | Diário, semanal, quinzenal, mensal, anual e personalizado por intervalo de dias. Permite vigência por data, quantidade ou indeterminada, com geração no intervalo consultado. Datas inexistentes no calendário civil são puladas. Cada ocorrência mantém o identificador ao ser reagendada ou cancelada. Alterações em toda a série ou nas seguintes, além do sincronismo com futuras escalas, seguem pendentes. |
| Controle de acesso | Genesiano visualiza atividades institucionais do próprio campus. A escrita exige o perfil de administração vigente no campus ou gestão United. Rascunhos e itens de gestão permanecem restritos. Agenda pública, visibilidade por equipe/pessoa e gestão ministerial delegada pendem da implementação das atribuições específicas. Atendimentos pastorais permanecem no escopo confidencial. |
| Espaços, notificações e integração | Reservas e conflitos, Minha Agenda, notificações, necessidades ministeriais, Google Calendar e fluxograma instituído da Agenda seguem pendentes. A rc.6 registra os impactos de integração com Igrejas e da mudança de nome para revisão dos processos. |
| Preparação para escalas | A ocorrência já tem identificador próprio. Vinculação de necessidades e distribuição de pessoas seguem pendentes. |

## Evidências e reversão

A migração `20261202204907_agenda_inicial_e_genesianos.sql` foi aplicada apenas no Supabase de homologação. O teste SQL transacional verifica escopo de leitura e escrita, tipos de outro campus, tipologia local, idempotência, confidencialidade da gestão, horários lidos de Igrejas, recorrência mensal e anual, reagendamento e cancelamento com identidade preservada. As contas e atividades do teste são fictícias e revertidas.

O teste no Chromium a 390 px usou API simulada para verificar modalidades do calendário, filtro de campus, formulário, extração ICS e nomenclatura. Também executou a regressão das funções homologadas nos adendos anteriores.

Para retornar à rc.5, restaurar os ativos anteriores e executar `supabase/homologacao/reverter-agenda-inicial.sql`. O histórico de atividades e auditoria é preservado.
