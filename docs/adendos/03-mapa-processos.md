# GÊNESIS | GESTÃO
# ADENDO 03 AO PROMPT MESTRE
## MAPA DE EIXOS E PROCESSOS INSTITUCIONAIS

**Data:** 02/12/2026  
**Natureza:** Consolidação institucional e requisitos de implementação evolutiva.  
**Aplicação:** https://genesis-gestao.pages.dev/

---

# PARTE I — DIRETRIZES FUNDAMENTAIS

## 1. Objetivo

Implementar o Mapa Institucional do Gênesis | Gestão como funcionalidade integrada de visualização, conhecimento e governança da estrutura organizacional da Gênesis Church.

O Mapa Institucional deverá permitir:

- Conhecer a estrutura dos campus.
- Consultar os seis eixos institucionais.
- Consultar os 24 componentes.
- Identificar lideranças autorizadas.
- Visualizar a implantação institucional.
- Consultar fluxogramas.
- Compreender procedimentos.
- Acessar documentos institucionais.
- Navegar para funcionalidades operacionais.
- Acompanhar mudanças nas regras de negócio.
- Identificar processos que necessitam de atualização.
- Preservar o histórico institucional.

Este adendo complementa:

1. Prompt Mestre de 30/11/2026.
2. Adendo 01 — Adequações funcionais, segurança e homologação.
3. Adendo 02 — Jornada Oficial, Documentos e Segurança Administrativa.

Em caso de divergência, prevalecerá a decisão institucional expressamente aprovada mais recente.

Não reconstruir a aplicação.

## 2. Princípios arquitetônicos

Preservar:

- Supabase.
- PostgreSQL.
- Supabase Auth.
- Row Level Security.
- GitHub.
- Cloudflare Pages.
- Custo de infraestrutura de R$ 0.
- Design System 2.0.
- Cadastro pessoal único.
- Estrutura multicampus.
- Catálogo institucional compartilhado.
- Permissões administrativas e eclesiásticas.
- Histórico de alterações.
- Confidencialidade pastoral.
- Proteção de dados pessoais e de menores.

Não cadastrar cartão, ativar faturamento ou contratar serviços.

Não criar uma segunda estrutura de cadastro exclusivamente para alimentar o mapa.

O Mapa Institucional será uma representação integrada das informações existentes nos módulos operacionais.

Adotar o princípio:

**Uma única fonte de informação, várias formas de visualização e utilização dos dados.**

---

# PARTE II — LOCALIZAÇÃO E NAVEGAÇÃO

## 3. Localização no sistema

Disponibilizar a funcionalidade dentro do módulo **Igrejas**.

Utilizar a nomenclatura **Mapa Institucional**.

Não criar um novo módulo principal independente.

Estrutura proposta:

Igrejas / Mapa Institucional

Organizar a funcionalidade em áreas integradas:

- Eixos e componentes.
- Lideranças.
- Processos.
- Documentos.
- Alertas e atualizações.

A organização interna das abas poderá ser adaptada tecnicamente, desde que sejam preservados os requisitos aprovados.

## 4. Página inicial

A página inicial deverá apresentar os seis eixos institucionais do campus selecionado.

Permitir expansão e recolhimento dos eixos.

Apresentar os respectivos componentes institucionais.

Manter o contexto do campus selecionado.

Não utilizar um segundo seletor de campus dentro da funcionalidade.

Utilizar o seletor único existente no cabeçalho institucional.

## 5. Modalidades de navegação

Preservar as modalidades:

- Gestão.
- Eixos.

Permitir acesso ao Mapa Institucional pelas duas modalidades.

Ambas deverão utilizar:

- As mesmas rotas.
- Os mesmos componentes.
- Os mesmos dados.
- As mesmas permissões.
- Os mesmos documentos.
- Os mesmos fluxogramas.
- Os mesmos históricos.

Não duplicar funcionalidades ou regras de negócio.

## 6. Busca integrada

Implementar busca integrada por:

- Eixo.
- Componente.
- Ministério.
- Liderança.
- Documento.
- Processo institucional.

A busca deverá respeitar as permissões e abrangências do usuário.

Não apresentar resultados de outros campus a usuários sem competência correspondente.

Não revelar informações restritas por meio de:

- Sugestões de busca.
- Quantidades de resultados.
- Trechos de documentos.
- Nomes protegidos.
- Metadados.
- URLs.
- Respostas de API.

Ao selecionar um resultado, direcionar o usuário à página correspondente.

## 7. Atalhos operacionais

Permitir que etapas de fluxogramas direcionem o usuário à funcionalidade operacional correspondente.

Exemplos:

- Aprovação cadastral → módulo Pessoas.
- Agendamento do Gabinete → funcionalidade de agendamento autorizada.
- Gestão ministerial → ministério correspondente.
- Assinatura de documento → área pessoal ou funcionalidade documental aplicável.

O atalho não concederá permissões.

Validar competências e requisitos no momento da execução.

Não disponibilizar atalhos operacionais fictícios para funcionalidades ainda não implementadas.

Quando uma ação ainda não existir, identificar sua indisponibilidade.

---

# PARTE III — VISIBILIDADE E CONTROLE DE ACESSO

## 8. Acesso básico

Todos os Genesianos autenticados poderão consultar o Mapa Institucional básico.

