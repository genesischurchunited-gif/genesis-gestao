# gênesis church — Registro consolidado de decisões da rodada inicial

Data: 29/11/2026

23 decisões numeradas aprovadas e diretrizes transversais. Consolidação literal dos registros versionados na branch develop, não substitui o Prompt Mestre nem a auditoria da fundação anterior. As decisões posteriores e complementos prevalecem sobre referências anteriores conflitantes: Decisão 07 e 18 aprovadas; verde não é cor de marca; Gestão não é nome público; as propostas técnicas explicitamente identificadas não são funcionalidades entregues nem aprovação de alterações de produção.

## Fontes versionadas

- 001-002-interface-navegacao.md — bf1b55e89a7fff22f1f04d7ce28952a7753b0737
- 003-autenticacao-marca.md — 071977dcd6774e8c4578001e26150537393d1c66
- 004-acesso-frequentador.md — 48110d3910bebd67e02552020c40fc711aceb4c7
- 005-trilha-aprovacao-eclesiastica.md — b3f315f86428105f86fc58b6de12b717f71c8532
- 006-cadastro-familiar.md — b1c5bae5f0f657f0334c61de4cfa24862ef26cd1
- 008-transferencia-campus.md — f81cbb6be771f8c93e39555062206d040c4f93a6
- 009-funcoes-permissoes.md — 042dd2be8033e1b4756acb12f2fae30b24271c9e
- 010-delegacao-autoridade.md — fc8e8f35f310f238ae4c050b9aae7a2b6f501aa0
- 011-catalogo-aptidoes.md — 5fed19641d390d3393c8f1589231920298e342e3
- 012-ingresso-ministerios.md — a71e9fc24f815c9bd37ed37005ab4075dc0d3fb8
- 013-requisitos-ministeriais-eventos.md — 723a8f11d51300c88d71ee4977f88dc1e4eda558
- 014-autoridade-eventos-acoes.md — dfc2e054e4dad18d38dee71114d19ee2b54e0b60
- 015-agenda-notificacoes.md — d920f79dc5f00b83db0bd8ada0e9d53256cd2b82
- 016-escalas-confirmacao.md — 5ce68f3c74159371cd3718cc172b608bca632313
- 017-elaboracao-escalas.md — 275741c064b0b64b28d8d2b58deeea54aa36be6a
- 018-controle-frequencia.md — 799b52eff08d645632987d84ebdc43136a29d3f4
- diretrizes-transversais-identidade-extratos.md — 5517a882b6a910d007a39051e09655e83784d0eb
- 019-023-e-007-encerramento.md — de89b920df043f51edc64c416a270808c2c6c56a

---

# Decisões 01 e 02 — Interface e navegação
Data: 29/11/2026
Estado: aprovadas pelo usuário; implementação e homologação pendentes.

## 01 — Interface
- Aplicação única e responsiva em computador, tablet e celular.
- Menu lateral recolhível, área central de conteúdo, barra superior com contexto de campus, notificações, idioma e perfil.
- Identidade institucional existente: preto, branco, cinza e detalhes em laranja e verde. Usar os logos oficiais após conferência visual, sem redesenhar a marca.
- Modos claro e escuro selecionáveis.
- Fonte de ativos localizada: https://drive.google.com/drive/folders/1hF3NhzOd43fpJHLr1NeXRdnp3xmjKpBg (arquivos ainda não conferidos visualmente).

## 02 — Navegação
- United: visão global consolidada e possibilidade de alternar entre os campus autorizados.
- Campus: visão local, indicadores e operações dentro do escopo autorizado.
- Menu dinâmico por perfil e permissões; acesso a um módulo não implica acesso a outros.
- Gênesis United não é um quinto campus.
- O front-end não constitui barreira de segurança: autorização efetiva permanece no Supabase/RLS e nas operações autorizadas.
- Preservar português, espanhol e inglês.
- Não conceder acesso real nem alterar políticas de produção apenas pela aprovação de interface.

Aprovações registradas na conversa do projeto. Não houve publicação nem alteração no banco nesta rodada.

---

# Decisão 03 — Autenticação híbrida e identidade pública
Data: 29/11/2026
Estado: aprovada pelo usuário; implementação e homologação de autenticação pendentes.

