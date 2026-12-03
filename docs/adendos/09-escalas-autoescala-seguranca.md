# GÊNESIS | GESTÃO

# ADENDO 09 — ESCALAS DE SERVIÇO, AUTOESCALA E SIMPLIFICAÇÃO DA SEGURANÇA

Data: 02/12/2026

## 1. GOVERNANÇA E REGISTRO OBRIGATÓRIO NO GITHUB

Antes de iniciar a implementação:

* Inspecione o estado atual do GitHub, Supabase, homologação e produção.
* Verifique o cumprimento dos Adendos 07 e 08.
* Registre integralmente este Adendo 09 no GitHub.
* Atualize o AGENTS.md, Prompt Mestre consolidado, matriz de requisitos, decisões institucionais, status e changelog.
* Preserve o histórico integral dos Adendos 01 a 09.
* Identifique expressamente as regras anteriores substituídas por este adendo.
* Registre as novas decisões como aprovadas, independentemente de sua implementação.
* Realize o commit documental antes de alterar o código.

O GitHub deverá permanecer como fonte oficial do projeto, permitindo a continuidade pelo Work e Codex e a auditoria independente pelo Claude.

Nenhuma decisão institucional deverá permanecer exclusivamente no histórico das conversas.

Esta obrigação é permanente e deverá ser aplicada a todos os desenvolvimentos futuros.

## 2. SIMPLIFICAÇÃO DO SEGUNDO FATOR DE AUTENTICAÇÃO — 2FA

Revisar integralmente a matriz de operações protegidas por 2FA.

Substituir as exigências anteriores incompatíveis com as decisões deste adendo.

O 2FA obrigatório deverá ficar restrito aos seguintes cinco grupos de operações críticas:

1. Nomeação e revogação de Master.
2. Concessão de permissões administrativas críticas.
3. Exportação de dados pessoais e backups do sistema.
4. Alterações estruturais nas políticas de segurança.
5. Exclusões em massa ou operações irreversíveis de alto impacto.

As demais operações deverão funcionar mediante sessão autenticada normalmente, respeitando as permissões do usuário.

Não exigir 2FA exclusivamente para:

* Aprovação de cadastros.
* Nomeação de lideranças ministeriais.
* Nomeação de lideranças de GCs.
* Transferências de Genesianos.
* Gestão de ministérios.
* Garimpo.
* Vinculação ministerial.
* Gestão de funções.
* Consultas institucionais.
* Atividades pastorais.
* Gestão de escalas.
* Gestão ordinária da Agenda.
* Alternância entre Modo Genesiano e Modo Gestão.

Preservar o controle de permissões, RLS, isolamento multicampus, confidencialidade, integridade dos dados e auditoria.

A retirada da obrigatoriedade de 2FA não implica concessão de novas permissões.

Classificar tecnicamente as operações existentes segundo os cinco grupos críticos aprovados, identificando eventuais ambiguidades antes de ampliar a exigência de segundo fator.

O objetivo é reduzir a burocracia e preservar a segurança das operações de maior impacto.

## 3. MODO GENESIANO E MODO GESTÃO

Preservar as decisões do Adendo 08.

Todo novo login deverá iniciar obrigatoriamente no Modo Genesiano.

Permitir alternância para o Modo Gestão aos usuários com atribuições administrativas, pastorais ou ministeriais.

Não exigir novo 2FA exclusivamente pela alternância.

Restaurar somente as competências efetivamente concedidas ao usuário.

Preservar as restrições efetivas no servidor, nas APIs e nas políticas de acesso.

## 4. ESCOPO DAS ESCALAS DE SERVIÇO

Preservar o Adendo 05 em todas as disposições que não tenham sido expressamente modificadas neste adendo.

Implementar um modelo único de Escalas de Serviço aplicável aos diferentes ministérios da Gênesis.

Disponibilizar a funcionalidade dentro do módulo Ministérios, integrada à Agenda institucional e ao Modo Genesiano.

Não criar sistemas independentes de escalas para cada ministério.

As particularidades operacionais dos ministérios serão definidas posteriormente na evolução da Gestão Ministerial.

## 5. INTEGRAÇÃO COM CULTOS E EVENTOS

Utilizar os cultos, celebrações e eventos já cadastrados na Agenda institucional.