Não disponibilizar acesso público e anônimo nesta etapa.

Genesianos comuns poderão consultar exclusivamente a estrutura e as lideranças de seu próprio campus.

Não permitir consulta de outros campus apenas em razão da condição de Genesiano.

Usuários com atribuições globais, administrativas ou eclesiásticas específicas poderão consultar outros campus conforme as permissões aprovadas nos adendos anteriores.

A regra de acesso local dos Genesianos comuns não elimina competências multicampus previamente concedidas.

## 9. Informações de lideranças

Permitir visualização de:

- Nome.
- Foto, quando disponível e autorizada.
- Cargo ou atribuição institucional.
- Eixo.
- Ministério.
- Campus.
- Condição de liderança principal ou compartilhada.
- Contatos institucionais autorizados.

Não exibir contatos pessoais das lideranças.

Não disponibilizar pelo mapa:

- Telefone pessoal.
- E-mail pessoal.
- Endereço residencial.
- Documentos de identificação.
- Informações familiares.
- Informações financeiras.
- Registros pastorais.
- Dados cadastrais privados.

A existência de foto no Cadastro Único não constituirá autorização automática para sua exibição institucional.

## 10. Integrantes das equipes

Não exibir integrantes das equipes ministeriais no Mapa Institucional, em nenhuma situação.

A proibição abrange:

- Listas de integrantes.
- Fotografias coletivas utilizadas como identificação nominal da equipe.
- Relações individuais de voluntários.
- Resultados de busca destinados a localizar integrantes comuns pelo mapa.

Preservar as consultas operacionais já autorizadas nos respectivos módulos de Gestão Ministerial.

Não retirar competências anteriormente aprovadas para gestão de equipes.

Indicadores agregados poderão ser utilizados conforme as permissões e regras institucionais existentes, sem exposição nominal dos integrantes.

## 11. Classificação de acesso aos processos

Permitir classificação de acesso por processo e documento.

A visibilidade dependerá:

- Da autenticação.
- Do perfil.
- Da atribuição.
- Da abrangência.
- Da competência específica.
- Da classificação institucional do conteúdo.

Não considerar todos os processos igualmente acessíveis.

A classificação deverá ser integrada à arquitetura de permissões existente.

Não criar um mecanismo paralelo de autorização que contorne os controles do sistema.

## 12. Área pessoal do Genesiano

Disponibilizar na área pessoal os processos e documentos institucionais aplicáveis ao Genesiano.

Apresentar somente conteúdos autorizados.

Permitir acesso às orientações relacionadas à sua jornada, aos seus documentos e às atividades em que esteja legitimamente envolvido.

Não confundir acesso a um procedimento com autorização para executar as ações administrativas nele descritas.

---

# PARTE IV — MAPA DE EIXOS E COMPONENTES

## 13. Estrutura institucional

Consultar dinamicamente o catálogo institucional existente no Supabase.

Não fixar os seis eixos e seus componentes diretamente no código como fonte definitiva de informação.

Preservar a estrutura atualmente aprovada.

### Eixo 01 — Adoração & Presença

1. Genesis Worship.
2. Intercessão.
3. Arte Profética.

### Eixo 02 — Experiência & Produção

4. Voluntários.
5. Mídia.
6. Gourmet.
7. Store.

### Eixo 03 — Conexão & Discipulado

8. Connect.
9. Trilha.
10. Batismo.
11. GC.

### Eixo 04 — Famílias & Gerações

12. ONE | Família.
13. Ministério de Homens.
14. Ministério de Mulheres.
15. Legacy Kids.
16. Teens.
17. Burning.

### Eixo 05 — Missões & Ação Social

18. Ministério Lucas.
19. Amor em Ação.
20. Fé em Ação.
21. Escola de Missões.

### Eixo 06 — Administração & Governança

22. Zeladoria.
23. Secretaria.
24. Tesouraria.

Os componentes possuem naturezas operacionais distintas.

Não presumir que todos sejam equipes ministeriais convencionais.

Preservar os critérios específicos de GC, Trilha e Escola de Missões.

## 14. Representação visual

Utilizar como representação principal:

**Eixos expansíveis contendo seus componentes institucionais.**

Disponibilizar organograma complementar.

O organograma deverá representar os relacionamentos institucionais existentes, respeitando a estrutura real de autoridade e as atribuições cadastradas.

Não inferir subordinação administrativa exclusivamente a partir da posição visual em um eixo.

Não atribuir automaticamente competências em razão da visualização hierárquica.

## 15. Lideranças

Consultar os vínculos reais de liderança.

Representar, conforme aplicável e autorizado:

- Pastor Geral da Gênesis United.
- Pastores responsáveis pelo campus.
- Lideranças globais de eixo.
- Lideranças locais de eixo.
- Lideranças ministeriais globais.
- Lideranças ministeriais locais.
- Lideranças principais.
- Lideranças compartilhadas.
- Responsáveis por formações.

Distinguir claramente as atribuições.

Permitir visualização de múltiplos pastores responsáveis quando existentes.

Não apresentar liderança não constituída como se estivesse preenchida.

Quando não houver liderança cadastrada, informar a ausência de nomeação ou de registro.

Não inventar nomes, cargos, fotografias ou vínculos.

## 16. Atualização automática das lideranças