- Autenticação híbrida: cadastro administrativo e solicitação de autocadastro pelo frequentador.
- E-mail e senha individuais, recuperação por e-mail e autenticação em duas etapas obrigatória para operações administrativas privilegiadas.
- Separar cadastro de pessoa, conta de acesso e situação eclesiástica; autocadastro não concede automaticamente membresia nem privilégios.
- Definir fluxo de aprovação, confirmação de identidade, consentimento e acesso inicial antes de ativar autocadastro público.
- O sistema é de toda a igreja, não apenas da administração.
- Não exibir a palavra "Gestão" como nome ou subtítulo da plataforma, inclusive no login, menu, títulos de página e página provisória.
- Usar provisoriamente Gênesis como nome visível e a marca institucional oficial após conferência dos logos. Não renomear os identificadores técnicos, repositório, banco ou endereço publicado sem decisão específica.
- Preservar segurança no Supabase, os quatro campus e a navegação por permissões.

---

# Decisão 04 — Acesso inicial do frequentador
Data: 29/11/2026
Estado: aprovada pelo usuário; implementação e homologação pendentes.

- O adulto que realiza autocadastro recebe a situação eclesiástica inicial Frequentador.
- Após confirmação do e-mail e registro do consentimento LGPD, terá acesso básico sem aguardar aprovação pastoral.
- O acesso inicial abrange o próprio cadastro (consulta e atualização de campos permitidos), agenda pública e informações gerais da igreja.
- Não permite consulta de cadastros de terceiros, dados restritos, tesouraria ou operações administrativas.
- A conta autenticada, a situação eclesiástica e as permissões permanecem independentes.
- O acesso básico não equivale à aprovação como Gênesiano, nem à membresia.
- Preservar as regras especiais para menores vinculados a responsáveis e pessoas com batismo reconhecido. Não presumir autorização de autocadastro independente para menores.
- Implementação futura deve validar consentimento, identidade, unicidade do cadastro e escopo no backend. Não liberar o autocadastro público antes de testes de segurança.
- Nenhuma alteração de produção no Supabase foi realizada por este registro.

---

# Decisão 05 — Trilha e aprovação eclesiástica
Data: 29/11/2026
Estado: aprovada pelo usuário; implementação e homologação pendentes.

- A conclusão da Trilha Gênesis é, como regra, requisito para aprovação eclesiástica de um frequentador adulto como Gênesiano.
- Exceções podem ser autorizadas pela liderança competente. A conclusão da Trilha e a situação eclesiástica continuam sendo registros independentes.
- Preservar as regras de aprovação e batismo reconhecido, inclusive ingresso direto como Gênesiano membro quando aplicável, respeitado o requisito da Trilha ou exceção autorizada.
- Preservar as regras especiais de menores.
- Proposta técnica para implementação: registrar justificativa, autor, data e contexto de cada exceção, sem marcar a Trilha como concluída indevidamente; validar a autorização no backend e manter auditoria. Detalhamento da competência e eventual prazo de regularização ainda não definido.
- Não houve alteração de produção no Supabase nesta rodada.

---

# Decisão 06 — Cadastro e vínculos familiares
Data: 29/11/2026
Estado: aprovada pelo usuário; implementação e homologação pendentes.

- Familiares externos podem ser cadastrados opcionalmente, com dados mínimos necessários e fundamento adequado para tratamento de dados. Não compõem indicadores eclesiásticos enquanto não possuírem vínculo eclesiástico. Não criar quinta situação eclesiástica.
- O cadastro de uma pessoa não pode exigir que seus familiares já estejam cadastrados, nem exigir o preenchimento de todos os vínculos familiares. A ausência de vínculo não impede finalizar o cadastro ou acessar as funcionalidades autorizadas.
- Um familiar da Gênesis pode ser cadastrado posteriormente; o vínculo deve poder ser acrescentado ou corrigido a qualquer momento, preservando os UUIDs e evitando duplicidades.
- Preservar reciprocidade das relações familiares quando confirmadas e as regras especiais de proteção de menores e identificação de responsável legal.
- Proposta técnica: permitir deixar vínculo em aberto, localizar posteriormente pessoa já cadastrada mediante busca restrita e solicitar associação com confirmação apropriada; não expor listagem geral ou dados de terceiros a usuários comuns. Não criar automaticamente registro duplicado ou vínculo com base somente em nome.
- Validação de vínculo, escopo de visualização e autorização de alteração devem ser tratados no backend; detalhes de aprovação do vínculo ainda podem ser definidos.
- Nenhuma alteração de produção no Supabase foi realizada por este registro.

