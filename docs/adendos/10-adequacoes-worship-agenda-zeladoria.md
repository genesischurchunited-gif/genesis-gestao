# GÊNESIS | GESTÃO

# ADENDO 10 — ADEQUAÇÕES FUNCIONAIS, WORSHIP, AGENDA E ZELADORIA

Data: 03/12/2026

## 1. GOVERNANÇA E CONTINUIDADE

Antes de implementar:

* Inspecionar o estado atual do sistema.
* Registrar integralmente este adendo no GitHub.
* Atualizar o Prompt Mestre, AGENTS.md, matriz de requisitos, decisões, status e changelog.
* Realizar o commit documental antes das alterações no código.
* Preservar os Adendos 01 a 09, ressalvadas as regras expressamente modificadas neste documento.

O GitHub permanece como fonte oficial de requisitos, decisões, implementação e auditoria, permitindo a continuidade pelo Work, Codex e a revisão independente pelo Claude.

Continuar a implementação das pendências anteriores, sem interromper funcionalidades já aprovadas.

## 2. CADASTRO DE GENESIANOS — PROFISSÕES

Substituir a lista extensa de profissões com caixas de seleção por uma lista suspensa pesquisável.

Permitir:

* Selecionar uma profissão.
* Adicionar outras profissões individualmente.
* Remover profissões selecionadas.
* Impedir duplicidades.

Manter o preenchimento facultativo e preservar o catálogo institucional existente.

A interface deverá ser compacta, interativa e responsiva.

## 3. TRILHA DO GENESIANO

Retirar do autocadastro a autodeclaração de realização ou conclusão da Trilha do Genesiano.

A situação deverá ser obtida automaticamente a partir do módulo Trilha e Formação, mediante integração com turmas, frequência e requisitos de conclusão.

Apresentar no cadastro:

* Não iniciada.
* Em andamento.
* Concluída.

Permitir validação autorizada das conclusões anteriores à implantação do sistema, preservando histórico e auditoria.

Preservar as regras de autorização excepcional já aprovadas.

## 4. ESCALAS — PADRÃO VISUAL OBRIGATÓRIO

Reproduzir fielmente o protótipo interativo de Escalas de Serviço aprovado pelo responsável pelo projeto na conversa de 03/12/2026.

Preservar:

* Cabeçalho e identidade visual.
* Indicadores superiores.
* Ciclo mensal de elaboração.
* Seleção horizontal dos cultos por data, dia da semana, horário e situação.
* Aba Montar escala.
* Aba Visão mensal.
* Aba Funções.
* Aba Equipe.
* Aba WhatsApp.
* Seleção interativa dos integrantes.
* Habilitação em múltiplas funções.
* Indicadores de distribuição individual de serviço.
* Publicação pelo líder.
* Responsividade.

Não redesenhar unilateralmente a interface.

Aplicar esse padrão a todos os ministérios.

Caso o protótipo original não esteja disponível no contexto de execução, solicitar sua referência visual, sem interromper as demais adequações.

## 5. FUNÇÕES E QUANTITATIVOS FLEXÍVEIS

O líder ministerial poderá criar, editar, excluir e inativar funções de seu ministério.

Preservar o histórico das funções anteriormente utilizadas.

Não exigir quantidade fixa de integrantes por função.

Permitir quantidade facultativa de referência para orientar a autoescala, sem transformar essa referência em obrigação permanente.

Na montagem de cada culto, permitir adicionar e retirar integrantes diretamente, sem modificar a configuração original da função.

Exemplo:

* Um culto poderá possuir três vocalistas.
* Outro culto poderá possuir seis vocalistas.
* Ambos poderão utilizar a mesma função Vocal, sem reconfiguração do catálogo.

Durante a autoescala, preservar o controle das vagas efetivamente abertas pelo líder e impedir ocupações concorrentes incompatíveis.

O líder poderá ampliar ou reduzir a composição final da escala, observadas as designações existentes e as notificações aos afetados.

## 6. FUNÇÕES EM ABERTO

Substituir a expressão “Vaga disponível” por “EM ABERTO”.

Permitir que o líder identifique expressamente as necessidades ainda pendentes.

Não gerar falsas vacâncias em razão de diferenças entre quantitativos de referência e a composição efetivamente homologada.

A homologação poderá ocorrer com funções em aberto.

Os indicadores deverão refletir as necessidades reais identificadas pela liderança.

## 7. EXTRATO DO WHATSAPP

