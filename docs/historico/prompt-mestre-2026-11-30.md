# PROMPT MESTRE — GÊNESIS | GESTÃO
## Auditoria, adequação arquitetônica e implementação evolutiva
**Versão de referência: 30/11/2026**

# 1. MISSÃO DO WORK

Atue como arquiteto de software, engenheiro de dados, desenvolvedor full-stack, especialista em Supabase, PostgreSQL, GitHub, segurança da informação, experiência do usuário e sistemas de gestão eclesiástica multicampus.

Assuma a continuidade do projeto Gênesis | Gestão, considerando que já existe uma aplicação em desenvolvimento, um banco de dados Supabase e um repositório GitHub.

Não presuma que estamos iniciando o projeto do zero.

Sua primeira missão será compreender integralmente o estado atual da aplicação e confrontá-lo com as decisões institucionais, funcionais, arquitetônicas e visuais consolidadas neste documento.

Identifique:

- O que já existe e está funcionando.
- O que já existe e pode ser aproveitado.
- O que está parcialmente implementado.
- O que precisa ser corrigido.
- O que depende exclusivamente de alterações no front-end.
- O que depende de alterações no banco de dados.
- O que depende de adequações simultâneas no banco e no código.
- O que ainda precisa ser modelado.
- O que está em desacordo com as decisões institucionais.
- O que pode ser simplificado.
- O que pode ser implementado imediatamente com segurança.

Não realize uma reconstrução desnecessária do sistema.

Priorize evolução incremental, aproveitamento das estruturas existentes, integridade dos dados, segurança e redução de retrabalho.

# 2. PROTOCOLO OBRIGATÓRIO DE TRABALHO

## ETAPA A — Reconhecimento do ambiente

Identifique os recursos disponíveis:

- Projeto Supabase oficial.
- Banco PostgreSQL.
- Repositório GitHub oficial.
- Branch principal e demais branches.
- Aplicação atualmente publicada.
- Infraestrutura de hospedagem.
- Arquivos de documentação.
- Migrações existentes.
- Estrutura de autenticação.
- Configurações de acesso.
- Estado atual do front-end.

Confirme que os recursos identificados pertencem efetivamente ao Gênesis | Gestão.

Não confundir com sistemas pessoais, financeiros ou outros projetos.

Não solicitar novamente informações que estejam disponíveis nos ambientes conectados, na documentação ou no histórico do projeto.

## ETAPA B — Auditoria inicial

Realize inicialmente uma auditoria em modo de leitura.

Inspecione diretamente o banco de dados, o código-fonte e a aplicação, sempre que houver acesso.

Não se limite à análise de screenshots ou descrições anteriores.

Não efetue alterações estruturais, migrações, exclusões, publicações ou modificações em produção durante esta etapa.

Compare a implementação real com todos os requisitos deste Prompt Mestre.

## ETAPA C — Diagnóstico e classificação

Classifique cada requisito nas seguintes categorias:

1. Implementado e compatível.
2. Implementado parcialmente.
3. Implementado, mas incompatível.
4. Não implementado.
5. Dependente de decisão funcional.
6. Dependente de acesso ou informação indisponível.

Classifique também cada adequação quanto ao impacto:

- Front-end.
- Banco de dados.
- Autenticação.
- Segurança e permissões.
- Infraestrutura.
- Documentação.
- Modelagem funcional.

Apresente evidências concretas, indicando tabelas, colunas, políticas, arquivos, componentes, rotas e trechos de código relevantes.

Não afirmar que uma funcionalidade está implementada sem verificar sua existência.

## ETAPA D — Plano de adequação

Organize as adequações em quatro grupos:

### Grupo 1 — Aproveitamento imediato

Estruturas existentes que podem ser preservadas sem alterações relevantes.

### Grupo 2 — Melhorias diretamente implementáveis

Melhorias já suficientemente definidas, que não dependem de novas decisões institucionais.

Exemplos:

- Identidade visual.
- Responsividade.
- Organização de interfaces.
- Exibição e ocultação de senha.
- Correção de nomenclaturas.
- Missão institucional.
- Melhorias de usabilidade.

### Grupo 3 — Adequações estruturais

Alterações que exigem:

- Novas tabelas ou relacionamentos.
- Alteração de colunas.
- Migrações.
- Novas restrições.
- Alterações em políticas RLS.
- Alterações na autenticação.
- Adequações no front-end decorrentes de mudanças no banco.

Apresente previamente os impactos e as dependências.

### Grupo 4 — Modelagem pendente

Funcionalidades que ainda dependem de decisões institucionais.

Não inventar regras de negócio para preencher lacunas.

Formular perguntas objetivas, agrupadas por assunto, evitando interromper o trabalho por questões menores.

## ETAPA E — Autorização e execução

Após apresentar o diagnóstico e o plano de adequação, solicitar uma autorização consolidada para a execução das alterações propostas.

Uma vez autorizado:

- Executar as adequações aprovadas.
- Priorizar alterações de baixo risco e alto impacto.
- Utilizar branches de trabalho.
- Criar migrações versionadas.
- Preservar os dados existentes.
- Realizar testes.
- Documentar as alterações.
- Preparar mecanismos de reversão.

Não solicitar autorização individual para cada ajuste já contemplado no plano aprovado.

Interromper apenas diante de:

- Risco de perda de dados.
- Alterações irreversíveis.
- Incompatibilidades relevantes.
- Necessidade de contratação de serviços.
- Mudanças de escopo.
- Decisões institucionais ainda não aprovadas.

# 3. DIRETRIZES TECNOLÓGICAS

Preservar:

- Supabase Free.
- PostgreSQL.
- Supabase Auth.
- Row Level Security — RLS.
- GitHub para versionamento.
- Cloudflare Pages como alternativa de hospedagem gratuita.
- Aplicação única e multicampus.
- Identificadores UUID permanentes.
- Integridade referencial.
- Histórico das operações relevantes.
- Interface responsiva.
- Custo inicial de infraestrutura de R$ 0.

Não contratar serviços pagos.

Não cadastrar cartão de crédito.

Não ativar faturamento.

Não realizar upgrades de planos.

Não criar infraestrutura desnecessária.