## Complemento aprovado — fluxo do formulário
- Para cada familiar que a pessoa desejar informar, perguntar: "Seu familiar é Gênesiano?" (Sim/Não).
- Sim: permitir selecionar o familiar já cadastrado mediante busca autorizada e confirmação apropriada do vínculo. Oferecer explicitamente a opção "Ainda não cadastrado".
- Se ainda não cadastrado: permitir pular a associação, sem criar automaticamente outra pessoa e sem impedir a conclusão do formulário. Exibir recomendação: "Aguarde o cadastro do seu familiar na plataforma. Depois, acesse Meu perfil > Familiares para atualizar o vínculo."
- Não: permitir informar familiar externo opcionalmente ou pular a etapa. Aplicar as regras de privacidade e dados mínimos já estabelecidas.
- Permitir atualizar os vínculos posteriormente. Preservar as regras especiais de responsável legal para menores.
- A pergunta é uma declaração inicial para orientar o formulário, não uma atribuição de situação eclesiástica. A situação oficial decorre do registro validado no sistema.

---

# Decisão 08 — Transferência entre campus
Data: 29/11/2026
Estado: aprovada pelo usuário; implementação e homologação pendentes.

- Preservar cadastro único e UUID, histórico eclesiástico e vínculos com datas de início e encerramento.
- Campus de origem mantém acesso autorizado ao histórico do próprio campus, mas não aos dados pessoais ou situação eclesiástica atuais após encerramento do vínculo, ressalvado outro vínculo ativo legitimamente autorizado.
- Campus de destino acessa dados pessoais atuais, situação eclesiástica atual, histórico eclesiástico anterior, formação/Trilha e batismo, conforme permissões e necessidade. Histórico do campus de origem acessível ao destino dentro desses limites; não implica acesso irrestrito a anotações sensíveis.
- Histórico financeiro permanece segregado por campus. United pode acessar mediante permissões financeiras específicas.
- United tem visão institucional de histórico e dados atuais conforme permissões específicas, sem acesso irrestrito automático.
- Transferência não altera automaticamente a situação eclesiástica, nem transfere funções ministeriais ou permissões administrativas.
- Preservar regras já aprovadas para vínculos simultâneos autorizados. Validar e auditar transferências no backend.
- Decisão 07 (autonomia cadastral) continua pendente de confirmação explícita.
- Nenhuma alteração de produção no Supabase realizada neste registro.

---

# Decisão 09 — Funções e permissões
Data: 29/11/2026
Estado: aprovada pelo usuário; implementação e homologação pendentes.

- Separar situação eclesiástica, função eclesiástica e perfil de acesso ao sistema.
- Uma pessoa pode acumular funções e atribuições autorizadas, mantendo cadastro único e conta individual.
- Nenhuma função eclesiástica concede acesso administrativo ou financeiro irrestrito automaticamente.
- Cada atribuição deve ter escopo autorizado (United, campus, eixo, ministério ou GC, conforme aplicável), início e encerramento.
- As permissões efetivas resultam das atribuições válidas e de suas condições, sem ampliar o escopo de uma atribuição por causa de outra. Encerrada uma atribuição, cessam seus acessos exclusivos; permanecem acessos legitimamente concedidos por outras atribuições.
- Preservar histórico, auditoria, isolamento entre campus, autorização no backend e permissões específicas de dados sensíveis e exportação.
- Os exemplos de funções apresentados na interface são ilustrativos, não constituem catálogo oficial aprovado.
- Decisão 07 permanece pendente de confirmação explícita.
- Nenhuma alteração de produção no Supabase realizada neste registro.

---

# Decisão 10 — Delegação descentralizada de autoridade
Data: 29/11/2026
Estado: aprovada pelo usuário; implementação e homologação pendentes.

- Master United: delegação em todos os níveis autorizados.
- Administrador de campus: delegação dentro do próprio campus.
- Líder de eixo: delegação dentro do eixo autorizado.
- Líder de ministério: delegação dentro do ministério autorizado.
- Líder de GC: delegação dentro do GC autorizado.
- Demais perfis: sem delegação, salvo autorização específica.
- A capacidade de delegar deve ser explicitamente autorizada e validada no backend; possuir uma permissão de uso não implica poder concedê-la.
- Proibir ampliação das próprias permissões, delegação fora do escopo autorizado e concessão superior à autoridade efetiva de delegação.
- Acessos sensíveis, incluindo finanças e exportação, exigem autorização específica.
- Registrar concessão, revogação, autor, destinatário, escopo e vigência para auditoria.
- Preservar isolamento entre campus e separação de funções e perfis de acesso (Decisão 09).
- A hierarquia de delegação não substitui o organograma eclesiástico oficial.
- Decisão 07 permanece pendente de confirmação explícita.
- Nenhuma alteração de produção no Supabase foi realizada neste registro.