Não exigir novo cadastro do culto para elaboração da escala.

Exemplos:

* Cultos de terça-feira.
* Cultos de quinta-feira.
* Celebrações de domingo.
* Cultos especiais.
* Eventos institucionais.
* Outras atividades que necessitem de equipes ministeriais.

Cada escala deverá estar vinculada à ocorrência correspondente.

Preservar a identidade, data, horário, local e histórico da ocorrência.

## 6. AUTONOMIA DOS LÍDERES MINISTERIAIS

O líder do ministério será responsável pela configuração das funções operacionais do respectivo ministério.

Permitir ao líder:

* Criar funções.
* Editar funções.
* Inativar funções.
* Excluir funções sem histórico ou dependências.
* Definir a quantidade máxima de vagas por função e culto.
* Habilitar integrantes para exercer funções.

Não atribuir essa competência automaticamente aos auxiliares de liderança.

Preservar as regras anteriormente aprovadas para liderança compartilhada.

Não exigir que a United crie individualmente todas as funções operacionais dos ministérios.

Não excluir destrutivamente funções que possuam histórico de utilização.

Exemplos de funções:

Genesis Worship:

* Baterista.
* Guitarrista.
* Baixista.
* Tecladista.
* Saxofonista.
* Vocalista.
* Naipe vocal específico.

Mídia:

* Projeção.
* Fotografia.
* Filmagem.
* Transmissão.
* Operação de áudio.

Esses exemplos são ilustrativos. Cada liderança definirá suas funções conforme a realidade do ministério.

## 7. HABILITAÇÃO DOS INTEGRANTES

Permitir que cada integrante seja habilitado em uma ou várias funções do ministério.

Exemplo:

Um integrante poderá estar habilitado simultaneamente como guitarrista, baixista e vocalista.

A habilitação deverá ser realizada pelo líder competente.

A interface deverá permitir atribuição e retirada de funções de maneira rápida, visual e interativa.

Evitar formulários extensos e tabelas excessivamente grandes.

Não permitir que um integrante ocupe uma vaga para a qual não esteja habilitado.

Preservar os requisitos institucionais de elegibilidade ministerial, incluindo vínculo ativo, idade mínima, batismo, autorizações e impedimentos aplicáveis.

## 8. CONFIGURAÇÃO DAS VAGAS

Permitir que o líder estabeleça as necessidades de cada culto ou atividade.

Para cada função, definir a quantidade de vagas disponíveis.

Permitir reaproveitar configurações recorrentes, evitando que o líder tenha de configurar manualmente todos os cultos semelhantes.

Exemplo:

Culto de domingo — Worship:

* Baterista: 1 vaga.
* Baixista: 1 vaga.
* Tecladista: 1 vaga.
* Vocalistas: 4 vagas.

A quantidade de vagas deverá orientar a autoescala e o acompanhamento das vacâncias.

Permitir ajustes conforme as necessidades de cada ocorrência.

## 9. AUTOESCALA

Implementar um modelo colaborativo de elaboração das escalas, denominado Autoescala.

Após a abertura das vagas, os integrantes poderão acessar o sistema pelo Modo Genesiano e escolher os cultos e funções em que desejam servir.

Apresentar somente vagas compatíveis com suas habilitações e requisitos institucionais.

Utilizar a ordem de adesão para preenchimento das vagas disponíveis.

Quando uma vaga estiver preenchida, impedir nova ocupação acima da quantidade configurada.

Apresentar outras vagas disponíveis.

Garantir controle de concorrência no servidor para impedir que duas pessoas ocupem simultaneamente a última vaga.

A escolha voluntária deverá representar um compromisso de serviço.

Não exigir confirmação adicional de quem escolheu sua própria vaga.

Preservar a possibilidade de distribuição manual pela liderança.

## 10. CICLO MENSAL DAS ESCALAS

Estabelecer um ciclo mensal para elaboração das escalas do mês seguinte.

Etapa 1 — Abertura

Abrir a autoescala dez dias antes do encerramento do mês corrente.

Notificar automaticamente todos os líderes e integrantes dos ministérios abrangidos.

Disponibilizar os cultos, funções e vagas existentes para o mês seguinte.

