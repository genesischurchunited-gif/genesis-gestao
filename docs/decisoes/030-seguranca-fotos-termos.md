# Complemento 30 — Segurança, fotografias e termos
Data: 29/11/2026
Estado: requisitos registrados, implementação pendente.

- Recuperação de senha pelo e-mail cadastrado, link temporário de uso único, sem revelar existência de conta.
- Limitar cinco tentativas consecutivas inválidas; bloqueio temporário controlado no servidor. Proposta técnica: 15 minutos, limitar por conta e origem sem permitir bloqueio abusivo; manter recuperação acessível. Validar capacidades e limites do Supabase Free antes de implantação. Não simular bloqueio exclusivamente no navegador.
- MFA opcional conforme decisão 26.
- Foto: captura pela câmera ou arquivo, prévia, enquadramento e compressão antes de envio. Meta 100 KB, máximo proposto 200 KB, resolução até 600 x 600, JPEG/WebP, armazenamento privado, uma foto vigente por pessoa. Validar tamanho e tipo no servidor; não guardar original desnecessariamente.
- Termo inicial de tratamento de dados necessário no cadastro. Referência indicada: Termo de Compromisso do Genesiano — Eklesia, https://docs.google.com/document/d/1ry4j98IJ5L8R04oytVlR_zjKmvG6DqsMUyIXjc1snYw/edit . O texto consultado contém autorização de imagem/voz e compromissos, mas não constitui aviso/consentimento completo para dados cadastrais de frequentadores. Adaptar sem impor compromisso de membresia ao frequentador, sem presumir aceite, com proteção de menores, versionamento e revisão jurídica por país.
- Termo de Compromisso do Genesiano, referência PDF https://drive.google.com/file/d/19HfuGPzTI7pxGZjko5CXoypjNS4X7tjo/view : integração eclesiástica.
- Termo de Voluntariado, https://drive.google.com/file/d/1KYZiJFbvO-NtyK84ewJcqLTdwmbxkL9N/view : antes do início de serviço voluntário.
- Código de Honra do Líder, https://drive.google.com/file/d/1VzFVjSvVYSRDlLkJfqfiigXlSvZ63lTj/view : antes de assumir liderança.
- Revisar futuramente todos os termos, preservar originais, versões e evidências de aceite. Priorizar o termo inicial agora. Não publicar texto jurídico sem revisão institucional.
- Exibir Gênesis Argentina — Buenos Aires, mantendo código e UUID. Links por campus devem pré-selecionar campus correspondente; não conferir privilégio por URL.
- Não houve alteração de produção nesta rodada.