Uma nomeação, substituição, revogação ou encerramento de liderança deverá atualizar automaticamente o mapa a partir dos registros oficiais.

Não exigir edição manual duplicada.

Preservar o histórico no módulo responsável.

Quando a mudança afetar orientações ou procedimentos textuais, gerar alerta de revisão correspondente.

## 17. Situação de implantação

Exibir os componentes independentemente de sua condição de implantação.

Preservar as situações aprovadas:

- Não implantado.
- Em implantação.
- Implantado.
- Atividades interrompidas.

Aplicar os critérios institucionais específicos definidos no Adendo 01.

### Ministério convencional

Líder principal e pelo menos outro integrante ativo.

### GC

Pelo menos um GC ativo no campus.

GC ativo pressupõe liderança constituída e declaração pastoral de funcionamento.

### Trilha

Responsável constituído e turma cadastrada, mesmo sem início.

### Escola de Missões

Responsável constituído e programa formativo cadastrado.

Preservar as regras de interrupção, retomada e permanência de implantação entre turmas.

Não criar critérios diferentes exclusivamente para o mapa.

## 18. Visão United

Permitir aos usuários globalmente autorizados comparar a implantação dos componentes entre campus.

Apresentar indicadores:

- Por campus.
- Por eixo.
- Por componente.
- Por situação de implantação.

Preservar os quatro campus:

- Bahia.
- Rio de Janeiro.
- Argentina.
- Paraguai.

United constitui abrangência institucional global, não um quinto campus.

Os indicadores deverão derivar dos mesmos dados utilizados pelos módulos operacionais.

Não disponibilizar comparações globais aos Genesianos comuns sem atribuição correspondente.

---

# PARTE V — PÁGINAS DOS COMPONENTES

## 19. Página institucional própria

Cada componente deverá possuir página institucional própria.

A página será construída a partir dos dados e relacionamentos existentes.

Prever:

- Nome.
- Identidade visual.
- Eixo institucional.
- Descrição.
- Propósito.
- Natureza operacional.
- Lideranças.
- Situação de implantação.
- Requisitos institucionais.
- Idade mínima de serviço.
- Subdivisões.
- Funções.
- Processos relacionados.
- Documentos relacionados.
- Orientações locais.
- Histórico institucional pertinente.
- Alertas de atualização aplicáveis.

Apresentar somente os conteúdos pertinentes à natureza do componente.

Não exibir integrantes individuais das equipes.

## 20. Conteúdo institucional

Somente a United poderá alterar:

- Nome institucional.
- Descrição institucional.
- Propósito.
- Diretrizes institucionais.
- Demais elementos reservados ao catálogo global.

Preservar as competências estabelecidas anteriormente.

Quando a operação modificar o catálogo institucional, aplicar as exigências de segundo fator já aprovadas.

Não interpretar a dispensa de 2FA para publicação de processos como dispensa para alterar o catálogo institucional.

## 21. Orientações locais

Permitir que lideranças locais acrescentem orientações específicas do respectivo campus.

As orientações locais:

- Não poderão modificar diretrizes globais.
- Não poderão contrariar regras institucionais.
- Deverão ser identificadas como conteúdo local.
- Deverão indicar o campus correspondente.
- Deverão possuir autoria.
- Deverão preservar histórico.
- Deverão respeitar a competência de publicação aprovada.

Distinguir elaboração de conteúdo de publicação oficial.

Lideranças poderão propor ou elaborar orientações, mas a publicação oficial dependerá da autoridade competente.

## 22. Subdivisões e funções

Exibir subdivisões e funções ministeriais cadastradas, conforme a visibilidade autorizada.

Utilizar os catálogos e relacionamentos existentes.

Não criar subdivisões ou funções fictícias para preencher a interface.

Não exibir a relação nominal de pessoas que ocupam funções comuns.

Preservar a distinção entre liderança institucional e integrante de equipe.

## 23. Requisitos ministeriais

Consultar as idades mínimas aprovadas no Adendo 01.

Não estabelecer idade mínima adicional por função.

Não transformar o mapa em mecanismo independente de elegibilidade ministerial.

A verificação de elegibilidade continuará ocorrendo nas funcionalidades operacionais autorizadas.

---

# PARTE VI — MODELO DE PROCESSOS INSTITUCIONAIS

## 24. Catálogo de processos

Criar ou adequar estrutura institucional de processos e procedimentos.

Permitir que um mesmo processo esteja relacionado a:

- Vários eixos.
- Vários componentes.
- Vários módulos.
- Documentos.
- Regras de negócio.
- Campus.
- Atribuições.
- Funcionalidades operacionais.

Evitar duplicidades.

Um processo transversal não deverá ser copiado integralmente para cada componente que o utilize.

Utilizar relacionamentos compartilhados.

## 25. Estrutura de cada processo

Prever, conforme aplicável:

- Identificador único.
- Nome.
- Descrição.
- Objetivo.
- Abrangência.
- Campus.
- Eixos relacionados.
- Componentes relacionados.
- Responsável pela manutenção.
- Classificação de acesso.
- Versão.
- Situação editorial.
- Situação de atualização.
- Data de vigência.
- Etapas.
- Decisões.
- Requisitos.
- Autoridades.
- Documentos.
- Ações operacionais.
- Histórico.

