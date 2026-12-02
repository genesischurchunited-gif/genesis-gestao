# GÊNESIS | GESTÃO
## ADENDO EXECUTIVO AO PROMPT MESTRE
### ADEQUAÇÕES FUNCIONAIS, SEGURANÇA E HOMOLOGAÇÃO
**Data: 02/12/2026**  
**Referência técnica: Auditoria da versão 0.4.1**

---

## 1. OBJETIVO

Evoluir a aplicação existente:

https://genesis-gestao.pages.dev/

Utilizar exclusivamente o projeto Supabase oficial, o repositório GitHub oficial e a infraestrutura Cloudflare Pages já adotada.

Não reconstruir o sistema do zero.

Preservar dados, estruturas compatíveis, funcionalidades existentes, identidade visual e decisões institucionais anteriores.

Este documento complementa o Prompt Mestre. Em caso de divergência, prevalecerá a decisão institucional expressamente aprovada mais recente.

Manter custo de infraestrutura de R$ 0.

Não cadastrar cartão, ativar faturamento ou contratar serviços.

---

## 2. REFERÊNCIA DA AUDITORIA 0.4.1

Considerar os resultados anteriormente relatados:

- Versão 0.4.1 publicada no Cloudflare Pages.
- Correspondência entre os principais arquivos publicados e o repositório inspecionado.
- 20 tabelas com RLS habilitada.
- Seis eixos institucionais.
- 24 componentes.
- Quatro campus ativos.
- Cadastro Único apresentando quatro opções de campus.
- Envio público do autocadastro ainda não liberado.
- Criação pública de contas desativada.
- Aviso de privacidade ainda não publicado.
- Interface de recuperação de senha existente, sem comprovação de entrega externa.
- Ausência de testes completos com sessões reais de cada perfil.
- Identificação de caminho administrativo de Pessoas que aceita sessão comum indevidamente.
- Catálogo institucional existente.
- Gestão Ministerial ainda dependente de adequações funcionais.

Revalidar essas informações diante da versão efetivamente existente no início da execução.

Não considerar uma funcionalidade implementada apenas porque sua interface ou tabela existe.

---

## 3. ESTRATÉGIA DE EXECUÇÃO

Executar inicialmente em homologação, após autorização específica.

Antes das alterações:

1. Identificar a versão atual do front-end.
2. Identificar o commit correspondente à publicação.
3. Inspecionar o repositório oficial.
4. Inspecionar o Supabase existente.
5. Identificar tabelas, funções, relacionamentos, permissões e políticas RLS.
6. Comparar a estrutura atual com o Prompt Mestre e este adendo.
7. Identificar funcionalidades reutilizáveis.
8. Identificar migrações necessárias.
9. Preparar estratégia de backup e reversão.
10. Registrar riscos, dependências e incompatibilidades.

Não criar tabelas, funções ou componentes duplicados quando estruturas compatíveis já existirem.

Manter as alterações rastreáveis no GitHub.

Não realizar migrações destrutivas.

---

## 4. DESIGN SYSTEM E NAVEGAÇÃO

Preservar integralmente o Design System 2.0 aprovado.

Identidade visual:

- Preto #181818.
- Branco #FFFFFF.
- Laranja #E98236.
- Verde #16834B.
- Cinza para informações secundárias.
- Vermelho para erros e situações críticas.

Manter:

- Cabeçalho institucional preto permanente.
- Menu lateral hierárquico, recolhível e organizado por ícones.
- Submenus expansíveis.
- Seletor único de campus no cabeçalho.
- Visão United inicial para usuários autorizados.
- Dashboards específicos por módulo.
- Aproveitamento integral da largura disponível.
- Menu pessoal do usuário.
- Responsividade para computador, tablet e celular.
- Componentes visuais reutilizáveis.
- Estados de carregamento, ausência de dados e erro.

Preservar as duas modalidades aprovadas de navegação:

- Gestão.
- Eixos.

Ambas deverão utilizar as mesmas rotas, consultas, componentes, dados e permissões.

Não duplicar funcionalidades.

A estrutura de eixos e componentes deverá ser consultada dinamicamente no banco de dados.

A área pessoal do Genesiano deverá ser simplificada, com prioridade para utilização em dispositivos móveis.

Missão institucional:

**Amamos, Acolhemos, Servimos e Influenciamos.**

---

## 5. ARQUITETURA DE USUÁRIOS E PERMISSÕES

Separar as seguintes dimensões:

- Identidade pessoal.
- Conta de autenticação.
- Perfil administrativo.
- Abrangência.
- Cargo eclesiástico.
- Atribuição ministerial.
- Permissão específica.
- Competência de delegação.
- Vigência da autorização.

Uma pessoa deverá possuir um Cadastro Único e uma conta pessoal, podendo acumular múltiplas atribuições.

Perfis administrativos:

- Master.
- Gestor.
- Operador.
- Consulta.
- Genesiano.

Master e Gestor poderão possuir abrangência global ou local, conforme suas atribuições.

A United constitui a organização global, não um quinto campus.

Preservar os quatro campus oficiais existentes e seus identificadores.

As competências pastorais não serão automaticamente concedidas em razão do perfil administrativo.

---

## 6. GOVERNANÇA ADMINISTRATIVA

### Master

Permitir múltiplos Masters.

Permitir Master United e Master restrito a campus.

Somente Master United poderá nomear ou revogar outro Master.

Proteger o último Master United contra revogação.

Somente Master com competência global poderá nomear Gestor United.

Master autorizado poderá nomear Gestores locais dentro da sua abrangência.

Master local não poderá administrar outro campus sem atribuição específica.

### Gestor

Gestor United poderá nomear Gestores locais.

Um Gestor poderá administrar vários campus, mediante atribuições específicas.

Gestor local poderá administrar usuários e conceder permissões operacionais dentro de sua competência.

Master United e Gestor United poderão:

- Criar e inativar campus.
- Administrar catálogos institucionais.
- Criar modelos institucionais de permissões.

Gestores locais poderão criar modelos de permissões exclusivos de seu campus, respeitando suas competências delegáveis.

### Restrições

Nenhum administrador poderá elevar os próprios privilégios, direta ou indiretamente.

Master e Gestor não terão acesso automático:

- Aos registros pastorais confidenciais.
- Aos motivos de afastamentos.
- Aos lançamentos financeiros detalhados.
- Às contribuições individuais.

Esses acessos dependerão de autorizações independentes.

---

## 7. DELEGAÇÃO E PERMISSÕES EFETIVAS

Diferenciar competência de execução de competência de delegação.

Um Gestor poderá conceder uma permissão que não possui pessoalmente para execução, desde que:

- Possua competência específica para delegá-la.
- Respeite sua abrangência.
- Registre justificativa obrigatória.
- Não viole restrições institucionais.
- Não eleve seus próprios privilégios.
- Gere registro de auditoria.

Permitir conjuntos reutilizáveis de permissões por atividade.

Permitir acumulação e personalização dos conjuntos.

Manter o perfil Consulta sem poderes de alteração decorrentes desse perfil.

Aplicar herança de competências conforme o nível hierárquico.

Não interpretar ausência de configuração individual como ausência automática de competência quando esta decorrer validamente do perfil.

Entretanto, operações sem classificação de segurança não deverão ser liberadas genericamente. Identificar a competência aplicável antes de disponibilizá-las.

Combinar permissões válidas, preservando o escopo de cada atribuição.

Restrições institucionais prevalecem sobre permissões concedidas.

Revogar automaticamente as permissões decorrentes de funções encerradas.

Permitir autorizações temporárias, com encerramento automático na data definida.

Revogações deverão impedir imediatamente novas operações, inclusive em sessões abertas.

Registrar concessões, alterações, revogações e acessos a informações confidenciais.

Permitir simulação das permissões efetivas de usuários, sem assumir sua identidade ou acessar seus dados privados.

---

## 8. AUTORIDADE PASTORAL

O Bispo poderá exercer simultaneamente a função de Pastor Geral da United e pastor de um campus.

O Pastor Geral poderá consultar informações pastorais confidenciais de todos os campus mediante atribuição pastoral global.

Pastores locais somente poderão consultar registros pastorais confidenciais para os quais estejam autorizados.

Presbíteros poderão realizar acompanhamentos e registrar informações pastorais mediante autorização.

A nomeação de presbíteros será realizada pelo pastor responsável, após alinhamento institucional.

Documentos do Gabinete de Ambientação serão acessíveis somente à liderança pastoral e aos perfis especificamente autorizados.

Preservar a separação entre:

- Dados cadastrais.
- Vida eclesiástica.
- Situação funcional.
- Registros pastorais confidenciais.

A área de administração não deverá expor automaticamente conteúdos pastorais reservados.

---

## 9. LIDERANÇAS MINISTERIAIS

Líderes globais de eixo serão nomeados pela United, mediante autoridade institucional autorizada.