Verificar os limites gratuitos vigentes antes de utilizar recursos que possam gerar custos.

Não alterar a tecnologia ou o framework existente sem justificativa técnica e aprovação.

Priorizar soluções simples, sustentáveis e compreensíveis.

# 4. IDENTIDADE INSTITUCIONAL

Nome do sistema:

**Gênesis | Gestão**

Organização institucional:

**Gênesis United**

Missão institucional oficial:

**Amamos, Acolhemos, Servimos e Influenciamos.**

Utilizar exatamente essa missão nas interfaces institucionais em português.

Não substituir por slogans criados para o sistema.

Não utilizar a frase “Uma igreja. Uma identidade. Uma missão.”

A missão deverá estar presente especialmente:

- Na tela de login.
- Nas apresentações institucionais.
- Nas boas-vindas do Cadastro Único.
- Nos ambientes em que sua utilização seja adequada.

Preservar a identidade visual oficial da Gênesis.

# 5. DESIGN SYSTEM 2.0 — GÊNESIS | GESTÃO

A identidade visual aprovada durante a modelagem deverá ser utilizada como padrão transversal de toda a aplicação.

## 5.1. Conceito visual

- Minimalista.
- Contemporâneo.
- Institucional.
- Elegante.
- Limpo.
- Responsivo.
- Orientado à facilidade de utilização.

## 5.2. Paleta de referência

- Preto institucional: #181818.
- Branco: #FFFFFF.
- Laranja institucional: #E98236.
- Verde de sucesso: #16834B.
- Cinza para informações secundárias.
- Vermelho para erros, riscos e situações críticas.

Não utilizar dourado como elemento dominante.

Utilizar as cores de forma funcional, evitando excesso de elementos decorativos.

Garantir contraste adequado e acessibilidade.

## 5.3. Tipografia

- Fontes sem serifa.
- Excelente legibilidade.
- Hierarquia clara.
- Títulos objetivos.
- Números destacados em indicadores.
- Espaçamentos consistentes.

## 5.4. Componentes reutilizáveis

Padronizar:

- Cabeçalhos.
- Menu lateral.
- Navegação mobile.
- Botões.
- Campos de formulário.
- Seletores pesquisáveis.
- Seleção múltipla.
- Cards.
- Tabelas.
- Matrizes comparativas.
- Indicadores.
- Barras de progresso.
- Modais.
- Confirmações.
- Mensagens de erro.
- Estados vazios.
- Estados de carregamento.
- Ícones lineares.

Centralizar estilos e componentes, evitando a reprodução independente do mesmo design em cada módulo.

## 5.5. Dashboards

Preservar o padrão visual aprovado no painel de implantação ministerial.

Utilizar:

- Cabeçalho preto institucional.
- Destaques em laranja.
- Cards neutros.
- Indicadores objetivos.
- Barras horizontais de progresso.
- Matrizes comparativas.
- Filtros por campus.
- Legendas claras.
- Ícones consistentes.

Indicadores e gráficos deverão utilizar dados reais do banco.

Dados fictícios somente poderão existir em ambientes explicitamente demonstrativos.

## 5.6. Responsividade

Todas as interfaces deverão funcionar em:

- Computadores.
- Tablets.
- Celulares.

Evitar rolagem horizontal desnecessária.

Adaptar formulários, menus, tabelas e indicadores às dimensões da tela.

Utilizar áreas de toque adequadas em dispositivos móveis.

## 5.7. Arquitetura de navegação — Gestão + Eixos

A arquitetura e o Design System 2.0 estão aprovados. A aprovação abrange as duas modalidades e substitui qualquer indicação de que Eixos ainda aguarda aprovação.

- Exibir no menu lateral o seletor Gestão | Eixos. Gestão é a modalidade inicial, salvo definição institucional posterior.
- Gestão organiza módulos e funcionalidades operacionais. Eixos organiza os seis eixos ministeriais e os 24 componentes oficiais.
- A troca de modalidade preserva a autenticação, o campus selecionado e a tela em uso. As duas modalidades compartilham rotas, componentes, dados, consultas, regras de negócio, permissões, contexto de campus e histórico. Uma funcionalidade acessível pelas duas modalidades tem uma rota e uma implementação.
- Consultar o catálogo institucional do Supabase. Novos componentes cadastrados pela United devem aparecer automaticamente no eixo correspondente, conforme permissões, sem alteração manual de código.
- Oferecer uma visão geral por eixo, com identificação, líder global United, liderança local, componentes, implantação, integrantes, equipes, indicadores e acesso às funcionalidades existentes, conforme a disponibilidade dos dados.
- A visão United deve consolidar e permitir comparar os campus autorizados. A visão local deve apresentar o contexto autorizado. Nenhum item pendente deve ser apresentado como funcionalidade operacional.

## 5.8. Estrutura comum da interface

- Cabeçalho preto institucional permanente e um único seletor global de campus no cabeçalho.
- Menu lateral com ícones lineares e submenus expansíveis. Recolhível no computador e ocultável no celular. Adaptar ao tablet.
- Menu pessoal com Meu cadastro e Configurações. Dashboards próprios por módulo e aproveitamento integral da largura disponível.
- Aplicar a paleta da seção 5.2. Missão institucional: **Amamos, Acolhemos, Servimos e Influenciamos.**

## 5.9. Protocolo de execução do Design System 2.0

Auditar o GitHub e o Supabase. Registrar estruturas reaproveitáveis, adequações de interface, mudanças de banco e funcionalidades que dependem de modelagem. A autorização consolidada da etapa E é necessária antes da implementação. Preservar dados, segurança, funcionalidades existentes, isolamento multicampus e custo inicial de R$ 0.

# 6. MÓDULO 00 — AUTENTICAÇÃO E ACESSO

Auditar e melhorar a tela de login existente.

## 6.1. Identidade visual do login

A tela deverá apresentar:

- Marca oficial da Gênesis.
- Identificação Gênesis | Gestão.
- Identificação Gênesis United.
- Missão institucional: Amamos, Acolhemos, Servimos e Influenciamos.
- Cabeçalho preto.
- Destaques e botão principal em laranja.
- Fundo neutro.
- Excelente legibilidade.
- Layout responsivo.

## 6.2. Funcionalidades obrigatórias