O modelo deverá ser extensível.

Não antecipar regras operacionais de módulos ainda não modelados.

## 26. Fluxogramas

Permitir representação de:

- Início.
- Etapa.
- Decisão.
- Condição.
- Caminho alternativo.
- Excepcionalidade.
- Retorno.
- Encerramento.
- Processo complementar.

Não restringir os fluxogramas a sequências lineares.

Permitir caminhos condicionais e convergentes.

Preservar a jornada híbrida de acolhimento aprovada no Adendo 02.

## 27. Informações das etapas

Cada etapa deverá identificar, quando aplicável:

### O que fazer

Descrição objetiva do procedimento.

### Quem faz

Autoridade, função ou liderança responsável.

### Quando fazer

Condição para início da etapa.

### Quais requisitos

Condições obrigatórias, permissões e impedimentos.

### Quais documentos

Documentos institucionais vinculados.

### Onde fazer

Atalho autorizado para a funcionalidade correspondente.

### O que acontece depois

Próximas etapas e caminhos possíveis.

Não inventar requisitos não aprovados.

## 28. Editor estruturado de fluxogramas

Disponibilizar edição diretamente na interface administrativa.

Utilizar editor estruturado, com geração automática da visualização gráfica.

Permitir:

- Criar etapas.
- Editar etapas.
- Reordenar elementos.
- Definir caminhos.
- Definir decisões.
- Relacionar requisitos.
- Relacionar documentos.
- Definir responsáveis.
- Inserir atalhos operacionais.
- Visualizar o fluxograma antes da publicação.
- Salvar como minuta.
- Encaminhar para aprovação.
- Publicar mediante competência autorizada.

Não exigir alterações no código-fonte para cada revisão de fluxograma.

Armazenar a estrutura do processo de forma editável e versionada.

Não utilizar apenas imagens estáticas como representação definitiva.

Validar referências inexistentes, caminhos inválidos e etapas desconectadas antes da publicação.

Permitir ciclos intencionais quando fizerem parte do procedimento, sem tratar todo retorno como erro.

## 29. Processos United e complementos locais

Permitir processos institucionais de abrangência United.

Permitir procedimentos locais complementares.

Os complementos locais deverão:

- Referenciar o processo institucional correspondente.
- Identificar o campus.
- Preservar as regras globais.
- Possuir responsáveis próprios quando necessário.
- Possuir versionamento.
- Respeitar as permissões locais.

Não permitir que um procedimento local altere silenciosamente um requisito obrigatório da United.

Quando houver incompatibilidade, encaminhar para revisão institucional.

---

# PARTE VII — JORNADA OFICIAL DE ACOLHIMENTO

## 30. Primeiro fluxograma institucional

Priorizar como primeiro processo completo:

**Jornada Oficial de Acolhimento.**

Utilizar exclusivamente as decisões aprovadas no Adendo 02.

Representar os dois caminhos regulares.

### Caminho A — Cadastro antes da Trilha

1. Acolhimento.
2. Ciência do Aviso de Privacidade antes da coleta.
3. Novo cadastro.
4. Situação Em aprovação.
5. Participação na Trilha.
6. Assinatura do Termo de Compromisso.
7. Aprovação administrativa.
8. Gabinete de Ambientação.
9. Continuidade da jornada.

### Caminho B — Trilha antes do cadastro

1. Acolhimento.
2. Ciência do Aviso de Privacidade antes da coleta.
3. Registro simplificado da Trilha.
4. Participação nas aulas.
5. Novo cadastro.
6. Integração do histórico.
7. Assinatura do Termo de Compromisso.
8. Aprovação administrativa.
9. Gabinete de Ambientação.
10. Continuidade da jornada.

O termo deverá ser assinado no último ato das aulas, salvo excepcionalidade autorizada.

O Novo cadastro deverá estar disponível em tempo hábil para assinatura do termo no Caminho B.

## 31. Elementos transversais da jornada

Representar separadamente:

- Batismo.
- GC.
- Situação cadastral.
- Situação eclesiástica.
- Excepcionalidades.
- Elegibilidade ministerial.

Não representar GC ou batismo como etapas obrigatoriamente situadas em uma única posição sequencial.

A ausência de GC não impedirá automaticamente o serviço.

O batismo será requisito de vínculo ministerial formal, conforme decisões anteriores.

## 32. Jornada de menores

Incluir caminho específico para menores, contemplando:

- Aviso de Privacidade.
- Novo cadastro pelo responsável.
- Validação da responsabilidade legal.
- Termo de Compromisso assinado pelo responsável.
- Autorização facultativa de imagem e voz.
- Aprovação cadastral.
- Jornada adequada à idade.
- Autorização geral de serviço ministerial antes do primeiro vínculo.
- Autorização complementar para serviço temporário em outro campus, quando aplicável.
- Transição para maioridade.

Não exigir Trilha individual prévia para cadastrar um dependente.

Não presumir que a dispensa de Trilha prévia para cadastro elimine os requisitos de serviço ministerial.

## 33. Excepcionalidades

Representar autorizações excepcionais de Trilha e Gabinete.

Preservar:

- Competência de Master ou Gestor autorizado.
- Segundo fator.
- Justificativa.
- Histórico.
- Pendências visíveis.
- Termo de Compromisso obrigatório.

