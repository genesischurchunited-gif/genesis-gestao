# Homologação CO-0007 · Adequações visuais da homologação

**Origem:** `central-operacional/ARQUITETURA.txt`, CO-0007, de 05/12/2026: avaliação direta do diretor às 17h43. **Responsável:** Claude (Engenharia). **Branch:** `claude/genesis-gestao-execucao-r5z48m`. **Ambiente:** homologação. Produção não alterada nem publicada.

**Referências:** [protótipo CO-0007](prototipos/19-co0007-revisao-visual.html), [protótipo do A14](prototipos/12-revisao-visual.html), A15-21 e Design System 2.1. O desenho do protótipo é linguagem visual. Não cria regra de negócio.

**Versão vista pelo diretor.** O SHA não foi informado. A interface de homologação mais recente antes desta frente era a 0.5.8-rc.10 (`e326608`). Nela, a Jornada aparecia como uma linha horizontal de botões. A rc.11 (`24c580e`) trouxe os ramos em cartões. Esta frente parte da rc.11.

## Situação por item

| Item | Situação | Versão |
| --- | --- | --- |
| V02 · Processos institucionais (percurso gráfico) | 🟡 Entregue em homologação, integrado à Etapa 07 | 0.5.8-rc.12 |
| V01 · Organogramas com conexões lógicas | 🟡 Entregue em homologação | 0.5.8-rc.13 |
| V03 · Visão geral com gráficos | 🟡 Entregue em homologação | 0.5.8-rc.13 |
| V04 · Barra de ferramentas da Agenda; "Exportar calendário"; sem calendário judaico | 🟡 Entregue em homologação | 0.5.8-rc.13 |
| V05 · Espaços em lista vertical | 🟡 Entregue em homologação | 0.5.8-rc.13 |

## V02 · Percurso gráfico da Jornada (rc.12)

### Antes e depois

| Antes (rc.11, 320 px) | Depois (rc.12) |
| --- | --- |
| [Cartões numerados](evidencias/co0007/v02-antes-rc11-320.png) | [320 px](evidencias/co0007/v02-jornada-320.png) · [390 px](evidencias/co0007/v02-jornada-390.png) · [1440 px](evidencias/co0007/v02-jornada-1440.png) · [PDF](evidencias/co0007/v02-jornada.pdf) |

As capturas usam dados fictícios e a API simulada do teste de navegador.

### O que mudou

- **Etapas.** Cada etapa é um botão com ícone vetorial, como no protótipo. O clique abre o detalhe do A15-21: tipo, responsáveis, próximas etapas, orientações e processos relacionados. O ícone é só ilustrativo.
- **Tronco.** O caminho principal e a entrada pelo QR geral ficam em colunas lado a lado. Uma junção vetorial leva à etapa comum, "Registro inicial no Connect", que aparece uma vez.
- **Facultativo.** O Café fica num destaque próprio, tracejado, com o rótulo "não é obrigatório".
- **Ramos em paralelo.** Acompanhamento, Trilha, Escola do Batismo e GC ficam ligados à mesma linha comum.
  - Com espaço suficiente (760 px ou mais no painel), os ramos ficam numa única linha.
  - Com menos espaço, ficam num trilho vertical, e cada ramo tem a própria ligação.
  - Os ramos nunca formam uma grade que quebra linha. Assim, a linha não sugere que um ramo depende de outro (critério do V01).
- **Sequência e simultaneidade.** Dentro de um ramo, as setas indicam a sequência. Uma etapa cujo texto termina em "em paralelo" fica ao lado da anterior, sem seta. É o caso do acompanhamento do Connect e da Equipe Pastoral.
- **Complementares.** Os 3 caminhos do A01 ficam numa seção recolhível, até a revisão da Gestão United.
- **PDF.** Vertical, com logo e sem dados individuais. Contém só o processo aberto, sem a barra de ferramentas e sem o contorno de foco. Dois defeitos anteriores foram corrigidos:
  - o painel de Grupos de Crescimento saía no PDF de qualquer processo;
  - o contorno de foco também saía impresso.
- **Celular.** A 320 px, as colunas do tronco põem o ícone acima do texto, com hifenização em português. Nenhuma palavra é cortada fora da regra.

### Regras preservadas

O conteúdo vem da versão de referência e não mudou. A rc.12 só mudou a interface. Os critérios mantidos:

- A jornada não virou sequência única obrigatória.
- O Café continua facultativo.
- O GC não aguarda Café nem Trilha.
- A celebração do batismo pode preceder a conclusão do curso.

### Testes (`tests/navegador-estabilizacao.mjs`, Chromium, API simulada)

O teste roda a 320, 390 e 1440 px e verifica:

- **Estrutura:** tronco em duas colunas alinhadas na junção, com a etapa comum uma vez; ordem e tipos dos ramos; Café facultativo; etapas "em paralelo" sem seta; Trilha com 3 setas; 19 etapas, todas com ícone vetorial.
- **Geometria:** a 1440 px, os ramos ficam numa única linha, e a linha comum começa e termina no centro do primeiro e do último ramo (tolerância de 1,5 px). A 320 px, os ramos ficam no trilho vertical, cada um com sua ligação.
- **Leiaute:** o texto das etapas cabe no cartão e não há rolagem horizontal.
- **Comportamento:** detalhe da etapa e retorno ao fluxo.
- **PDF:** logo, sem barra, só o processo, sem contorno e sem dados individuais.

As demais suítes de navegador foram aprovadas. A `estabilizacao-052` mantém a falha antiga da linha de base.

**Não executado:** Safari iOS real e captura a 768 px (o critério dos 768 px do V01 será coberto no pacote do organograma).

### Reversão

Faça `git revert` do commit de interface da rc.12. A rc.11 volta aos cartões, com o mesmo conteúdo e a mesma API. Não há migração.

## V01 · Organograma (rc.13)

### Antes e depois

| Eixo | Antes (rc.12) | Depois (rc.13) |
| --- | --- | --- |
| Famílias & Gerações (6 componentes) | [1440 px](evidencias/co0007/v01-antes-organograma-eixo4-1440.png) · [390 px](evidencias/co0007/v01-antes-organograma-eixo4-390.png) | [1440 px](evidencias/co0007/v01-depois-organograma-eixo4-1440.png) · [390 px](evidencias/co0007/v01-depois-organograma-eixo4-390.png) |
| Administração & Governança (3 componentes) | [1440 px](evidencias/co0007/v01-antes-organograma-eixo6-1440.png) · [390 px](evidencias/co0007/v01-antes-organograma-eixo6-390.png) | [1440 px](evidencias/co0007/v01-depois-organograma-eixo6-1440.png) · [390 px](evidencias/co0007/v01-depois-organograma-eixo6-390.png) |

### Causa e correção

**Causa.** Os componentes ficavam numa grade fixa de 4 colunas (2 no celular), com uma linha CSS de largura fixa:

- Com 6 componentes, a grade quebrava em duas linhas. ONE | Família e Teens apareciam pendurados sob Burning e Legacy Kids, como se descendessem deles.
- Com 3 componentes, a linha passava do último componente.

**Correção.**

- Cada eixo mostra os filhos numa única linha, com o número real de irmãos (`--n`).
- A linha comum vai do centro do primeiro ao centro do último filho. O cálculo desconta o espaçamento entre colunas. A mesma fórmula vale para a linha dos 6 eixos e para o PDF do organograma.
- Se faltar espaço, a área dos componentes rola na horizontal, com um aviso. A haste do eixo rola junto e fica sempre no centro da linha.
- Cada componente tem `data-parent` com o ID do eixo.
- O conteúdo institucional não mudou.

### Testes

Para os 6 eixos (24 componentes), a 320, 390, 768 e 1440 px, o teste verifica:

- todos os componentes estão presentes, e todos têm o eixo como pai;
- os irmãos ficam numa única linha;
- a linha comum se alinha ao centro do primeiro e do último filho (tolerância de 1,5 px);
- a haste do eixo cai no centro da linha;
- a linha dos 6 eixos está alinhada;
- a página não rola na horizontal.

O mesmo teste reprova a rc.12, ou seja, detecta o defeito.

### Reversão

Faça `git revert` do commit de interface da rc.13. Não há migração.

## V04 · Ferramentas da Agenda e calendário gregoriano (rc.13)

### Antes e depois

| Antes (rc.13 parcial, 390 px) | Depois (390 px) |
| --- | --- |
| [Botões de texto, "Exportar ICS"](evidencias/co0007/v04-antes-agenda-ferramentas-390.png) | [Ferramentas com ícones](evidencias/co0007/v04-depois-agenda-ferramentas-390.png) |

### O que mudou

- **Barra de ferramentas.** Cinco ferramentas com ícone vetorial e rótulo: Ocupação dos espaços, Tipos de atividade, Modelos de celebração, Exportar calendário e Imprimir ou salvar em PDF. No celular (até 720 px), ficam numa grade de 3 colunas, sem corte de texto.
- **"Exportar calendário".** Substitui "Exportar ICS". O arquivo continua no formato iCalendar, com `CALSCALE:GREGORIAN` e horários em UTC. As permissões e o conteúdo exportado não mudaram.
- **Calendário judaico ("21 de quis leve").**
  - **Causa provável (hipótese, não confirmada em iPhone real).** Os formatadores usavam `pt-BR` sem fixar o calendário. Um aparelho com o calendário hebraico ativo nas preferências faz o navegador formatar 01/12/2026 como "21 de Kislev de 5787". Esse texto corresponde ao relato do diretor.
  - **Correção.** Os formatadores de data dos 13 arquivos JavaScript públicos passaram a usar `pt-BR-u-ca-gregory-nu-latn`. As datas armazenadas e os fusos não mudaram.
  - **Limitação.** O seletor nativo de data do iOS (`<input type=date>`) segue a preferência do aparelho. O aplicativo não controla esse seletor. O valor enviado continua no formato ISO gregoriano.