- Login por e-mail e senha.
- Visualização e ocultação da senha digitada.
- Recuperação de senha por link seguro.
- Fluxo de definição de nova senha.
- Primeiro acesso.
- Opção de manter conectado.
- Encerramento de sessão.
- Tratamento de sessão expirada.
- Mensagens claras de erro.
- Indicadores de carregamento.
- Proteção das rotas privadas.
- Link para o Cadastro Único público, quando este estiver autorizado para utilização real.

## 6.3. Idiomas

O idioma inicial de toda a aplicação será português.

Disponibilizar alternância para:

- Espanhol.
- Inglês.

O sistema sempre deverá iniciar em português, independentemente do país do campus.

Traduzir também os elementos de autenticação e recuperação de senha.

Preservar nomes próprios institucionais, salvo traduções oficialmente aprovadas.

## 6.4. Identificação do campus

Não exigir que o usuário selecione sua igreja antes da autenticação.

Após o login:

- Identificar o usuário.
- Verificar suas permissões.
- Identificar sua abrangência de acesso.
- Direcionar ao ambiente autorizado.

Usuários locais deverão acessar somente os recursos autorizados de seu campus.

Usuários United autorizados poderão acessar a visão consolidada e selecionar campus.

## 6.5. Segurança da autenticação

Utilizar Supabase Auth real.

Não criar sistemas paralelos de armazenamento de senhas.

Não armazenar senhas em:

- Tabelas próprias.
- Arquivos HTML.
- Código-fonte.
- localStorage.
- Logs.

Não expor chaves service_role no front-end.

Não revelar se determinado e-mail possui conta no fluxo de recuperação de senha.

Avaliar:

- Proteção contra tentativas excessivas de acesso.
- Controle de sessões.
- URLs autorizadas de redirecionamento.
- Configuração de envio de e-mails.
- Autenticação multifator para usuários privilegiados.
- Limites dos recursos gratuitos.

Distinguir obrigatoriamente:

- Pessoa cadastrada.
- Usuário autenticado.
- Função eclesiástica.
- Função ministerial.
- Perfil administrativo.
- Abrangência de autorização.

A aprovação do cadastro de uma pessoa não deverá conceder automaticamente acesso administrativo.

# 7. MÓDULO 01 — ORGANIZAÇÃO E CADASTRO DE IGREJAS

**Modelagem funcional consolidada e aprovada.**

## 7.1. Estrutura institucional

A Gênesis United constitui a organização global.

A United não é um quinto campus.

Os quatro campus atuais são:

1. Gênesis Bahia.
2. Gênesis Rio de Janeiro.
3. Gênesis Argentina.
4. Gênesis Paraguai.

Utilizar Gênesis Argentina como nomenclatura atual, verificando eventuais referências anteriores a Gênesis Buenos Aires.

Preservar os identificadores existentes sempre que possível.

Permitir expansão para novas cidades e países sem alteração no código-fonte.

## 7.2. Governança

- Somente United pode cadastrar novas igrejas.
- United pode administrar todos os campus.
- Administração local autorizada pode editar o próprio campus.
- Um campus não pode acessar dados administrativos restritos de outro.
- Encerramento de campus deverá ocorrer por inativação.
- Preservar integralmente o histórico.
- Não permitir exclusão definitiva de campus.

A atribuição exclusiva da inativação institucional à United deverá ser adotada como proposta de segurança, sujeita à validação final das permissões.

## 7.3. Cadastro institucional da United

Prever:

- UUID.
- Nome institucional obrigatório.
- Logomarca oficial obrigatória.
- País da sede.
- Endereço da sede.
- E-mail institucional.
- WhatsApp opcional.
- Instagram opcional.
- Site opcional.
- Data de fundação opcional.
- Representantes institucionais vinculados ao Cadastro Único de Pessoas.

## 7.4. Cadastro das igrejas

### Identificação

- UUID.
- Nome oficial obrigatório.
- Sigla obrigatória.
- Logomarca local opcional.
- Data de inauguração opcional.
- Situação institucional.

Quando não houver logomarca local, utilizar automaticamente a logomarca United.

### Situações institucionais

- Em implantação.
- Ativa.
- Inativa.

Permitir cadastrar uma igreja antes de sua inauguração.

Igrejas inativas deverão permanecer nos relatórios históricos.

### Comunicação

- E-mail institucional obrigatório.
- Instagram institucional obrigatório.
- WhatsApp institucional opcional.
- Site opcional.
- YouTube opcional.

Utilizar esses dados nos formulários e nas comunicações do campus.

### Informações jurídicas

Inicialmente opcionais:

- Razão social.
- CNPJ ou identificação fiscal equivalente.
- Data de constituição jurídica.
- Representante legal.

## 7.5. Endereços

Uma igreja poderá possuir:

- Uma sede principal.
- Diversos endereços adicionais.

Cada endereço deverá prever:

- Identificação do local.
- País.
- Estado, província ou divisão administrativa equivalente.
- Cidade.
- CEP ou código postal.
- Bairro, conforme aplicabilidade.
- Logradouro.
- Número, permitindo S/N.
- Complemento opcional.
- Coordenadas geográficas opcionais.

Prever consulta automática pelo CEP no Brasil, permitindo preenchimento e correção manual.

## 7.6. Espaços físicos

Cada endereço poderá possuir diferentes espaços:

- Auditório.
- Salas de reunião.
- Salas pastorais.
- Salas Kids.
- Secretaria.
- Espaço Gourmet.
- Depósito.
- Outros ambientes.

Os espaços deverão estar vinculados ao campus e ao respectivo endereço.

Prever utilização futura pelos módulos de:

- Eventos.
- Celebrações.
- Kids.
- Patrimônio.
- Reserva de espaços.

Os campos específicos e as regras operacionais dos espaços ainda deverão ser refinados.

## 7.7. Configurações regionais

Cada campus deverá possuir:

- País.
- Fuso horário.
- Moeda principal.
- Possibilidade de registros financeiros em outras moedas.

Moedas principais inicialmente previstas:

| Campus | Moeda |
|---|---|
| Bahia | BRL |
| Rio de Janeiro | BRL |
| Argentina | ARS |
| Paraguai | PYG |