Líderes locais de eixo serão nomeados pelo pastor responsável pelo campus.

Líderes globais poderão consultar informações necessárias e autorizadas dos componentes de seu eixo em todos os campus.

Não poderão alterar diretamente equipes locais apenas em razão da liderança global.

Sua atuação será de acompanhamento e orientação.

Líderes locais de eixo poderão formalizar vínculos ministeriais em todos os ministérios do seu eixo, respeitando os requisitos institucionais.

Líderes principais poderão formalizar vínculos em seus respectivos ministérios.

Permitir liderança ministerial compartilhada com competências equivalentes, quando formalmente atribuídas.

Preservar:

- Múltiplos ministérios por pessoa.
- Múltiplas funções.
- Múltiplas subdivisões.
- Histórico de lideranças.
- Histórico ministerial.

O acesso a impedimentos funcionais não implicará acesso aos motivos pastorais.

---

## 10. LIDERANÇAS DE GC

Líderes de GC poderão:

- Consultar integrantes do próprio grupo.
- Consultar outras pessoas especificamente autorizadas.
- Incluir integrantes, registrando sua concordância.
- Consultar informações ministeriais funcionais pertinentes.
- Registrar observações confidenciais de acompanhamento.
- Encaminhar situações à liderança pastoral.

Não poderão consultar indiscriminadamente todos os Genesianos do campus.

Não poderão determinar impedimentos para serviço ministerial em razão exclusiva da liderança de GC.

Permitir liderança compartilhada de GC.

Preservar confidencialidade, atribuições e histórico.

---

## 11. SEGUNDO FATOR DE AUTENTICAÇÃO

Utilizar TOTP nativo do Supabase Auth, por meio de aplicativo autenticador.

Não utilizar SMS ou WhatsApp nesta etapa.

A configuração será obrigatória para usuários que possuam competências protegidas.

Solicitar o código no primeiro acesso a uma operação protegida.

Permitir e recomendar autenticador de reserva.

Parâmetros aprovados:

- Validade máxima da autenticação reforçada: quatro horas.
- Inatividade máxima: 30 minutos.
- Nova confirmação para operações especialmente críticas.
- Manutenção do acesso comum após vencimento da autenticação reforçada.

Implementar controles de duração e inatividade no servidor.

Não confiar exclusivamente na indicação AAL2 ou em controles de interface para comprovar a atualidade da autenticação reforçada.

Verificar a compatibilidade dos controles com o plano gratuito.

---

## 12. MATRIZ OBRIGATÓRIA DE SEGUNDO FATOR

### Governança e segurança — 2FA obrigatório

- Nomear ou revogar Master.
- Nomear ou revogar Gestor.
- Conceder ou revogar permissões administrativas.
- Alterar modelos de permissões.
- Consultar auditoria de segurança.
- Simular permissões de usuários.

### Organização institucional — 2FA obrigatório

- Criar ou inativar campus.
- Alterar catálogos institucionais.
- Nomear lideranças institucionais.

Editar horários de cultos poderá utilizar sessão comum.

### Pessoas — 2FA obrigatório

- Aprovar autocadastros.
- Unificar cadastros duplicados.
- Transferir Genesianos entre campus.
- Alterar situação eclesiástica de terceiros.
- Exportar cadastros em massa.

Sessão comum permitida para:

- Consultar cadastro individual autorizado.
- Atualizar o próprio endereço e contatos.

### Gestão Ministerial — 2FA obrigatório

- Conceder ou revogar autorizações excepcionais.

Sessão comum permitida para:

- Vincular integrantes a ministérios.
- Definir funções ministeriais.
- Realizar garimpo ministerial.
- Organizar escalas.

### Confidencialidade pastoral — 2FA obrigatório

- Consultar registros pastorais confidenciais.
- Registrar acompanhamento pastoral confidencial.
- Determinar pausas orientadas e afastamentos.
- Autorizar retorno após afastamento.

Consultar impedimentos funcionais poderá utilizar sessão comum.

### Tesouraria — 2FA obrigatório

- Consultar lançamentos financeiros detalhados.
- Realizar lançamentos financeiros.
- Excluir ou estornar lançamentos.
- Consultar contribuições individuais de terceiros.
- Exportar dados financeiros.

Total: 32 operações avaliadas, sendo 24 protegidas e oito permitidas em sessão comum.

A matriz de Tesouraria constitui requisito de segurança para funcionalidades existentes ou futuras, não autorização para antecipar a modelagem financeira completa.