## Complemento — Operador de Ministério
Aprovado pelo usuário em 29/11/2026.
- Prever perfil funcional Operador de Ministério, com atribuição individual por ministério e permissões específicas delegadas pelo líder autorizado.
- Além de consultar escalas, informar disponibilidade e operacionalizar atividades autorizadas, pode criar, editar e encaminhar propostas de conteúdo ou planejamento para deferimento do líder (ex.: repertório do Gênesis Worship).
- O líder mantém a competência de aprovação final. Operador não pode aprovar a própria proposta nem publicar como definitiva sem deferimento. A delegação para elaborar não equivale a delegação para aprovar.
- Proposta técnica de estados: rascunho, aguardando aprovação, devolvido para ajustes, aprovado e publicado; alterações materiais após aprovação exigem nova revisão. Registrar autor, responsável pela decisão, data e histórico de versões.
- A aprovação pertence ao líder competente dentro do escopo do ministério; a definição de substituição formal em sua ausência permanece pendente. O líder pode elaborar e aprovar diretamente seus próprios conteúdos, conforme competência.
- Implementar autorização no backend por operação e escopo; não depender apenas da interface.
- Verificar compatibilidade com o catálogo existente de dez perfis (perfil operador genérico e especialização por escopo); não criar perfil duplicado nem alterar catálogo de produção sem aprovação técnica específica. A exigência funcional é obrigatória independentemente da modelagem escolhida.

---

# Decisão 11 — Catálogo de aptidões e talentos
Data: 29/11/2026
Estado: aprovada pelo usuário; implementação e homologação pendentes.

- Cadastro descentralizado: os campus, por meio de usuários autorizados, podem cadastrar novas aptidões sem aprovação prévia da United. Os campus não podem excluir aptidões.
- Toda aptidão cadastrada deve estar vinculada a pelo menos um ministério da estrutura institucional. Exemplos adicionais expressamente citados: teatro, dança, pintura e ação social.
- Catálogo expansível, sem lista fechada ou necessidade de alterar código-fonte para novas aptidões.
- Cada pessoa pode indicar, independentemente, habilidade/experiência e interesse em aprender. Preenchimento opcional.
- A indicação de aptidão não constitui ingresso automático em equipe ministerial.
- Proposta técnica: relacionamento muitos-para-muitos entre aptidões e ministérios, para evitar duplicação quando uma habilidade atende a mais de um ministério; vincular aos componentes reais do catálogo institucional, sem inventar novos ministérios.
- Proposta técnica: preservar histórico, registrar campus e autor da criação, impedir exclusão física pelos campus e prever inativação/mesclagem controlada pela United, sem perder referências históricas. A visibilidade global ou local das novas aptidões, as permissões de edição e o fluxo de tradução ainda precisam ser definidos.
- Respeitar isolamento, permissões e privacidade na consulta a talentos.
- Nenhuma alteração de produção no Supabase foi realizada neste registro.

---

# Decisão 12 — Ingresso em ministérios por iniciativa da liderança
Data: 29/11/2026
Estado: aprovada pelo usuário; implementação e homologação pendentes.

## Mobilização orientada pela demanda
- O ingresso em ministérios parte da liderança, conforme a demanda do ministério, e não de solicitação de ingresso do liderado. Informar aptidões e interesses não equivale a candidatar-se a um ministério.
- Na área de trabalho do líder, disponibilizar identificação e pesquisa de pessoas com aptidões vinculadas ao seu ministério, respeitando escopo e permissões. O líder pode avaliar e filtrar antes de decidir convidar; não há convite automático.
- Disponibilizar dados básicos pertinentes: nome/identificação, idade, GC, líderes do GC, participação em outros ministérios e aptidões autodeclaradas, incluindo experiência, interesse e descrição aberta em texto. Não expor dados pessoais sensíveis, financeiros ou contatos desnecessários; proteger especialmente menores.
- Permitir à pessoa descrever em texto livre sua experiência ou interesse em cada aptidão; vincular a descrição à indicação individual de aptidão. Esta exigência complementa a Decisão 11.
- A pesquisa deve possibilitar combinar critérios, dentro do escopo autorizado. A pessoa somente ingressa mediante iniciativa e validação da liderança e sua concordância; não confundir convite com ingresso.
- O fluxo de consulta e convite não implica acesso indiscriminado aos cadastros de outros campus, nem concessão de permissões administrativas.