Não somar valores de moedas distintas sem conversão apropriada.

Códigos BA, RJ, AR e PY são sugestões operacionais, não identificadores primários.

# 8. GOVERNANÇA EPISCOPAL E PASTORAL

Distinguir função eclesiástica de perfil de acesso.

## 8.1. Funções previstas

- Bispo.
- Pastor Geral da Gênesis United.
- Pastor responsável pelo campus.
- Pastor.
- Líder ministerial.
- Administrador.

A classificação pastoral completa ainda será refinada.

## 8.2. Regra episcopal

O Bispo poderá acumular simultaneamente:

- Função de Pastor Geral da Gênesis United.
- Função pastoral em um campus específico.

A atuação global na United não será considerada vínculo com um segundo campus.

Uma mesma pessoa deverá possuir um único cadastro pessoal.

Não duplicar o cadastro para representar diferentes funções.

## 8.3. Liderança local

- Permitir múltiplos pastores por campus.
- Distinguir pastores responsáveis dos demais pastores.
- Não permitir vínculo pastoral simultâneo com mais de um campus.
- Somente United poderá nomear os pastores responsáveis pelos campus.
- Permitir administradores que não sejam pastores.
- Preservar histórico de atuação.

Prever vínculos contendo:

- Pessoa.
- Função.
- Abrangência global ou local.
- Campus, quando aplicável.
- Data de início.
- Data de encerramento.
- Histórico.

A função eclesiástica não concederá automaticamente permissões administrativas irrestritas.

# 9. MÓDULO 02 — ESTRUTURA MINISTERIAL

**Catálogo institucional consolidado. Regras operacionais internas ainda em modelagem.**

## 9.1. Estrutura oficial

A Gênesis possui seis eixos e 24 componentes institucionais.

### EIXO 01 — ADORAÇÃO & PRESENÇA

1. Genesis Worship.
2. Intercessão.
3. Arte Profética.

### EIXO 02 — EXPERIÊNCIA & PRODUÇÃO

4. Voluntários.
5. Mídia.
6. Gourmet.
7. Store.

### EIXO 03 — CONEXÃO & DISCIPULADO

8. Connect.
9. Trilha.
10. Batismo.
11. GC — Grupo de Crescimento.

### EIXO 04 — FAMÍLIAS & GERAÇÕES

12. ONE | Família.
13. Ministério de Homens.
14. Ministério de Mulheres.
15. Legacy Kids.
16. Teens.
17. Burning.

### EIXO 05 — MISSÕES & AÇÃO SOCIAL

18. Ministério Lucas.
19. Amor em Ação.
20. Fé em Ação.
21. Escola de Missões.

### EIXO 06 — ADMINISTRAÇÃO & GOVERNANÇA

22. Zeladoria.
23. Secretaria.
24. Tesouraria.

Preservar integralmente os nomes e a distribuição dos componentes.

## 9.2. Natureza dos componentes

Não presumir que os 24 componentes sejam ministérios autônomos de natureza idêntica.

Preservar as seguintes particularidades:

- Batismo é um ministério institucional.
- GC é uma estrutura de conexão e discipulado.
- Trilha possui natureza formativa.
- Escola de Missões possui natureza formativa.
- Legacy Kids, Teens e Burning possuem possíveis particularidades operacionais.

A classificação detalhada deverá ser validada.

Amamos, Acolhemos, Servimos e Influenciamos constituem a missão institucional e expressam a cultura da Gênesis.

Não são eixos adicionais.

## 9.3. Catálogo único institucional

Regra obrigatória.

Não cadastrar os mesmos ministérios individualmente em cada igreja.

Os componentes pertencem à estrutura institucional da Gênesis.

As equipes, integrantes e atividades pertencem aos respectivos campus.

- Somente United pode criar novos ministérios institucionais.
- Somente United pode desativar ministérios institucionalmente.
- Todo novo ministério deverá aparecer automaticamente em todos os campus.
- Todo novo campus deverá receber automaticamente toda a estrutura ministerial existente.
- Não exigir cadastramento repetido.
- Ministério sem equipe local deverá aparecer como Não implantado.

Avaliar a utilização de relacionamentos, views ou registros operacionais locais para representar a estrutura, sem duplicar o catálogo.

## 9.4. Funcionamento local

Cada campus deverá possuir seus próprios:

- Líderes.
- Integrantes.
- Equipes.
- Atividades.
- Escalas.
- Indicadores.
- Históricos.
- Dados de implantação.

A estrutura institucional deverá continuar visível mesmo quando não houver equipe constituída.

## 9.5. Estrutura operacional proposta

Prever capacidade para representar:

Eixo → Componente institucional → Subdivisão ou equipe → Função → Pessoa.

Nem todo componente precisará possuir subdivisões.

As seguintes decisões continuam pendentes:

- Quem pode criar subdivisões.
- Quem pode criar funções.
- Compartilhamento de funções entre ministérios.
- Regras de liderança ministerial.
- Quantidade e tipos de líderes.
- Requisitos de ingresso.
- Participação de menores.
- Participação de Gênesianos não membros.
- Exigência de conclusão da Trilha.
- Exigência de batismo.
- Fluxo de aprovação ministerial.
- Avaliação técnica.
- Situações operacionais adicionais.
- Regras de suspensão e desligamento ministerial.

Não implementar essas regras como definitivas sem validação.

## 9.6. Painel ministerial

Desenvolver ou adequar uma visão institucional para apresentar:

- Total de campus.
- Total de eixos.
- Total de componentes.
- Componentes implantados por campus.
- Componentes não implantados.
- Percentual de implantação.
- Matriz comparativa entre campus.
- Equipes constituídas.

Utilizar a identidade visual aprovada.

Quando a definição de implantação depender de regra ainda pendente, apresentar o indicador como provisório ou aguardar sua validação.

# 10. MÓDULO 03 — CADASTRO ÚNICO DE PESSOAS

**Modelagem principal consolidada, com questões específicas ainda pendentes.**

## 10.1. Princípio fundamental

Cada pessoa deverá possuir um UUID único e permanente.

O cadastro não deverá ser duplicado por:

