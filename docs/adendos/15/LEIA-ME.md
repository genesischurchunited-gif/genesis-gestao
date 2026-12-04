# Pacote de implementação — Adendo 15

1. Leia `../15-connect-acolhimento-cursos.md` integralmente (fonte funcional consolidada).
2. Abra `Genesis-Adendo15.html` em navegador moderno. Protótipo autocontido, sem serviços externos; dados fictícios, reiniciados ao recarregar. Não contém credenciais ou dados reais.
3. Use `Matriz-Aceite.csv` para rastrear cada requisito e anexar evidências. Todos começam sem verificação de produção.
4. Compare com Prompt Mestre, A01–A14 e banco/código efetivos. Preservar decisões anteriores e corrigir divergências, não copiar dados da demonstração.
5. Implementar no sistema real, homologar e publicar somente conforme autorização, custo R$ 0. Não tratar protótipo como entrega funcional. Pontos residuais da seção 11 devem ser validados antes de habilitar regras dependentes.

## Referências consultadas nesta conversa
- Planilha: https://docs.google.com/spreadsheets/d/1wU6tEwjfiHafjO4SxCUPjNbvvy7X-fMANFoF2XedsUs/edit
- Pasta: https://drive.google.com/drive/folders/1okD77E4HADVdnsmtFOZNGqaL-eQsdy3F
- Referência visual anterior: Adendo 14, Design System 2.1. O pacote não substitui os adendos anteriores.

## Limitações
A demonstração não possui autenticação, RLS, persistência real, QR de URL publicada, notificações reais, calendário integrado, exportação institucional definitiva, nem envio de WhatsApp. O modo impressão da Jornada é referência gráfica. Nenhuma alteração na produção foi realizada.

## Verificação do protótipo
Sintaxe JavaScript validada. Chromium 390×844: 31 abas renderizadas, sem overflow horizontal da página; teste de cadastro inicial fictício, registro da aula pendente da Trilha, bloqueio de confirmação do batismo quando faltam aulas, abertura de detalhes da Jornada e abertura/fechamento do menu móvel. Nenhum erro JS observado nesses passos. O ambiente bloqueou file://, portanto os testes foram realizados carregando o conteúdo HTML diretamente. Safari/iOS real, PDF final, autenticação, segurança, persistência, automações e produção não foram validados. Algumas telas são referências simplificadas (programação por aula, escalas, indicadores, perfis, biblioteca, atribuições e currículo); a especificação completa prevalece. O organograma A14 é requisito de regressão, não uma tela reimplementada neste protótipo.
