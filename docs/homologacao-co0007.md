# Homologação CO-0007 · Adequações visuais da homologação

**Origem:** `central-operacional/ARQUITETURA.txt`, CO-0007, de 05/12/2026: avaliação direta do diretor às 17h43. **Responsável:** Claude (Engenharia). **Branch:** `claude/genesis-gestao-execucao-r5z48m`. **Ambiente:** homologação. Produção não alterada nem publicada.

**Referências:** [protótipo CO-0007](prototipos/19-co0007-revisao-visual.html), [protótipo do A14](prototipos/12-revisao-visual.html), A15-21 e Design System 2.1. O desenho do protótipo é linguagem visual. Não cria regra de negócio.

**Versão vista pelo diretor.** O SHA não foi informado. A interface de homologação mais recente antes desta frente era a 0.5.8-rc.10 (`e326608`). Nela, a Jornada aparecia como uma linha horizontal de botões. A rc.11 (`24c580e`) trouxe os ramos em cartões. Esta frente parte da rc.11.

## Situação por item

| Item | Situação | Versão |
| --- | --- | --- |
| V02 · Processos institucionais (percurso gráfico) | 🟡 Entregue em homologação, integrado à Etapa 07 | 0.5.8-rc.12 |
| V01 · Organogramas com conexões lógicas | 🟡 Entregue em homologação | 0.5.8-rc.13 |
| V03 · Visão geral com gráficos | 🔴 Próximo pacote | — |
| V04 · Barra de ferramentas da Agenda; "Exportar calendário"; sem calendário judaico | 🔴 Próximo pacote | — |
| V05 · Espaços em lista vertical | 🔴 Próximo pacote | — |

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

## Publicação

Nenhuma. A CO-0007 é uma solicitação visual em homologação e não aprova o release. A promoção segue a DEC-014.