## Seleção técnica
- Alguns ministérios exigem validação técnica por audição ou processo equivalente. O líder pode abrir uma seleção e convidar pessoas identificadas na pesquisa para participar.
- Proposta de denominação genérica: Seleção ministerial, com tipo configurável (ex.: Audição, avaliação técnica, entrevista ou atividade prática). A exigência de seleção depende do ministério, não é universal.
- Proposta técnica: registrar demanda, critérios, período, convites, respostas, avaliação e decisão final do líder. Distinguir convite para seleção de convite para ingresso; aprovação técnica não gera vínculo automaticamente sem confirmação final. Operador de Ministério pode preparar propostas quando autorizado, reservando deferimento ao líder (Decisão 10).
- Proposta técnica: histórico auditável de convites e decisões, sem exposição de avaliações individuais a outros candidatos. Regras de visibilidade, seleção de menores e condições específicas de ingresso serão detalhadas antes da ativação.
- Nenhuma alteração de produção no Supabase realizada neste registro.

---

# Decisão 13 — Requisitos ministeriais e participação em eventos e ações
Data: 29/11/2026
Estado: requisitos aprovados pelo usuário; implementação e homologação pendentes.

## Vínculo ministerial permanente
- Regra geral de ingresso: Gênesiano membro, cadastro regular, batismo reconhecido, conclusão da Trilha Gênesis, consentimento LGPD registrado e todos os termos aplicáveis aceitos.
- Requisitos configuráveis por ministério, admitindo exceções autorizadas. A autoridade competente e os limites de exceção ainda serão definidos. Exceções eclesiásticas não dispensam requisitos legais, proteção de menores ou requisitos de segurança obrigatórios.
- Distinguir participação ministerial permanente de participação pontual em evento ou ação. A participação em evento não cria automaticamente vínculo ministerial, altera situação eclesiástica ou concede permissões administrativas.
- Proposta técnica: registrar requisitos por ministério, versão dos termos, pendências, justificativa de exceção, autor e decisão; validar no backend.

## Eventos e ações
- Qualquer pessoa pode participar de eventos e ações, independentemente de situação eclesiástica ou vínculo ministerial, observadas as exigências legais, de segurança e específicas da atividade. Pessoas externas podem participar; identificar participantes sem exigir membresia ou conta de acesso.
- Cadastrar cada evento ou ação, seu coordenador, seu líder e as pessoas alocadas por conjunto de funções.
- Exemplo informado: Natal, coordenadora Pra. Deniara, líder André, conjuntos de funções teatro, dança, mídia, pintura e louvor. Exemplo de estrutura, não lançamento de evento real.
- Proposta técnica: denominar conjuntos de funções "Frentes de atuação"; cada frente pode reunir pessoas, funções individuais e, se necessário, um responsável. Frentes podem ser temporárias e não equivalem necessariamente a ministérios permanentes.
- Proposta técnica: evento/ação com título, campus ou abrangência institucional, período, local, coordenação, liderança, frentes, atribuições e histórico. Reutilizar UUID de pessoas já cadastradas e evitar duplicidades; definir forma de cadastro mínimo para externos antes de implementar.
- Coordenação e liderança de evento são funções contextuais, não perfis globais de acesso. Definir competências e delegação no escopo do evento.
- Nenhuma alteração de produção no Supabase foi realizada neste registro.

---

# Decisão 14 — Autoridade sobre eventos e ações
Data: 29/11/2026
Estado: aprovada pelo usuário; implementação e homologação pendentes.

- Modelo descentralizado com aprovação: United e administradores autorizados de campus podem criar eventos institucionais dentro de seus escopos; líderes de eixos, ministérios e GCs podem propor eventos e ações de suas áreas, sujeitos à aprovação da autoridade superior competente.
- A proposta não equivale à publicação oficial. Integrar eventos aprovados ao calendário institucional, observando conflitos de datas, espaços, recursos e equipes.
- Preservar as atribuições de coordenação, liderança e frentes de atuação definidas na Decisão 13, sem confundi-las com autorização global de acesso.
- Proposta técnica: registrar rascunho, submissão, decisão, devolução para ajustes, publicação e cancelamento, com autoria, data e histórico. Validar escopo e competência no backend.
- A autoridade concreta de aprovação em cada nível e as competências do coordenador e líder de evento ainda precisam ser detalhadas.
- Nenhuma alteração de produção no Supabase realizada neste registro.

---

