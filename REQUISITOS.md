# Matriz de requisitos

Um ID acompanha o mesmo requisito ao longo do tempo. Novas entregas registram ambiente, SHA, teste e cobertura. O catálogo ao final permite recuperar cada seção da fonte. Onde existem linhas operacionais mais específicas, use seus IDs para acompanhar a implementação. Prioridades abaixo seguem a ordem autorizada de continuidade de 02/12/2026. P0 é Modo Genesiano, P1 GCs, P2 Agenda, P3 Escalas, P4 demais frentes. GOV identifica a implantação documental do A07.

**Estados.** Em validação aguarda confirmação. Aprovado tem decisão aplicável e ausência de entrega comprovada. Em desenvolvimento indica trabalho ativo identificável. Parcialmente implementado indica alcance ou cobertura incompleta. Em homologação indica candidata disponível com verificação em curso. Homologado exige aceite e evidência no escopo. Publicado exige disponibilidade confirmada no ambiente aplicável. Bloqueado exige dependência material registrada. O status de uma funcionalidade em homologação não se transfere para produção.

## Matriz operacional de referência

| ID | Prioridade | Requisito e origem | Dependência ou lacuna | Situação | Evidência |
| --- | --- | --- | --- | --- | --- |
| MODO-001 | P0 | Alternância do Master e retorno, mesma conta e identidade · A06 §17 | Papel canônico e escopos aprovados | Parcialmente implementado | [rc.10](https://github.com/genesischurchunited-gif/genesis-gestao/blob/7fa3bffc2f5f8007c07907a472a38d769bfe9a21/docs/homologacao-0.5.0-rc.10.md) |
| MODO-002 | P0 | Redução por sessão no servidor, APIs, RLS e 2FA · A06 §§17, 22 | Cenários para o papel canônico, múltiplas abas e ambientes | Em homologação | rc.8 e rc.10, ensaios transacionais e regressões |
| MODO-003 | P0 | Menus e funcionalidades pessoais · A06 §17 | Telas pessoais e integrações ainda não disponíveis | Parcialmente implementado | rc.8–rc.10 |
| MODO-004 | P0 | Alternância sem desafio específico · A09 §3 | Atribuição vigente | Em homologação | [rc.12](https://github.com/genesischurchunited-gif/genesis-gestao/blob/c7fb9a7b94702b6b44049488ac24ac422ab4d1eb/docs/homologacao-0.5.0-rc.12.md) |
| GC-001 | P1 | Hierarquia, liderança compartilhada, escopo e histórico · A06 §§2–5 | Ciclo de nomeação e todas as situações de implantação | Parcialmente implementado | [rc.9](https://github.com/genesischurchunited-gif/genesis-gestao/blob/0fcee87e95b45b4c0047479db38d2adca691c7f0/docs/homologacao-0.5.0-rc.9.md) |
| GC-002 | P1 | Vínculo formal único, visitas, capacidade de 16 e diretório · A06 §§6, 8–9, 12 | Verificação em homologação do conjunto de perfis e buscas | Em homologação | rc.9, SQL de vínculo, diretório e visitas |
| GC-003 | P1 | Programação e ocorrências, frequência e justificativas · A06 §§10–12, 14 | Frequência histórica e agregada completa | Parcialmente implementado | rc.9, encontros e visibilidade da Agenda |
| GC-004 | P1 | Participação de menores com autorização geral e distinção de serviço · A06 §7 | Versão vigente do instrumento e conferência de cobertura | Bloqueado | A06 §7 e AUD-004 |
| GC-005 | P1 | Pendências, avisos internos e histórico de cobrança · A06 §11 | Aceite do fluxo integral e consolidação de supervisão | Em homologação | rc.10, ensaios de escopo, RLS e registro |
| GC-006 | P1 | Planejar e aprovar multiplicação, preservar genealogia e avisar · A06 §13 | Cobertura de todos os perfis e destinos | Em homologação | rc.9, SQL de transferência e aviso |
| GC-007 | P1 | Indicadores, filtros, detalhamento e série histórica · A06 §15 | Indicadores restantes e fórmulas residuais | Parcialmente implementado | rc.9, painel semanal e capacidade |
| GC-008 | P1 | Separação pastoral, Mapa sem lista nominal e processos · A06 §§16, 19 | Processos editoriais e documentos autorizados | Parcialmente implementado | rc.9 e alerta da rc.10 |
| GC-009 | P1 | Parâmetros residuais não definidos no A08 · A06 §21 | Decisões expressas | Em validação | A06 §21 |
| AGE-001 | P2 | Agenda compartilhada e visões mensal, semanal, diária e lista · A04 §§17–31 | Gestão completa de séries e exceções com reservas | Parcialmente implementado | [rc.7](https://github.com/genesischurchunited-gif/genesis-gestao/blob/7fa3bffc2f5f8007c07907a472a38d769bfe9a21/docs/homologacao-0.5.0-rc.7.md) |
| AGE-002 | P2 | Celebrações, modelos, substituição e público · A04 §§32–36 | Mudança de horário e vínculo explícito de lançamentos | Parcialmente implementado | rc.7 |
| AGE-003 | P2 | Reservas, montagem, desmontagem e conflitos · A04 §§37–42 | Lote por série e vínculos de endereços | Parcialmente implementado | rc.7, ensaio de concorrência e atomicidade |
| AGE-004 | P2 | Agenda pública, Minha Agenda, permissões e notificações · A04 §§43–52, 58–66 | Delegação e visibilidade específica | Parcialmente implementado | rc.7 |
| ESC-001 | P3 | Necessidades por função e ocorrência e disponibilidade · A04 §§53–57, A05 | Integração completa com elegibilidade e confirmação | Parcialmente implementado | [rc.8](https://github.com/genesischurchunited-gif/genesis-gestao/blob/b886a614d0981389aa8481fc53acc33b1a875405/docs/homologacao-0.5.0-rc.8.md) |
| ESC-002 | P3 | Elaborar, publicar, confirmar, substituir e verificar escalas · A05 | Agenda, elegibilidade, perfis e integrações | Aprovado | A05, ausência de entrega integral registrada na rc.8 |
| ESC-003 | P3 | Limites, deslocamento, menores, alertas e demais parâmetros · A05 §129 | Deliberação ou conferência jurídica e técnica | Em validação | A05 §129 |
| PES-001 | P4 | Cadastro único e autocadastro de Genesianos · Prompt Mestre e A01 | Requisitos adicionais da jornada, campos e indicadores | Parcialmente implementado | [rc.5](https://github.com/genesischurchunited-gif/genesis-gestao/commit/acdbc353743d2e6ec23918bae0de485771481902) e relatórios rc.1–rc.5 |
| MAP-001 | P4 | Mapa, processos e revisão institucional · A03 | Relacionar documentos e completar cobertura de processos | Parcialmente implementado | [rc.6](https://github.com/genesischurchunited-gif/genesis-gestao/blob/7fa3bffc2f5f8007c07907a472a38d769bfe9a21/docs/homologacao-0.5.0-rc.6.md) |
| JOR-001 | P4 | Jornada, documentos e segurança administrativa · A02 | Íntegra do A02 para confronto completo | Parcialmente implementado | rc.6 e [AUD-001](AUDITORIA.md) |
| GOV-001 | GOV | Fonte oficial, instruções, histórico e evidências · A07 §§1–3, 5 | Completar a íntegra do A02 e o detalhamento de cobertura | Parcialmente implementado | Arquivos deste commit documental |
| GOV-002 | GOV | Divisão de papéis e guia de acesso em leitura · A07 §4 | Ativação opcional pelo titular, após verificar permissões | Publicado | [AGENTS.md](AGENTS.md) e [AUDITORIA.md](AUDITORIA.md) |
| GOV-003 | GOV | Método e registro de auditoria independente · A07 §§6–7 | Execução de uma revisão pelo agente independente | Publicado | [AUDITORIA.md](AUDITORIA.md) |

## Catálogo de origem por seção

Os IDs de origem abrangem as seções e subseções numeradas. Os itens internos conservam seu texto e a ordem na fonte. Este índice registra o escopo documental. As seções mistas que descrevem proposta, validação ou lacuna exigem conferência do texto antes de virar trabalho aprovado. O estado técnico é o da matriz operacional quando a linha correspondente existe. Fora dela, ainda é necessária a conferência individual de implementação e evidências.

### PM

[prompt-mestre-2026-11-30](docs/historico/prompt-mestre-2026-11-30.md)

| ID de origem | Seção |
| --- | --- |
| PM-01 | §1 · MISSÃO DO WORK |
| PM-02 | §2 · PROTOCOLO OBRIGATÓRIO DE TRABALHO |
| PM-03 | §3 · DIRETRIZES TECNOLÓGICAS |
| PM-04 | §4 · IDENTIDADE INSTITUCIONAL |
| PM-05 | §5 · DESIGN SYSTEM 2.0 — GÊNESIS \| GESTÃO |
| PM-05-01 | §5.1 · Conceito visual |
| PM-05-02 | §5.2 · Paleta de referência |
| PM-05-03 | §5.3 · Tipografia |
| PM-05-04 | §5.4 · Componentes reutilizáveis |
| PM-05-05 | §5.5 · Dashboards |
| PM-05-06 | §5.6 · Responsividade |
| PM-05-07 | §5.7 · Arquitetura de navegação — Gestão + Eixos |
| PM-05-08 | §5.8 · Estrutura comum da interface |
| PM-05-09 | §5.9 · Protocolo de execução do Design System 2.0 |
| PM-06 | §6 · MÓDULO 00 — AUTENTICAÇÃO E ACESSO |
| PM-06-01 | §6.1 · Identidade visual do login |
| PM-06-02 | §6.2 · Funcionalidades obrigatórias |
| PM-06-03 | §6.3 · Idiomas |
| PM-06-04 | §6.4 · Identificação do campus |
| PM-06-05 | §6.5 · Segurança da autenticação |
| PM-07 | §7 · MÓDULO 01 — ORGANIZAÇÃO E CADASTRO DE IGREJAS |
| PM-07-01 | §7.1 · Estrutura institucional |
| PM-07-02 | §7.2 · Governança |
| PM-07-03 | §7.3 · Cadastro institucional da United |
| PM-07-04 | §7.4 · Cadastro das igrejas |
| PM-07-05 | §7.5 · Endereços |
| PM-07-06 | §7.6 · Espaços físicos |
| PM-07-07 | §7.7 · Configurações regionais |
| PM-08 | §8 · GOVERNANÇA EPISCOPAL E PASTORAL |
| PM-08-01 | §8.1 · Funções previstas |
| PM-08-02 | §8.2 · Regra episcopal |
| PM-08-03 | §8.3 · Liderança local |
| PM-09 | §9 · MÓDULO 02 — ESTRUTURA MINISTERIAL |
| PM-09-01 | §9.1 · Estrutura oficial |
| PM-09-02 | §9.2 · Natureza dos componentes |
| PM-09-03 | §9.3 · Catálogo único institucional |
| PM-09-04 | §9.4 · Funcionamento local |
| PM-09-05 | §9.5 · Estrutura operacional proposta |
| PM-09-06 | §9.6 · Painel ministerial |
| PM-10 | §10 · MÓDULO 03 — CADASTRO ÚNICO DE PESSOAS |
| PM-10-01 | §10.1 · Princípio fundamental |
| PM-10-02 | §10.2 · Identificação pessoal |
| PM-10-03 | §10.3 · Profissões |
| PM-10-04 | §10.4 · Contatos pessoais |
| PM-10-05 | §10.5 · Endereço pessoal |
| PM-10-06 | §10.6 · Cadastro familiar |
| PM-10-07 | §10.7 · Integração e vida eclesiástica |
| PM-10-08 | §10.8 · Situação cadastral |
| PM-10-09 | §10.9 · Situação eclesiástica |
| PM-10-10 | §10.10 · Autocadastro |
| PM-11 | §11 · HABILIDADES |
| PM-11-01 | §11.1 · Regras definitivas |
| PM-11-02 | §11.2 · Proteções técnicas recomendadas |
| PM-11-03 | §11.3 · Catálogo inicial |
| PM-12 | §12 · TERMO DE COMPROMISSO DO GENESIANO |
| PM-12-01 | §12.1 · Requisitos de implementação |
| PM-12-02 | §12.2 · Pendências anteriores à implantação definitiva |
| PM-13 | §13 · ADMINISTRAÇÃO E HISTÓRICO DE PESSOAS |
| PM-14 | §14 · SEGURANÇA MULTICAMPUS E PROTEÇÃO DE DADOS |
| PM-15 | §15 · AUDITORIA TÉCNICA DO SUPABASE |
| PM-16 | §16 · AUDITORIA DO GITHUB |
| PM-17 | §17 · ALTERAÇÕES NO BANCO DE DADOS |
| PM-18 | §18 · ALTERAÇÕES NO FRONT-END |
| PM-19 | §19 · ORDEM DE IMPLEMENTAÇÃO |
| PM-20 | §20 · TESTES OBRIGATÓRIOS |
| PM-21 | §21 · ENTREGÁVEIS DA PRIMEIRA ETAPA |
| PM-22 | §22 · CONTROLE VISUAL DO PROJETO |
| PM-23 | §23 · INSTRUÇÃO FINAL AO WORK |

### A01

[01-adequacoes](docs/adendos/01-adequacoes.md)

| ID de origem | Seção |
| --- | --- |
| A01-01 | §1 · OBJETIVO |
| A01-02 | §2 · REFERÊNCIA DA AUDITORIA 0.4.1 |
| A01-03 | §3 · ESTRATÉGIA DE EXECUÇÃO |
| A01-04 | §4 · DESIGN SYSTEM E NAVEGAÇÃO |
| A01-05 | §5 · ARQUITETURA DE USUÁRIOS E PERMISSÕES |
| A01-06 | §6 · GOVERNANÇA ADMINISTRATIVA |
| A01-07 | §7 · DELEGAÇÃO E PERMISSÕES EFETIVAS |
| A01-08 | §8 · AUTORIDADE PASTORAL |
| A01-09 | §9 · LIDERANÇAS MINISTERIAIS |
| A01-10 | §10 · LIDERANÇAS DE GC |
| A01-11 | §11 · SEGUNDO FATOR DE AUTENTICAÇÃO |
| A01-12 | §12 · MATRIZ OBRIGATÓRIA DE SEGUNDO FATOR |
| A01-13 | §13 · RECUPERAÇÃO DO SEGUNDO FATOR |
| A01-14 | §14 · CADASTRO ÚNICO E ÁREA PESSOAL |
| A01-15 | §15 · GARIMPO E VINCULAÇÃO MINISTERIAL |
| A01-16 | §16 · REQUISITOS PARA SERVIÇO MINISTERIAL |
| A01-17 | §17 · AUTORIZAÇÕES EXCEPCIONAIS |
| A01-18 | §18 · TERMO DE COMPROMISSO |
| A01-19 | §19 · IDADES MÍNIMAS MINISTERIAIS |
| A01-20 | §20 · AUTORIZAÇÃO ELETRÔNICA DE MENORES |
| A01-21 | §21 · CONTA PESSOAL DO MENOR E MAIORIDADE |
| A01-22 | §22 · PAUSAS, AFASTAMENTOS E RETORNO |
| A01-23 | §23 · SERVIÇO TEMPORÁRIO ENTRE CAMPUS |
| A01-24 | §24 · IMPLANTAÇÃO MINISTERIAL |
| A01-25 | §25 · IMPLANTAÇÃO DE GC |
| A01-26 | §26 · IMPLANTAÇÃO DE FORMAÇÃO |
| A01-27 | §27 · DASHBOARDS E MONITORAMENTO |
| A01-28 | §28 · MAPA DE EIXOS E PROCESSOS INSTITUCIONAIS |
| A01-29 | §29 · CONTROLE DE ATUALIZAÇÃO DOS PROCESSOS |
| A01-30 | §30 · PRIVACIDADE E LIBERAÇÃO DO AUTOCADASTRO |
| A01-31 | §31 · TESTES OBRIGATÓRIOS |
| A01-32 | §32 · PENDÊNCIAS QUE NÃO DEVEM SER RESOLVIDAS UNILATERALMENTE |
| A01-33 | §33 · AUTORIZAÇÃO PARA HOMOLOGAÇÃO |
| A01-34 | §34 · ENTREGA DA HOMOLOGAÇÃO |
| A01-35 | §35 · PUBLICAÇÃO EM PRODUÇÃO |
| A01-36 | §36 · PRINCÍPIOS INEGOCIÁVEIS |

### A03

[03-mapa-processos](docs/adendos/03-mapa-processos.md)

| ID de origem | Seção |
| --- | --- |
| A03-01 | §1 · Objetivo |
| A03-02 | §2 · Princípios arquitetônicos |
| A03-03 | §3 · Localização no sistema |
| A03-04 | §4 · Página inicial |
| A03-05 | §5 · Modalidades de navegação |
| A03-06 | §6 · Busca integrada |
| A03-07 | §7 · Atalhos operacionais |
| A03-08 | §8 · Acesso básico |
| A03-09 | §9 · Informações de lideranças |
| A03-10 | §10 · Integrantes das equipes |
| A03-11 | §11 · Classificação de acesso aos processos |
| A03-12 | §12 · Área pessoal do Genesiano |
| A03-13 | §13 · Estrutura institucional |
| A03-14 | §14 · Representação visual |
| A03-15 | §15 · Lideranças |
| A03-16 | §16 · Atualização automática das lideranças |
| A03-17 | §17 · Situação de implantação |
| A03-18 | §18 · Visão United |
| A03-19 | §19 · Página institucional própria |
| A03-20 | §20 · Conteúdo institucional |
| A03-21 | §21 · Orientações locais |
| A03-22 | §22 · Subdivisões e funções |
| A03-23 | §23 · Requisitos ministeriais |
| A03-24 | §24 · Catálogo de processos |
| A03-25 | §25 · Estrutura de cada processo |
| A03-26 | §26 · Fluxogramas |
| A03-27 | §27 · Informações das etapas |
| A03-28 | §28 · Editor estruturado de fluxogramas |
| A03-29 | §29 · Processos United e complementos locais |
| A03-30 | §30 · Primeiro fluxograma institucional |
| A03-31 | §31 · Elementos transversais da jornada |
| A03-32 | §32 · Jornada de menores |
| A03-33 | §33 · Excepcionalidades |
| A03-34 | §34 · Responsável pela manutenção |
| A03-35 | §35 · Publicação institucional |
| A03-36 | §36 · Segundo fator |
| A03-37 | §37 · Versionamento |
| A03-38 | §38 · Regra institucional obrigatória |
| A03-39 | §39 · Identificação de impactos |
| A03-40 | §40 · Atualizações automáticas |
| A03-41 | §41 · Situações de atualização |
| A03-42 | §42 · Destinatários dos alertas |
| A03-43 | §43 · Apresentação dos alertas |
| A03-44 | §44 · Lembretes |
| A03-45 | §45 · Encerramento da revisão |
| A03-46 | §46 · Processos desatualizados |
| A03-47 | §47 · Referência documental única |
| A03-48 | §48 · Versões vigentes |
| A03-49 | §49 · Documentos externos do Google Drive |
| A03-50 | §50 · Impressão em PDF |
| A03-51 | §51 · Identidade visual |
| A03-52 | §52 · Responsividade |
| A03-53 | §53 · Estados da interface |
| A03-54 | §54 · Modelo lógico |
| A03-55 | §55 · Segurança |
| A03-56 | §56 · Relacionamento com regras operacionais |
| A03-57 | §57 · Rotinas de atualização |
| A03-58 | §58 · Entrega prioritária |
| A03-59 | §59 · Catálogo inicial de processos candidatos |
| A03-60 | §60 · Testes de navegação |
| A03-61 | §61 · Testes de visibilidade |
| A03-62 | §62 · Testes de processos |
| A03-63 | §63 · Testes de atualização |
| A03-64 | §64 · Testes documentais |
| A03-65 | §65 · Evidências |
| A03-66 | §66 · Inspeção inicial |
| A03-67 | §67 · Homologação |
| A03-68 | §68 · Produção |
| A03-69 | §69 · Entregáveis |
| A03-70 | §70 · Diretriz final |

### A04

[04-agenda](docs/adendos/04-agenda.md)

| ID de origem | Seção |
| --- | --- |
| A04-01 | §1 · Documentos de referência |
| A04-02 | §2 · Arquitetura e restrições |
| A04-03 | §3 · Alteração definitiva de Pessoas para Genesianos |
| A04-04 | §4 · Estrutura técnica |
| A04-05 | §5 · Situações eclesiásticas |
| A04-06 | §6 · Referência de interface |
| A04-07 | §7 · Design System 2.0 |
| A04-08 | §8 · Menu lateral |
| A04-09 | §9 · Responsividade do menu |
| A04-10 | §10 · Padrão de dashboards |
| A04-11 | §11 · Organização funcional proposta |
| A04-12 | §12 · Indicadores principais |
| A04-13 | §13 · Aniversários e comemorações |
| A04-14 | §14 · Qualidade cadastral |
| A04-15 | §15 · Composição dos Genesianos |
| A04-16 | §16 · Jornada de acolhimento |
| A04-17 | §17 · Objetivo |
| A04-18 | §18 · Localização |
| A04-19 | §19 · Visualizações |
| A04-20 | §20 · Campus |
| A04-21 | §21 · Integração entre módulos |
| A04-22 | §22 · Catálogo inicial |
| A04-23 | §23 · Autonomia dos campus |
| A04-24 | §24 · Relacionamentos |
| A04-25 | §25 · Modalidades |
| A04-26 | §26 · Cadastro de atividades |
| A04-27 | §27 · Atividades únicas e recorrentes |
| A04-28 | §28 · Padrões de recorrência |
| A04-29 | §29 · Vigência |
| A04-30 | §30 · Alteração de recorrências |
| A04-31 | §31 · Duplicação |
| A04-32 | §32 · Modelos reutilizáveis |
| A04-33 | §33 · Integração com Igrejas |
| A04-34 | §34 · Múltiplas celebrações |
| A04-35 | §35 · Celebrações especiais |
| A04-36 | §36 · Público presente |
| A04-37 | §37 · Integração com Igrejas |
| A04-38 | §38 · Reservas múltiplas |
| A04-39 | §39 · Ocupação efetiva |
| A04-40 | §40 · Conflitos |
| A04-41 | §41 · Atividades externas |
| A04-42 | §42 · Agenda de espaços |
| A04-43 | §43 · Atividades gerais |
| A04-44 | §44 · Atividades ministeriais |
| A04-45 | §45 · Atividades envolvendo outros ministérios |
| A04-46 | §46 · Aprovação de atividades |
| A04-47 | §47 · Segundo fator |
| A04-48 | §48 · Agenda institucional autenticada |
| A04-49 | §49 · Agenda pública |
| A04-50 | §50 · Visibilidade restrita |
| A04-51 | §51 · Gabinetes e atendimentos pastorais |
| A04-52 | §52 · Minha agenda |
| A04-53 | §53 · Vínculo com ocorrências |
| A04-54 | §54 · Modelos de necessidades ministeriais |
| A04-55 | §55 · Necessidades por ocorrência |
| A04-56 | §56 · Vagas e pessoas |
| A04-57 | §57 · Atividades sem escala |
| A04-58 | §58 · Situações |
| A04-59 | §59 · Adiamento |
| A04-60 | §60 · Alterações relevantes |
| A04-61 | §61 · Cancelamento |
| A04-62 | §62 · Alteração de horário com escalas |
| A04-63 | §63 · Fusos horários |
| A04-64 | §64 · Exportação ICS |
| A04-65 | §65 · Google Calendar |
| A04-66 | §66 · Impressão em PDF |
| A04-67 | §67 · Modelo lógico |
| A04-68 | §68 · Integração com estruturas existentes |
| A04-69 | §69 · Segurança |
| A04-70 | §70 · Rotinas automáticas |
| A04-71 | §71 · Controle de atualização |
| A04-72 | §72 · Fluxograma da Agenda |
| A04-73 | §73 · Prioridades |
| A04-74 | §74 · Testes de nomenclatura e interface |
| A04-75 | §75 · Testes da Agenda |
| A04-76 | §76 · Testes de reservas |
| A04-77 | §77 · Testes de permissões |
| A04-78 | §78 · Testes de visibilidade |
| A04-79 | §79 · Testes de preparação das escalas |
| A04-80 | §80 · Testes temporais e integrações |
| A04-81 | §81 · Inspeção inicial |
| A04-82 | §82 · Homologação |
| A04-83 | §83 · Produção |
| A04-84 | §84 · Relatório de implementação |
| A04-85 | §85 · Diretriz final |

### A05

[05-escalas](docs/adendos/05-escalas.md)

| ID de origem | Seção |
| --- | --- |
| A05-01 | §1 · Documentos de referência |
| A05-02 | §2 · Arquitetura e restrições |
| A05-03 | §3 · Objetivo do módulo |
| A05-04 | §4 · Localização |
| A05-05 | §5 · Visualização inicial |
| A05-06 | §6 · Visualizações complementares |
| A05-07 | §7 · Planejamento mensal |
| A05-08 | §8 · Impressão e exportação |
| A05-09 | §9 · Ocorrências |
| A05-10 | §10 · Necessidades ministeriais |
| A05-11 | §11 · Escalas integradas |
| A05-12 | §12 · Atividades sem escala |
| A05-13 | §13 · Alterações nas necessidades |
| A05-14 | §14 · Elaboração ministerial |
| A05-15 | §15 · Lideranças de eixo |
| A05-16 | §16 · Pastores responsáveis |
| A05-17 | §17 · United |
| A05-18 | §18 · Publicação |
| A05-19 | §19 · Segundo fator |
| A05-20 | §20 · Verificação obrigatória |
| A05-21 | §21 · Vínculo ministerial |
| A05-22 | §22 · Funções |
| A05-23 | §23 · Habilidades |
| A05-24 | §24 · Batismo |
| A05-25 | §25 · GC |
| A05-26 | §26 · Revalidação contínua |
| A05-27 | §27 · Impedimento posterior à publicação |
| A05-28 | §28 · Confidencialidade dos impedimentos |
| A05-29 | §29 · Minha disponibilidade |
| A05-30 | §30 · Disponibilidade habitual |
| A05-31 | §31 · Indisponibilidades |
| A05-32 | §32 · Disponibilidade não informada |
| A05-33 | §33 · Indisponibilidade declarada |
| A05-34 | §34 · Preferência de frequência |
| A05-35 | §35 · Alterações de disponibilidade |
| A05-36 | §36 · Distribuição manual |
| A05-37 | §37 · Sugestões automáticas |
| A05-38 | §38 · Planejamento em lote |
| A05-39 | §39 · Critérios eliminatórios |
| A05-40 | §40 · Critérios de equilíbrio |
| A05-41 | §41 · Períodos de análise |
| A05-42 | §42 · Alteração das sugestões |
| A05-43 | §43 · Transparência |
| A05-44 | §44 · Implementação das sugestões |
| A05-45 | §45 · Conflitos incompatíveis |
| A05-46 | §46 · Acumulação de funções |
| A05-47 | §47 · Período operacional |
| A05-48 | §48 · Limites de serviço |
| A05-49 | §49 · Intervalos e deslocamentos |
| A05-50 | §50 · Concorrência |
| A05-51 | §51 · Situações da escala |
| A05-52 | §52 · Publicação parcial |
| A05-53 | §53 · Confirmação individual |
| A05-54 | §54 · Prazo de confirmação |
| A05-55 | §55 · Ausência de resposta |
| A05-56 | §56 · Recusa |
| A05-57 | §57 · Republicação |
| A05-58 | §58 · Alterações na Agenda |
| A05-59 | §59 · Cancelamento |
| A05-60 | §60 · Solicitação de substituição |
| A05-61 | §61 · Indicação de substituto |
| A05-62 | §62 · Validação da substituição |
| A05-63 | §63 · Permutas |
| A05-64 | §64 · Fluxo da permuta |
| A05-65 | §65 · Substituições emergenciais |
| A05-66 | §66 · Histórico de alterações |
| A05-67 | §67 · Requisitos |
| A05-68 | §68 · Área do responsável |
| A05-69 | §69 · Confirmação |
| A05-70 | §70 · Notificações |
| A05-71 | §71 · Horários e carga de serviço |
| A05-72 | §72 · Revogação da autorização |
| A05-73 | §73 · Serviço temporário em outro campus |
| A05-74 | §74 · Maioridade |
| A05-75 | §75 · Canais |
| A05-76 | §76 · Lembrete anterior ao serviço |
| A05-77 | §77 · Notificações relevantes |
| A05-78 | §78 · Minha Agenda |
| A05-79 | §79 · Minhas escalas |
| A05-80 | §80 · Exportação ICS |
| A05-81 | §81 · Registro de participação |
| A05-82 | §82 · Situações de realização |
| A05-83 | §83 · Apoio emergencial |
| A05-84 | §84 · Encerramento |
| A05-85 | §85 · Correções posteriores |
| A05-86 | §86 · Ausências |
| A05-87 | §87 · Indicadores obrigatórios |
| A05-88 | §88 · Dimensões de análise |
| A05-89 | §89 · Cobertura de vagas |
| A05-90 | §90 · Taxa de confirmação |
| A05-91 | §91 · Frequência individual |
| A05-92 | §92 · Concentração de serviço |
| A05-93 | §93 · Comparações |
| A05-94 | §94 · Proibição de ranking público |
| A05-95 | §95 · Dados reais |
| A05-96 | §96 · Identidade visual |
| A05-97 | §97 · Central de escalas |
| A05-98 | §98 · Planejamento no computador |
| A05-99 | §99 · Experiência no celular |
| A05-100 | §100 · Estados da interface |
| A05-101 | §101 · Modelo lógico |
| A05-102 | §102 · Referências existentes |
| A05-103 | §103 · Segurança |
| A05-104 | §104 · Integridade transacional |
| A05-105 | §105 · Rotinas automáticas |
| A05-106 | §106 · Auditoria |
| A05-107 | §107 · Integração com o Mapa Institucional |
| A05-108 | §108 · Documentos relacionados |
| A05-109 | §109 · Impactos institucionais |
| A05-110 | §110 · Alertas de atualização |
| A05-111 | §111 · Estado anterior |
| A05-112 | §112 · Dependências obrigatórias |
| A05-113 | §113 · Ordem de implementação |
| A05-114 | §114 · Testes de elegibilidade |
| A05-115 | §115 · Testes de disponibilidade |
| A05-116 | §116 · Testes de conflitos |
| A05-117 | §117 · Testes de sugestões |
| A05-118 | §118 · Testes de publicação |
| A05-119 | §119 · Testes de substituições e permutas |
| A05-120 | §120 · Testes de menores |
| A05-121 | §121 · Testes de realização |
| A05-122 | §122 · Testes de indicadores |
| A05-123 | §123 · Testes de segurança |
| A05-124 | §124 · Inspeção inicial |
| A05-125 | §125 · Homologação |
| A05-126 | §126 · Produção |
| A05-127 | §127 · Entregáveis |
| A05-128 | §128 · Classificação de implementação |
| A05-129 | §129 · Pendências residuais |
| A05-130 | §130 · Diretriz final |

### A06

[06-grupos-modo-genesiano](docs/adendos/06-grupos-modo-genesiano.md)

| ID de origem | Seção |
| --- | --- |
| A06-01 | §1 · DIRETRIZES DE IMPLEMENTAÇÃO |
| A06-02 | §2 · GRUPOS DE CRESCIMENTO |
| A06-03 | §3 · HIERARQUIA DOS GCs |
| A06-04 | §4 · PERMISSÕES |
| A06-05 | §5 · CADASTRO DOS GCs |
| A06-06 | §6 · VÍNCULO DOS GENESIANOS |
| A06-07 | §7 · PARTICIPAÇÃO DE MENORES |
| A06-08 | §8 · CAPACIDADE DOS GCs |
| A06-09 | §9 · LOCALIZAÇÃO |
| A06-10 | §10 · ENCONTROS SEMANAIS |
| A06-11 | §11 · CONTROLE SEMANAL E PENDÊNCIAS |
| A06-12 | §12 · FREQUÊNCIA E VISITANTES |
| A06-13 | §13 · MULTIPLICAÇÃO DOS GCs |
| A06-14 | §14 · AGENDA DOS GCs |
| A06-15 | §15 · INDICADORES |
| A06-16 | §16 · ACOMPANHAMENTO PASTORAL |
| A06-17 | §17 · MODO GESTÃO E MODO GENESIANO |
| A06-18 | §18 · DESIGN SYSTEM 2.0 |
| A06-19 | §19 · MAPA INSTITUCIONAL E PROCESSOS |
| A06-20 | §20 · ORDEM DE IMPLEMENTAÇÃO |
| A06-21 | §21 · DECISÕES AINDA NÃO VALIDADAS |
| A06-22 | §22 · SEGURANÇA, TESTES E HOMOLOGAÇÃO |
| A06-23 | §23 · ENTREGÁVEIS |
| A06-24 | §24 · DIRETRIZ FINAL |

### A07

[07-governanca](docs/adendos/07-governanca.md)

| ID de origem | Seção |
| --- | --- |
| A07-01 | §1 · FONTE OFICIAL DO PROJETO |
| A07-02 | §2 · ORGANIZAÇÃO DOCUMENTAL |
| A07-03 | §3 · CONTROLE DOS REQUISITOS |
| A07-04 | §4 · GOVERNANÇA DOS AGENTES |
| A07-05 | §5 · REGRA PERMANENTE DE ATUALIZAÇÃO |
| A07-06 | §6 · AUDITORIA INDEPENDENTE |
| A07-07 | §7 · AUTORIZAÇÃO E EXECUÇÃO |

## Adendo 08 · requisitos aprovados

| ID | Prioridade | Requisito | Dependência | Situação | Fonte |
| --- | --- | --- | --- | --- | --- |
| A08-01 | GOV | Registro documental prévio | Adendo 07 | Publicado | [A08 §1](docs/adendos/08-consolidacao-execucao.md) |
| A08-02 | P0 | Elegibilidade por atribuição, sessão inicial Genesiano e competências concedidas | Auth, atribuições institucionais e RLS | Parcialmente implementado | [A08 §2](docs/adendos/08-consolidacao-execucao.md) · [rc.11](https://github.com/genesischurchunited-gif/genesis-gestao/blob/e123b57632a6dc6ce8bc35311125ecff40e4bbd8/docs/homologacao-0.5.0-rc.11.md) |
| A08-03 | P4 | Garimpo facultativo, contato humano e vínculo formal separado | Cadastro único, aptidões e permissões | Aprovado | [A08 §3](docs/adendos/08-consolidacao-execucao.md) |
| A08-04 | P1 | Visitantes externos agregados ou identificação facultativa com privacidade | Aviso de Privacidade para dados opcionais | Aprovado | [A08 §4](docs/adendos/08-consolidacao-execucao.md) |
| A08-05 | P1 | Visitantes Genesianos entre congregações e preservação do vínculo | Diretório mínimo e RLS | Em homologação | [A08 §5](docs/adendos/08-consolidacao-execucao.md) · [rc.13](https://github.com/genesischurchunited-gif/genesis-gestao/blob/a19a3a812d5245cada8a16ba936e412ce80b8f6c/docs/homologacao-0.5.0-rc.13.md) |
| A08-06 | P1 | Avisos deduplicados à origem após registro de presença | A08-05 e atribuições da origem | Em homologação | [A08 §6](docs/adendos/08-consolidacao-execucao.md) · [rc.13](https://github.com/genesischurchunited-gif/genesis-gestao/blob/a19a3a812d5245cada8a16ba936e412ce80b8f6c/docs/homologacao-0.5.0-rc.13.md) |
| A08-07 | P1 | Prazo de 24 h para realização e frequência e cobrança | Encontros e frequência em homologação | Em homologação | [A08 §7](docs/adendos/08-consolidacao-execucao.md) · [rc.11](https://github.com/genesischurchunited-gif/genesis-gestao/blob/e123b57632a6dc6ce8bc35311125ecff40e4bbd8/docs/homologacao-0.5.0-rc.11.md) |
| A08-08 | P1 | Alerta de três ausências consecutivas | Histórico de frequência e vínculo | Em homologação | [A08 §8](docs/adendos/08-consolidacao-execucao.md) · [rc.13](https://github.com/genesischurchunited-gif/genesis-gestao/blob/a19a3a812d5245cada8a16ba936e412ce80b8f6c/docs/homologacao-0.5.0-rc.13.md) |
| A08-09 | P1 | Hierarquia e competências de nomeação | Competências de campus e 2FA aplicável | Aprovado | [A08 §9](docs/adendos/08-consolidacao-execucao.md) |
| A08-10 | P1 | Anfitrião, auxiliar e líder em formação opcionais | Vínculos e RLS | Aprovado | [A08 §10](docs/adendos/08-consolidacao-execucao.md) |
| A08-11 | P1 | Perfis e classificações locais | Gestão local | Aprovado | [A08 §11](docs/adendos/08-consolidacao-execucao.md) |
| A08-12 | P1 | Faixas etárias e idade no encontro | Nascimento conhecido | Parcialmente implementado | [A08 §12](docs/adendos/08-consolidacao-execucao.md) · [rc.11](https://github.com/genesischurchunited-gif/genesis-gestao/blob/e123b57632a6dc6ce8bc35311125ecff40e4bbd8/docs/homologacao-0.5.0-rc.11.md) |
| A08-13 | P1 | Frequência principal, crianças, adolescentes e total | A08-12 e frequência registrada | Parcialmente implementado | [A08 §13](docs/adendos/08-consolidacao-execucao.md) · [rc.11](https://github.com/genesischurchunited-gif/genesis-gestao/blob/e123b57632a6dc6ce8bc35311125ecff40e4bbd8/docs/homologacao-0.5.0-rc.11.md) |
| A08-14 | P1 | Capacidade de 16 entre vinculados a partir de 12 anos | A08-12 e vínculo ativo | Em homologação | [A08 §14](docs/adendos/08-consolidacao-execucao.md) · [rc.11](https://github.com/genesischurchunited-gif/genesis-gestao/blob/e123b57632a6dc6ce8bc35311125ecff40e4bbd8/docs/homologacao-0.5.0-rc.11.md) |
| A08-15 | P1 | Indicadores e filtros por competência | A08-04 a A08-14 | Aprovado | [A08 §15](docs/adendos/08-consolidacao-execucao.md) |
| A08-16 | P4 | Preservação das decisões anteriores | Adendos anteriores | Aprovado | [A08 §16](docs/adendos/08-consolidacao-execucao.md) |
| A08-17 | P4 | Revisão de processos | A03 e processos afetados | Parcialmente implementado | [A08 §17](docs/adendos/08-consolidacao-execucao.md) · [rc.11](https://github.com/genesischurchunited-gif/genesis-gestao/blob/e123b57632a6dc6ce8bc35311125ecff40e4bbd8/docs/homologacao-0.5.0-rc.11.md) |
| A08-18 | GOV | Homologação, preservação técnica e promoção condicionada | RLS, testes e reversão | Aprovado | [A08 §18](docs/adendos/08-consolidacao-execucao.md) |
| A08-19 | GOV | Entregáveis | Evidências e commits | Aprovado | [A08 §19](docs/adendos/08-consolidacao-execucao.md) |
| A08-20 | GOV | Rastreabilidade contínua | GitHub | Aprovado | [A08 §20](docs/adendos/08-consolidacao-execucao.md) |

| A08-02-MFA | P0 | Alternância sem novo segundo fator · substituído por A09-03 | Atribuição vigente | Aprovado | [A09 §3](docs/adendos/09-escalas-autoescala-seguranca.md) |

## Adendo 09 · requisitos aprovados

| ID | Prioridade | Requisito | Dependência | Situação | Fonte |
| --- | --- | --- | --- | --- | --- |
| A09-01 | GOV | GOVERNANÇA E REGISTRO OBRIGATÓRIO NO GITHUB | Evidências versionadas | Publicado | [A09 §1](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-02 | P0 | SIMPLIFICAÇÃO DO SEGUNDO FATOR DE AUTENTICAÇÃO — 2FA | Mapa de permissões e inventário RPC | Parcialmente implementado | [A09 §2](docs/adendos/09-escalas-autoescala-seguranca.md) · [rc.12](https://github.com/genesischurchunited-gif/genesis-gestao/blob/c7fb9a7b94702b6b44049488ac24ac422ab4d1eb/docs/homologacao-0.5.0-rc.12.md) |
| A09-03 | P0 | MODO GENESIANO E MODO GESTÃO | A08-02 | Em homologação | [A09 §3](docs/adendos/09-escalas-autoescala-seguranca.md) · [rc.12](https://github.com/genesischurchunited-gif/genesis-gestao/blob/c7fb9a7b94702b6b44049488ac24ac422ab4d1eb/docs/homologacao-0.5.0-rc.12.md) |
| A09-04 | P3 | ESCOPO DAS ESCALAS DE SERVIÇO | Agenda, escopo e elegibilidade conforme a operação | Aprovado | [A09 §4](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-05 | P3 | INTEGRAÇÃO COM CULTOS E EVENTOS | Agenda, escopo e elegibilidade conforme a operação | Aprovado | [A09 §5](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-06 | P3 | AUTONOMIA DOS LÍDERES MINISTERIAIS | Agenda, escopo e elegibilidade conforme a operação | Aprovado | [A09 §6](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-07 | P3 | HABILITAÇÃO DOS INTEGRANTES | Agenda, escopo e elegibilidade conforme a operação | Aprovado | [A09 §7](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-08 | P3 | CONFIGURAÇÃO DAS VAGAS | Agenda, escopo e elegibilidade conforme a operação | Aprovado | [A09 §8](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-09 | P3 | AUTOESCALA | Agenda, escopo e elegibilidade conforme a operação | Aprovado | [A09 §9](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-10 | P3 | CICLO MENSAL DAS ESCALAS | Agenda, escopo e elegibilidade conforme a operação | Parcialmente implementado | [A09 §10](docs/adendos/09-escalas-autoescala-seguranca.md) · [rc.12](https://github.com/genesischurchunited-gif/genesis-gestao/blob/c7fb9a7b94702b6b44049488ac24ac422ab4d1eb/docs/homologacao-0.5.0-rc.12.md) |
| A09-11 | P3 | DESIGNAÇÃO DIRETA PELA LIDERANÇA | Agenda, escopo e elegibilidade conforme a operação | Aprovado | [A09 §11](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-12 | P3 | VACÂNCIAS | Agenda, escopo e elegibilidade conforme a operação | Aprovado | [A09 §12](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-13 | P3 | LIMITES DE SERVIÇO | Agenda, escopo e elegibilidade conforme a operação | Aprovado | [A09 §13](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-14 | P3 | PERMUTAS | Agenda, escopo e elegibilidade conforme a operação | Aprovado | [A09 §14](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-15 | P3 | SUBSTITUIÇÕES | Agenda, escopo e elegibilidade conforme a operação | Aprovado | [A09 §15](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-16 | P3 | REGISTRO DO SERVIÇO REALIZADO | Agenda, escopo e elegibilidade conforme a operação | Aprovado | [A09 §16](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-17 | P3 | COBRANÇA DOS REGISTROS | Agenda, escopo e elegibilidade conforme a operação | Aprovado | [A09 §17](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-18 | P3 | ESCALA GERAL DO CULTO | Agenda, escopo e elegibilidade conforme a operação | Aprovado | [A09 §18](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-19 | P3 | COMPARTILHAMENTO PELO WHATSAPP | Agenda, escopo e elegibilidade conforme a operação | Aprovado | [A09 §19](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-20 | P3 | FORMATO DAS MENSAGENS PARA WHATSAPP | Agenda, escopo e elegibilidade conforme a operação | Aprovado | [A09 §20](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-21 | P3 | TECNOLOGIA DE COMPARTILHAMENTO | Agenda, escopo e elegibilidade conforme a operação | Aprovado | [A09 §21](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-22 | P3 | NOTIFICAÇÕES | Agenda, escopo e elegibilidade conforme a operação | Aprovado | [A09 §22](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-23 | P3 | DESIGN SYSTEM E EXPERIÊNCIA DO USUÁRIO | Agenda, escopo e elegibilidade conforme a operação | Aprovado | [A09 §23](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-24 | P3 | INDICADORES | Agenda, escopo e elegibilidade conforme a operação | Aprovado | [A09 §24](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-25 | P3 | GESTÃO MINISTERIAL ESPECÍFICA | Agenda, escopo e elegibilidade conforme a operação | Aprovado | [A09 §25](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-26 | GOV | PRESERVAÇÃO DOS ADENDOS ANTERIORES | Evidências versionadas | Aprovado | [A09 §26](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-27 | GOV | ATUALIZAÇÃO DOS PROCESSOS INSTITUCIONAIS | Evidências versionadas | Parcialmente implementado | [A09 §27](docs/adendos/09-escalas-autoescala-seguranca.md) · [rc.12](https://github.com/genesischurchunited-gif/genesis-gestao/blob/c7fb9a7b94702b6b44049488ac24ac422ab4d1eb/docs/homologacao-0.5.0-rc.12.md) |
| A09-28 | GOV | TESTES OBRIGATÓRIOS | Evidências versionadas | Aprovado | [A09 §28](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-29 | GOV | IMPLEMENTAÇÃO E PUBLICAÇÃO | Evidências versionadas | Aprovado | [A09 §29](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-30 | GOV | ENTREGÁVEIS OBRIGATÓRIOS | Evidências versionadas | Aprovado | [A09 §30](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-31 | GOV | DIRETRIZ FINAL | Evidências versionadas | Aprovado | [A09 §31](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-17-PRAZO | P3 | Prazo para classificar presença como atrasada | Parametrização institucional | Em validação | [A09 §17](docs/adendos/09-escalas-autoescala-seguranca.md) |
| A09-25-MOD | P3 | Modelagem das particularidades de Worship e demais ministérios | Aprovação própria | Em validação | [A09 §25](docs/adendos/09-escalas-autoescala-seguranca.md) |

## Adendo 10

| ID | Requisito | Dependência | Situação | Fonte |
| --- | --- | --- | --- | --- |
| A10-01 | GOVERNANÇA E CONTINUIDADE | Contratos e testes aplicáveis | Publicado | [§1](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) |
| A10-02 | CADASTRO DE GENESIANOS — PROFISSÕES | Contratos e testes aplicáveis | Em homologação | [§2](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) · [rc.14](https://github.com/genesischurchunited-gif/genesis-gestao/blob/a4d18d911e7bad24317ff6651aa199997bf5912d/docs/homologacao-0.5.0-rc.14.md) |
| A10-03 | TRILHA DO GENESIANO | Trilha e Formação | Parcialmente implementado | [§3](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) · [rc.14](https://github.com/genesischurchunited-gif/genesis-gestao/blob/a4d18d911e7bad24317ff6651aa199997bf5912d/docs/homologacao-0.5.0-rc.14.md) |
| A10-04 | ESCALAS — PADRÃO VISUAL OBRIGATÓRIO | [Protótipo disponível](docs/prototipos/01-escalas.html) e integração ao sistema | Aprovado | [§4](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) |
| A10-05 | FUNÇÕES E QUANTITATIVOS FLEXÍVEIS | Contratos e testes aplicáveis | Aprovado | [§5](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) |
| A10-06 | FUNÇÕES EM ABERTO | Contratos e testes aplicáveis | Aprovado | [§6](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) |
| A10-07 | EXTRATO DO WHATSAPP | Contratos e testes aplicáveis | Aprovado | [§7](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) |
| A10-08 | GENESIS WORSHIP — GESTÃO MUSICAL | Escopo ministerial e Agenda conforme a operação | Aprovado | [§8](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) |
| A10-09 | WORSHIP VOCAL — FUNÇÕES E COMPETÊNCIAS | Escopo ministerial e Agenda conforme a operação | Aprovado | [§9](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) |
| A10-10 | MONTAGEM E HOMOLOGAÇÃO DO REPERTÓRIO | Escopo ministerial e Agenda conforme a operação | Aprovado | [§10](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) |
| A10-11 | MEDLEY | Escopo ministerial e Agenda conforme a operação | Aprovado | [§11](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) |
| A10-12 | INTEGRAÇÃO WORSHIP E MÍDIA | Escopo ministerial e Agenda conforme a operação | Aprovado | [§12](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) |
| A10-13 | URGÊNCIA DE HOMOLOGAÇÃO | Escopo ministerial e Agenda conforme a operação | Aprovado | [§13](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) |
| A10-14 | ENSAIOS DO WORSHIP | Escopo ministerial e Agenda conforme a operação | Aprovado | [§14](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) |
| A10-15 | AGENDA MINISTERIAL E OCUPAÇÃO DOS ESPAÇOS | Escopo ministerial e Agenda conforme a operação | Aprovado | [§15](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) |
| A10-16 | CADASTRO DOS ESPAÇOS FÍSICOS | Escopo ministerial e Agenda conforme a operação | Aprovado | [§16](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) |
| A10-17 | RESERVAS DIRETAS | Escopo ministerial e Agenda conforme a operação | Aprovado | [§17](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) |
| A10-18 | ALTERAÇÃO E CANCELAMENTO DE RESERVAS | Escopo ministerial e Agenda conforme a operação | Aprovado | [§18](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) |
| A10-19 | ZELADORIA — GESTÃO DOS ESPAÇOS | Escopo ministerial e Agenda conforme a operação | Aprovado | [§19](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) |
| A10-20 | ZELADORIA — SOLICITAÇÕES DE MANUTENÇÃO | Contratos e testes aplicáveis | Aprovado | [§20](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) |
| A10-21 | DESIGN SYSTEM E USABILIDADE | Contratos e testes aplicáveis | Aprovado | [§21](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) |
| A10-22 | PROCESSOS INSTITUCIONAIS | Contratos e testes aplicáveis | Parcialmente implementado | [§22](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) · [rc.14](https://github.com/genesischurchunited-gif/genesis-gestao/blob/a4d18d911e7bad24317ff6651aa199997bf5912d/docs/homologacao-0.5.0-rc.14.md) |
| A10-23 | EXECUÇÃO, HOMOLOGAÇÃO E PRODUÇÃO | Contratos e testes aplicáveis | Aprovado | [§23](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) |
| A10-24 | ENTREGÁVEIS | Contratos e testes aplicáveis | Aprovado | [§24](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) |

## Adendo 11 — Comunicação

| ID | Requisito | Situação inicial | Dependência |
|---|---|---|---|
| A11-01 | Navegação e protótipo Comunicação | Parcialmente implementado | Visão geral e Demandas inspiradas no pacote consolidado na rc.16 |
| A11-02 | Escala compartilhada, seis funções, acúmulo e extrato | Aprovado | Agenda, Escalas, Worship |
| A11-03 | Central de demandas, perfis, triagem, histórico e aprovação | Parcialmente implementado | Abertura, triagem, complementos, histórico, aprovação pela liderança e avisos pessoais na rc.16. Faltam os demais perfis, aprovação delegada e validação do solicitante. |
| A11-04 | Antecedência e indicadores | Parcialmente implementado | Indicadores filtráveis sobre registros reais, prazo acordado e carga da equipe na rc.16. Antecedência depende da unidade de contagem. |
| A11-05 | Demandas antecipadas de Eventos | Aprovado | Agenda, responsável pelo evento |
| A11-06 | Biblioteca institucional e escopo intercampus | Aprovado | Catálogo e autorização de arquivos |
| A11-07 | Formação, habilidades e reconhecimento | Aprovado | Formação e Garimpo |
| A11-08 | Unidade de contagem do prazo mínimo | Em validação | Decisão institucional |
| A11-09 | Valores, níveis e evidências de Formação | Em validação | Decisão institucional |

Fonte e critérios de aceite em [Adendo 11](docs/adendos/11-comunicacao.md).

Evidências de A11-01 e A11-03 na [rc.15](https://github.com/genesischurchunited-gif/genesis-gestao/blob/ce9500586eee983e587dd25e71a989c8286c5676/docs/homologacao-0.5.0-rc.15.md).

Evidências de A11-01, A11-03 e A11-04 na [rc.16](https://github.com/genesischurchunited-gif/genesis-gestao/blob/ef35b9dcf715e8c41d9e9a9e5394ea93ee4a527b/docs/homologacao-0.5.0-rc.16.md).

## Legacy Kids — complemento do Adendo 11

| ID | Requisito | Situação |
| --- | --- | --- |
| A11K-01 | Liderança, núcleos e autonomia das escalas | Parcialmente implementado. Configuração United por campus na [rc.17](https://github.com/genesischurchunited-gif/genesis-gestao/blob/0b68274df567126c6518fc368938b8bb940063f7/docs/homologacao-0.5.0-rc.17.md). Atribuições e escalas pendentes. |
| A11K-02 | Cadastro Kids, vínculo ao Cadastro Único e privacidade | Aprovado |
| A11K-03 | Classificação etária, transferência justificada e histórico | Aprovado, faixas a conferir |
| A11K-04 | Check-in único, pré-check-in, acesso direto de genesiano, ocupação e capacidade | Aprovado |
| A11K-05 | Par de etiquetas, impressão e reimpressão auditada | Aprovado, homologação física pendente |
| A11K-06 | Check-out, presença, ocorrências restritas e indicadores | Aprovado |
| A11K-07 | Testes, auditoria, permissões e isolamento multicampus | Aprovado |

[Complemento integral](docs/adendos/11-legacy-kids.html).

[A11K-01 · rc.18](https://github.com/genesischurchunited-gif/genesis-gestao/blob/0be694a6572d71ef4e23c9be5a7d63d5d225846a/docs/homologacao-0.5.0-rc.18.md) — cartões e controle de limite aplicados à configuração por campus. Atribuições e escalas permanecem pendentes.

## Disponibilidade em produção · 0.5.0

Modo de sessão, fluxos de GCs, Agenda e reservas, planejamento de escalas e disponibilidade, Comunicação e configuração de núcleos do Legacy Kids foram promovidos no escopo das implementações testadas. A disponibilidade em produção não altera a abrangência dos requisitos parciais registrados acima. [Escopo e evidências](https://github.com/genesischurchunited-gif/genesis-gestao/blob/2d2602e412e188bbd6d33bab3f02a5026fb6b918/docs/releases/0.5.0.md).

## Adendo 12 — Serviço Voluntário

| ID | Requisito | Situação |
| --- | --- | --- |
| A12-01 | Design System 2.1, navegação por perfil e revisão retroativa | Parcial em produção: Serviço Voluntário, Comunicação e navegação compartilhada. |
| A12-02 | Escalas, funções, substituição e serviço do dia | Parcial em produção: designações multifunção e publicação individual pela United. |
| A12-03 | Checklist, encerramento e histórico | Aprovado |
| A12-04 | Contagem oficial, revisões e indicadores de frequência | Em produção: contagem, histórico e painel do módulo. Integração com indicadores gerais pendente. |
| A12-05 | Turmas, recepção compartilhada e auditoria Kids | Parcial em produção: nomenclatura nas telas ativas. Recepção e auditoria pendentes. |
| A12-06 | Auditoria Connect por culto e mês | Aprovado |
| A12-07 | Demandas, ocorrências e histórico gerencial | Aprovado |
| A12-08 | Testes, auditoria, permissões e publicação | Aprovado |

[Requisitos integrais](docs/adendos/12-servico-voluntario.md).

[Evidências da 0.5.1](https://github.com/genesischurchunited-gif/genesis-gestao/blob/10a0fe6fae59bed52321f1b8c7fbadbb13f0fcda/docs/releases/0.5.1.md).

## Adendo 13 — Gourmet, Store e Gestão Comercial e Financeira

| ID | Requisito | Situação |
| --- | --- | --- |
| A13-01 | §1 · Execução e precedência | Registro aprovado. Implementação futura. |
| A13-02 | §2 · Design System 2.1 e perfis | Aprovado. Implementação e verificação pendentes. |
| A13-03 | §3 · Escalas e equipe | Aprovado. Implementação e verificação pendentes. |
| A13-04 | §4 · Componente comercial único e PDV | Aprovado. Implementação e verificação pendentes. |
| A13-05 | §5 · Operação simplificada de Gourmet | Aprovado. Implementação e verificação pendentes. |
| A13-06 | §6 · Compras, importação e reembolsos | Aprovado. Implementação e verificação pendentes. |
| A13-07 | §7 · Contas, transferências, conciliação e resultados | Aprovado. Implementação e verificação pendentes. |
| A13-08 | §8 · Recebíveis, previsão, cobrança e bloqueios | Aprovado. Implementação e verificação pendentes. |
| A13-09 | §9 · Suspensão de e-mails operacionais | Aprovado. Implementação e verificação pendentes. |
| A13-10 | §10 · Store: catálogo, estoque, reservas e loja | Aprovado. Implementação e verificação pendentes. |
| A13-11 | §11 · Consignações e encomendas | Aprovado. Implementação e verificação pendentes. |
| A13-12 | §12 · Segurança, dados e critérios de aceite | Aprovado. Implementação e verificação pendentes. |

O catálogo de requisitos preserva as regras de cada seção do [texto integral](docs/adendos/13-gourmet-store-financas.md). A aprovação documental não ativa recursos nem comprova testes.

## Adendo 14

| ID | Prioridade | Requisito | Dependências | Situação | Evidência |
| --- | --- | --- | --- | --- | --- |
| A14-01 | P0 | Campus inicial pelo vínculo, identificação dos modos e navegação por Gestão e Eixos | A08-02, A09-03, Auth, Cadastro Único, catálogo e permissões | Publicado | [A14 §1](docs/adendos/14-revisao-visual.md) · [Acesso ao Modo Gestão](docs/producao-0.5.4.md) · [Campus inicial](docs/producao-0.5.5.md) · [0.5.6](https://github.com/genesischurchunited-gif/genesis-gestao/blob/ae90dee307ef3107e5ab86e1dcfaf84b1b701de5/docs/homologacao-adendo-14.md) · [Produção](docs/producao-0.5.6.md) |
| A14-02 | P2 | Organograma interativo, detalhes autorizados e PDF A4 paisagem completo | Catálogo, Mapa Institucional, lideranças e documentos | Publicado | [A14 §2](docs/adendos/14-revisao-visual.md) · [0.5.6](https://github.com/genesischurchunited-gif/genesis-gestao/blob/ae90dee307ef3107e5ab86e1dcfaf84b1b701de5/docs/homologacao-adendo-14.md) · [Produção](docs/producao-0.5.6.md) |
| A14-03 | P2 | Agenda mensal compacta, ações, navegação e visibilidade aplicada no servidor | Agenda, fuso, RLS e regras de reserva | Publicado | [A14 §3](docs/adendos/14-revisao-visual.md) · [0.5.6](https://github.com/genesischurchunited-gif/genesis-gestao/blob/ae90dee307ef3107e5ab86e1dcfaf84b1b701de5/docs/homologacao-adendo-14.md) · [Produção](docs/producao-0.5.6.md) |
| A14-04 | P4 | Comunicação com navegação superior por ícones | A11, permissões ministeriais e componentes compartilhados | Publicado | [A14 §4](docs/adendos/14-revisao-visual.md) · [0.5.6](https://github.com/genesischurchunited-gif/genesis-gestao/blob/ae90dee307ef3107e5ab86e1dcfaf84b1b701de5/docs/homologacao-adendo-14.md) (fluxos já persistidos) · [Produção](docs/producao-0.5.6.md) |
| A14-05 | P0 | Homologação visual, autenticada e responsiva, incluindo Safari/iOS, e verificação pós-publicação | A14-01 a A14-04 | Publicado | [A14 §§5–6](docs/adendos/14-revisao-visual.md) · [0.5.6](https://github.com/genesischurchunited-gif/genesis-gestao/blob/ae90dee307ef3107e5ab86e1dcfaf84b1b701de5/docs/homologacao-adendo-14.md) (Safari/iOS físico pendente) · [Produção](docs/producao-0.5.6.md) |

## Adendo 15

| ID | Prioridade | Requisito | Dependências | Situação | Evidência |
| --- | --- | --- | --- | --- | --- |
| A15-01 | P4 | Precedência, arquitetura R$ 0, campus de vínculo, organograma com seis eixos irmãos e DS 2.1 | A14, catálogo real | Aprovado | [A15](docs/adendos/15-connect-cursos-jornada.md) · [Matriz](docs/adendos/15-matriz-aceite.csv) |
| A15-02 | P4 | E-mail só de autenticação e segurança, WhatsApp manual e Instagram oficial por campus | A13 §9, URLs oficiais (§11) | Aprovado | [A15](docs/adendos/15-connect-cursos-jornada.md) · [Matriz](docs/adendos/15-matriz-aceite.csv) |
| A15-03 | P4 | Formulário público "Queremos te conhecer" único, sem login, com QR real, origem e operador | A01 §30, aviso de privacidade | Aprovado | [A15](docs/adendos/15-connect-cursos-jornada.md) · [Matriz](docs/adendos/15-matriz-aceite.csv) |
| A15-04 | P4 | Campos do cadastro inicial, quatro categorias, intenção, telefone obrigatório e privacidade | Texto jurídico (§11) | Aprovado | [A15](docs/adendos/15-connect-cursos-jornada.md) · [Matriz](docs/adendos/15-matriz-aceite.csv) |
| A15-05 | P4 | Deduplicação segura, histórico, vínculo posterior ao Cadastro Único e pendência automática | Pessoas, Cadastro Único | Aprovado | [A15](docs/adendos/15-connect-cursos-jornada.md) · [Matriz](docs/adendos/15-matriz-aceite.csv) |
| A15-06 | P4 | Equipe do Connect, distribuição em lote, visibilidade por responsável e escalas | Escalas, atribuições | Aprovado | [A15](docs/adendos/15-connect-cursos-jornada.md) · [Matriz](docs/adendos/15-matriz-aceite.csv) |
| A15-07 | P4 | Prazos de 24 h e três semanas, tentativas, alertas e encerramento após três sem resposta consecutivas, com intervalo mínimo de 24 h e contagem zerada na reabertura | Regra decidida em 04/12/2026 | Aprovado | [A15](docs/adendos/15-connect-cursos-jornada.md) · [Matriz](docs/adendos/15-matriz-aceite.csv) |
| A15-08 | P4 | Encerramento motivado, reabertura, encaminhamento a GC e cuidado pastoral restrito | GC-002, confidencialidade | Aprovado | [A15](docs/adendos/15-connect-cursos-jornada.md) · [Matriz](docs/adendos/15-matriz-aceite.csv) |
| A15-09 | P4 | Biblioteca United e local, mensagens por categoria, indicadores e exportação | Comunicação, 2FA de exportação | Aprovado | [A15](docs/adendos/15-connect-cursos-jornada.md) · [Matriz](docs/adendos/15-matriz-aceite.csv) |
| A15-10 | P4 | Equipe Pastoral de Acolhimento e Integração paralela e fila de integração | Designações pastorais | Aprovado | [A15](docs/adendos/15-connect-cursos-jornada.md) · [Matriz](docs/adendos/15-matriz-aceite.csv) |
| A15-11 | P4 | Café de Recepção facultativo, Agenda, convites e presenças | Agenda | Aprovado | [A15](docs/adendos/15-connect-cursos-jornada.md) · [Matriz](docs/adendos/15-matriz-aceite.csv) |
| A15-12 | P4 | Motor único de Cursos, edições, aulas versionadas, equipe e Agenda | Catálogo, Agenda | Aprovado | [A15](docs/adendos/15-connect-cursos-jornada.md) · [Matriz](docs/adendos/15-matriz-aceite.csv) |
| A15-13 | P4 | Inscrição por turma, celular, vagas atômicas, identidade segura e presença por aula | A15-05 | Aprovado | [A15](docs/adendos/15-connect-cursos-jornada.md) · [Matriz](docs/adendos/15-matriz-aceite.csv) |
| A15-14 | P4 | Histórico de atuação de coordenador, adjunto, professor e monitor, sem medalha automática | Regra de medalhas (§11) | Aprovado | [A15](docs/adendos/15-connect-cursos-jornada.md) · [Matriz](docs/adendos/15-matriz-aceite.csv) |
| A15-15 | P4 | Trilha com três aulas em qualquer ordem e turma, sem dupla contagem | A15-12, A10 | Aprovado | [A15](docs/adendos/15-connect-cursos-jornada.md) · [Matriz](docs/adendos/15-matriz-aceite.csv) |
| A15-16 | P4 | Gabinete Pastoral, fila, agendamento, realização e parecer opcional confidencial | Termo do Genesiano, A02 | Aprovado | [A15](docs/adendos/15-connect-cursos-jornada.md) · [Matriz](docs/adendos/15-matriz-aceite.csv) |
| A15-17 | P4 | Conclusão da Trilha como um dos requisitos para servir | A05, A09, A08 §3 | Aprovado | [A15](docs/adendos/15-connect-cursos-jornada.md) · [Matriz](docs/adendos/15-matriz-aceite.csv) |
| A15-18 | P4 | Escola do Batismo, painel e situação "não informado" distinta de "não batizado" | batismos | Aprovado | [A15](docs/adendos/15-connect-cursos-jornada.md) · [Matriz](docs/adendos/15-matriz-aceite.csv) |
| A15-19 | P4 | Currículo versionado, reposições e equivalência explícita | Equivalência (§11) | Aprovado | [A15](docs/adendos/15-connect-cursos-jornada.md) · [Matriz](docs/adendos/15-matriz-aceite.csv) |
| A15-20 | P4 | Celebração de batismo, confirmação condicionada às aulas e proteção de menores | Agenda, autorizações de menores | Aprovado | [A15](docs/adendos/15-connect-cursos-jornada.md) · [Matriz](docs/adendos/15-matriz-aceite.csv) |
| A15-21 | P4 | Jornada do Genesiano em fluxo vertical, detalhes e PDF institucional | Mapa, processos | Aprovado | [A15](docs/adendos/15-connect-cursos-jornada.md) · [Matriz](docs/adendos/15-matriz-aceite.csv) |
| A15-22 | P4 | Reuso do esquema, RLS/RPC, 2FA, auditoria, concorrência e limites do plano Free | Todos os anteriores | Aprovado | [A15](docs/adendos/15-connect-cursos-jornada.md) · [Matriz](docs/adendos/15-matriz-aceite.csv) |

## Arquitetura de Sistemas · 05/12/2026

| ID | Prioridade | Requisito | Dependências | Situação | Evidência |
| --- | --- | --- | --- | --- | --- |
| ARQ-01 | P4 | Cadastro Base institucional por campus | Campus, catálogo | Aprovado | [Decisões](DECISOES.md) |
| ARQ-02 | P4 | Redes sociais, múltiplos canais de WhatsApp e formas de contribuição | ARQ-01, A15-02 | Aprovado | [Decisões](DECISOES.md) |
| ARQ-03 | P4 | Painel de pendências do Cadastro Base com regularização direta | ARQ-01 | Aprovado | [Decisões](DECISOES.md) |
| ARQ-04 | P4 | Contribuições sem 2FA, perfis autorizados, auditoria e notificação a pastor e Tesouraria na alteração bancária | ARQ-02, A09 §2 | Aprovado | [Decisões](DECISOES.md) |
| ARQ-05 | P4 | Revisão da tela de login | Protótipo revisado | Aprovado | [Decisões](DECISOES.md) |
| ARQ-06 | P4 | Página inicial própria do Modo Genesiano | A06, A14 | Aprovado | [Decisões](DECISOES.md) |
| ARQ-07 | P4 | Contribuições como ícone de acesso rápido | ARQ-02 | Aprovado | [Decisões](DECISOES.md) |
| ARQ-08 | P4 | Preservar o modelo aprovado da Agenda Pública | A04 | Aprovado | [Decisões](DECISOES.md) |

## Adendo 15 · Complemento 01 · 05/12/2026

| ID | Prioridade | Requisito | Dependências | Situação | Evidência |
| --- | --- | --- | --- | --- | --- |
| A15-C01-R001 | P4 | Cadastro Base em Administração, por campus, reaproveitando cadastros existentes | ARQ-01 | Aprovado | [C01](docs/adendos/15-complemento-01.md) · [Matriz](docs/adendos/15-C01-matriz-aceite.csv) |
| A15-C01-R002 | P4 | Pendências do Cadastro Base clicáveis no painel Gestão (obrigatório, complementar, completo) | ARQ-03 | Aprovado | [C01](docs/adendos/15-complemento-01.md) · [Matriz](docs/adendos/15-C01-matriz-aceite.csv) |
| A15-C01-R003 | P4 | Redes sociais institucionais por campus, sem valores fixos no código | ARQ-02, A15-02 | Aprovado | [C01](docs/adendos/15-complemento-01.md) · [Matriz](docs/adendos/15-C01-matriz-aceite.csv) |
| A15-C01-R004 | P4 | Vários canais de WhatsApp identificados por campus | ARQ-02 | Aprovado | [C01](docs/adendos/15-complemento-01.md) · [Matriz](docs/adendos/15-C01-matriz-aceite.csv) |
| A15-C01-R005 | P4 | Contribuições: Pix e contas por campus, sem 2FA nesta operação, perfis autorizados | ARQ-04 | Aprovado | [C01](docs/adendos/15-complemento-01.md) · [Matriz](docs/adendos/15-C01-matriz-aceite.csv) |
| A15-C01-R006 | P4 | Auditoria antes/depois e alerta interno a pastor responsável e Tesouraria | ARQ-04 | Aprovado | [C01](docs/adendos/15-complemento-01.md) · [Matriz](docs/adendos/15-C01-matriz-aceite.csv) |
| A15-C01-R007 | P4 | Login aprovado com olho da senha por toque | ARQ-05 | Aprovado | [C01](docs/adendos/15-complemento-01.md) · [Matriz](docs/adendos/15-C01-matriz-aceite.csv) |
| A15-C01-R008 | P4 | Carregamento institucional real e entrada no início Genesiano | ARQ-06 | Aprovado | [C01](docs/adendos/15-complemento-01.md) · [Matriz](docs/adendos/15-C01-matriz-aceite.csv) |
| A15-C01-R009 | P4 | Início Genesiano com atalhos compactos; Contribuições como mais um ícone | ARQ-06, ARQ-07 | Aprovado | [C01](docs/adendos/15-complemento-01.md) · [Matriz](docs/adendos/15-C01-matriz-aceite.csv) |
| A15-C01-R010 | P4 | Agenda Pública mensal de sete colunas, modelo A14 | ARQ-08 | Aprovado | [C01](docs/adendos/15-complemento-01.md) · [Matriz](docs/adendos/15-C01-matriz-aceite.csv) |
| A15-C01-R011 | P4 | Continuidade técnica: testes do Connect, integração sem duplicar PR #7, evidências | A15-22 | Aprovado | [C01](docs/adendos/15-complemento-01.md) · [Matriz](docs/adendos/15-C01-matriz-aceite.csv) |