### Testes

- `tests/calendario-gregoriano.mjs` varre todos os formatadores de data e reprova formatador sem calendário gregoriano. Também confirma que o calendário hebraico produziria "Kislev", ou seja, que o teste detecta o defeito.
- `tests/navegador-estabilizacao.mjs` verifica:
  - o `.ics` com `CALSCALE:GREGORIAN` e sem termos hebraicos;
  - as 5 ferramentas, na ordem, com ícone e sem corte a 390 px;
  - que o rótulo "Exportar ICS" não existe mais;
  - que a Agenda não mostra "Kislev" nem "5787";
  - o PDF da Agenda sem a barra de ferramentas, com a programação e sem datas hebraicas;
  - as visões Mês, Semana, Dia e Lista sem rolagem horizontal.

### Reversão

Faça `git revert` do commit `cfaa3c7`. Não há migração.

## V05 · Espaços em lista vertical (rc.13)

### Antes e depois

| Antes (390 px) | Depois |
| --- | --- |
| [Cartões em grade](evidencias/co0007/v05-antes-espacos-390.png) | [390 px](evidencias/co0007/v05-depois-espacos-390.png) · [1440 px](evidencias/co0007/v05-depois-espacos-1440.png) |

### O que mudou

- Painel "Ambientes cadastrados", com "＋ Novo espaço".
- Um ambiente por linha: ícone, nome, uso ("Uso exclusivo" ou "Compartilhamento autorizado"), ocupação de hoje, situação (Ativo ou Inativo) e botão Editar.
- A ocupação de hoje vem dos dados de ocupação já carregados pela página. Não há consulta nova.
- **Sem capacidade.** O protótipo mostra capacidade, mas o cadastro de espaços não tem esse campo. Não criei campo nem regra. Fica registrado como pendência de definição.

### Testes

O teste verifica: a ordem e o texto das linhas; todas as linhas alinhadas à esquerda, uma por linha; ícone e botão dentro da tela; e a edição, que abre o formulário com a situação correta.

### Reversão

Faça `git revert` do commit `7a6abb4`. Não há migração.

## V03 · Visão geral com gráficos (rc.13)

### Antes e depois

| Antes (390 px) | Depois |
| --- | --- |
| [Tabelas](evidencias/co0007/v03-antes-visao-geral-390.png) | [390 px](evidencias/co0007/v03-depois-visao-geral-390.png) · [1440 px](evidencias/co0007/v03-depois-visao-geral-1440.png) |

### O que mudou

- **Situação eclesiástica.** Rosca com as categorias oficiais da situação e "Sem situação registrada". A legenda mostra quantidade e percentual. O denominador é o total de genesianos vinculados ao campus. Na visão United, o denominador é o de genesianos únicos, sem contar a mesma pessoa duas vezes. Cada categoria tem cor fixa, independente da quantidade.
- **Últimos cultos.** Barras dos 5 últimos cultos registrados, em ordem cronológica, com data, tipo, total, visitantes e crianças. O período aparece no rodapé. "Ver dados em tabela" mantém a leitura acessível.
- **Estado vazio.** Sem dados, a página mostra uma mensagem e nenhum gráfico. Não há dado fictício na interface.
- Os dados vêm das mesmas consultas da versão anterior. Não há consulta nova nem migração.

### Testes

A 390 e 1440 px, o teste verifica:

- o estado vazio, sem rosca e sem barras;
- o total e o "100%";
- a soma da legenda igual ao denominador;
- a rosca proporcional;
- os 5 últimos cultos, em ordem, com barras proporcionais;
- que um culto fora do recorte não entra;
- a ausência de rolagem horizontal.

### Reversão

Faça `git revert` do commit `af7ff1a`, só da parte de `public/`. Não há migração.

## Testes do pacote rc.13

| Suíte | Tipo | Resultado |
| --- | --- | --- |
| `tests/navegador-estabilizacao.mjs` | Navegador, API simulada | ✅ 26 blocos |
| `tests/calendario-gregoriano.mjs` | Estático (Node) | ✅ |
| `login-toque`, `meu-cadastro-053`, `connect-etapa02`, `browser-voluntario`, `config-ambientes` | Navegador, API simulada | ✅ |
| `tests/estabilizacao-052.mjs` | Navegador, API simulada | ❌ Falha antiga (`.gn-map-axis`), igual à linha de base |

**Não executado:** Safari iOS real (sem WebKit nem aparelho no contêiner); teste ponta a ponta contra o banco de homologação; prévia Cloudflare. O pacote não tem migração.

## Publicação

Nenhuma. A CO-0007 é uma solicitação visual em homologação e não aprova o release. A promoção segue a DEC-014.