Aprimorar significativamente a apresentação das mensagens geradas pelo sistema.

Utilizar:

* Cabeçalho institucional.
* Identificação da congregação e do ministério.
* Período da escala.
* Separação clara entre cultos.
* Datas e horários.
* Funções agrupadas.
* Nomes dos integrantes.
* Destaque para funções EM ABERTO.
* Situação parcial ou definitiva.
* Link direto para a escala.

Preservar o padrão interativo aprovado no protótipo.

Permitir compartilhamento das escalas parciais, definitivas e atualizadas, bem como das funções em aberto.

O líder compartilhará somente informações do próprio ministério.

Os pastores autorizados poderão compartilhar a Escala Geral do Culto.

Não contratar API paga de WhatsApp.

## 8. GENESIS WORSHIP — GESTÃO MUSICAL

Implementar funcionalidades específicas do Worship dentro da Gestão Ministerial, integradas à Agenda e às Escalas de Serviço.

Cada congregação terá seu próprio catálogo musical, com autonomia integral, sem dependência da United ou dos demais campus.

O cadastro da música deverá conter:

* Nome da música.
* Cantor ou intérprete de referência.
* Campo para link externo, como YouTube, Spotify ou outra plataforma.

O link deverá direcionar o usuário à plataforma externa.

Não exigir tonalidades, cifras, letras ou outras informações musicais nesta etapa.

Preservar o histórico dos repertórios quando músicas forem editadas ou retiradas do catálogo.

## 9. WORSHIP VOCAL — FUNÇÕES E COMPETÊNCIAS

Prever duas funções operacionais distintas:

* Vocal.
* Condutor do Culto.

O líder do Worship possuirá autonomia permanente sobre o catálogo musical e os repertórios de todos os cultos de sua competência.

Poderá delegar atividades específicas a integrantes autorizados.

O integrante escalado como Condutor do Culto poderá elaborar e alterar o repertório do respectivo culto e acrescentar músicas ao catálogo musical do campus.

Essa competência não equivale à concessão integral das permissões do líder ministerial.

## 10. MONTAGEM E HOMOLOGAÇÃO DO REPERTÓRIO

Vincular cada repertório à ocorrência existente na Agenda.

Permitir que o líder monte antecipadamente repertórios para vários cultos.

Permitir ao responsável:

* Pesquisar músicas do catálogo.
* Adicionar músicas.
* Cadastrar novas músicas.
* Retirar músicas do repertório.
* Reorganizar a sequência por arraste.

Exigir homologação pelo líder do Worship.

Alterações realizadas pelo condutor após a homologação deverão passar por nova homologação.

Enquanto a alteração não for aprovada, manter válido o repertório anteriormente homologado.

Preservar versões e histórico.

## 11. MEDLEY

Na inclusão de cada música, disponibilizar uma caixa de seleção denominada Medley.

Quando desmarcada, a música permanecerá como item normal.

Quando marcada:

* Expandir o item.
* Apresentar botão de adicionar outra música.
* Permitir acrescentar quantas músicas forem necessárias.
* Permitir repetir músicas, inclusive retornar à primeira canção.
* Permitir reorganizar a sequência interna.
* Permitir movimentar o medley inteiro dentro do repertório.

Não criar formulários separados ou etapas desnecessárias.

Preservar essa organização hierárquica em todas as visualizações e exportações.

## 12. INTEGRAÇÃO WORSHIP E MÍDIA

Após homologação, disponibilizar automaticamente o repertório aos integrantes do Worship escalados para o culto e à equipe responsável pela Projeção da Mídia.

O repertório deverá alimentar diretamente o roteiro do culto, preservando:

* Sequência musical.
* Músicas.
* Medleys.
* Intérpretes.
* Links.
* Versão homologada.

Não exigir lançamento duplicado pela Mídia.

Após nova homologação, notificar automaticamente as equipes afetadas.

Disponibilizar extrato organizado do repertório para compartilhamento pelo WhatsApp.

## 13. URGÊNCIA DE HOMOLOGAÇÃO

Não estabelecer prazo impeditivo para homologação do repertório.

Entretanto, quando faltarem 24 horas para o culto e o repertório ainda não estiver homologado:

* Classificar a pendência como urgente.
* Destacar a demanda no painel inicial do líder.
* Gerar notificação interna.
* Enviar aviso por e-mail, utilizando infraestrutura de custo zero.

Manter o alerta ativo até a regularização.

Não bloquear o culto nem homologar automaticamente o repertório.

