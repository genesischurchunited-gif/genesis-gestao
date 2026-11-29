# Diretrizes transversais — Identidade visual e extratos para WhatsApp
Data: 29/11/2026
Estado: requisitos solicitados pelo usuário; implementação e homologação pendentes.

## Identidade visual — complemento às decisões 01 e 03
- Referência de desenvolvimento: Genesis_Church_Manual_Identidade_Visual_v0_4.pdf, minuta para validação enviada em 29/11/2026. Não tratá-la como identidade oficial definitiva.
- Conforme pp. 2–4, usar assinatura em minúsculas com acento (gênesis church), preto #000000, branco #FFFFFF e laranja #FF6300 como acento. Não utilizar o verde proposto #72965D como cor de identidade; usuário esclareceu que não representa bem a marca.
- Cinzas neutros para organização; cores semânticas de estado somente quando necessárias, com texto/ícones e contraste adequado.
- Montserrat como referência provisória, não como fonte oficial comprovada. Preservar proporções e respiro do símbolo. Logotipo vetorial e demais pontos de homologação seguem pendentes (p. 6).
- Não exibir Gestão na identidade pública. Aplicar em login, módulos, modos claro/escuro e componentes compartilhados. Manter identificadores técnicos existentes.

## Extratos para WhatsApp — requisito de todos os módulos
- Toda ação operacional relevante (cadastros, escalas, agendamentos, eventos/ações, seleções, convites, repertórios, aprovações, alterações, frequência, reuniões e outros fluxos) deve disponibilizar extrato textual pronto para copiar e colar no WhatsApp.
- Gerar extratos individuais e consolidados quando pertinente, após registro bem-sucedido e também na consulta do histórico. Não emitir confirmação de ação que não foi persistida.
- Proposta de interface: ação "Copiar extrato para WhatsApp", com prévia e cópia em texto simples, formatação compatível com WhatsApp (*negrito*, quebras de linha, listas curtas), feedback de cópia e alternativa de seleção manual.
- Incluir nome da atividade, campus/área, datas e horários locais, responsáveis, situação e informações operacionais pertinentes; adequar ao idioma e ao público. Não incluir automaticamente dados pessoais sensíveis, documentos, informações financeiras individuais, anotações pastorais, avaliações privadas ou informações de menores. Respeitar autorização e finalidade do compartilhamento, com modelos internos restritos quando cabíveis.
- O recurso não depende de API paga, envio automático pelo WhatsApp ou integração com WhatsApp Business. E-mail e notificações internas continuam conforme Decisão 15.
- Proposta técnica: componente reutilizável de geração de extratos, com modelos por operação e controle de campos autorizados no backend; não apenas uma função isolada por módulo.
- Decisão 18 (modalidade de frequência) permanece pendente de confirmação. Decisão 07 também permanece pendente.
- Nenhuma alteração de produção no Supabase realizada neste registro.