# Decisão 15 — Agenda integrada, conflitos e notificações
Data: 29/11/2026
Estado: aprovada pelo usuário; implementação e homologação pendentes.

- Agenda integrada, sem duplicar lançamentos, reunindo cultos, ministérios, GCs, formação, eventos, ações e reuniões. Visibilidade conforme escopo: United, campus, ministério, GC, agenda individual e agenda pública.
- Identificar conflitos de horário, pessoas, espaços, equipamentos e indisponibilidades conhecidas. Alertar e permitir decisão de responsável autorizado mediante justificativa auditável.
- Enviar alertas por e-mail quando houver novo agendamento que inclua a pessoa.
- Ao acessar a plataforma, apresentar aviso destacado de novo agendamento que inclua o usuário, com informações da atividade. Manter informações disponíveis em uma central de notificações e na agenda individual.
- Proposta técnica: registrar notificações persistentes por destinatário, com leitura, data, vínculo à atividade e prevenção de duplicidade; distinguir leitura de confirmação de participação. Notificar também mudanças relevantes e cancelamentos, sem expor dados de terceiros.
- A entrega de e-mail deverá respeitar a infraestrutura de custo inicial zero, limites do provedor e segurança. Não contratar serviços nem ativar faturamento. Canal de envio, limites, autenticação de domínio/remetente e contingência ainda precisam ser verificados; não prometer entrega externa antes da homologação.
- Nenhuma alteração de produção no Supabase foi realizada neste registro.

---

# Decisão 16 — Escalas e confirmação de presença
Data: 29/11/2026
Estado: aprovada pelo usuário; implementação e homologação pendentes.

- A exigência de confirmação de presença será configurável pelo líder responsável em cada escala ou atividade, dentro de seu escopo autorizado.
- Distinguir escalas com confirmação obrigatória de escalas em que a confirmação é opcional.
- Disponibilizar ao responsável acompanhamento atualizado de pessoas confirmadas, pendentes e indisponíveis; leitura de notificação não equivale a confirmação de presença.
- Integrar escalas à agenda individual, ao controle de conflitos e às notificações no sistema e por e-mail (Decisão 15).
- Proposta técnica: permitir prazo de confirmação, lembretes de respostas pendentes e registro de alterações e substituições. O prazo e as regras de substituição serão configurados conforme decisões posteriores.
- Operadores autorizados podem elaborar propostas de escala; o deferimento permanece com a liderança competente (Decisão 10).
- Confirmar intenção de participar não equivale ao registro de presença efetiva.
- Nenhuma alteração de produção no Supabase realizada neste registro.

---

# Decisão 17 — Disponibilidade e elaboração de escalas
Data: 29/11/2026
Estado: aprovada pelo usuário; implementação e homologação pendentes.

- Disponibilizar as modalidades manual e automatizada de elaboração de escalas. O líder autorizado escolhe a modalidade, ajusta a sugestão e conserva a aprovação final. Operador de Ministério pode elaborar propostas quando delegado, sem aprová-las.
- Integrantes podem registrar indisponibilidade por data, horário, período e recorrência. Ausência de restrição registrada não equivale a confirmação de presença.
- Na elaboração, apresentar disponibilidade, conflitos conhecidos, habilitação para a função, histórico e distribuição das escalas.
- Proposta técnica: algoritmo determinístico de distribuição, sem dependência de IA paga; respeitar requisitos de habilitação, vigência de vínculos, capacidade e restrições obrigatórias. Considerar equilíbrio da carga, última participação e preferências como critérios de sugestão.
- Conflitos seguem a Decisão 15: alerta e eventual exceção autorizada com justificativa, sem contornar exigências legais ou de segurança.
- Sugestão automática é rascunho, nunca publicação nem aprovação automática. Permitir ajustes manuais e sinalizar vagas não preenchidas.
- Integrar agenda, notificações e confirmação configurável (Decisões 15 e 16). Critérios detalhados de distribuição, substituição e presença efetiva serão tratados separadamente.
- Nenhuma alteração de produção no Supabase realizada neste registro.

---

# Decisão 18 — Controle de frequência
Data: 29/11/2026
Estado: aprovada pelo usuário; implementação e homologação pendentes.