A dispensa do Gabinete permanecerá válida até realização ou revogação.

Gerar lembretes a cada 30 dias.

Após revogação, impedir serviço e novas escalas quando o Gabinete permanecer pendente, preservando vínculos ministeriais.

Não marcar etapas dispensadas como realizadas.

---

# PARTE VIII — GOVERNANÇA DOS PROCESSOS

## 34. Responsável pela manutenção

Cada processo deverá possuir responsável formal pela manutenção.

Distinguir:

- Responsável pelo conteúdo.
- Autor da alteração.
- Autoridade de publicação.
- Responsável pela revisão.
- Responsável pela validação de impacto.

Uma mesma pessoa poderá acumular atribuições quando institucionalmente autorizada.

Não presumir que responsabilidade pela manutenção implique poderes administrativos irrestritos.

## 35. Publicação institucional

Processos de abrangência United poderão ser publicados por:

- Master United.
- Gestor United autorizado.

Orientações e procedimentos locais complementares poderão ser publicados por:

- Master autorizado no respectivo campus.
- Gestor autorizado no respectivo campus.

Preservar o escopo de atuação.

Não permitir publicação local de alterações nas diretrizes globais.

## 36. Segundo fator

Publicar uma versão de processo ou fluxograma não exigirá segundo fator exclusivamente em razão dessa operação.

Aplicar a mesma regra da publicação documental definida no Adendo 02.

Continuar exigindo autenticação, competência válida e auditoria.

Não dispensar 2FA das operações protegidas que eventualmente sejam executadas em conjunto.

Exemplos:

- Alteração do catálogo institucional.
- Alteração de permissões.
- Nomeação de lideranças.
- Concessão de excepcionalidade.

A publicação de conteúdo não poderá servir de mecanismo indireto para alterar regras de segurança ou competências.

## 37. Versionamento

Preservar as versões anteriores dos processos e fluxogramas.

Registrar:

- Número da versão.
- Data.
- Autor.
- Autoridade de publicação.
- Motivo da alteração.
- Conteúdo anterior.
- Conteúdo publicado.
- Vigência.
- Referências documentais.

Não alterar retroativamente uma versão publicada.

Permitir preparação de nova minuta sem modificar a versão vigente.

Preservar referências históricas.

Distinguir situação editorial de situação de atualização.

Um processo pode possuir versão publicada vigente e, simultaneamente, necessitar de revisão em razão de mudança de regra.

---

# PARTE IX — ALERTAS E CONTROLE DE ATUALIZAÇÃO

## 38. Regra institucional obrigatória

Toda alteração no sistema que enseje mudança em processo institucional deverá gerar alerta rastreável.

O sistema deverá identificar:

- O que mudou.
- Qual regra foi afetada.
- Qual processo foi afetado.
- Qual documento foi afetado.
- Qual componente foi afetado.
- Quem é responsável pela revisão.
- Qual a situação atual da atualização.

Preservar a exigência aprovada nos adendos anteriores:

**O sistema deve informar se o processo precisa ser atualizado ou se já foi atualizado.**

## 39. Identificação de impactos

Relacionar processos e documentos às regras de negócio e funcionalidades correspondentes.

Combinar:

- Relacionamentos estruturados.
- Alterações de parâmetros.
- Eventos operacionais.
- Referências a requisitos institucionais.
- Registro de mudanças de código.
- Análise humana quando necessária.

Não afirmar que toda mudança de código poderá ser interpretada automaticamente.

Quando uma alteração técnica não puder ser classificada automaticamente, exigir registro de impacto na documentação da mudança.

Não depender exclusivamente de memória humana para identificar processos afetados.

## 40. Atualizações automáticas

Mudanças em dados estruturados deverão atualizar automaticamente as visualizações que dependam diretamente deles.

Exemplos:

- Mudança de liderança.
- Atualização de nome institucional.
- Alteração de situação de implantação.
- Inclusão de novo componente.
- Alteração de parâmetros ministeriais.

Quando a atualização automática for suficiente, registrar o impacto como tratado automaticamente.

Quando houver conteúdo textual ou procedimento afetado, gerar alerta de revisão.

Não confundir atualização automática da visualização com revisão efetiva de um procedimento.

## 41. Situações de atualização

Preservar os estados institucionais:

- Atualizado.
- Necessita atualização.
- Em revisão.
- Atualizado após alteração.

Permitir encerramento de revisão sem alteração textual quando houver justificativa válida e aprovação autorizada.

Registrar esse resultado no histórico.

Não exigir criação artificial de nova versão quando o procedimento permanecer correto.

## 42. Destinatários dos alertas

Notificar:

- Responsável formal pela manutenção do processo.
- Gestores competentes.

Respeitar o escopo institucional e as permissões.

Não enviar indiscriminadamente alertas a todos os administradores.

Não expor informações confidenciais nos textos das notificações.

## 43. Apresentação dos alertas

Disponibilizar alertas na:

- Central de notificações.
- Área de acompanhamento dos processos.

Evitar centrais independentes e redundantes.

Permitir consultar:

- Processo afetado.
- Motivo.
- Data da mudança.
- Responsável.
- Situação.
- Versão vigente.
- Alteração relacionada.
- Histórico de tratamento.

## 44. Lembretes

Gerar primeiro lembrete após sete dias de revisão pendente.

