# ADENDO 14 — Revisão visual, navegação e contexto institucional
Aprovado em 03/12/2026. Referência visual: `Genesis-Adendo14-Aprovado.html`. Aplicar sobre o sistema existente, sem substituir funcionalidades por dados fictícios. Preservar todos os requisitos anteriores não expressamente alterados.

## 1. Contexto e navegação
- O incidente inicialmente atribuído ao perfil Master foi esclarecido pelo responsável: estava navegando na visão pública/Genesiano. Não presumir perda de permissões.
- Ao iniciar sessão, abrir o campus de vínculo do usuário, inclusive Master Global (no caso relatado, Gênesis Bahia). Outros campus permanecem selecionáveis conforme autorização real. Nunca ampliar permissões por seleção visual.
- Identificar claramente Modo Gestão e Modo Genesiano e oferecer alternância acessível aos perfis autorizados. Gestão/Eixos são duas formas de navegação dentro do Modo Gestão, não perfis de segurança distintos.
- Menu lateral com botão sempre acessível, recolhível no desktop e sobreposto no celular; fechar após selecionar rota. Gestão: Visão geral, Agenda, Genesianos, Igrejas, Mapa institucional, Processos institucionais, Funções ministeriais, Configurações; preservar subrotas e atribuições autorizadas existentes. Eixos: seis eixos e respectivos componentes do catálogo real. Não agrupar Cultos e Voluntários. Serviço Voluntário, Legacy Kids, Comunicação e GCs são componentes com identidade e acesso próprios dentro de seus eixos. Não duplicar lógica nem criar novos catálogos concorrentes.

## 2. Mapa institucional
- Organograma efetivo com linhas de ligação e hierarquia: igreja selecionada → seis eixos → componentes. Raiz Gênesis Bahia (ou campus selecionado), United somente na visão global. Seis eixos horizontais no desktop quando houver espaço, adaptação sem corte no celular.
- Selecionar eixo abre pastor responsável e cartões dos componentes; selecionar componente abre Pastor responsável, Liderança ministerial, Estrutura interna, Documentos e processos e acesso à área ministerial. Dados reais do catálogo, vínculos, documentos e permissões; mostrar ausência de cadastro sem inventar nomes. Respeitar confidencialidade. Preservar alertas de revisão de processos quando houver alterações que afetem fluxos.
- Exportar PDF em A4 paisagem, organograma completo dos seis eixos e 24 componentes vigentes, identidade/logomarca local, conexões e lideranças reais autorizadas; não imprimir apenas o eixo expandido nem a interface de navegação. Usar figura institucional original como referência quando recuperada. O HTML contém estilo de impressão demonstrativo; não equivale a homologação do PDF final com dados reais.
- Conferir nomes e componentes com catálogo institucional, inclusive Comunicação (não Mídia) e Serviço Voluntário (não Voluntários). Os nomes de componentes não confirmados no protótipo são ilustrativos; não migrar ou renomear automaticamente por causa do HTML.

## 3. Agenda
- Mensal como apresentação inicial, sete colunas visíveis sem rolagem horizontal, datas compactas, indicadores por tipo e detalhes do dia selecionado. Modos mensal/semanal/diário/lista; navegação temporal conforme modo, Hoje e busca. Botão Nova atividade destacado; ocupação, modelos e exportação em atalhos compactos. Não substituir as rotinas aprovadas anteriormente por formulários reduzidos.
- Visibilidade: pergunta clara «Quem poderá visualizar?», opções Pública, Todos os genesianos (do campus), Somente lideranças, Somente gestão do campus, aplicadas no servidor conforme as regras autorizadas. Validar abrangência exata com catálogo de permissões vigente. Preservar regras de recorrência, modelos, espaços, conflitos, demandas interministeriais, histórico e exportação da Agenda dos adendos anteriores.
- Data inicial real do campus e fuso local, não a data fixa de demonstração. Não copiar eventos fictícios.

## 4. Comunicação
- Preservar todas as funções e regras do A11, com identidade ministerial e navegação superior por ícones, apenas área selecionada aberta. Reutilizar componente visual aprovado, não a antiga lista de accordions. Sem duplicar cabeçalho ou menu no produto final.

## 5. Critérios de aceite
- Comparar produção com o HTML e os modelos aprovados; testar em celular (incluindo Safari/iOS real) e desktop. Menu deve abrir, fechar e navegar em todos os perfis; trocar campus sem misturar dados; seis eixos acessíveis e hierarquia navegável; PDF completo com identidade local; calendário sem corte e modos funcionando; regras anteriores e autorizações preservadas.
- Conferir código, migrations, RLS, RPC, testes autenticados e publicação Cloudflare. Não tratar commit, protótipo ou HTTP 200 como comprovação de funcionamento. Manter custo R$ 0 e não introduzir serviços pagos. Registrar divergências, evidências, versão e reversão. Não remover dados existentes.

## 6. Limites da referência
HTML autocontido demonstrativo. Testado por carregamento do conteúdo no Chromium em viewport 390×844: 35 células do calendário, sem overflow horizontal, seis eixos, abertura dos detalhes, mudança de campus, seis colunas na mídia de impressão, acesso a Comunicação e nenhum erro JS observado nesses passos. A abertura por file:// foi bloqueada pelo ambiente de teste; Safari/iOS real, PDF final e sessão autenticada não foram testados. A figura institucional original não foi recuperada nesta etapa. Comunicação reutiliza referência anterior, não foi integralmente redesenhada neste adendo. Nenhuma alteração em produção foi efetuada.
