# Decisão 13 — Requisitos ministeriais e participação em eventos e ações
Data: 29/11/2026
Estado: requisitos aprovados pelo usuário; implementação e homologação pendentes.

## Vínculo ministerial permanente
- Regra geral de ingresso: Gênesiano membro, cadastro regular, batismo reconhecido, conclusão da Trilha Gênesis, consentimento LGPD registrado e todos os termos aplicáveis aceitos.
- Requisitos configuráveis por ministério, admitindo exceções autorizadas. A autoridade competente e os limites de exceção ainda serão definidos. Exceções eclesiásticas não dispensam requisitos legais, proteção de menores ou requisitos de segurança obrigatórios.
- Distinguir participação ministerial permanente de participação pontual em evento ou ação. A participação em evento não cria automaticamente vínculo ministerial, altera situação eclesiástica ou concede permissões administrativas.
- Proposta técnica: registrar requisitos por ministério, versão dos termos, pendências, justificativa de exceção, autor e decisão; validar no backend.

## Eventos e ações
- Qualquer pessoa pode participar de eventos e ações, independentemente de situação eclesiástica ou vínculo ministerial, observadas as exigências legais, de segurança e específicas da atividade. Pessoas externas podem participar; identificar participantes sem exigir membresia ou conta de acesso.
- Cadastrar cada evento ou ação, seu coordenador, seu líder e as pessoas alocadas por conjunto de funções.
- Exemplo informado: Natal, coordenadora Pra. Deniara, líder André, conjuntos de funções teatro, dança, mídia, pintura e louvor. Exemplo de estrutura, não lançamento de evento real.
- Proposta técnica: denominar conjuntos de funções "Frentes de atuação"; cada frente pode reunir pessoas, funções individuais e, se necessário, um responsável. Frentes podem ser temporárias e não equivalem necessariamente a ministérios permanentes.
- Proposta técnica: evento/ação com título, campus ou abrangência institucional, período, local, coordenação, liderança, frentes, atribuições e histórico. Reutilizar UUID de pessoas já cadastradas e evitar duplicidades; definir forma de cadastro mínimo para externos antes de implementar.
- Coordenação e liderança de evento são funções contextuais, não perfis globais de acesso. Definir competências e delegação no escopo do evento.
- Nenhuma alteração de produção no Supabase foi realizada neste registro.