Gerar lembretes semanais enquanto permanecer a necessidade de atualização.

Encerrar os lembretes quando a revisão for devidamente concluída.

Evitar notificações duplicadas para o mesmo destinatário, processo e período.

A regra de sete dias refere-se à revisão de processos.

Não alterar os prazos já aprovados para:

- Gabinete de Ambientação.
- GCs sem encontros registrados.
- Outras notificações institucionais.

## 45. Encerramento da revisão

Permitir dois resultados:

### Revisão com alteração

- Atualizar o processo.
- Registrar nova versão.
- Obter publicação autorizada.
- Preservar o histórico.
- Encerrar o alerta.

### Revisão sem alteração

- Registrar a análise realizada.
- Apresentar justificativa.
- Obter validação autorizada.
- Preservar a versão existente.
- Encerrar o alerta.

Não permitir encerramento sem evidência de tratamento.

Uma mudança posterior deverá poder gerar nova necessidade de revisão.

## 46. Processos desatualizados

Quando um processo necessitar de atualização:

- Preservar a versão vigente.
- Exibir aviso visível ao usuário autorizado.
- Identificar a existência de mudança pendente.
- Bloquear orientações comprovadamente inválidas.
- Impedir execução de ações incompatíveis com as regras atuais.
- Preservar o histórico.

Não ocultar automaticamente todo o processo.

Não apresentar orientação invalidada como instrução executável.

Distinguir:

- Conteúdo ainda válido.
- Conteúdo em revisão.
- Conteúdo comprovadamente inválido.

A identificação e o bloqueio deverão ser compatíveis com os controles reais de negócio.

Não confiar exclusivamente em avisos visuais.

---

# PARTE X — DOCUMENTOS E INTEGRAÇÕES

## 47. Referência documental única

Permitir vincular um mesmo documento a vários processos e componentes.

Não duplicar arquivos ou textos apenas para estabelecer novos relacionamentos.

Utilizar os registros documentais existentes.

Preservar os quatro documentos principais definidos no Adendo 02.

Não reescrever seus textos sem autorização.

## 48. Versões vigentes

Ao consultar um documento a partir de um processo atual, abrir automaticamente a versão vigente aplicável.

Respeitar:

- País.
- Campus.
- Idioma.
- Abrangência.
- Classificação de acesso.

Preservar referências históricas para processos e documentos anteriormente publicados ou assinados.

Não substituir retroativamente a versão associada a uma assinatura eletrônica.

Distinguir documento vigente de documento histórico efetivamente utilizado.

## 49. Documentos externos do Google Drive

Permitir vínculo com documentos externos armazenados no Google Drive.

Exigir:

- Referência válida.
- Identificação do documento.
- Acesso autorizado.
- Verificação de versão ou revisão.
- Classificação institucional.
- Responsável pelo conteúdo.
- Registro histórico pertinente.

Não duplicar o documento quando a referência externa for suficiente.

Não tornar arquivos públicos apenas para permitir consulta pelo sistema.

Não contornar permissões do Google Drive.

Não assumir que uma URL garante acesso ou integridade documental.

Quando não for possível identificar automaticamente mudanças em documentos externos, registrar necessidade de verificação pelo responsável.

Quando necessário preservar evidência de conteúdo assinado ou versão histórica, não depender exclusivamente de um link externo mutável.

Utilizar mecanismos compatíveis com custo zero.

Apresentar previamente eventuais limitações técnicas da integração.

## 50. Impressão em PDF

Disponibilizar fluxogramas e procedimentos para impressão em PDF.

Incluir:

- Identidade institucional.
- Nome do processo.
- Abrangência.
- Campus, quando aplicável.
- Versão.
- Data.
- Situação de atualização.
- Fluxograma.
- Descrição das etapas.
- Referências documentais aplicáveis.

Quando o processo estiver desatualizado, incluir aviso correspondente no PDF.

Respeitar as permissões do usuário.

Não incluir informações restritas apenas porque o documento será impresso.

Priorizar solução compatível com o plano gratuito, inclusive impressão formatada pelo navegador quando suficiente.

Preservar legibilidade e evitar cortes indevidos de fluxogramas.

---

# PARTE XI — DESIGN SYSTEM E EXPERIÊNCIA DO USUÁRIO

## 51. Identidade visual

Preservar o Design System 2.0:

- Cabeçalho preto permanente.
- Preto #181818.
- Branco #FFFFFF.
- Laranja #E98236.
- Verde #16834B.
- Cinza para informações secundárias.
- Vermelho para erros e situações críticas.
- Menu lateral com ícones.
- Navegação hierárquica.
- Agrupamentos expansíveis.
- Seletor único de campus.
- Aproveitamento integral da largura disponível.

Manter a missão institucional:

**Amamos, Acolhemos, Servimos e Influenciamos.**

## 52. Responsividade

Garantir funcionamento em computador, tablet e celular.

Permitir expansão e recolhimento dos eixos.

Utilizar fluxogramas legíveis em telas pequenas.

Oferecer navegação textual equivalente quando uma representação gráfica ampla prejudicar a leitura.

Evitar rolagem horizontal desnecessária.

Garantir rolagem independente do menu lateral aberto no celular.

Não permitir que a rolagem do menu seja indevidamente transferida para a página de fundo.

