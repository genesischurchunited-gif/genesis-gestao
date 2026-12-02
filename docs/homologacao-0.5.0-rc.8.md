# Gênesis | Gestão · Modos, GCs e preparação de Escalas

02/12/2026 · [Homologação](https://homologacao-0-5.genesis-gestao.pages.dev/)

Base `85d7dca3d87b4b148979dd3bc5fa7787c38a6ef2` na branch `homologacao-0-5`. A migração `20261202213741_modo_genesiano_gc_escalas_rc8.sql` usa o mesmo Supabase, GitHub e Cloudflare. Custo adicional de R$ 0.

| Frente | Implementação e pendências |
| --- | --- |
| Modo Gestão e Modo Genesiano | Alternância no menu do usuário, com UUID, vínculos e mesma conta. O servidor guarda a restrição por sessão e aplica a decisão às competências usadas em APIs e RLS. A experiência limitada abre Meu cadastro, preserva Minha Agenda, Meu GC e Minha disponibilidade e oferece o Mapa somente nos campus de vínculo. Outra sessão permanece independente. A homologação usa o perfil global de gestão já existente e exige cadastro pessoal vinculado. O papel separado de Master e a extensão para outros perfis seguem pendentes. |
| Grupos de Crescimento | Participantes referenciam Genesianos com vínculo ativo no campus. Concordância, referência principal ou complementar e encerramentos ficam em histórico. Meu GC exibe somente os vínculos próprios, com dados de reunião sem endereço residencial. Gestão registra encontro já iniciado a partir da ocorrência da Agenda, com tema, visitantes agregados e indicador de acompanhamento após 30 dias sem registro. Faltam liderança compartilhada, declaração pastoral, estados de implantação, frequência individual, multiplicação, fluxo de alterações de ocorrências de GC e delegações específicas. |
| Funções e vagas | Catálogo institucional único por componente, cadastrado pela United com TOTP recente. Quantidade de vagas e observação por função e ocorrência, com histórico e controle de versão. As ocorrências encerradas ficam indisponíveis para novas alterações. Modelos reutilizáveis de necessidades, vínculo de função ao voluntário, designação, sugestões, confirmações, permutas, força de trabalho e calendário de escalas seguem pendentes. |
| Minha disponibilidade | Registros próprios de horários habituais, indisponibilidade por intervalo e preferência mensal. A observação facultativa fica na área pessoal. Integração com elegibilidade, avisos de conflito após publicação e representação de menores dependem dos fluxos operacionais de Escalas. |
| Continuidade do Adendo 04 | Estruturas existentes de Agenda, espaços e ocorrências reutilizadas para o planejamento. Edição de séries com reservas, substituição com novos horários e as demais pendências da matriz da rc.7 seguem registradas. |
| Processos | Três alertas para revisão nos processos de Usuários e Permissões, Gestão de GCs e planejamento de Escalas. Revisão e publicação formal dos fluxogramas seguem no fluxo institucional. |

## Evidências

- SQL com dados fictícios e reversão. Vínculo de GC, registro de encontro, disponibilidade, planejamento de vagas, exigência de TOTP no catálogo, proteção contra leitura de outro campus e revogação de sessão.
- PostgREST real e acesso direto com RLS. O mesmo JWT perdeu acesso ao catálogo e às competências administrativas após entrar em Modo Genesiano. A segunda sessão manteve acesso e a sessão restrita recuperou a gestão após alternância explícita. As contas fictícias foram removidas.
- Chromium em 390 px com API simulada. Alternância e retorno no menu, retirada das opções administrativas e regressões de Agenda, Mapa, menu, login e 2FA.

## Reversão

Restaurar a interface rc.7 pela árvore do commit-base. Preservar a restrição por sessão no banco e o histórico de GCs, funções e disponibilidade. Com a interface anterior, a saída e um novo login permitem iniciar uma sessão de gestão conforme as competências vigentes.