Etapa 2 — Autoescala

Disponibilizar quatro dias para os integrantes escolherem suas vagas.

Durante esse período:

* Apresentar vagas preenchidas.
* Apresentar vagas disponíveis.
* Permitir acompanhamento da cobertura.
* Permitir compartilhamento das escalas parciais pelo WhatsApp.

Etapa 3 — Ajustes pela liderança

Reservar os três dias seguintes para que o líder:

* Identifique vacâncias.
* Complemente as escalas.
* Ajuste a distribuição.
* Resolva conflitos.
* Realize contatos pessoais quando necessário.
* Prepare a escala definitiva.

Etapa 4 — Publicação

A escala definitiva deverá estar publicada até três dias antes do encerramento do mês.

Utilizar o último dia do mês corrente como referência para o cálculo dos prazos, considerando o fuso horário do campus.

Exemplo para um mês que termina no dia 31:

* Dia 21: abertura.
* Dia 25: encerramento da autoescala e início dos ajustes.
* Dia 28: prazo final para publicação.

Os horários técnicos de transição deverão ser consistentes, evitando sobreposição ou lacunas entre as etapas.

## 11. DESIGNAÇÃO DIRETA PELA LIDERANÇA

Permitir ao líder preencher diretamente as vagas remanescentes.

O Genesiano designado receberá uma notificação.

Não exigir confirmação obrigatória após designação direta.

Revogar a regra anterior de confirmação obrigatória em 48 horas estabelecida no Adendo 05, inclusive para a autoescala.

Preservar o contato humano pela liderança quando necessário.

Permitir designações e ajustes emergenciais, inclusive próximos ao início da atividade.

Continuar respeitando a elegibilidade, as autorizações legais, a disponibilidade e os conflitos incompatíveis.

Não interpretar uma notificação como autorização para descumprir requisitos institucionais.

A participação de menores deverá continuar respeitando as regras de representação legal, sem presumir que a retirada da confirmação geral dispense autorizações legalmente necessárias.

## 12. VACÂNCIAS

Permitir publicação de escalas parcialmente preenchidas.

Apresentar claramente:

* Vagas previstas.
* Vagas preenchidas.
* Vagas disponíveis.
* Cobertura da escala.
* Funções ainda descobertas.

Não impedir a publicação exclusivamente pela existência de vacâncias.

Disponibilizar alertas e indicadores às lideranças responsáveis.

Permitir preenchimento posterior das vagas remanescentes.

## 13. LIMITES DE SERVIÇO

Não estabelecer quantidade máxima obrigatória de serviços por pessoa, por semana ou por mês.

Preservar as verificações de incompatibilidade operacional, horários, deslocamentos e demais requisitos obrigatórios.

Apresentar indicadores de frequência e distribuição de serviço para:

* Líder do ministério.
* Liderança do eixo.
* Pastor responsável.
* Demais autoridades competentes.

Permitir identificar quem serviu mais vezes e avaliar a distribuição das atividades.

Não transformar esses indicadores em punições, bloqueios automáticos ou rankings públicos.

Preservar eventuais restrições legais aplicáveis aos menores.

## 14. PERMUTAS

Permitir que dois Genesianos troquem suas respectivas designações.

A solicitação deverá estar disponível no Modo Genesiano.

Exigir:

* Concordância das pessoas envolvidas.
* Habilitação para as respectivas funções.
* Elegibilidade ministerial.
* Ausência de conflitos incompatíveis.
* Atendimento das demais condições institucionais.

Após a concordância das partes e validação dos requisitos pelo sistema, efetivar automaticamente a permuta.

Não exigir aprovação adicional do líder.

Notificar a liderança competente e os Genesianos envolvidos.

Preservar a designação original até que a permuta seja efetivada.

Executar a alteração de forma transacional, evitando troca parcialmente concluída.

Preservar todo o histórico.

## 15. SUBSTITUIÇÕES

Permitir que um Genesiano solicite substituição.

Permitir que indique outro integrante habilitado.

Não obrigar o Genesiano a encontrar substituto.

Quando houver substituto indicado, exigir sua concordância e validar automaticamente os requisitos aplicáveis.

Após o atendimento das condições, permitir a efetivação sem aprovação adicional da liderança, notificando os envolvidos.

