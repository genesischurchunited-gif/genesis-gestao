# Gênesis | Gestão · 0.5.0-rc.13

## Entrega

- A08-05. A liderança do grupo visitado seleciona a congregação de origem e localiza o visitante pelo nome completo. A seleção não abre a ficha de outro campus. O histórico fica disponível em Meu GC, sem alterar o vínculo original.
- A08-06. O registro gera avisos internos aos líderes e à coordenação do grupo de origem e aos pastores registrados na origem para visitas entre congregações. Chave única por encontro, visitante e destinatário evita duplicatas. O aviso exige atribuição atual para leitura. A regra pastoral cobre o cadastro vigente na hierarquia de GCs.
- A08-08. O painel mostra alerta de acompanhamento aos líderes e coordenadores quando as três últimas frequências válidas foram ausências. Justificativa ou presença interrompe a sequência. Reuniões não realizadas e lançamentos ausentes ficam fora do cálculo.
- A08-17. Dois processos sinalizados para revisão. Visitas e notificações, e acompanhamento de participantes.

## Evidências

Migração `supabase/migrations/20261203011730_visitas_e_ausencias_gc_rc13.sql`. Teste SQL `supabase/tests/gc_adendo06.sql` com dados fictícios e transação revertida. Visita entre campus, histórico pessoal, isolamento, confirmação sem duplicação, aviso a três competências e sequência de ausências. Chromium com API simulada em 390, 768 e 1440 px, com histórico pessoal e regressões de navegação.

## Reversão e pendências

Restaurar os arquivos públicos da rc.12. A migração é aditiva e deve preservar as visitas já registradas. Produção permanece na rc.5, que não contém as dependências dos GCs em homologação. Esta entrega não inclui visitantes externos identificados, Garimpo ou execução completa de Escalas. Sem custo adicional de infraestrutura.