## 14. ENSAIOS DO WORSHIP

Permitir cadastro de ensaios individuais e recorrentes.

O líder poderá cadastrar e homologar ensaios antecipadamente.

O Condutor do Culto poderá cadastrar ensaios vinculados ao culto para o qual estiver escalado, mediante homologação do líder.

Prever:

* Culto vinculado, quando aplicável.
* Data.
* Horário.
* Local.
* Recorrência.
* Observações facultativas.

Permitir programar ensaios recorrentes, inclusive todas as sextas-feiras durante determinado período.

Após homologação, convocar automaticamente todos os integrantes escalados para o culto correspondente.

Disponibilizar acesso ao repertório e ao compromisso na área pessoal.

Permitir ao integrante justificar antecipadamente sua ausência no ensaio.

O líder poderá acompanhar presenças, ausências e justificativas.

A ausência no ensaio não implicará automaticamente retirada da escala do culto.

Não apresentar desnecessariamente a ausência no ensaio na escala principal do culto.

## 15. AGENDA MINISTERIAL E OCUPAÇÃO DOS ESPAÇOS

Cada ministério terá sua visão específica de Agenda, utilizando a mesma base da Agenda Institucional.

Não criar agendas paralelas ou registros duplicados.

Os ensaios deverão integrar a Agenda Geral para efeito de ocupação e reserva de espaços.

Classificar ensaios como atividades internas, com identificação visual diferenciada.

Não exibir automaticamente ensaios na agenda pública da congregação.

Usuários autorizados a criar eventos deverão visualizar as ocupações existentes para evitar conflitos.

Preservar as restrições de acesso às informações internas e confidenciais.

## 16. CADASTRO DOS ESPAÇOS FÍSICOS

Cada congregação poderá cadastrar seus próprios espaços.

Exemplos:

* Templo Principal.
* Salas do Legacy Kids.
* Auditórios.
* Salas de reuniões.
* Espaços externos.

Permitir cadastro e edição pelos:

* Pastores responsáveis pela congregação.
* Masters e gestores competentes.
* Secretaria autorizada.
* Líder da Zeladoria.

Preservar as competências do pastor do eixo responsável pela Zeladoria.

Registrar capacidade, características e situação operacional do ambiente, quando aplicável.

Os bloqueios deverão ocorrer por espaço, data e horário, permitindo atividades simultâneas em ambientes distintos.

## 17. RESERVAS DIRETAS

Permitir que líderes ministeriais autorizados reservem diretamente os espaços existentes, sem aprovação administrativa adicional, desde que estejam disponíveis.

Verificar automaticamente:

* Reservas existentes.
* Sobreposição de horários.
* Períodos de montagem e desmontagem.
* Suspensões para manutenção.
* Demais restrições anteriormente aprovadas.

Permitir reservas individuais e recorrentes.

Não confundir a confirmação direta da reserva com a homologação ministerial do ensaio ou repertório.

Preservar as regras de conflitos e exceções aprovadas no Adendo 04.

## 18. ALTERAÇÃO E CANCELAMENTO DE RESERVAS

Permitir alterações e cancelamentos pelo:

* Líder do ministério responsável.
* Pastor do respectivo eixo.
* Pastor responsável pela congregação.
* Master ou gestor autorizado.
* Secretaria autorizada.

Respeitar a abrangência de cada usuário.

Toda alteração ou cancelamento de reserva confirmada deverá exigir justificativa.

O líder do ministério afetado deverá receber notificação contendo:

* Atividade afetada.
* Alteração realizada.
* Justificativa.
* Identificação do responsável pela alteração.

Notificar também os demais envolvidos quando houver impacto sobre seus compromissos.

Preservar o histórico e revalidar a disponibilidade em caso de remanejamento.

## 19. ZELADORIA — GESTÃO DOS ESPAÇOS

A Zeladoria terá competências específicas sobre a gestão física dos ambientes, sob supervisão do pastor do respectivo eixo.

Permitir ao líder da Zeladoria:

* Cadastrar espaços.
* Editar suas características.
* Consultar a agenda de ocupação.
* Suspender espaços para manutenção.
* Informar justificativa.
* Informar previsão de liberação, quando conhecida.
* Liberar espaços após manutenção.

Ao suspender um espaço:

* Bloquear novas reservas no período afetado.
* Identificar todas as atividades já agendadas.
* Notificar os responsáveis pelas atividades.
* Notificar a Secretaria e as lideranças pastorais competentes.
* Identificar visualmente a suspensão na Agenda.
* Sinalizar atividades pendentes de remanejamento.

