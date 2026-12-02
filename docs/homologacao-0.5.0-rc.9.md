# Gênesis | Gestão · Adendo 06

02/12/2026 · [Homologação](https://homologacao-0-5.genesis-gestao.pages.dev/) · branch `homologacao-0-5`

## Matriz de aderência

| Requisitos | Situação da rc.9 |
| --- | --- |
| §§2–5 e 16 · Organização e competências | Supervisões, coordenações e lideranças compartilhadas com histórico. Acompanhamento nominal dentro da competência de cada grupo. O cadastro mantém nome, campus, local, horário e histórico e recebe perfil e data de início. Implantação e interrupção como situações formais e nomeação institucional completa ainda pendentes. |
| §§6–9 · Vínculo, proteção e diretório | Um vínculo formal ativo por pessoa, histórico preservado, referência de 16 sem bloqueio e sem contar visitantes. Diretório exige vínculo no campus e só retorna endereço completo com autorização registrada no grupo. Nenhum novo termo por encontro. A autorização legal vigente e a elegibilidade de menores ainda precisam de validação documental e de ensaio específico. |
| §§10–12 e 14 · Encontros e frequência | Programação semanal, reagendamento, realizado e não realizado com justificativa. Sem lançamento é uma situação distinta. Frequência nominal e visitante Genesiano pelo registro existente, com visitantes externos apenas em quantidade. Pendência semanal no painel e indicador de 30 dias. Encontros fora da Agenda geral. Faltam avisos individuais automáticos ao líder, rotina de cobrança com histórico e detalhamento completo da frequência histórica. |
| §13 · Multiplicação | Plano de distribuição entre grupos ativos existentes, efetivação transacional dentro da competência, genealogia, vínculo único e aviso persistente em Meu GC. Cadastro dos grupos de destino é feito previamente. A interface exibe destinos visíveis ao autor do plano. |
| §15 · Indicadores | Painel com filtros por liderança, GC, coordenação, supervisão e período. Inclui previstos, realizados, não realizados, pendências, vínculos, capacidade e visitantes agregados. Restam integração, série histórica, grupos em implantação e interrupção, consolidação da frequência e indicadores completos de multiplicação. |
| §§17–18 · Modo e interface | Alternância no menu do usuário e aplicação no servidor, inclusive nas novas operações de GC. Usa a gestão global existente e a mesma identidade. Preserva 2FA das operações protegidas. O papel canônico Master e a extensão a outros perfis, bem como as telas pessoais ainda ausentes, seguem pendentes. |
| §19 · Mapa e processos | Mapa mostra hierarquia sem listas de participantes. Fluxos de vinculação, encontros, pendências e multiplicação disponíveis para consulta. Três alertas no controle de revisão existente. A publicação formal dos fluxogramas e a vinculação de documentos dependem da revisão institucional. |
| §20 · Adendos anteriores | Mantidas as funcionalidades de Agenda e Escalas. As lacunas das rc.7 e rc.8, incluindo substituição e edição de séries com reservas, integrações operacionais e regras de Escalas, continuam abertas. |

## Decisões institucionais em aberto

Catálogo de perfis de GC, atribuições de anfitriões e auxiliares, competência de nomeação, prazo exato de lançamento, alertas de ausências individuais consecutivas, fórmulas definitivas, extensão da alternância, modo inicial após login e exigência adicional de autenticação na alternância.

A autorização geral do responsável precisa ser conferida quanto às finalidades de participação e registro de frequência. O art. 14 da LGPD e o Enunciado CD/ANPD nº 1/2023 orientam avaliar o melhor interesse de crianças e adolescentes. [LGPD](https://www.planalto.gov.br/ccivil_03/_ato2015-2018/2018/lei/l13709compilado.htm) · [Enunciado](https://bibliotecadigital.mj.gov.br/handle/1/10215/2/Enunciado_ANPD_2023_1.html)

## Evidências e reversão

Migração aplicada ao Supabase de homologação: `20261202223735_gc_adendo06_rc9.sql`.

- Chromium em 390 px com API simulada. Menu lateral, modo, painel semanal, busca no diretório e campo obrigatório de justificativa. Regressões em 1440, 768 e 390 px.

- Ensaios `supabase/tests/gc_adendo06.sql` e `supabase/tests/modo_gc_escalas.sql` com contas fictícias em transação revertida. Cobrem vínculo único, escopo por grupo e campus, diretório, proteção das tabelas, ocorrência sem registro, justificativa, visita, visibilidade na Agenda, multiplicação, aviso e restrição por sessão.
- Para reverter a interface, aplicar a árvore da rc.8 por novo commit na branch de homologação. Preservar a migração, o vínculo único e os registros de frequência e multiplicação. A reversão de banco exige uma migração compensatória que preserve o histórico.
- Custo adicional R$ 0. Supabase, GitHub e Cloudflare existentes, sem contratação ou ativação de faturamento.