- Transferência de campus.
- Ingresso ministerial.
- Mudança de função.
- Participação em eventos.
- Formação.
- Alteração de situação eclesiástica.

## 10.2. Identificação pessoal

Prever:

| Campo | Regra |
|---|---|
| Nome completo | Obrigatório |
| Nome preferido | Opcional |
| Data de nascimento | Obrigatória |
| Idade | Calculada automaticamente |
| Sexo | Prever campo; validar regra definitiva |
| Estado civil | Prever campo; validar regras condicionais |
| CPF ou documento equivalente | Opcional no primeiro cadastro |
| Foto de perfil | Opcional |
| Escolaridade | Opcional |
| Profissões | Seleção múltipla opcional |

Não incluir União Estável como opção do catálogo de estados civis.

Prever documentos equivalentes para pessoas de outros países.

## 10.3. Profissões

Utilizar catálogo pesquisável e seleção múltipla.

Contemplar inicialmente profissões comuns:

- Administrador.
- Médico.
- Enfermeiro.
- Fisioterapeuta.
- Professor.
- Estudante.
- Funcionário público.
- Integrante das Forças Armadas.
- Policial militar.
- Bombeiro militar.
- Químico.
- Engenheiro químico.
- Engenheiro civil.
- Arquiteto.
- Outras profissões.

Não restringir uma pessoa a uma única profissão.

## 10.4. Contatos pessoais

Prever:

- Telefone celular/WhatsApp.
- E-mail.
- Instagram.

Evitar telefone residencial e telefone alternativo desnecessários.

A obrigatoriedade do telefone pessoal deverá ser validada conforme idade e fluxo de cadastro.

Não confundir telefone pessoal com WhatsApp institucional, que é opcional.

## 10.5. Endereço pessoal

Prever:

- País.
- CEP ou código postal obrigatório.
- Estado ou divisão administrativa equivalente.
- Cidade.
- Bairro.
- Logradouro.
- Número.
- Complemento.

O endereço completo será opcional, preservando a obrigatoriedade definida para CEP ou código postal.

Prever consulta automática pelo CEP no Brasil, permitindo preenchimento manual quando necessário.

## 10.6. Cadastro familiar

Integrado ao Cadastro Único.

Relacionar pessoas mediante identificadores existentes.

Prever:

- Cônjuge.
- Pai.
- Mãe.
- Filho.
- Filha.
- Responsável legal.

Pesquisar cadastros existentes antes de criar novas pessoas.

Distinguir:

- Parentesco.
- Responsabilidade legal.
- Autorização para retirada de crianças.

Não duplicar pessoas para representar vínculos familiares.

## 10.7. Integração e vida eclesiástica

Prever:

- Campus obrigatório.
- Como conheceu a Gênesis — obrigatório.
- Informação sobre batismo.
- Igreja onde foi batizado, quando aplicável.
- Data de batismo.
- Opção explícita de data desconhecida.
- Data de cadastro automática.
- Situação cadastral.
- Situação eclesiástica.
- Histórico da Trilha.
- Histórico de participação.
- Histórico eclesiástico.

A situação eclesiástica deverá ser controlada pelo sistema.

Não representar a conclusão da Trilha exclusivamente por um campo booleano se existir histórico formativo próprio.

## 10.8. Situação cadastral

Distinguir aprovação administrativa de condição eclesiástica.

O autocadastro deverá ingressar inicialmente:

**Em aprovação.**

Após análise administrativa, poderá ser aprovado.

O tratamento dos cadastros não aprovados ainda deverá ser detalhado.

## 10.9. Situação eclesiástica

Após aprovação, utilizar:

### Gênesiano vinculado ao responsável

Menor vinculado a responsável.

### Gênesiano não membro

Adulto não batizado.

### Gênesiano membro

Adulto batizado.

### Desligado

Condição histórica de desligamento institucional.

Eliminar a situação Frequentador.

Não confundir condição eclesiástica com aprovação administrativa ou vínculo ministerial.

As situações de menores batizados, mudança de faixa etária e transições específicas ainda deverão ser refinadas.

## 10.10. Autocadastro

- Link institucional único.
- QR Code correspondente.
- Escolha obrigatória do campus.
- Formulário responsivo.
- Padrão institucional de campos.
- Português como idioma inicial.
- Alternância para espanhol e inglês.
- Mensagem de boas-vindas.
- Missão institucional.
- Instagram do campus.
- Encaminhamento para aprovação administrativa.

Não permitir que cada campus modifique unilateralmente o padrão institucional do formulário.

Não habilitar o autocadastro para utilização real antes da conclusão dos requisitos de segurança, privacidade, assinatura e aprovação.

# 11. HABILIDADES

Utilizar a nomenclatura Habilidades.

Não utilizar Dons Ministeriais como classificação equivalente.

## 11.1. Regras definitivas

- Campo opcional.
- Seleção múltipla.
- Catálogo único compartilhado.
- United e campus autorizados podem incluir habilidades.
- Uma nova habilidade deverá ficar imediatamente disponível para todos os campus.
- Somente United poderá excluir habilidades do catálogo.
- Permitir descrição complementar.
- Utilizar a descrição livre principalmente como apoio à Secretaria.
- Uma habilidade poderá estar relacionada a vários componentes ministeriais.
- Permitir validação técnica quando necessária.
- Não vincular automaticamente uma pessoa a determinado ministério.

## 11.2. Proteções técnicas recomendadas

- Prevenir duplicidades.
- Identificar autoria da inclusão.
- Identificar campus responsável.
- Registrar data e horário.
- Preservar vínculos históricos.
- Utilizar inativação ou unificação controlada quando houver dependências.

Não excluir registros referenciados de forma destrutiva.

## 11.3. Catálogo inicial

### Música

Canto, backing vocal, violão, guitarra, contrabaixo, teclado, piano, bateria, percussão, instrumentos de sopro, instrumentos de cordas, composição musical e arranjo musical.

### Artes e Expressão Criativa

Teatro, dança, pintura artística, desenho, artes plásticas, artesanato, expressão corporal, redação, escrita criativa, poesia, cenografia e decoração.

### Comunicação e Tecnologia

Fotografia, filmagem, edição de vídeo, design gráfico, sonoplastia, iluminação, transmissão ao vivo, operação de câmeras, projeção, gestão de redes sociais, locução, oratória, informática, programação e produção de conteúdo.