---

## 13. RECUPERAÇÃO DO SEGUNDO FATOR

Permitir recuperação mediante autenticador de reserva.

Quando necessária recuperação administrativa, exigir confirmação de identidade, justificativa, segurança reforçada e auditoria.

Competências:

- Master United: outro Master United.
- Master local: Master United.
- Gestor United: Master United.
- Gestor local: Master autorizado ou Gestor United.
- Operador: Master ou Gestor autorizado.
- Liderança pastoral ou ministerial: Master ou Gestor autorizado.
- Genesiano: Master, Gestor ou operador especificamente autorizado.

Revogar sessões anteriores após reinício administrativo do segundo fator.

Exigir nova configuração antes de operações protegidas.

Notificar o usuário por e-mail quando seu segundo fator for alterado ou reiniciado.

Não permitir que o administrador conheça a senha ou configure secretamente um autenticador em nome do usuário.

Preparar procedimento emergencial para perda de acesso de todos os Masters United.

Submeter esse procedimento à validação antes de disponibilizá-lo.

---

## 14. CADASTRO ÚNICO E ÁREA PESSOAL

Preservar todos os requisitos aprovados anteriormente.

Todo Genesiano adulto poderá possuir conta pessoal.

Lideranças utilizarão a mesma conta pessoal para acessar funcionalidades administrativas autorizadas.

Permitir atualização direta de:

- Nome completo.
- Data de nascimento.
- Documentos pessoais.
- Contatos.
- Foto.
- Endereço.
- Profissões.
- Habilidades.

Não exigir aprovação administrativa prévia para alterações de dados de adultos.

A alteração de dados cadastrais não deverá modificar automaticamente competências sensíveis, identidade de autenticação ou autoria de documentos anteriormente assinados.

Adotar controles de integridade, duplicidade e histórico, sem contrariar a autonomia cadastral aprovada.

Permitir ao Genesiano consultar:

- Seu cadastro.
- Sua família, dentro das permissões legais.
- Seu GC.
- Seus vínculos ministeriais.
- Suas escalas.
- Sua formação.
- Seus documentos, termos e certificados.

Permitir informar disponibilidade para escalas.

Não exigir WhatsApp ou Instagram.

Preservar e-mail obrigatório e os demais requisitos do Cadastro Único aprovados.

O momento de abertura do cadastro na jornada de acolhimento deverá ser compatibilizado com o fluxo institucional definitivo, não presumido a partir da interface atualmente existente.

---

## 15. GARIMPO E VINCULAÇÃO MINISTERIAL

Não implementar candidaturas abertas ou solicitações de ingresso ministerial.

O garimpo será exclusivamente uma ferramenta de pesquisa de pessoas e habilidades.

Não criar filas de candidatos ou listas privadas de acompanhamento.

Não gerar expectativas automáticas de ingresso.

A vinculação será realizada pelo líder principal ou líder local de eixo competente, após alinhamento pastoral e registro da concordância do Genesiano.

Permitir liderança compartilhada conforme atribuições aprovadas.

Preservar histórico.

---

## 16. REQUISITOS PARA SERVIÇO MINISTERIAL

Verificar:

- Cadastro aprovado.
- Batismo em igreja evangélica.
- Termo de Compromisso assinado.
- Trilha concluída ou excepcionalidade autorizada.
- Gabinete de Ambientação realizado ou dispensa autorizada.
- Idade mínima ministerial.
- Autorização do responsável legal, quando aplicável.

Ausência de vínculo com GC deverá gerar alerta, sem impedir o serviço.

Consolidação permanece retirada dos requisitos enquanto estiver em avaliação.

Pessoas não batizadas poderão prestar serviços pontuais mediante orientação da liderança, sem vínculo ministerial formal ou escala regular.

O Termo de Compromisso permanece obrigatório para todos os Genesianos.

---

## 17. AUTORIZAÇÕES EXCEPCIONAIS

Master ou Gestor autorizado poderá conceder excepcionalidade relacionada à Trilha e ao Gabinete de Ambientação.

Exigir:

- Justificativa.
- Identificação do autorizador.
- Segundo fator.
- Registro histórico.
- Abrangência do campus.

A autorização será válida para todos os ministérios do campus.

Não haverá prazo fixo para a excepcionalidade da Trilha, que permanecerá até conclusão ou revogação.

A dispensa do Gabinete manterá aviso visível.

Não marcar artificialmente requisitos como concluídos.