Quando não houver substituto, encaminhar a necessidade ao líder responsável.

Permitir substituições emergenciais realizadas diretamente pela liderança.

Não apagar o histórico da designação original.

## 16. REGISTRO DO SERVIÇO REALIZADO

Implementar registro obrigatório de presença e ausência dos integrantes escalados.

O lançamento será realizado pelo líder do ministério após o culto ou atividade.

A interface deverá ser extremamente simples.

Para cada pessoa escalada, apresentar a pergunta:

Serviu? Sim ou Não.

Permitir registrar a informação com um único toque ou clique.

Evitar justificativas obrigatórias, formulários extensos e excesso de campos.

Distinguir internamente:

* Serviu.
* Não serviu.
* Ainda não registrado.

O terceiro estado não deverá ser contabilizado automaticamente como ausência.

Quando houver permuta ou substituição efetivada, apresentar a pessoa efetivamente designada, preservando o histórico anterior.

## 17. COBRANÇA DOS REGISTROS

Gerar notificações ao líder do ministério quando houver lançamento de presença pendente.

Na área da liderança pastoral do eixo, disponibilizar acompanhamento dos atrasos.

Apresentar:

* Ministério.
* Culto ou atividade.
* Data.
* Liderança responsável.
* Situação do lançamento.
* Quantidade de registros pendentes.
* Tempo decorrido.

Permitir que a liderança do eixo identifique quais ministérios ainda não concluíram seus lançamentos.

Não aplicar punições automáticas.

O prazo exato para classificar um lançamento como atrasado ainda deverá ser parametrizado ou submetido à decisão institucional. Não inventar um prazo definitivo.

## 18. ESCALA GERAL DO CULTO

Implementar uma visão consolidada de cada culto ou atividade.

Disponibilizar aos pastores autorizados:

* Identificação do culto.
* Data e horário.
* Ministérios envolvidos.
* Funções.
* Integrantes escalados.
* Vagas preenchidas.
* Vacâncias.
* Cobertura geral.
* Alterações recentes.
* Situação dos registros de serviço.

A Escala Geral deverá reunir as escalas ministeriais existentes, sem duplicar designações.

O líder ministerial continuará responsável por sua própria escala.

Não conceder ao líder acesso irrestrito às escalas dos demais ministérios.

## 19. COMPARTILHAMENTO PELO WHATSAPP

Estabelecer o compartilhamento pelo WhatsApp como requisito obrigatório e transversal de Escalas de Serviço.

Disponibilizar compartilhamento em todas as etapas relevantes:

* Abertura da autoescala.
* Escala parcial.
* Relação de vagas disponíveis.
* Relação de vacâncias.
* Escala definitiva.
* Escala atualizada após permuta.
* Escala atualizada após substituição.
* Outras configurações e lançamentos pertinentes.

O líder ministerial poderá compartilhar exclusivamente as escalas de seu próprio ministério.

Os pastores autorizados poderão compartilhar a Escala Geral do Culto.

Respeitar a abrangência e as permissões do usuário em todas as exportações.

## 20. FORMATO DAS MENSAGENS PARA WHATSAPP

Gerar automaticamente mensagens organizadas e prontas para encaminhamento.

Incluir, conforme a finalidade:

* Identificação da Gênesis.
* Congregação.
* Ministério.
* Período.
* Cultos e datas.
* Horários.
* Funções.
* Nomes dos integrantes escalados.
* Vagas disponíveis.
* Situação da escala.
* Prazo de participação, quando aplicável.
* Link direto para acessar a escala no sistema.

Exemplo ilustrativo:

GÊNESIS | WORSHIP

ESCALA PARCIAL — JANEIRO

Domingo — 10h

Bateria: João
Baixo: Pedro
Teclado: VAGA DISPONÍVEL
Vocal: Maria
Vocal: VAGA DISPONÍVEL

Ainda temos vagas disponíveis.

Acesse o Gênesis | Gestão para participar da autoescala:

[Link direto da escala]

O sistema deverá gerar o conteúdo automaticamente com os dados reais da escala.

Não exigir montagem manual de mensagens ou capturas de tela.

## 21. TECNOLOGIA DE COMPARTILHAMENTO