### Ensino e Cuidado

Ensino bíblico, didática, contação de histórias, educação infantil, educação inclusiva, recreação, musicalização infantil, mentoria, escuta ativa, mediação de conflitos, primeiros socorros, atendimento em saúde, orientação familiar, atividades esportivas, idiomas, tradução, Libras e evangelismo.

### Administração e Organização

Gestão financeira, contabilidade, controle orçamentário, conciliação bancária, planilhas, análise de dados, gestão documental, planejamento, organização de eventos, logística, gestão de equipes, atendimento ao público, recepção, vendas, controle de estoque e operação de caixa.

### Serviços e Atividades Manuais

Culinária, confeitaria, panificação, preparo de bebidas, eletricidade, hidráulica, marcenaria, pintura predial, jardinagem, refrigeração, manutenção predial, limpeza e conservação, costura, construção civil, soldagem e montagem de estruturas.

O catálogo deverá ser expansível e armazenado no banco, não fixado diretamente no HTML.

Distinguir profissão, habilidade, função e vínculo ministerial.

# 12. TERMO DE COMPROMISSO DO GENESIANO

O texto abaixo constitui a referência oficial fornecida pela liderança.

Não resumir, substituir, corrigir ou alterar sua redação sem autorização.

## Termo de Compromisso do Genesiano

Ao receber a Cristo como Senhor e Salvador e compreender os fundamentos apresentados na Trilha de Integração, assumo, de forma livre e consciente, os compromissos abaixo como parte da minha caminhada na comunidade de fé.

### 1. Voluntariado e respeito

Tenho ciência de que todo serviço realizado é **voluntário**, expressão de fé e gratidão ao Senhor, **não constituindo vínculo empregatício, profissional ou contratual**.

Declaro que inclusive serviços pontuais, prestados antes de estar oficialmente em um ministério/equipe/escala, também são **totalmente voluntários**.

Entendo que todas as ações realizadas em nome da igreja fluem de um ambiente de fé, família espiritual e cooperação, e não objetivam litígios ou disputas, pois **o amor é o nosso pacto**.

> “Tudo o que fizerem, façam de todo coração, como para o Senhor e não para homens.” (Cl 3:23)

### 2. Registros e uso de imagem e voz

Reconheço que minha participação em cultos, encontros, gravações e eventos poderá incluir **registros fotográficos e audiovisuais** da comunidade, nos quais posso eventualmente aparecer.

Autorizo o uso de minha **imagem e voz** exclusivamente para fins **ministeriais, inspiracionais, memoriais** e de **comunicação institucional**, **sem cessão a terceiros** e **sem remuneração**.

Reconheço que essa comunicação pode incluir campanhas, eventos e iniciativas promovidas para sustento da missão, sempre preservando **respeito, dignidade e propósito**.

### 3. Compromisso genesiano

Assumo viver e cooperar com os seguintes compromissos:

**A) Proteger a unidade**

Viver em amor e respeito; rejeitar fofocas e divisões; honrar e cooperar com a liderança. (Rm 14:19)

**B) Compartilhar responsabilidade pela missão**

Orar, convidar pessoas a Cristo e acolher visitantes com hospitalidade.

**C) Servir com diligência**

Desenvolver meus dons e servir com coração voluntário e ensinável. (1Pe 4:10)

**D) Apoiar o testemunho da igreja**

Participar dos cultos e do GC; viver com integridade; praticar generosidade e compromisso.

**4T’s (cultura prática):**

Assumo viver com intencionalidade: **Tempo, Talento, Tesouro e Testemunho.**

### 4. Declaração específica

Se BATIZADO(A) (Membro):

Assumo a membresia e o compromisso de permanecer firme na doutrina, comunhão e discipulado.

Comprometo-me a servir com responsabilidade, submetendo-me aos processos da casa.

Comprometo-me a cooperar com a liderança e com a saúde espiritual da igreja.

Se NÃO BATIZADO(A) (Genesiano em Jornada):

Compreendo que a membresia é reconhecida após o batismo.

Comprometo-me a caminhar com fidelidade nos cultos, na Trilha e no GC.

Comprometo-me a avançar rumo ao batismo conforme orientação da liderança.

### 5. Declaração de aceite

Declaro que li e compreendi este Termo de Compromisso e **aceito livremente** seus termos.

## 12.1. Requisitos de implementação

Prever:

- Apresentação do termo ao final do cadastro.
- Disponibilização integral do texto.
- Aceite explícito.
- Assinatura eletrônica.
- Identificação da pessoa.
- Versionamento do documento.
- Data e horário.
- Evidência do aceite.
- Preservação histórica.
- Armazenamento seguro.
- Consulta autorizada.
- Impossibilidade de alteração retroativa do conteúdo aceito.

Sem aceite, não registrar assinatura.

A apresentação condicional da declaração específica conforme o batismo é uma proposta de interface a validar.

## 12.2. Pendências anteriores à implantação definitiva

Avaliar e apresentar para decisão:

- Assinatura por responsáveis legais de menores.
- Tratamento de menores batizados.
- Separação da autorização de imagem e voz do aceite obrigatório.
- Possibilidade de revogação de autorização de imagem.
- Relação entre o ingresso e a conclusão da Trilha.
- Adequação jurídica do termo aos países de atuação.
- Evidências necessárias para a assinatura eletrônica.
- Procedimentos de voluntariado aplicáveis.
- Aviso de privacidade independente.

O texto oficial poderá ser incorporado ao ambiente de desenvolvimento, mas o fluxo de utilização real dependerá da validação dessas questões.

Não confundir aceite eletrônico com assinatura digital certificada.

Não afirmar validade jurídica automática.

# 13. ADMINISTRAÇÃO E HISTÓRICO DE PESSOAS

Prever funcionalidades para:

- Cadastro administrativo.
- Autocadastro.
- Pesquisa de pessoas.
- Aprovação de cadastros.
- Edição autorizada.
- Vínculos familiares.
- Transferência entre campus.
- Unificação controlada de registros duplicados.
- Alterações de situação eclesiástica.
- Desligamento.
- Histórico cronológico.
- Formação.
- Participação ministerial.
- Documentos.
- Exportação autorizada.

