# Gênesis | Gestão — Homologação 0.5.0-rc.2

02/12/2026 · Adendo ao Prompt Mestre · Branch `homologacao-0-5`

[Ambiente de homologação](https://homologacao-0-5.genesis-gestao.pages.dev/)

## Escopo entregue

- TOTP nativo do Supabase para as operações já existentes de aprovação de autocadastro, transferência, alteração de situação eclesiástica de terceiros, concessão e revogação de acesso e consulta de auditoria. As permissões existentes por escopo continuam valendo. A política nova se aplica no servidor também ao acesso direto por API.
- A sessão reforçada tem validade máxima de quatro horas a partir da prova TOTP registrada no JWT autenticado. O servidor exige reconfirmação após 30 minutos sem uso de operações protegidas. A sessão comum permanece disponível para ações autorizadas. A interface solicita o código na aprovação e na transferência, com possibilidade de cancelar. O cadastro inicial do autenticador usa uma chave exibida na janela de confirmação.
- A idade mínima aprovada para serviço foi registrada no catálogo dos 24 componentes e é exibida na Estrutura institucional e nos Eixos. A regra trata de serviço nas equipes. A validação no futuro vínculo ministerial ainda depende do fluxo correspondente.
- A tela **Revisão de processos** da United mostra quatro alertas registrados nesta versão, com regra, documento relacionado, versão, situação e revisão a designar. Os alertas são cadastrados por migração revisada. A base exige evidência de revisão para marcar um registro como atualizado. A gestão de revisores e a atualização pelo painel ainda estão pendentes.

## Evidências e limites

| Teste | Resultado |
|---|---|
| SQL transacional em homologação | Cadastro de adulto e menor, aprovação com TOTP recente, recusa de AAL1 e de TOTP vencido, restrição de campus, escopo United, idade dos 24 componentes, alertas e restrições sobre a tabela de sessões. As fichas do teste são revertidas. |
| Auth e RPC reais de homologação | Uma conta fictícia matriculou e verificou um fator TOTP nativo. A sessão real AAL2 apresentou `totp` no JWT e passou pela proteção. A sessão comum manteve acesso à fila e recebeu 403 na aprovação. O campus alheio recebeu 403 mesmo com TOTP. |
| Navegador automatizado e API simulada | Código incorreto, cancelamento, repetição da mesma operação, navegação dos alertas, responsividade em 1440, 768 e 390 px e regressão de Gestão e Eixos. Pendentes testes autenticados na interface publicada com todos os perfis. |
| Produção e e-mail | Sem migrações produtivas. Confirmação e recuperação por destinatários externos ainda pendentes. |

## Migrações e reversão

- `20261202103000_totp_operacoes_existentes.sql`: contexto reforçado por sessão e proteção das rotas existentes.
- `20261202103100_idade_servico_ministerial.sql`: parâmetro de idade no catálogo existente.
- `20261202103200_impactos_processos.sql`: registro privado de impactos e rota de consulta da United.
- Os scripts em `supabase/homologacao/reverter-*-20261202.sql` restauram os contratos anteriores e preservam os registros de teste, parâmetros e histórico. Aplicar somente em homologação, junto com a reversão da interface para a rc.1.

## Pendências por requisito

| Área | Situação |
|---|---|
| Matriz completa de Master, Gestor, Operador, Consulta e atribuições eclesiásticas | Ainda não implementada. Os papéis legados e o isolamento por campus continuam vigentes. Delegação, proteção do último Master, revogação por papel e testes de todos os perfis ainda não concluídos. |
| Segundo fator | Parcial. Operações existentes protegidas na base atual. Faltam operações ainda sem fluxo, autenticador de reserva configurável pela área pessoal, recuperação administrativa e a definição das operações que exigirão reconfirmação individual. |
| Pessoas, termo e menores | Parcial. Mantém o Cadastro Único e os vínculos preexistentes. Edição autônoma integral, autorização geral de menores, transição aos 18 anos, assinatura e PDF ainda não concluídos. A abertura e os usos regulados dependem das validações institucionais e jurídicas do adendo. |
| Ministérios, GCs e formação | Parcial. Parâmetros de idade e consulta de lideranças disponíveis. Vínculos, elegibilidade, dispensas, critérios de implantação, pausas, afastamentos e serviço temporário ainda não integrados. |
| Mapa e processos | Parcial. Catálogo e lideranças de eixo consultáveis. Faltam pastores, situação operacional, fluxogramas com documentos, registro de revisão pela interface e sugestões automáticas de impacto. |
| Abertura pública | Bloqueada até aviso oficial, validação de privacidade, teste completo de e-mail externo, prevenção de abuso, jornada de acolhimento aprovada e autorização de publicação. |

Não houve contratação de serviço nesta entrega. Foi reutilizada a infraestrutura de homologação de custo mensal informado de R$ 0. O rollout produtivo é uma decisão independente.