O Termo de Compromisso jamais poderá ser dispensado.

Disponibilizar sua assinatura antecipada quando necessária à autorização excepcional.

Manter separadas as evidências de cumprimento de requisitos e as autorizações excepcionais.

A vigência específica da dispensa do Gabinete deverá permanecer identificada como decisão complementar, caso ainda não exista definição institucional suficiente.

---

## 18. TERMO DE COMPROMISSO

Utilizar o texto oficial aprovado pela Gênesis.

Momento regular:

Último ato das aulas da Trilha, antes do Gabinete de Ambientação.

Nos casos excepcionais, permitir assinatura antecipada.

Método:

- Assinatura eletrônica.
- Aceite expresso.
- Identidade confirmada.
- Sem assinatura desenhada obrigatória.

Preservar conteúdo integral assinado, versão, autoria, data, evidências de integridade e histórico.

Disponibilizar PDF no Cadastro Único.

Impedir alteração retroativa de documentos assinados.

Para menores, a assinatura será realizada pelo responsável legal habilitado.

Ao completar a maioridade, o Genesiano deverá assinar pessoalmente um novo termo, preservando o anterior.

A autorização ministerial de menores será documento independente.

Compatibilizar o tratamento de imagem e voz de menores com o texto institucional oficial, sem modificar unilateralmente o termo aprovado.

---

## 19. IDADES MÍNIMAS MINISTERIAIS

Parametrizar as idades no banco de dados.

Somente a United poderá alterar os parâmetros institucionais.

Não implementar idade mínima adicional por função.

Tabela aprovada:

### Adoração & Presença

- Genesis Worship: 12 anos.
- Intercessão: 12 anos.
- Arte Profética: 10 anos.

### Experiência & Produção

- Voluntários: 12 anos.
- Mídia: 12 anos.
- Gourmet: 14 anos.
- Store: 16 anos.

### Conexão & Discipulado

- Connect: 14 anos.
- Trilha: 18 anos.
- Batismo: 18 anos.
- GC: 18 anos.

### Famílias & Gerações

- ONE | Família: 18 anos.
- Ministério de Homens: 18 anos.
- Ministério de Mulheres: 18 anos.
- Legacy Kids: 14 anos.
- Teens: 16 anos.
- Burning: 16 anos.

### Missões & Ação Social

- Ministério Lucas: 18 anos.
- Amor em Ação: 14 anos.
- Fé em Ação: 14 anos.
- Escola de Missões: 16 anos.

### Administração & Governança

- Zeladoria: 16 anos.
- Secretaria: 18 anos.
- Tesouraria: 18 anos.

As idades referem-se ao serviço nas equipes, não à participação nas atividades promovidas pelos componentes.

Não utilizar esses parâmetros para dispensar restrições legais ou cuidados de segurança aplicáveis.

---

## 20. AUTORIZAÇÃO ELETRÔNICA DE MENORES

A decisão definitiva substitui a autorização individual por ministério.

Adotar autorização geral para todos os ministérios nos quais o menor esteja elegível, dentro do campus autorizado.

Permitir múltiplos responsáveis legais.

Validar inicialmente a responsabilidade legal pela Secretaria ou liderança autorizada.

Solicitar documentos comprobatórios somente quando necessários.

Qualquer responsável legal habilitado poderá autorizar, respeitadas as restrições aplicáveis.

Em caso de discordância, suspender a autorização até resolução.

A autorização terá validade indeterminada, até revogação, maioridade ou encerramento aplicável.

Não exigir nova autorização a cada ingresso em outro ministério elegível.

Mudança de função não exigirá nova autorização, salvo mudança relevante nas condições do serviço.

Transferência definitiva de campus exigirá nova autorização.

Permitir revogação direta pelo responsável, a qualquer momento.

A revogação deverá produzir efeito imediato, impedindo serviço e novas escalas, com tratamento das escalas futuras existentes.

Notificar as lideranças pertinentes, sem exposição desnecessária dos motivos familiares.

Permitir reativação somente mediante nova autorização válida e resolução de eventuais conflitos.

Disponibilizar PDF no cadastro do menor e na área do responsável autorizado.

Tratar uso de imagem e voz separadamente.

Preservar todo o histórico.

Distinguir responsável legal de pessoa autorizada apenas a buscar o menor no Legacy Kids.

Não permitir que a revogação exclua o cadastro pessoal.

Submeter à validação complementar o efeito do encerramento de um único vínculo ministerial sobre a autorização geral, sem presumir que todos os outros vínculos devam ser encerrados.