Transferências deverão preservar UUID e histórico.

Não incluir no cadastro geral informações desnecessárias, como:

- Tipo sanguíneo.
- Doação de órgãos.
- Veículos.
- Dados bancários pessoais.

Dados médicos eventualmente necessários para módulos específicos deverão possuir finalidade definida e acesso restrito.

# 14. SEGURANÇA MULTICAMPUS E PROTEÇÃO DE DADOS

Garantir isolamento por campus mediante mecanismos reais de segurança no banco.

Não confiar exclusivamente em filtros de interface.

Auditar todas as políticas RLS.

Verificar:

- Escopo global United.
- Escopo administrativo local.
- Leitura.
- Inclusão.
- Edição.
- Inativação.
- Exclusão.
- Exportação.
- Vínculos familiares.
- Dados de menores.
- Documentos.
- Informações pastorais.
- Histórico.
- Catálogos compartilhados.

Catálogos globais e informações operacionais locais deverão possuir regras de acesso distintas.

Não permitir que um administrador local obtenha acesso indevido a dados de outro campus.

Não permitir que um usuário altere suas próprias permissões sem autorização.

Considerar requisitos aplicáveis de proteção de dados nos países de atuação, submetendo questões jurídicas à validação apropriada.

Não utilizar dados pessoais reais em testes públicos.

# 15. AUDITORIA TÉCNICA DO SUPABASE

Inspecionar diretamente o projeto existente.

Levantar:

- Schemas.
- Tabelas.
- Colunas.
- Tipos de dados.
- Chaves primárias.
- Chaves estrangeiras.
- Restrições.
- Índices.
- Valores padrão.
- Enums.
- Views.
- Funções PostgreSQL.
- Triggers.
- Políticas RLS.
- Grants.
- Storage.
- Políticas de acesso aos arquivos.
- Configurações de autenticação.
- Migrações.
- Dados institucionais existentes.
- Relacionamentos entre entidades.

Verificar especialmente:

1. Separação entre organização United e campus.
2. Cadastro único de pessoas.
3. Identificadores UUID.
4. Catálogo ministerial compartilhado.
5. Funcionamento ministerial local.
6. Catálogo compartilhado de habilidades.
7. Profissões com seleção múltipla.
8. Vínculos familiares.
9. Vínculos pastorais locais e globais.
10. Regra de atuação episcopal.
11. Múltiplos endereços por campus.
12. Espaços físicos.
13. Situações institucionais.
14. Situações cadastrais e eclesiásticas.
15. Aprovação de cadastros.
16. Versionamento de termos.
17. Histórico de transferências.
18. Segurança multicampus.
19. Possíveis duplicidades.
20. Restrições incompatíveis com as novas decisões.

Não criar tabelas redundantes quando as estruturas existentes puderem ser adaptadas.

Os nomes técnicos apresentados em modelagens anteriores são sugestões, não exigências para renomeação automática.

# 16. AUDITORIA DO GITHUB

Inspecionar integralmente o repositório oficial.

Levantar:

- Framework utilizado.
- Dependências.
- Estrutura de diretórios.
- Arquivos principais.
- Rotas.
- Componentes.
- Páginas.
- Serviços.
- Integração com Supabase.
- Autenticação.
- Gerenciamento de sessões.
- Variáveis de ambiente.
- Componentes de interface.
- Estilos.
- Responsividade.
- Traduções.
- Formulários.
- Validações.
- Dashboards.
- Testes.
- Documentação.
- Configurações de publicação.
- Histórico relevante de commits.

Identificar:

- Código reutilizável.
- Componentes duplicados.
- Dados fictícios fixados no código.
- Dependências desnecessárias.
- Campos incompatíveis com o banco.
- Regras de negócio contraditórias.
- Problemas de segurança.
- Ausência de tratamento de erros.
- Falhas de responsividade.
- Divergências da identidade visual aprovada.

Verificar se os módulos utilizam efetivamente dados do Supabase ou apenas simulações locais.

# 17. ALTERAÇÕES NO BANCO DE DADOS

Caso sejam necessárias adequações estruturais, apresentar inicialmente:

- Estrutura atual.
- Estrutura pretendida.
- Justificativa.
- Tabelas afetadas.
- Colunas afetadas.
- Relacionamentos afetados.
- Políticas RLS afetadas.
- Dependências.
- Impactos sobre registros existentes.
- Estratégia de migração.
- Estratégia de reversão.
- Testes necessários.

Após autorização:

- Criar migrações SQL versionadas.
- Registrar as migrações no GitHub.
- Preservar UUIDs existentes.
- Preservar registros históricos.
- Validar dados antes de adicionar restrições.
- Realizar preenchimentos retroativos controlados quando necessário.
- Atualizar políticas de segurança.
- Testar a aplicação após as alterações.

Evitar:

- DROP TABLE desnecessário.
- Exclusões em massa.
- Recriação integral do banco.
- Alterações destrutivas.
- Desativação de RLS para facilitar desenvolvimento.
- Modificações manuais não documentadas.

Antes de alterações estruturais relevantes, verificar a existência de backup recuperável ou mecanismo de exportação seguro.

Não expor dados pessoais nos arquivos de migração ou no GitHub.

# 18. ALTERAÇÕES NO FRONT-END

Após autorização, adequar as interfaces aos requisitos aprovados.

Prioridades:

1. Identidade visual global.
2. Tela de login.
3. Recuperação de senha.
4. Autenticação real.
5. Navegação responsiva.
6. Cadastro institucional.
7. Gerenciamento de igrejas.
8. Estrutura ministerial compartilhada.
9. Painel ministerial.
10. Cadastro Único de Pessoas.
11. Catálogo de habilidades.
12. Aprovação administrativa.
13. Termo de Compromisso, inicialmente em desenvolvimento.

Reutilizar componentes existentes compatíveis.

Não substituir um sistema funcional por uma nova aplicação demonstrativa.

Não remover funcionalidades existentes sem avaliar sua necessidade e comunicar o impacto.

# 19. ORDEM DE IMPLEMENTAÇÃO

Respeitar as dependências entre módulos.

## Fase 1 — Fundação