## 53. Estados da interface

Prever:

- Carregando.
- Sem resultados.
- Sem liderança constituída.
- Documento indisponível.
- Sem autorização.
- Processo em revisão.
- Processo ainda não publicado.
- Componente não implantado.
- Falha de comunicação.

Não preencher ausência de informação com dados inventados.

Distinguir dados reais de exemplos demonstrativos.

---

# PARTE XII — ARQUITETURA TÉCNICA PROPOSTA

## 54. Modelo lógico

Avaliar a necessidade de estruturas para representar:

- Processos.
- Versões de processos.
- Etapas.
- Conexões entre etapas.
- Relacionamentos com eixos e componentes.
- Relacionamentos com documentos.
- Relacionamentos com regras de negócio.
- Classificações de acesso.
- Responsáveis.
- Complementos locais.
- Eventos de mudança.
- Alertas de impacto.
- Registros de revisão.
- Publicações.

Essas estruturas representam requisitos lógicos, não determinação de criação de uma tabela para cada elemento.

Inspecionar o banco existente.

Reutilizar estruturas compatíveis.

Evitar excesso de tabelas e relacionamentos desnecessários.

## 55. Segurança

Aplicar RLS e demais controles de autorização efetiva.

Proteger:

- Consultas diretas.
- APIs.
- Documentos.
- Versões históricas.
- Resultados de busca.
- Edição.
- Publicação.
- Exportação.
- Impressão.
- Notificações.

Garantir isolamento entre campus.

Não confiar exclusivamente em filtros do front-end.

Não expor credenciais privilegiadas.

Não permitir manipulação direta do identificador de campus para obter informações de outra unidade.

Não permitir publicação, edição ou encerramento de alertas por usuários sem competência.

## 56. Relacionamento com regras operacionais

O Mapa Institucional deverá documentar e representar as regras vigentes.

Não deverá se tornar uma fonte paralela e contraditória de regras executáveis.

A edição de um fluxograma não poderá, por si só:

- Alterar permissões.
- Dispensar requisitos.
- Conceder acesso.
- Alterar idades mínimas.
- Modificar vínculos.
- Aprovar cadastros.
- Concluir etapas operacionais.
- Alterar condições de segurança.

Quando o conteúdo exigir mudança real de uma regra de negócio, utilizar a funcionalidade administrativa competente e gerar o impacto correspondente.

## 57. Rotinas de atualização

Avaliar mecanismos compatíveis com a infraestrutura gratuita para:

- Atualização de indicadores.
- Identificação de mudanças.
- Geração de alertas.
- Lembretes semanais.
- Encerramento de revisões.
- Verificação de referências externas.

Não contratar serviços adicionais.

Não afirmar viabilidade técnica sem verificar as limitações reais do ambiente.

---

# PARTE XIII — ESCOPO DA PRIMEIRA ENTREGA

## 58. Entrega prioritária

A primeira entrega deverá contemplar:

1. Mapa completo dos quatro campus, seis eixos e 24 componentes.
2. Página inicial baseada no campus selecionado.
3. Eixos expansíveis.
4. Organograma complementar.
5. Lideranças reais e autorizadas.
6. Situação de implantação.
7. Páginas institucionais dos componentes.
8. Busca integrada.
9. Jornada Oficial de Acolhimento.
10. Caminhos alternativos da jornada.
11. Documentos institucionais relacionados.
12. Editor estruturado de processos.
13. Versionamento.
14. Alertas de atualização.
15. Controle de revisão.
16. Lembretes semanais.
17. Impressão em PDF.
18. Vinculação autorizada de documentos externos.
19. Integração com a central de notificações.
20. Testes de acesso e isolamento entre campus.

A inclusão dos demais processos ocorrerá progressivamente.

Não condicionar a primeira entrega à conclusão de todos os módulos futuros.

## 59. Catálogo inicial de processos candidatos

Considerar como inventário inicial, sujeito à organização e maturidade dos requisitos:

1. Jornada Oficial de Acolhimento.
2. Novo cadastro.
3. Aprovação cadastral.
4. Trilha de Integração.
5. Gabinete de Ambientação.
6. Batismo.
7. Garimpo ministerial.
8. Vinculação ministerial.
9. Autorização de menores.
10. Transferência entre campus.
11. Serviço temporário entre campus.
12. Pausa, afastamento e retorno.
13. Implantação de GC.
14. Implantação de formação.
15. Recuperação do segundo fator.
16. Recuperação emergencial de Masters.
17. Transição para maioridade.
18. Gestão de documentos institucionais.
19. Atendimento de privacidade.
20. Escalas de serviço.
21. Entrada e saída no Legacy Kids.
22. Procedimentos financeiros.

O inventário não constitui aprovação automática do conteúdo detalhado de cada processo.

Não apresentar procedimentos ainda não modelados como oficiais ou concluídos.

Priorizar a Jornada Oficial de Acolhimento.

---

# PARTE XIV — TESTES E HOMOLOGAÇÃO

## 60. Testes de navegação

Verificar:

- Acesso pelo módulo Igrejas.
- Navegação Gestão.
- Navegação Eixos.
- Seletor único de campus.
- Expansão dos seis eixos.
- Exibição dos componentes.
- Busca integrada.
- Páginas institucionais.
- Organograma.
- Atalhos operacionais.
- Responsividade.
- Rolagem do menu lateral.