Utilizar compartilhamento nativo do dispositivo ou abertura do WhatsApp com mensagem previamente preenchida.

Disponibilizar também a opção de copiar o texto.

Não contratar API paga de WhatsApp.

Não exigir número de WhatsApp no cadastro dos Genesianos.

Não realizar disparos automáticos externos sem autorização e infraestrutura apropriadas.

Distinguir notificações automáticas internas de compartilhamentos externos iniciados pelo usuário.

Os links deverão exigir autenticação e respeitar as permissões aplicáveis.

Não incluir documentos, contatos particulares, dados sensíveis ou informações pastorais nas mensagens ordinárias.

Preservar as exigências de segurança para exportações críticas de dados pessoais.

Manter custo adicional de infraestrutura de R$ 0.

## 22. NOTIFICAÇÕES

Implementar notificações internas para:

* Abertura da autoescala.
* Encerramento do período de autoescala.
* Vacâncias para a liderança.
* Prazo de publicação.
* Publicação definitiva.
* Designações diretas.
* Alterações de escala.
* Solicitações de permuta.
* Solicitações de substituição.
* Permutas efetivadas.
* Substituições efetivadas.
* Cancelamentos.
* Pendências de registro de presença.

Evitar duplicidade de notificações.

Preservar os lembretes de serviço anteriormente aprovados que não tenham sido modificados neste adendo.

Priorizar a Central de Notificações e utilizar e-mail quando tecnicamente viável a custo zero.

## 23. DESIGN SYSTEM E EXPERIÊNCIA DO USUÁRIO

Preservar integralmente o Design System 2.0.

O módulo deverá ser visual, ágil, intuitivo e responsivo.

Priorizar:

* Calendários interativos.
* Cards compactos.
* Filtros simples.
* Seleção rápida de funções.
* Visualização imediata das vagas.
* Acompanhamento visual da cobertura.
* Ações com poucos cliques.
* Registro de presença com um toque.
* Compartilhamento facilitado pelo WhatsApp.
* Navegação adequada para celular e computador.

Evitar tabelas enormes, formulários extensos e excesso de etapas.

Utilizar tabelas somente quando efetivamente facilitarem a análise.

A facilidade de utilização é requisito funcional, não apenas preferência estética.

## 24. INDICADORES

Disponibilizar dashboards com:

* Cultos previstos.
* Cultos com escala publicada.
* Escalas incompletas.
* Vagas previstas.
* Vagas preenchidas.
* Vacâncias.
* Cobertura por ministério.
* Participação na autoescala.
* Designações realizadas pela liderança.
* Permutas.
* Substituições.
* Serviços efetivamente realizados.
* Ausências.
* Registros de presença pendentes.
* Frequência individual de serviço.
* Distribuição dos serviços.
* Evolução mensal.

Permitir filtros por congregação, eixo, ministério, função, culto e período.

Distinguir designações previstas de serviços efetivamente realizados.

Preservar a confidencialidade e as permissões hierárquicas.

## 25. GESTÃO MINISTERIAL ESPECÍFICA

Após a consolidação das funcionalidades comuns de Escalas de Serviço, preparar a evolução do módulo Gestão Ministerial para contemplar as particularidades de cada ministério.

Exemplos de funcionalidades futuras:

* Worship: repertório, músicas, tonalidades, cifras e ensaios.
* Mídia: planejamento de produção e distribuição de atividades.
* Outros ministérios: funcionalidades específicas de sua atuação.

Esses exemplos constituem previsão arquitetural, não aprovação integral de seus requisitos.

Não implementar unilateralmente funcionalidades específicas sem a correspondente modelagem institucional.

A próxima etapa de modelagem deverá iniciar pelo Genesis Worship.

## 26. PRESERVAÇÃO DOS ADENDOS ANTERIORES

Preservar todas as decisões anteriores que não tenham sido expressamente substituídas.

Especialmente:

* Cadastro único de Genesianos.
* Estrutura multicampus.
* Elegibilidade ministerial.
* Proteção de menores.
* Disponibilidade individual.
* Integração com a Agenda.
* Confidencialidade pastoral.
* Histórico de designações.
* Gestão Ministerial.
* Grupos de Crescimento.
* Garimpo.
* Mapa Institucional.
* Modo Genesiano.
* Controle de permissões.
* Auditoria.
* Governança do GitHub.