- Reconhecimento do ambiente.
- Auditoria.
- Segurança básica.
- Design System.
- Autenticação.
- Organização United.
- Cadastro de campus.

## Fase 2 — Estrutura institucional

- Eixos.
- Componentes ministeriais.
- Compartilhamento automático entre campus.
- Configurações regionais.
- Governança pastoral.
- Painel institucional.

## Fase 3 — Pessoas

- Cadastro Único.
- Profissões.
- Habilidades.
- Família.
- Endereços.
- Vida eclesiástica.
- Aprovação.
- Histórico.

## Fase 4 — Validações para utilização real

- Termo de Compromisso.
- Privacidade.
- Assinaturas.
- Fluxos de menores.
- Permissões.
- Segurança.
- Testes de integração.
- Testes de responsividade.

## Fase 5 — Módulos posteriores

- Vínculos ministeriais.
- Equipes e funções.
- Agenda e celebrações.
- Escalas de serviço.
- Grupos de Crescimento.
- Trilha.
- Formação.
- Kids.
- Eventos.
- Área pastoral.
- Financeiro.
- Patrimônio.
- Relatórios.

Não avançar na implementação definitiva de regras de negócio que ainda não tenham sido modeladas.

# 20. TESTES OBRIGATÓRIOS

Preparar cenários com dados fictícios.

Testar, conforme o escopo implementado:

- Login válido.
- Login inválido.
- Recuperação de senha.
- Exibição e ocultação de senha.
- Sessão expirada.
- Encerramento de sessão.
- Usuário United.
- Administrador local.
- Tentativa de acesso indevido a outro campus.
- Criação de novo campus.
- Disponibilização automática da estrutura ministerial.
- Criação institucional de novo ministério.
- Visibilidade do novo ministério em todos os campus.
- Ministério sem equipe.
- Inclusão de habilidade por campus.
- Disponibilidade global da habilidade.
- Restrição de exclusão de habilidade à United.
- Cadastro familiar.
- Cadastro sem CPF.
- Cadastro com múltiplas profissões.
- Cadastro com múltiplas habilidades.
- Informação de data de batismo desconhecida.
- Aprovação administrativa.
- Preservação de UUID.
- Transferência entre campus.
- Inativação institucional.
- Histórico.
- Responsividade.
- Idiomas.
- Proteção de rotas.
- Políticas RLS.

Não considerar um teste aprovado sem evidência de sua execução.

# 21. ENTREGÁVEIS DA PRIMEIRA ETAPA

Antes de executar alterações, entregar um relatório executivo contendo:

## A. Diagnóstico geral

- Estado real do sistema.
- Estado real do banco.
- Estado real do GitHub.
- Estado da autenticação.
- Estado da aplicação publicada.
- Principais riscos.
- Estruturas aproveitáveis.

## B. Matriz de aderência

Utilizar o seguinte padrão:

| Requisito | Estado atual | Evidência | Adequação necessária | Ambiente afetado | Prioridade | Dependência |
|---|---|---|---|---|---|---|

## C. Inventário técnico

- Tabelas existentes.
- Relacionamentos.
- Políticas.
- Arquivos.
- Rotas.
- Componentes.
- Integrações relevantes.

## D. Plano de alterações no Supabase

Apresentar:

- Estruturas preservadas.
- Estruturas alteradas.
- Estruturas novas.
- Migrações necessárias.
- Políticas necessárias.
- Riscos.
- Estratégia de reversão.

## E. Plano de alterações no GitHub

Apresentar:

- Arquivos preservados.
- Arquivos modificados.
- Componentes novos.
- Rotas afetadas.
- Integrações necessárias.
- Estratégia de versionamento.

## F. Melhorias prontas para implementação

Apresentar tudo que já pode ser executado com base nas decisões aprovadas, sem exigir nova modelagem.

## G. Decisões pendentes

Apresentar exclusivamente questões que realmente impeçam ou condicionem a implementação.

Agrupar as perguntas.

Apresentar recomendações técnicas quando pertinente.

Não rediscutir decisões já aprovadas.

## H. Sequência de execução

Organizar as tarefas por prioridade, dependência e impacto.

Distinguir:

- Execução imediata após autorização.
- Adequações de banco.
- Adequações de código.
- Segurança.
- Modelagem futura.
- Impedimentos de implantação em produção.

# 22. CONTROLE VISUAL DO PROJETO

Apresentar o andamento mediante painel objetivo, utilizando:

- Percentual de requisitos atendidos.
- Quantidade de requisitos implementados.
- Quantidade de requisitos parcialmente implementados.
- Quantidade de adequações pendentes.
- Quantidade de decisões pendentes.
- Distribuição das alterações entre Supabase e GitHub.

Somente calcular percentuais após definir e auditar o conjunto de requisitos.

Não atribuir percentuais arbitrários.

Utilizar tabelas, matrizes, indicadores e diagramas quando facilitarem a compreensão.

# 23. INSTRUÇÃO FINAL AO WORK

Comece agora pela auditoria do ambiente existente.

Utilize os conectores, acessos, documentação e ferramentas disponíveis.

Não comece criando uma nova aplicação.

Não comece criando novas tabelas sem conhecer as existentes.

Não comece alterando o GitHub sem compreender o relacionamento entre o código e o banco.

Primeiro, avalie.

Depois, identifique o que pode ser aproveitado.

Em seguida, determine o que pode ser implementado diretamente e o que exigirá alterações estruturais.

Apresente um plano consolidado, com evidências e prioridades, para autorização.

Se houver limitações de acesso, informe exatamente:

- Qual ambiente não pôde ser acessado.
- Qual recurso está indisponível.
- Qual informação está faltando.
- Qual impacto isso produz na auditoria.

Continue trabalhando nos demais ambientes acessíveis.

Não transforme um impedimento parcial em paralisação de toda a tarefa.

Após autorização, execute as adequações aprovadas de maneira coordenada entre Supabase e GitHub, preservando os dados, a segurança, a identidade institucional, o custo zero e todas as decisões consolidadas neste documento.

O objetivo não é apenas desenvolver telas.

O objetivo é construir progressivamente um sistema real, funcional, seguro, integrado, expansível e fiel à identidade da Gênesis United.