---

## 21. CONTA PESSOAL DO MENOR E MAIORIDADE

Não estabelecer idade mínima institucional fixa para conta pessoal de menor.

A possibilidade de possuir conta dependerá de autorização do responsável e dos requisitos legais aplicáveis.

Não exigir documento eletrônico separado exclusivamente para criação da conta, sem prejuízo do registro da autorização e das exigências legais.

Permitir atualização de dados comuns pelo menor.

Aplicar controles adicionais a alterações de identidade e responsabilidade legal.

Permitir ao responsável revogar o acesso à conta do menor, preservando cadastro e histórico.

Ao completar 18 anos:

- Iniciar automaticamente a transição para gestão independente.
- Exigir confirmação de identidade.
- Encerrar acessos decorrentes exclusivamente da responsabilidade sobre menor de idade.
- Preservar eventual representação legal válida.
- Solicitar assinatura pessoal do Termo de Compromisso.
- Preservar documentos anteriores.
- Preservar vínculos ministeriais, verificando os requisitos aplicáveis.

Não alterar a identidade única da pessoa.

Não utilizar simples alteração autodeclarada da data de nascimento para ampliar privilégios.

---

## 22. PAUSAS, AFASTAMENTOS E RETORNO

Preservar a cultura institucional de cuidado e restauração.

Situações:

- Ativo.
- Pausa pessoal.
- Pausa orientada pela igreja.
- Afastamento conduzido pela liderança.
- Vínculo encerrado.

A pausa pessoal será registrada pela liderança autorizada.

Pausa orientada e afastamento serão determinados pela liderança pastoral autorizada.

Poderão atingir um ou todos os ministérios.

Retorno após afastamento pastoral dependerá de autorização pastoral.

Preservar histórico e documentos.

Restringir motivos confidenciais.

Líderes ministeriais visualizarão impedimentos funcionais sem acesso automático aos motivos.

Movimentações ministeriais não alterarão automaticamente a situação eclesiástica.

---

## 23. SERVIÇO TEMPORÁRIO ENTRE CAMPUS

Permitir atuação temporária sem transferência automática de membresia.

Exigir autorização das lideranças envolvidas e período determinado.

Preservar UUID, histórico e campus de origem.

Encerrar a disponibilidade temporária quando terminar sua vigência.

Não ampliar indevidamente o acesso aos dados do campus de origem.

Para menores, verificar a abrangência da autorização legal antes do serviço em outro campus.

Caso a regra aplicável à autorização temporária não esteja suficientemente definida, manter a funcionalidade correspondente bloqueada para publicação até validação.

---

## 24. IMPLANTAÇÃO MINISTERIAL

Distinguir componentes convencionais, GCs e formação.

Ministério convencional será considerado implantado quando possuir líder principal e pelo menos outro integrante ativo.

Situações:

- Não implantado.
- Em implantação.
- Implantado.
- Atividades interrompidas.

Master ou Gestor autorizado poderá realizar alterações manuais da situação operacional dos ministérios convencionais.

Permitir interrupção temporária, preservando histórico.

Metas de desenvolvimento serão funcionalidade futura.

---

## 25. IMPLANTAÇÃO DE GC

O componente GC será considerado implantado em um campus quando existir pelo menos um GC ativo.

Um GC será considerado ativo quando possuir:

- Liderança constituída.
- Declaração pastoral de funcionamento.

Não exigir quantidade mínima fixa de integrantes para caracterização de funcionamento.

Permitir liderança compartilhada.

Permitir GCs em implantação.

GC sem encontros registrados por 30 dias deverá gerar alerta.

A ausência prolongada de registros não inativará automaticamente o GC.

A liderança competente deverá avaliar a situação.

Preservar histórico, declarações e registros de encontros.

---

## 26. IMPLANTAÇÃO DE FORMAÇÃO

### Trilha

Considerar implantada quando houver:

- Responsável constituído.
- Pelo menos uma turma cadastrada, mesmo sem início.

### Escola de Missões

Considerar implantada quando houver:

- Responsável constituído.
- Programa formativo cadastrado.

Formações permanecerão implantadas durante os intervalos entre turmas.

Permitir interrupção temporária da operação.

A liderança responsável pela formação poderá declarar interrupção ou retomada.

Preservar histórico.

Não confundir implantação institucional da formação com execução efetiva de uma turma.

---

## 27. DASHBOARDS E MONITORAMENTO

Identificar automaticamente o cumprimento dos critérios de implantação a partir dos registros existentes.

