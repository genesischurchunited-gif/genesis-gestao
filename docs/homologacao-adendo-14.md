# Adendo 14 · Candidata 0.5.6

## Implementação

- A14-01. Cabeçalho compartilhado com modo explícito, menu Gestão conforme a ordem aprovada e Eixos com os componentes do catálogo. O menu móvel tem sobreposição, fechamento ao navegar e rolagem própria. Mantida a seleção por vínculo da 0.5.5.
- A14-02. Organograma interativo, detalhes por componente, processos, vista United autorizada e PDF em A4 paisagem. Consultado o catálogo institucional, que tem seis eixos e 24 componentes. A marca institucional padrão vem do [arquivo da Gênesis Church](https://drive.google.com/file/d/14eo96yKevjLP1qtiBsTUdPsOZkDmtvtK/view). O título identifica o campus selecionado. Lideranças e estruturas sem dados publicáveis aparecem como indisponíveis.
- A14-03. Calendário mensal, sete colunas, indicadores por tipo e detalhes do dia. Modos semana, dia e lista. Mantidos recorrência, ocupação e reservas, modelos, histórico, exportação e necessidades de serviço. As quatro visibilidades são avaliadas no Supabase. Atividade pública confirmada exibe título, descrição e horário.
- A14-04. Comunicação com abas superiores, detalhe de demanda em diálogo, fila e triagem, indicadores, necessidades de escala, Agenda vinculada pelo campus e data, referências de demandas e configuração da equipe. As escalas completas e o acervo documental autônomo dependem dos módulos de origem. A aba Biblioteca usa as referências das demandas que a pessoa pode consultar.
- A14-05. A candidata não é a versão oficial de produção. Validação em Safari/iOS físico e aferição final de fidelidade pendentes. 

## Evidências antes da publicação

- [Teste SQL](../supabase/tests/adendo14_agenda_e_comunicacao.sql) em homologação com quatro identidades fictícias e rollback. Cobriu as quatro visibilidades, sessão inicial restrita, liderança em Gestão, isolamento entre campus, necessidades da Comunicação e recorrência pública anônima.
- [Suíte Chromium](../tests/navegador-estabilizacao.mjs), com respostas controladas, cobre o menu e rolagem a 390 px, seleção pelo vínculo, alternância, organograma, edição de processos, Agenda, reservas, Comunicação e regressões. Navegação exercitada em larguras de 320, 390, 768 e 1440 px. A verificação de PDF produziu uma página de 841,92 × 594,96 pt com a marca, os seis eixos e os 24 componentes do catálogo.
- Registros de revisão criados para Agenda, Mapa Institucional e Comunicação. A implantação usa a infraestrutura existente a custo adicional R$ 0.

## Ambiente publicado para aceite

A candidata está em [homologação](https://homologacao-adendo-14.genesis-gestao.pages.dev/) com o projeto Supabase isolado. O login de teste via Supabase Auth e a API REST reais passaram para campus de vínculo, alternância de modo, Mapa com seis eixos e 24 componentes, as quatro visibilidades e o acesso autorizado à Comunicação. A conta fictícia de teste foi desativada ao concluir. O Chromium testou a interface com dados controlados. As capturas do Mapa em 390 px foram comparadas com o HTML aprovado e orientaram os ajustes de texto e espaçamento.

## Reversão

Reverter os ativos do pacote. Para as migrações, remover as novas entradas de interface primeiro. As atividades com as novas visibilidades precisam ser preservadas e revisadas explicitamente antes de restaurar as funções antigas. Evitar reclassificação automática de informação restrita.
