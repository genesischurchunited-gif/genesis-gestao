# Auditoria de estabilização — Gênesis | Gestão 0.5.2

## Incidentes corrigidos

Na versão 0.5.1, os scripts de Autocadastro e Recuperação de Senha servidos em produção configuravam o Supabase de homologação. As páginas oficiais permitiam conexões somente com o projeto de produção, causando falha no navegador. A versão 0.5.2 concentra a configuração nas páginas de entrada, autocadastro, recuperação e Agenda pública. A autenticação e as permissões continuam no projeto oficial, sem migração de banco.

A tela autenticada agora oferece nova tentativa se falhar a consulta de permissões. A alternância de modo mostra o erro em aviso visível, bloqueia cliques simultâneos e reconstrói a área de acordo com o contexto devolvido pelo servidor. O painel continua protegido no servidor.

## Matriz de critérios operacionais revisados

Esta é uma amostra explícita de critérios prioritários, com comparação do código publicado, testes de interface e evidência transacional registrada nas versões anteriores. O percentual é **critérios plenamente confirmados ÷ critérios selecionados**. Pendências, itens parciais e itens sem teste contam zero. Os números medem a cobertura deste recorte. O percentual integral dos adendos exige auditoria de todos os requisitos do catálogo e validação por perfil no site publicado. Para o Adendo 02, a fonte integral ainda não está no repositório.

| Adendo | Critérios confirmados | Critérios restantes da amostra | Cobertura |
| --- | --- | --- | --- |
| 01 · Fundação e cadastro | Seleção de campus e configuração de autocadastro pelo banco oficial. Recuperação direcionada ao projeto correto. | Fluxo externo de recuperação até troca de senha; jornada completa; autorizações e serviço de menores. | 2/5 · 40% |
| 02 · Jornada e documentos | Evidência parcial de jornada configurável no Mapa. | Fonte integral, documentos, coberturas funcionais e perfis. | Não calculável |
| 03 · Mapa e processos | Exibição de eixos e processos; edição e registro de revisão. | Cobertura documental de todos os processos; lembretes e destinatários completos; aceite por perfil no domínio oficial. | 2/5 · 40% |
| 04 · Agenda | Navegação mensal, semanal, diária e lista; reservas com conflitos; separação entre agenda pública e gestão. | Gestão integral de recorrências e espaços; integração Google Calendar; lançamento e indicadores de público integrados à Agenda. | 3/6 · 50% |
| 05 · Escalas | Configuração de necessidade por ocorrência e disponibilidade individual. | Condições de elegibilidade completas; escala interministerial compartilhada em todos os módulos; fluxos de solicitação e substituição conforme últimas decisões; layout aprovado integral. | 1/5 · 20% |
| 06 · GCs | Acompanhamento com justificativa; consulta restrita por perfil; separação da Agenda geral. | Cobertura integral da hierarquia, indicadores, multiplicação e instrumentos de autorização. | 3/7 · 43% |
| 07 · Governança | Fonte versionada; organização de decisões e requisitos; trilha de auditoria. | Revisão externa independente concluída; cobertura verificável de todo o catálogo. | 3/5 · 60% |
| 08 · Consolidação | Início no modo restrito no servidor; controle de prazo e distinção de ausência; visitas e avisos de origem. | Fluxo completo de visitante externo com política de dados; Garimpo; indicadores e classificações integralmente integrados. | 3/6 · 50% |
| 09 · Segurança e autoescala | Alternância sem desafio adicional; operações críticas protegidas nos casos testados; limites do ciclo mensal calculados. | Cobertura integral da matriz 2FA; ocupação concorrente de vaga; permuta e substituição; WhatsApp e indicadores completos. | 3/7 · 43% |
| 10 · Worship, Agenda e Zeladoria | Profissões pesquisáveis e múltiplas; retirada da autodeclaração da Trilha. | Validação de Trilha pelo módulo de origem; escala fiel ao protótipo; repertórios/medleys e ensaios; suspensão e manutenção. | 2/6 · 33% |
| 11 · Comunicação e Legacy Kids | Fila auditada e complementos; indicadores filtráveis existentes; configuração de turmas com limite. | Escala compartilhada; integração Eventos; Biblioteca; atendimento e etiquetas Kids; antecedência e aprovações delegadas. | 3/8 · 38% |
| 12 · Serviço Voluntário | Contagem única por ocorrência e revisão; Turmas nas telas ativas do Legacy Kids. | Escalas completas e serviço do dia; checklist e ocorrências; auditoria Kids; auditoria Connect; integração de Demandas; Design System 2.1 retroativo módulo a módulo. | 2/8 · 25% |

## Evidências de estabilização

Teste Chromium da candidata em 390, 768 e 1440 px com API simulada, incluindo falha e recuperação da consulta de permissões. Cobertura adicional de navegação, Agenda, GCs, Mapa, cadastro, Serviço Voluntário, Comunicação e Turmas. A verificação de autoria e permissões de operações sensíveis usa ensaios transacionais das versões anteriores. Na produção, conferir as interações públicas com os serviços de origem e o bloqueio de rotas privadas sem autenticação. Ainda falta uma sessão institucional real para validar os fluxos autenticados no navegador publicado.

## Reversão

Não há alteração de esquema ou dados. A reversão de arquivos é possível pelo Cloudflare Pages. A 0.5.1 contém o defeito de conexão de Autocadastro e Recuperação. Se for preciso reverter outra parte do pacote, preservar a configuração unificada de produção e as URLs com versão dos scripts.