Gerar alerta quando um componente deixar de atender aos critérios.

Disponibilizar à United visão consolidada e comparativa:

- Por campus.
- Por eixo.
- Por componente.
- Por situação operacional.

Prever indicadores de:

- Implantação.
- Lideranças constituídas.
- Integrantes ativos.
- Pessoas sem GC.
- Trilha.
- Autorizações excepcionais.
- Pausas e afastamentos.
- Autorizações de menores.
- GCs sem registros recentes.
- Situação das formações.

Utilizar dados reais.

Dados fictícios deverão ser identificados como demonstração ou homologação.

---

## 28. MAPA DE EIXOS E PROCESSOS INSTITUCIONAIS

Desenvolver a estrutura de um mapa institucional interativo, acessível dentro do Gênesis | Gestão.

O mapa deverá apresentar:

- Os seis eixos.
- Os 24 componentes.
- Lideranças globais.
- Lideranças locais.
- Pastores responsáveis.
- Situação de implantação.
- Acesso aos documentos e processos relacionados.
- Navegação por campus.

Preservar a integração com a estrutura real do banco de dados.

Prever fluxogramas interativos para procedimentos institucionais, permitindo consultar documentos e orientações a partir de cada etapa.

O fluxo de acolhimento deverá ser elaborado a partir da jornada institucional efetivamente aprovada, incluindo as etapas aplicáveis de Trilha, cadastro, batismo, Termo de Compromisso e Gabinete.

Não inventar etapas nem considerar definitiva uma sequência ainda em discussão.

---

## 29. CONTROLE DE ATUALIZAÇÃO DOS PROCESSOS

Toda alteração de regra de negócio ou funcionalidade que afete um processo institucional deverá gerar alerta.

Identificar:

- Regra alterada.
- Processo afetado.
- Documento ou fluxograma relacionado.
- Versão anterior.
- Nova versão.
- Responsável pela revisão.
- Data da alteração.
- Situação da atualização.

Permitir identificar claramente se o processo:

- Está atualizado.
- Necessita revisão.
- Está em revisão.
- Foi atualizado após a alteração.

Utilizar relacionamento rastreável entre requisitos, regras de negócio, funcionalidades, documentos e processos.

Não declarar um documento atualizado automaticamente apenas porque o código foi alterado.

Registrar a revisão efetiva.

Apresentar proposta técnica de identificação de impactos, distinguindo detecção automática de impactos que dependam de análise humana.

---

## 30. PRIVACIDADE E LIBERAÇÃO DO AUTOCADASTRO

Não liberar o envio público de autocadastros antes de:

1. Disponibilizar o aviso oficial de privacidade.
2. Validar a confirmação de conta.
3. Validar a recuperação de senha.
4. Testar destinatários externos.
5. Testar segurança e prevenção de abusos.
6. Validar o tratamento de dados pessoais e de menores.
7. Compatibilizar o autocadastro com o fluxo institucional de acolhimento.
8. Receber autorização específica para publicação.

Manter distintos:

- Aviso de privacidade e tratamento de dados.
- Termo de Compromisso do Genesiano.
- Autorização ministerial de menores.
- Autorização aplicável ao uso de imagem e voz.

Não presumir aprovação jurídica dos documentos.

---

## 31. TESTES OBRIGATÓRIOS

Executar testes com contas reais de homologação e dados fictícios.

Verificar:

- Master United.
- Master local.
- Gestor United.
- Gestor local.
- Gestor multicampus.
- Operador.
- Consulta.
- Pastor Geral.
- Pastor local.
- Presbítero.
- Líder global de eixo.
- Líder local de eixo.
- Líder ministerial.
- Líder de GC.
- Genesiano.
- Responsável legal.
- Menor com acesso próprio.

Testar:

- Isolamento entre campus.
- Permissões herdadas.
- Permissões individuais.
- Permissões temporárias.
- Revogação imediata.
- Encerramento de atribuições.
- Tentativas de elevação de privilégios.
- Proteção do último Master United.
- Delegação autorizada e não autorizada.
- Confidencialidade pastoral.
- Confidencialidade financeira.
- Sessões AAL1 e AAL2.
- Acesso direto à API.
- Expiração da autenticação reforçada.
- Inatividade.
- Nova confirmação de operações críticas.
- Recuperação do autenticador.
- Entrega de notificações.
- Aprovação de autocadastro.
- Assinatura eletrônica.
- Geração e integridade de PDFs.
- Autorizações e revogações de menores.
- Transição para maioridade.
- Requisitos ministeriais.
- Implantação de GC e formação.
- Alertas de atualização de processos.
- Responsividade.