Não reabrir decisões já aprovadas.

Continuar a implementação das pendências técnicas do Adendo 08.

## 27. ATUALIZAÇÃO DOS PROCESSOS INSTITUCIONAIS

Identificar os processos afetados por este adendo.

Atualizar ou gerar alertas de revisão para:

* Usuários e Permissões.
* Segurança e 2FA.
* Modo Genesiano.
* Gestão Ministerial.
* Habilitação de funções.
* Agenda.
* Autoescala.
* Elaboração de Escalas.
* Publicação de Escalas.
* Permutas.
* Substituições.
* Registro de presença.
* Notificações.
* Compartilhamento.
* Indicadores.
* Mapa Institucional.

Preservar as regras de versionamento e alertas estabelecidas no Adendo 03.

## 28. TESTES OBRIGATÓRIOS

Executar testes de ponta a ponta em homologação, utilizando dados fictícios.

Verificar especialmente:

* Matriz simplificada de 2FA.
* Preservação das operações críticas.
* Alternância entre modos sem novo 2FA específico.
* Restrições efetivas no servidor.
* Criação de funções pelo líder competente.
* Tentativas de criação por usuários não autorizados.
* Habilitação em múltiplas funções.
* Autoescala.
* Disputa simultânea pela última vaga.
* Cálculo dos prazos mensais.
* Designação direta.
* Publicação com vacâncias.
* Permuta sem aprovação adicional.
* Substituições.
* Conflitos de horário.
* Proteção de menores.
* Registro simplificado de presença.
* Pendências de lançamento.
* Escala Geral do Culto.
* Compartilhamento pelo WhatsApp.
* Restrições de compartilhamento por ministério.
* Links autenticados.
* Indicadores.
* Isolamento entre congregações.
* Responsividade.
* Regressões das funcionalidades anteriormente homologadas.

Não considerar uma funcionalidade concluída apenas pela existência de interface ou estrutura no banco.

## 29. IMPLEMENTAÇÃO E PUBLICAÇÃO

Preservar:

* Supabase Free.
* PostgreSQL.
* Supabase Auth.
* GitHub.
* Cloudflare Pages.
* RLS.
* Cadastro único.
* Estrutura multicampus.
* Design System 2.0.
* Matriz de permissões.
* Integridade dos dados.
* Custo de infraestrutura de R$ 0.

Prossiga com autonomia nas funcionalidades aprovadas.

Não interrompa a execução por decisões pendentes que não impeçam o desenvolvimento.

Preserve a autorização anteriormente concedida para publicação em produção das funcionalidades integralmente homologadas, condicionada à segurança, integridade dos dados, ausência de regressões e possibilidade de reversão.

Realize os ensaios necessários considerando as diferenças entre os esquemas de homologação e produção.

Não publique funcionalidades incompletas ou insuficientemente testadas.

Não execute migrações destrutivas.

## 30. ENTREGÁVEIS OBRIGATÓRIOS

Apresente:

* Commit documental do Adendo 09.
* Links dos documentos oficiais atualizados.
* Prompt Mestre consolidado.
* Matriz de requisitos atualizada.
* Nova matriz de operações protegidas por 2FA.
* Funcionalidades implementadas.
* Versão de homologação.
* Versão de produção.
* Commits de implementação.
* Evidências dos testes.
* Processos afetados.
* Alertas de revisão.
* Estratégia de reversão.
* Confirmação de custo zero.
* Pendências técnicas.
* Somente as decisões institucionais que efetivamente dependam do responsável pelo projeto.

## 31. DIRETRIZ FINAL

O sistema deverá reduzir o trabalho das lideranças, distribuir responsabilidades, facilitar a participação dos Genesianos e proporcionar informações confiáveis aos pastores.

Não transformar a gestão ministerial em um processo burocrático.

Priorizar simplicidade, interatividade, segurança e integração.

Toda decisão deverá estar registrada no GitHub.

Toda implementação deverá possuir documentação, histórico, evidências e situação atualizada.

Execute efetivamente. Não se limite a diagnósticos ou planos.

Amamos, Acolhemos, Servimos e Influenciamos.

FIM DO ADENDO 09