Não cancelar automaticamente atividades anteriormente agendadas.

Preservar o histórico das suspensões e liberações.

## 20. ZELADORIA — SOLICITAÇÕES DE MANUTENÇÃO

Permitir que as lideranças dos demais ministérios registrem solicitações de manutenção para a Zeladoria e acompanhem sua resolução.

Proposta inicial de fluxo simplificado:

* Identificação do espaço ou equipamento.
* Descrição da necessidade.
* Registro da solicitação.
* Acompanhamento pela Zeladoria.
* Atualização da situação.
* Comunicação da resolução ao solicitante.

Disponibilizar painel de demandas para o líder da Zeladoria e acompanhamento pelo pastor do respectivo eixo.

Evitar burocracia e formulários extensos.

Os critérios detalhados de prioridade, prazos, classificação e responsabilidades complementares serão definidos posteriormente.

## 21. DESIGN SYSTEM E USABILIDADE

Preservar integralmente o Design System 2.0.

Priorizar interfaces interativas, compactas, responsivas e com poucas etapas.

Utilizar como referência obrigatória o protótipo de Escalas de Serviço aprovado.

Não substituir interfaces interativas por tabelas extensas sem necessidade.

Preservar o padrão visual e funcional já aprovado pelo responsável pelo projeto.

## 22. PROCESSOS INSTITUCIONAIS

Atualizar ou gerar alertas de revisão para os processos afetados, especialmente:

* Cadastro de Genesianos.
* Trilha do Genesiano.
* Gestão Ministerial.
* Escalas de Serviço.
* Autoescala.
* Homologação de escalas.
* Worship.
* Repertórios e ensaios.
* Mídia e Projeção.
* Agenda Institucional.
* Reservas de espaços.
* Zeladoria.
* Manutenção.
* Notificações.

Preservar as regras de versionamento, auditoria e atualização do Mapa Institucional.

## 23. EXECUÇÃO, HOMOLOGAÇÃO E PRODUÇÃO

Preservar Supabase, GitHub, Cloudflare Pages, cadastro único, arquitetura multicampus, RLS, matriz de permissões, política simplificada de 2FA e custo de infraestrutura de R$ 0.

Executar testes de ponta a ponta, utilizando dados fictícios em homologação.

Verificar especialmente:

* Permissões das lideranças.
* Quantitativos flexíveis.
* Funções em aberto.
* Preservação dos históricos.
* Homologação e versionamento de repertórios.
* Medleys.
* Integração Worship e Projeção.
* Reservas recorrentes.
* Conflitos de ocupação.
* Suspensões para manutenção.
* Notificações.
* WhatsApp.
* Responsividade.
* Isolamento entre congregações.

Preservar a autorização de publicação em produção das funcionalidades integralmente homologadas, condicionada à segurança, integridade dos dados, ausência de regressões e possibilidade de reversão.

Não publicar funcionalidades incompletas.

## 24. ENTREGÁVEIS

Apresentar:

* Commit documental do Adendo 10.
* Links dos documentos oficiais atualizados.
* Prompt Mestre consolidado.
* Matriz de requisitos atualizada.
* Funcionalidades implementadas.
* Evidências dos testes.
* Versões de homologação e produção.
* Commits de implementação.
* Processos afetados.
* Alertas de revisão.
* Estratégia de reversão.
* Confirmação de custo zero.
* Somente as decisões que efetivamente dependam do responsável pelo projeto.

Não interromper a execução das funcionalidades aprovadas em razão de decisões independentes ainda pendentes.

Execute efetivamente. Não se limite a diagnósticos ou planos.

Amamos, Acolhemos, Servimos e Influenciamos.

FIM DO ADENDO 10


## Complemento aprovado — Worship Vocal e Instrumental (06/12/2026)

As oito deliberações do diretor e a transição do catálogo estão consolidadas no [Complemento Worship integrado v1.0](10-complemento-worship-integrado.md), com [matriz de aceite](10-worship-matriz-aceite.md) e [HTML 26](../prototipos/26-worship-integrado.html). Dois ministérios distintos, mesma ocorrência e visão integrada, publicação independente, homologação do repertório pelo líder Vocal, tom pelo Condutor em alinhamento Instrumental, acumulação compatível e ensaio conjunto único. A05 §20 permanece vigente sem dispensa de piloto. Preservar histórico, catálogo dinâmico e demais requisitos A10.