Não confiar apenas em testes visuais.

Testar efetivamente as restrições no servidor, nas políticas RLS e nas funções utilizadas.

---

## 32. PENDÊNCIAS QUE NÃO DEVEM SER RESOLVIDAS UNILATERALMENTE

Manter registradas:

- Validação jurídica do voluntariado de menores.
- Validação jurídica da representação legal e assinaturas.
- Proteção de dados nos países de atuação.
- Compatibilização do uso de imagem e voz com o termo oficial.
- Efeito do encerramento de um vínculo sobre a autorização geral.
- Autorização de menores para serviço temporário em outro campus.
- Vigência específica da dispensa do Gabinete.
- Procedimento emergencial de recuperação de todos os Masters United.
- Fluxo definitivo de acolhimento e momento do Cadastro Único.
- Aviso oficial de privacidade.
- Operações adicionais que deverão exigir nova confirmação de segundo fator.
- Controles complementares de alterações cadastrais sensíveis.

Não antecipar a modelagem detalhada de Escalas, Agenda, Tesouraria, Legacy Kids e demais módulos ainda não concluídos.

Não transformar propostas técnicas em decisões institucionais sem validação.

---

## 33. AUTORIZAÇÃO PARA HOMOLOGAÇÃO

A autorização de desenvolvimento deverá ser expressamente separada da autorização de publicação.

Antes de iniciar alterações, apresentar:

- Resultado da inspeção atual.
- Escopo de execução.
- Estruturas reutilizadas.
- Migrações previstas.
- Impactos.
- Plano de reversão.
- Dependências.
- Estratégia de homologação.
- Confirmação de custo zero.

Solicitar uma autorização consolidada para:

- Trabalhar no repositório oficial em branch de desenvolvimento.
- Realizar alterações de código.
- Executar migrações em ambiente de homologação.
- Utilizar dados fictícios.
- Criar contas de teste.
- Realizar testes funcionais e de segurança.
- Gerar uma versão de homologação.

Não executar migrações no banco de produção sem autorização específica.

Não utilizar dados pessoais reais em homologação.

Se a segregação segura da homologação não for possível no plano gratuito, apresentar alternativas antes de prosseguir.

A autorização de homologação não constitui autorização de publicação em produção.

---

## 34. ENTREGA DA HOMOLOGAÇÃO

Ao finalizar, apresentar:

1. Link de homologação.
2. Versão desenvolvida.
3. Branch e commit.
4. Relação de funcionalidades implementadas.
5. Migrações executadas.
6. Evidências dos testes.
7. Matriz de permissões validada.
8. Resultados dos testes de segurança.
9. Resultados dos testes de e-mail.
10. Pendências funcionais.
11. Pendências jurídicas.
12. Riscos residuais.
13. Plano de reversão.
14. Confirmação de custo de infraestrutura.
15. Relação dos processos institucionais afetados.

Classificar cada requisito:

- Implementado e testado.
- Implementado parcialmente.
- Não implementado.
- Bloqueado.
- Dependente de decisão.
- Dependente de validação jurídica.

---

## 35. PUBLICAÇÃO EM PRODUÇÃO

A publicação somente poderá ocorrer após:

- Conclusão da homologação.
- Apresentação das evidências.
- Resolução das pendências impeditivas.
- Validação dos procedimentos de segurança.
- Aprovação expressa do responsável pelo projeto.

Não realizar publicação automática em produção.

Não promover branch de desenvolvimento para produção sem autorização.

Não liberar autocadastro público antecipadamente.

Não aplicar migrações produtivas por consequência automática da homologação.

Solicitar autorização de publicação em uma etapa independente.

---

## 36. PRINCÍPIOS INEGOCIÁVEIS

- Sistema único.
- Cadastro Único.
- Identidade pessoal única.
- Estrutura multicampus.
- Governança institucional United.
- Segurança no servidor.
- RLS preservada.
- Confidencialidade pastoral.
- Proteção de menores.
- Histórico preservado.
- Documentos assinados íntegros.
- Interface responsiva.
- Processos institucionais atualizados.
- Custo de infraestrutura de R$ 0.

Executar com autonomia técnica dentro das decisões aprovadas, sem inventar novas regras institucionais.

Apresentar inicialmente o diagnóstico e o plano consolidado de execução para autorização de homologação.