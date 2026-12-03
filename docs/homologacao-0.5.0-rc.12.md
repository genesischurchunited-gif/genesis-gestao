# Gênesis | Gestão · 0.5.0-rc.12

[Homologação](https://homologacao-0-5.genesis-gestao.pages.dev/) · [Adendo 09](https://github.com/genesischurchunited-gif/genesis-gestao/blob/4addda1bafb34a998016426cc0ba38872118c103/docs/adendos/09-escalas-autoescala-seguranca.md)

## Matriz de 2FA

| Operação | Aplicação na candidata |
| --- | --- |
| Nomear ou revogar Master | 2FA obrigatório por decisão. A RPC de gestão do Master ainda não está disponível no esquema. |
| Administrar permissões críticas | TOTP recente em concessão de `admin_campus` e `auditor`, e na revogação destes ou da gestão e administração globais. A concessão global continua fora da RPC. Visualizador e operador de campus usam AAL1, com competência e auditoria. As revogações de alto impacto preservam a proteção já existente. |
| Exportar dados pessoais ou backups | 2FA obrigatório por decisão. Nenhum novo endpoint de exportação ou backup nesta entrega. |
| Alterar estruturalmente políticas de segurança | 2FA obrigatório por decisão. A revisão não abriu um endpoint para mudar RLS ou políticas. |
| Exclusões em massa ou operações irreversíveis de alto impacto | 2FA obrigatório por decisão. A revisão não abriu endpoints desse tipo. |
| Operações ordinárias | Aprovar autocadastro, transferir vínculo, registrar situação eclesiástica, consultar auditoria, configurar a estrutura de GCs e cadastrar função ministerial no catálogo técnico existente aceitam AAL1. Preservam autorizações, proteção no banco e auditoria aplicável. |
| Alternância de modo | Mantém Modo Genesiano no login e alternância por competência concedida, sem novo TOTP específico. A autorização em cada RPC continua obrigatória. |

## Calendário de Escalas

Em Agenda → Necessidades de serviço, o calendário do ciclo para o mês seguinte usa o fuso local do campus. A autoescala teria quatro dias a partir do dia de abertura. Seguem três dias de ajustes e o dia-limite de publicação. O horário adotado para transições é meia-noite local, com o dia de publicação inclusivo. Esta entrega calcula e exibe as datas. A abertura de vagas, os fluxos de adesão e os avisos automáticos ainda precisam ser implementados.

## Evidências e reversão

Migração `supabase/migrations/20261203010441_adendo09_2fa_e_ciclo_escala_rc12.sql`. Ensaios SQL transacionais no PostgreSQL com dados fictícios para AAL1, TOTP vencido, TOTP recente, sessão inválida, calendário de meses de 28 a 31 dias, autocadastro, troca de modo, GC e Agenda. Chromium com API simulada em 390, 768 e 1440 px, incluindo o calendário de Escalas na Agenda e regressões de autenticação e navegação. Dois alertas de revisão em Segurança e 2FA e Elaboração de Escalas.

Para reverter, restaurar os ativos da rc.11 e aplicar `supabase/homologacao/reverter-adendo09-rc12.sql` para restabelecer contratos anteriores de 2FA. A API de cálculo é aditiva e pode permanecer sem uso. Produção permanece na rc.5. Custo adicional de infraestrutura R$ 0.
