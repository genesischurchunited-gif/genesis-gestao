# Gênesis | Gestão · Adendo 03 em homologação

02/12/2026 · [Homologação 0.5.0-rc.5](https://homologacao-0-5.genesis-gestao.pages.dev/#mapa)

Base inspecionada: branch `homologacao-0-5`, commit `279528e56fc2a34058edafa4206c1b8051f08e4a`. Banco isolado de homologação com quatro campus, seis eixos, 24 componentes e base de lideranças de eixo sem registros ativos no momento da inspeção. Os componentes, idades mínimas, vínculos, atribuições de acesso, auditoria e revisão de processos são reutilizados. A infraestrutura continua a R$ 0.

| Entrega do Adendo 03 | Aderência desta versão |
| --- | --- |
| Mapa em Igrejas, seis eixos com expansão e 24 componentes, seletor único, acesso em Gestão e Eixos | Implementado e testado. O backend restringe o mapa básico aos vínculos ativos e aplica os escopos administrativos existentes. |
| Página de componente e busca por eixo, componente, liderança e processo | Implementado parcialmente. Usa o catálogo e as lideranças por eixo. Faltam dados de implantação, lideranças de componente, pastores, subdivisões, orientações locais, busca documental e organograma separado. |
| Jornada Oficial de Acolhimento | Implementado e testado como referência de homologação. Inclui os dois caminhos regulares, menores e as excepcionalidades descritas no Adendo 03. Os atalhos disponíveis reaproveitam rotas já operacionais. |
| Editor estruturado e histórico de versões | Implementado parcialmente. Edição de caminhos e etapas, ordenação, prévia, minuta, encaminhamento, publicação pela gestão United e preservação das versões. O primeiro publicador assume a manutenção se ainda não houver responsável. Faltam relações gráficas arbitrárias, tela de histórico, motivo editorial, publicação local e atribuições granulares. |
| Impressão em PDF | Implementada via navegador, com teste da expansão dos três caminhos. |
| Alertas e revisão | Implementado parcialmente. Reutiliza a revisão da United e sinaliza um impacto pendente na jornada. Faltam a central de notificações, lembretes semanais e integração automática com eventos operacionais. |
| Documentos, referências históricas e Google Drive | Pendente. O Aviso de Privacidade fictício da base de testes ficou fora da referência institucional. Faltam versões oficiais e controles de acesso documentais integrados. |
| Implantação, visão comparativa United e lideranças reais | Dependente dos cadastros operacionais e de dados institucionais disponíveis. A interface indica a ausência de indicador homologado. |

## Evidências

- SQL transacional em Supabase de homologação com contas fictícias. Acesso do Genesiano ao próprio campus, recusa de acesso a outro campus, recusa de edição ao Genesiano, escopo United, etapas válidas, isolamento da minuta, aprovação, publicação e trilha de auditoria. Os dados do teste são revertidos.
- Chromium em 390 px com API simulada. Seleção de campus, busca, página de componente, três percursos, preparação da impressão e prévia editorial. A regressão de login, autocadastro, recuperação, revisão de processos, segundo fator e menu móvel também passou.

## Migrações e reversão

A migração `20261202194545_mapa_institucional_e_jornada.sql` acrescenta duas tabelas privadas com RLS e funções de acesso com verificação de escopo. A migração `20261202194659_alerta_jornada_mapa_institucional.sql` registra a revisão da Jornada na estrutura existente. Para reverter a disponibilização, restaurar os ativos da rc.4 e executar `supabase/homologacao/reverter-mapa-institucional.sql`, preservando o histórico armazenado.

A mudança foi destinada exclusivamente à branch e ao banco de homologação. A coleta pública e a promoção para produção seguem as condições previamente definidas.