## 61. Testes de visibilidade

Verificar:

- Genesiano comum.
- Usuário do próprio campus.
- Tentativa de consulta de outro campus.
- Master local.
- Master United.
- Gestor local.
- Gestor multicampus.
- Gestor United.
- Liderança global.
- Liderança local.
- Perfil Consulta.
- Usuário não autenticado.

Confirmar que:

- Genesianos comuns consultam apenas o próprio campus.
- Atribuições globais respeitam seus escopos.
- Integrantes comuns das equipes não aparecem no mapa.
- Contatos pessoais de lideranças não são expostos.
- Fotografias dependem de autorização.
- Documentos respeitam classificação de acesso.
- Buscas não revelam informações restritas.

## 62. Testes de processos

Verificar:

- Criação de minuta.
- Criação de etapas.
- Caminhos alternativos.
- Conexões.
- Excepcionalidades.
- Validação estrutural.
- Referências documentais.
- Atalhos operacionais.
- Publicação autorizada.
- Tentativa de publicação indevida.
- Complementos locais.
- Histórico de versões.
- Preservação da versão vigente durante revisão.
- Impressão.

## 63. Testes de atualização

Simular:

- Mudança de liderança.
- Alteração de idade mínima.
- Mudança de nome institucional.
- Alteração de documento.
- Mudança de regra de negócio.
- Inclusão de componente.
- Alteração de procedimento.

Verificar:

- Atualização automática quando aplicável.
- Identificação de processos afetados.
- Geração de alertas.
- Destinatários corretos.
- Lembrete após sete dias.
- Repetição semanal.
- Revisão com alteração.
- Revisão sem alteração.
- Justificativa.
- Validação autorizada.
- Encerramento dos alertas.
- Bloqueio de orientações inválidas.

## 64. Testes documentais

Verificar:

- Abertura da versão vigente.
- Referências históricas.
- Vínculo de um documento a vários processos.
- Documento externo autorizado.
- Documento externo sem permissão.
- Documento externo alterado.
- Link inválido.
- Preservação de documentos assinados.
- PDF com versão e situação de atualização.

## 65. Evidências

Não considerar funcionalidades implementadas apenas porque suas interfaces existem.

Apresentar evidências dos testes.

Utilizar contas de homologação e dados fictícios.

Não utilizar dados pessoais reais ou dados de menores em testes desnecessários.

Testar autorização efetiva no servidor, RLS e APIs.

---

# PARTE XV — AUTORIZAÇÕES E ENTREGA

## 66. Inspeção inicial

Antes de implementar:

- Inspecionar a versão atual.
- Identificar branch e commit.
- Inspecionar estruturas existentes.
- Comparar com o Prompt Mestre e os três adendos.
- Identificar estruturas reutilizáveis.
- Identificar migrações necessárias.
- Apresentar riscos.
- Confirmar custo zero.
- Preparar estratégia de reversão.

Não presumir que os Adendos 01 e 02 já estejam integralmente implementados.

## 67. Homologação

Verificar a autorização de homologação anteriormente concedida.

Não solicitar novamente autorizações que permaneçam válidas e cubram integralmente a atividade.

Caso este adendo represente ampliação material de escopo, solicitar autorização complementar consolidada.

Não realizar alterações destrutivas.

Não executar migrações diretamente em produção.

## 68. Produção

A publicação em produção dependerá de autorização específica.

A autorização de homologação não constitui autorização de produção.

Preservar os bloqueios técnicos e as condições de publicação definidos anteriormente.

Não liberar coleta pública de dados, documentos ou funcionalidades sensíveis em desacordo com as exigências aplicáveis.

Não interpretar a aprovação deste adendo como autorização automática de publicação.

## 69. Entregáveis

Apresentar:

- Diagnóstico técnico.
- Matriz de aderência.
- Plano de implementação.
- Relação de estruturas preservadas.
- Migrações.
- Branch e commit.
- Versão de homologação.
- Link de homologação.
- Mapa Institucional funcional.
- Fluxograma de acolhimento.
- Editor estruturado.
- Integração documental.
- Evidências de segurança.
- Evidências de testes.
- Alertas implementados.
- Processos atualizados.
- Processos pendentes de revisão.
- Limitações.
- Riscos residuais.
- Plano de reversão.
- Confirmação de custo zero.

Classificar cada requisito como:

- Implementado e testado.
- Implementado parcialmente.
- Não implementado.
- Bloqueado.
- Dependente de decisão.
- Dependente de informação.
- Dependente de validação jurídica.

## 70. Diretriz final

O Mapa Institucional deverá permitir conhecer a Gênesis, compreender seus processos e localizar orientações oficiais de forma simples, visual e segura.

Preservar a unidade institucional e a autonomia operacional autorizada de cada campus.

Utilizar os mesmos dados dos módulos existentes.

Não criar cadastros paralelos.

Não expor integrantes das equipes.

Não ampliar permissões.

Não inventar regras de negócio.

Não apresentar informações fictícias como reais.

Manter processos e documentos atualizados.

Executar com simplicidade, segurança, rastreabilidade e custo zero.

**Amamos, Acolhemos, Servimos e Influenciamos.**

# FIM DO ADENDO 03