- Modalidades configuráveis por atividade: chamada manual, QR Code, validação individual e registro coletivo com ajuste de exceções.
- Componente compartilhado entre GCs, ministérios, formação, eventos e ações, ensaios e reuniões.
- Distinguir escala, confirmação de intenção e presença efetiva. Prever participação de pessoas não escaladas, quando autorizada.
- Registrar presença, ausência, ausência justificada e pendência; preservar histórico e responsáveis por alterações.
- Proposta técnica: QR Code com validade limitada e validação de atividade e identidade; registro coletivo sujeito a conferência do responsável. Não alterar situação eclesiástica automaticamente por indicadores de frequência.
- Disponibilizar extratos para WhatsApp conforme diretrizes transversais, respeitando privacidade e escopo de acesso.
- Nenhuma alteração de produção no Supabase realizada neste registro.

---

# Diretrizes transversais — Identidade visual e extratos para WhatsApp
Data: 29/11/2026
Estado: requisitos solicitados pelo usuário; implementação e homologação pendentes.

## Identidade visual — complemento às decisões 01 e 03
- Referência de desenvolvimento: Genesis_Church_Manual_Identidade_Visual_v0_4.pdf, minuta para validação enviada em 29/11/2026. Não tratá-la como identidade oficial definitiva.
- Conforme pp. 2–4, usar assinatura em minúsculas com acento (gênesis church), preto #000000, branco #FFFFFF e laranja #FF6300 como acento. Não utilizar o verde proposto #72965D como cor de identidade; usuário esclareceu que não representa bem a marca.
- Cinzas neutros para organização; cores semânticas de estado somente quando necessárias, com texto/ícones e contraste adequado.
- Montserrat como referência provisória, não como fonte oficial comprovada. Preservar proporções e respiro do símbolo. Logotipo vetorial e demais pontos de homologação seguem pendentes (p. 6).
- Não exibir Gestão na identidade pública. Aplicar em login, módulos, modos claro/escuro e componentes compartilhados. Manter identificadores técnicos existentes.

## Extratos para WhatsApp — requisito de todos os módulos
- Toda ação operacional relevante (cadastros, escalas, agendamentos, eventos/ações, seleções, convites, repertórios, aprovações, alterações, frequência, reuniões e outros fluxos) deve disponibilizar extrato textual pronto para copiar e colar no WhatsApp.
- Gerar extratos individuais e consolidados quando pertinente, após registro bem-sucedido e também na consulta do histórico. Não emitir confirmação de ação que não foi persistida.
- Proposta de interface: ação "Copiar extrato para WhatsApp", com prévia e cópia em texto simples, formatação compatível com WhatsApp (*negrito*, quebras de linha, listas curtas), feedback de cópia e alternativa de seleção manual.
- Incluir nome da atividade, campus/área, datas e horários locais, responsáveis, situação e informações operacionais pertinentes; adequar ao idioma e ao público. Não incluir automaticamente dados pessoais sensíveis, documentos, informações financeiras individuais, anotações pastorais, avaliações privadas ou informações de menores. Respeitar autorização e finalidade do compartilhamento, com modelos internos restritos quando cabíveis.
- O recurso não depende de API paga, envio automático pelo WhatsApp ou integração com WhatsApp Business. E-mail e notificações internas continuam conforme Decisão 15.
- Proposta técnica: componente reutilizável de geração de extratos, com modelos por operação e controle de campos autorizados no backend; não apenas uma função isolada por módulo.
- Decisão 18 (modalidade de frequência) permanece pendente de confirmação. Decisão 07 também permanece pendente.
- Nenhuma alteração de produção no Supabase realizada neste registro.

---

# Decisões 07 e 19–23 — Encerramento da rodada inicial
Data: 29/11/2026
Estado: aprovadas pelo usuário; implementação e homologação pendentes.

## 07 — Autonomia cadastral
- O próprio usuário altera foto, telefone, endereço, profissão, aptidões, interesses e estado civil; vínculos familiares observam a confirmação apropriada e a Decisão 06.
- Nome completo, nascimento e documento de identificação exigem validação. Mudança do e-mail de autenticação exige confirmação de segurança.
- Campus por transferência autorizada; situação eclesiástica, batismo e funções ministeriais por liderança competente; permissões por administrador autorizado.
- Histórico e autoria das alterações relevantes.

