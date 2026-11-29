# Complemento 25 — GCs, mapa e primeiro acesso
29/11/2026 — requisitos aprovados; implementação pendente.
- Master United terá conta individual vinculada ao cadastro único de pessoa, que é membro da Gênesis. A situação eclesiástica e o acesso técnico são independentes. Provisionamento administrativo inicial com MFA; não conceder privilégio por autocadastro.
- Administração cadastra líderes dos GCs. Líder autorizado cadastra endereço/localização no mapa, bairro/área, dia e horário do seu GC e mantém alterações.
- Mudanças geram notificações aos envolvidos e extrato pronto para WhatsApp.
- Usuários cadastrados, autenticados e autorizados visualizam mapa com pontos dos GCs, dia e horário. Público externo visualiza apenas bairro/área, dia e horário; não fornecer coordenadas/endereço exato na API pública ou nos arquivos estáticos, nem explicar a restrição na interface.
- Mapa com estética prata/cinza, símbolos dos GCs, contraste e responsividade; fonte cartográfica e limites gratuitos a verificar. Não enviar endereços residenciais a terceiros sem avaliação de privacidade.
- Preservar vínculo único por pessoa, visitantes, crianças e QR Code dos encontros.
- Prioridade: login e primeiro acesso Master, sem reativar contas de teste.
