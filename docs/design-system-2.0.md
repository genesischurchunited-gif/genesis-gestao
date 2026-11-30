# Gênesis | Gestão — Design System 2.0
## Gestão + Eixos · decisão institucional aprovada

**Referência da auditoria em 30/11/2026.** A aprovação define o padrão de produto. A implementação fica sujeita à autorização consolidada do projeto.

### Navegação e identidade

- Exibir um seletor **Gestão | Eixos** no menu lateral. Gestão é o modo inicial, salvo definição institucional posterior. Gestão organiza módulos operacionais. Eixos apresenta o catálogo ministerial.
- Alternar modos na mesma sessão, preservando campus, página atual, dados e histórico. Quando uma funcionalidade aparece nos dois modos, os dois atalhos apontam para a mesma rota e renderizam o mesmo componente.
- Compartilhar consultas, dados, permissões, regras de negócio e registros. A modalidade é um estado de navegação e não altera o escopo de acesso.
- Usar cabeçalho preto institucional permanente, um único seletor de campus no cabeçalho, menu lateral expansível e recolhível no computador e ocultável no celular. Manter Meu cadastro e Configurações no menu pessoal. Usar ícones lineares, dashboards por módulo, largura disponível e adaptação a computador, tablet e celular.
- Paleta institucional com preto `#181818`, branco `#FFFFFF`, laranja `#E98236` e verde `#16834B`.
- Missão institucional: **Amamos, Acolhemos, Servimos e Influenciamos.**

### Catálogo e visão por eixo

Ler os eixos e componentes do catálogo institucional do Supabase, usando os identificadores permanentes e a hierarquia vigente. Preservar os seis eixos e 24 componentes. Componentes novos cadastrados pela United devem aparecer sob o eixo correspondente sem mudança no código. A leitura do catálogo e o acesso a cada funcionalidade obedecem às respectivas permissões.

A visão geral de cada eixo reúne, conforme existam dados autorizados, identificação, líder global United, liderança local, componentes, implantação, integrantes, equipes, indicadores e atalhos funcionais. Usar uma visão parametrizada pelo identificador do eixo. A visão United consolida e compara os campus autorizados. A visão local exibe exclusivamente o campus selecionado e autorizado. Exibir uma indicação clara quando a informação ainda não estiver disponível. Só apresentar como operacional uma funcionalidade implementada e homologada.

### Auditoria inicial do repositório e do banco

| Área | Evidência atual | Adequação |
| --- | --- | --- |
| Catálogo oficial | O Supabase tem seis registros em `public.eixos` e 24 em `public.componentes_institucionais`. O componente já referencia um eixo por `eixo_id`. O frontend já lê ambos na Estrutura institucional. | Reaproveitar tabelas, IDs, ordenação e a consulta. A criação dos dois modos de navegação e a visão básica por eixo não exigem duplicação do catálogo nem migração estrutural. |
| Interface e contexto | `public/app.js` monta um menu fixo e já mantém o campus selecionado. `public/index.html` autentica pelo Supabase. `public/app.css` tem base responsiva. | Extrair uma estrutura de navegação compartilhada, implementar o seletor, guardar o estado em sessão e endereçar as telas existentes com uma rota canônica compatível com o frontend estático. Adequar paleta, largura, cabeçalho, menu pessoal, ícones e comportamento responsivo. |
| Permissões | A leitura das duas tabelas do catálogo passa por políticas RLS com `genesis_private.permite('catalogo', NULL)`. O banco tem atribuições de acesso e vínculos pessoa–campus. | Preservar as políticas atuais. Verificar com perfis reais quais componentes devem ser visíveis e quais ações devem ser permitidas. Qualquer restrição ministerial adicional precisa ser aplicada no servidor e testada antes de habilitar os atalhos correspondentes. |
| Funcionalidades operacionais | O código já contém fluxos para Pessoas, Autocadastros, GCs e Cultos. Há entradas de menu que ainda exibem estado não operacional. | Ligar os componentes com correspondência autorizada aos fluxos já existentes. Ausência de rota ou de funcionalidade deve aparecer como estado de disponibilidade, sem simular consultas ou alterações. |
| Dados ministeriais | A relação eixo–componente existe. O inventário não revelou entidades específicas de liderança de eixo, implantação por campus, integrantes por ministério ou equipes ministeriais. | Modelar vínculos, vigência, responsabilidades, equipes e implantação antes de exibir esses dados como operacionais. A visão consolidada requer regras de agregação e testes de isolamento. |
| Cadastro institucional pela United | O catálogo já permite que o frontend consulte novos registros. Não foi localizado um fluxo administrativo operacional para gerir seus componentes. | Modelar e homologar escrita restrita à United, com histórico e validação de vínculo com o eixo. O menu deve funcionar com novos itens do catálogo desde a primeira entrega. |

### Plano para autorização consolidada

1. **Interface com estruturas existentes.** Aplicar a identidade, criar os dois modos, reutilizar sessão, seleção de campus, consultas e fluxos homologados, e criar a visão básica por eixo com os dados do catálogo.
2. **Banco e regras ministeriais.** Definir liderança global e local, vínculos de pessoas, equipes, implantação por campus, indicadores, gestão United e controles por perfil. Preparar migrações aditivas e versionadas apenas após autorização.
3. **Homologação.** Conferir Gestão como modo inicial, troca de modo na mesma sessão, manutenção do campus e da página, equivalência de rotas, exibição automática de componente novo, perfis United e locais, negação de acesso cruzado e responsividade. Validar que itens pendentes não aparecem como operacionais.

Preservar dados, histórico, isolamento multicampus, segurança e custo adicional de R$ 0.

### Entrega da interface 0.4.0

A primeira entrega usa os contratos existentes do Supabase. A navegação Gestão + Eixos, as visões de catálogo e o indicador de GCs ativos reutilizam as consultas com o escopo já autorizado. As rotas dos fluxos de Pessoas e GCs são compartilhadas. A comparação de GCs ativos na visão United usa apenas os campus autorizados.

Foram verificados a sintaxe JavaScript e o fluxo de navegação com catálogo e APIs simulados, incluindo seleção de campus, rota compartilhada, atualização do catálogo e consultas restritas ao campus local. Liderança, equipes, integrantes, implantação ministerial e demais indicadores ainda dependem dos modelos e permissões correspondentes.