## 19 — Grupos de Crescimento
- A pessoa pode manifestar interesse em um GC; ingresso depende de validação do líder. Não pode possuir mais de um vínculo ativo de integrante de GC, inclusive entre campus. Pode visitar outros GCs sem alterar o vínculo principal.
- Registro de encontro diferencia integrantes do próprio GC, visitantes Gênesianos e visitantes não Gênesianos.
- Cada GC tem QR Code próprio, associado ao GC e à sessão válida de encontro. A pessoa de outro GC que registrar presença pelo QR Code do GC visitado será classificada como visitante, preservando o vínculo de origem.
- O líder também pode registrar manualmente visitante, campus de origem quando existente e presença. Reutilizar cadastro único quando identificado, evitando duplicação.
- Visitante externo: permitir registro mínimo, WhatsApp e endereço opcionais, conforme finalidade, consentimento quando aplicável e proteção de menores. Não presumir vínculo eclesiástico nem criar membresia. A expressão final incompleta sobre visitante não Gênesiano no relato original não foi interpretada como requisito adicional.
- Proposta técnica: uma presença por pessoa/encontro, histórico, distinção de visitantes vinculados ou não à Gênesis, QR com validação de sessão e prevenção de replay, alternativa manual. Extratos e indicadores separam frequência dos integrantes e visitantes.

## 20 — Sigilo e acompanhamento pastoral
- Acesso aos registros pastorais restritos limitado ao pastor específico responsável pelo atendimento, ao pastor geral da igreja/campus correspondente e ao pastor geral da United, mediante identificação e autorização institucional explícitas.
- Outros pastores não recebem acesso por título, função genérica ou escopo administrativo; eventual compartilhamento específico somente mediante autorização apropriada, conforme opção C aprovada.
- Não presumir acesso de administrador técnico, líder de GC ou outros perfis. Auditoria de acesso, proteção de conteúdo, segregação por escopo e finalidade; nenhuma inclusão automática de conteúdo pastoral em extratos WhatsApp ou dashboards.
- Proposta técnica: registrar responsável individual, atribuições pastorais gerais vigentes e autorização específica de compartilhamento. Definir tratamento de substituição, encerramento de atribuição, retenção e direitos do titular antes da implementação.

## 21 — Formação e cursos
- United administra formações institucionais. Campus e ministérios autorizados podem propor cursos sujeitos à aprovação superior.
- Suportar cursos com aulas em vídeo por link do YouTube ou de outros provedores, além de modalidades presenciais ou materiais conforme a formação.
- Preservar cursos, módulos, etapas, turmas, participantes, critérios de conclusão e Trilha Gênesis de três módulos.
- Proposta técnica: validar URLs, permitir link externo quando incorporação indisponível, registrar progresso e conclusão conforme critérios, sem presumir que abrir um vídeo comprova aprendizado. Não depender de hospedagem paga de vídeos.

## 22 — Documentos, termos e assinaturas
- United administra modelos institucionais; campus podem propor documentos complementares.
- Aceites e assinaturas digitais devem ser identificados, versionados, auditáveis, seguros e juridicamente adequados ao tipo de documento. Exigir confirmação por senha no ato de assinatura, sem armazenar a senha no registro de assinatura ou logs.
- Disponibilizar assinatura física quando necessária juridicamente, com registro de modalidade, documento assinado, responsável pela conferência e evidência documental protegida.
- Proposta técnica: reautenticação recente, consentimento explícito, vínculo à versão imutável e hash do documento, identidade do signatário, data/hora, registro de evidência e integridade, possibilidade de verificar a assinatura, retenção conforme necessidade. MFA para operações privilegiadas conforme regras anteriores.
- Não afirmar que senha, hash ou auditoria isoladamente garantem validade jurídica. Classificar documentos por exigência legal e jurisdição (Brasil, Argentina, Paraguai), validar modalidade adequada antes de uso; se necessária assinatura qualificada/certificado ou formalidade adicional, não substituí-la por aceite simples. Preservar custo inicial zero, sem contratar serviços sem autorização.

## 23 — Dashboards e indicadores
- United define e padroniza os painéis e indicadores, iguais para todos os campus; comparação usa critérios, fórmulas, denominadores e períodos uniformes.
- Visualização de dados permanece limitada ao campus/escopo e às permissões do usuário; United pode consolidar conforme autorização. Painéis iguais não significam dados compartilhados entre campus.
- Proposta técnica: catálogo central de indicadores com definições, fontes, periodicidade e histórico de versões; filtros padronizados; extratos WhatsApp autorizados. Não expor conteúdo pastoral ou dados pessoais sensíveis em painéis gerais.

## Encerramento
- As 23 decisões numeradas estão aprovadas, incluindo a 07 anteriormente pendente e as diretrizes transversais de identidade visual e extratos WhatsApp.
- As propostas técnicas identificadas acima ainda exigem desenho e homologação; não equivalem a funcionalidades entregues.
- Nenhuma alteração no Supabase foi realizada nesta rodada.
