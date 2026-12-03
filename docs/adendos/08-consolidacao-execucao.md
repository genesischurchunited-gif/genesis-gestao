# GÊNESIS | GESTÃO

# ADENDO 08 — CONSOLIDAÇÃO DE DECISÕES FUNCIONAIS E EXECUÇÃO

Data: 02/12/2026

## 1. GOVERNANÇA E REGISTRO NO GITHUB

Antes de iniciar a implementação:

* Verifique o cumprimento do Adendo 07.
* Inspecione o estado atual do GitHub, Supabase, homologação e produção.
* Registre integralmente este adendo no repositório.
* Atualize o AGENTS.md, Prompt Mestre, matriz de requisitos, decisões institucionais, status e changelog, conforme suas respectivas finalidades.
* Preserve o histórico integral dos Adendos 01 a 08.
* Registre como aprovadas as decisões expressamente estabelecidas neste documento, independentemente de sua implementação.
* Realize o commit documental antes da implementação.

Não permita que decisões institucionais permaneçam exclusivamente no histórico das conversas do ChatGPT.

O GitHub deverá permitir a continuidade do projeto pelo Work, Codex e demais agentes, bem como a auditoria independente pelo Claude.

Não duplique documentos desnecessariamente.

As decisões mais recentes expressamente aprovadas prevalecem sobre disposições anteriores incompatíveis.

## 2. MODO GENESIANO

Disponibilizar a alternância entre Modo Gestão e Modo Genesiano para todos os usuários com atribuições administrativas, pastorais ou ministeriais.

Estabelecer o Modo Genesiano como modo inicial obrigatório após cada novo login, independentemente do último modo utilizado.

Disponibilizar no Modo Genesiano, conforme as funcionalidades existentes:

* Meu cadastro.
* Atualização dos próprios dados.
* Solicitação de correções cadastrais.
* Minha jornada.
* Assinatura e aceite de termos.
* Agenda da igreja.
* Minha Agenda.
* Minhas escalas.
* Minha disponibilidade.
* Meus ministérios.
* Meu GC.
* Meus documentos.
* Mapa Institucional.
* Notificações pessoais.

Preservar a mesma conta, identidade, UUID e vínculos.

Restringir efetivamente as permissões privilegiadas durante a utilização do Modo Genesiano, inclusive no servidor, nas APIs e nas políticas RLS.

Ao retornar ao Modo Gestão, restaurar somente as competências efetivamente concedidas ao usuário.

Preservar todas as exigências de 2FA anteriormente aprovadas.

A exigência de novo 2FA especificamente pela alternância para o Modo Gestão permanece pendente de decisão institucional.

## 3. GARIMPO MINISTERIAL

O Garimpo deverá ser uma ferramenta facultativa de identificação de potenciais integrantes dos ministérios.

Permitir às lideranças autorizadas:

* Pesquisar Genesianos por habilidades, dons e características compatíveis.
* Adicionar pessoas à lista de potenciais integrantes.
* Retirar pessoas da lista livremente.

O contato inicial deverá ser humano, realizado pela liderança.

Não implementar:

* Obrigatoriedade de abordagem.
* Prazos para abordagem.
* Cobranças de abordagem.
* Lembretes automáticos de abordagem.
* Convites automáticos.
* Obrigatoriedade de registrar conversas, contatos ou justificativas.

O Garimpo não é um processo obrigatório de recrutamento.

A inclusão na lista não constitui vínculo ministerial.

Preservar as regras anteriormente aprovadas para vinculação formal aos ministérios.

## 4. VISITANTES DOS GCs

Não estabelecer limite numérico de visitantes.

Permitir ao líder registrar apenas a quantidade de visitantes externos ou, facultativamente, registrar:

* Nome.
* Telefone.
* Endereço.

Esses dados pessoais não serão obrigatórios.

Evitar dupla contagem entre visitantes identificados e quantitativos agregados.

Não criar automaticamente cadastro de Genesiano para visitantes externos.

Não implementar QR Code ou autorregistro de visitantes nesta etapa.

O registro será realizado pelo líder responsável.

Preservar as regras de privacidade, proteção de dados e ciência do Aviso de Privacidade quando houver coleta de dados pessoais.

## 5. VISITANTES GENESIANOS

Permitir registrar visitantes Genesianos de qualquer congregação da Gênesis, inclusive de outros países.

O líder deverá selecionar:

1. Congregação de origem.
2. Genesiano pertencente à congregação selecionada.

Utilizar o cadastro único existente.

Disponibilizar somente as informações necessárias à identificação da pessoa, sem conceder acesso indevido a dados pessoais ou pastorais de outros campus.

Registrar a visita no histórico do Genesiano.

Preservar seu vínculo formal com o GC de origem.

Não criar vínculo complementar ou transferência automática.

## 6. NOTIFICAÇÕES DE VISITAS

Quando um Genesiano visitar outro GC, notificar automaticamente:

* Líder do GC de origem.
* Coordenador do GC de origem.

Quando a visita ocorrer em outra congregação, notificar adicionalmente o pastor responsável pela congregação de origem.

A notificação deverá informar:

* Nome do Genesiano.
* GC de origem, quando houver.
* GC visitado.
* Congregação visitada.
* Data do encontro.

Exemplo:

“Fulano, integrante do GC Tomba, participou do GC Mangabeira em 02/12/2026.”

Exemplo internacional:

“Fulano, integrante do GC da Gênesis Buenos Aires, participou do GC Mangabeira, na Gênesis Bahia, em 02/12/2026.”

As notificações deverão ser geradas automaticamente a partir do registro de presença.

Não exigir lançamento adicional pelo líder.

Evitar notificações duplicadas.

## 7. PRAZO DE REGISTRO DOS ENCONTROS

Estabelecer o prazo de 24 horas após o horário previsto do encontro semanal para registro de sua realização e frequência.

Após esse prazo:

* Gerar alerta de pendência para o líder.
* Sinalizar a pendência ao coordenador.
* Disponibilizar a informação nos painéis das lideranças superiores competentes.

Na área do coordenador, disponibilizar rotina específica para acompanhamento e cobrança dos registros pendentes.

Distinguir:

* Encontro realizado.
* Encontro não realizado.
* Encontro reagendado.
* Encontro sem registro.

Exigir justificativa quando o encontro não for realizado.

Não presumir que um encontro deixou de acontecer apenas porque ainda não foi registrado.

Preservar o histórico.

## 8. AUSÊNCIAS CONSECUTIVAS

Gerar alerta após três ausências consecutivas de um Genesiano em encontros efetivamente realizados.

Notificar:

* Líder do GC.
* Coordenador do GC.

O alerta terá finalidade de acompanhamento e cuidado.

Não contabilizar como ausência encontros não realizados, cancelados ou com frequência ainda não registrada.

Não aplicar punições, impedimentos ministeriais ou desligamentos automáticos.

## 9. HIERARQUIA E NOMEAÇÃO DOS GCs

Preservar a hierarquia:

Pastor → Supervisores → Coordenadores → Líderes → Participantes.

Permitir vários supervisores por congregação, várias coordenações por supervisor e vários GCs por coordenador.

O pastor responsável e o Master/Gestor autorizado poderão nomear supervisores e coordenadores, respeitando suas competências institucionais.

A nomeação dos líderes de GC será preferencialmente realizada pelo coordenador responsável.

Supervisores, pastores e Masters/Gestores competentes também poderão realizar essas nomeações.

Permitir acúmulo de funções, inclusive:

* Pastor e supervisor.
* Supervisor e coordenador.
* Coordenador e líder de GC.
* Outras combinações compatíveis com as competências institucionais.

Preservar a liderança compartilhada.

Não confundir acúmulo de funções com ampliação irrestrita de permissões.

Preservar as competências da liderança do eixo Conexão & Discipulado.

## 10. FUNÇÕES COMPLEMENTARES

Disponibilizar como funções opcionais:

* Anfitrião.
* Auxiliar de liderança.
* Líder em formação.

Nenhuma dessas funções será obrigatória para funcionamento do grupo.

Não conceder automaticamente competências administrativas ou pastorais em razão dessas atribuições.

## 11. AUTONOMIA DAS CONGREGAÇÕES

Cada congregação poderá criar, editar e administrar seus próprios nomes, perfis e classificações de GCs.

Permitir organizações por:

* Bairro.
* Endereço.
* Região.
* Faixa etária.
* Público específico.
* Outros critérios locais.

Não impor catálogo único obrigatório administrado pela United.

Uma congregação poderá organizar seus GCs geograficamente, enquanto outra poderá utilizar classificações como GC Teens, GC Jovens ou GC Casais.

## 12. CLASSIFICAÇÃO ETÁRIA DOS GCs

Estabelecer as seguintes faixas etárias para fins gerenciais e estatísticos:

* Crianças: até 11 anos.
* Adolescentes: de 12 a 16 anos, inclusive.
* Demais participantes: a partir dos 17 anos.

Essa classificação não modifica a condição jurídica de menor de idade nem as regras de autorização legal e serviço ministerial.

Considerar a idade na data do encontro para os indicadores históricos.

## 13. FREQUÊNCIA DOS GCs

Apresentar separadamente:

* Frequência principal: participantes com 12 anos ou mais.
* Adolescentes: participantes de 12 a 16 anos, já incluídos na frequência principal.
* Crianças: participantes até 11 anos, contabilizados separadamente.
* Total geral de pessoas presentes, incluindo crianças.

Exemplo:

11 participantes com 17 anos ou mais, quatro adolescentes e cinco crianças.

Apresentar:

* Frequência principal: 15.
* Adolescentes: 4.
* Crianças: 5.
* Total geral: 20.

Não contabilizar crianças no indicador principal.

Não somar novamente os adolescentes ao total principal.

Permitir registro quantitativo de visitantes por faixa etária, sem identificação nominal obrigatória.

Quando não houver informação etária, não presumir ou inventar idade.

## 14. CAPACIDADE DE REFERÊNCIA

Manter a capacidade de referência de 16 participantes formalmente vinculados, considerando somente pessoas com 12 anos ou mais.

Excluir do cálculo:

* Crianças até 11 anos.
* Visitantes.
* Pessoas sem vínculo formal ativo.

Gerar alerta quando o quantitativo ultrapassar 16 participantes.

Não bloquear novos vínculos.

Não determinar multiplicação automaticamente.

## 15. INDICADORES E DASHBOARDS

Disponibilizar indicadores de:

* Total de Genesianos ativos.
* Genesianos vinculados a GCs.
* Genesianos sem GC.
* Percentual de integração.
* Crianças vinculadas.
* Adolescentes vinculados.
* Demais participantes vinculados.
* Frequência principal.
* Frequência de crianças.
* Frequência de adolescentes.
* Total geral de presentes.
* Visitantes externos.
* Visitantes Genesianos.
* Visitas entre congregações.
* GCs acima da capacidade de referência.
* Encontros previstos.
* Encontros realizados.
* Encontros não realizados.
* Encontros sem registro.
* Pendências de lançamento.
* Ausências consecutivas.
* Multiplicações.
* Evolução histórica.

Considerar todos os Genesianos ativos, inclusive crianças, no indicador geral de integração, permitindo análises específicas por faixa etária.

Permitir filtros por congregação, supervisão, coordenação, GC e período.

Coordenadores e supervisores deverão ter acesso aos indicadores agregados e aos registros nominais correspondentes às suas competências.

Distinguir pessoas únicas, vínculos, frequência e participações.

## 16. PRESERVAÇÃO DAS DECISÕES ANTERIORES

Preservar integralmente as regras aprovadas nos adendos anteriores, especialmente:

* Vínculo formal único com GC.
* Possibilidade de visitas a outros GCs.
* Participação de menores abrangida pela autorização geral aplicável.
* Endereço dos GCs disponível aos Genesianos autenticados da congregação.
* Agenda própria dos GCs, sem inclusão automática na Agenda geral.
* Multiplicação autorizada pelas lideranças competentes.
* Distribuição de participantes na multiplicação sem aceite individual obrigatório, com notificação.
* Confidencialidade pastoral.
* Histórico de vínculos.
* Mapa Institucional.
* Alertas de atualização de processos.
* Escalas de Serviço.

Não solicitar novamente decisões já aprovadas.

## 17. ATUALIZAÇÃO DOS PROCESSOS INSTITUCIONAIS

Identificar os processos afetados pelas alterações deste adendo.

Atualizar ou gerar alertas de revisão, especialmente em:

* Gestão de GCs.
* Registro de encontros.
* Frequência.
* Acompanhamento de participantes.
* Visitas entre congregações.
* Multiplicação.
* Nomeação de lideranças.
* Garimpo ministerial.
* Usuários e Permissões.
* Modo Genesiano.
* Notificações.
* Indicadores institucionais.

Preservar os requisitos de versionamento, revisão e alertas estabelecidos no Adendo 03.

## 18. IMPLEMENTAÇÃO E PUBLICAÇÃO

Preservar:

* Supabase Free.
* PostgreSQL.
* Supabase Auth.
* GitHub.
* Cloudflare Pages.
* RLS.
* 2FA.
* Cadastro único.
* Estrutura multicampus.
* Design System 2.0.
* Matriz de permissões.
* Integridade dos dados.
* Custo de infraestrutura de R$ 0.

Prossiga com autonomia nas funcionalidades aprovadas.

Não interrompa a execução por pendências que não impeçam o desenvolvimento.

Utilize dados fictícios em homologação.

Preserve a autorização anteriormente concedida para publicação em produção das funcionalidades integralmente homologadas, condicionada à segurança, integridade dos dados, ausência de regressões e possibilidade de reversão.

Não publique funcionalidades incompletas ou insuficientemente testadas.

Não reconstrua funcionalidades existentes sem necessidade comprovada.

## 19. ENTREGÁVEIS

Apresente:

* Commit do registro documental deste adendo.
* Links dos documentos oficiais atualizados.
* Prompt Mestre consolidado.
* Matriz de requisitos atualizada.
* Versão atual de homologação.
* Versão atual de produção.
* Funcionalidades efetivamente implementadas.
* Evidências dos testes.
* Commits de implementação.
* Processos institucionais afetados.
* Alertas de revisão.
* Pendências técnicas.
* Somente as decisões institucionais que ainda dependam do responsável pelo projeto.

## 20. DIRETRIZ FINAL

O GitHub deverá representar fielmente todas as decisões aprovadas, mesmo antes de sua implementação.

Toda evolução funcional deverá possuir documentação correspondente, requisitos identificados, histórico, evidências e situação atualizada.

Não permita que a documentação fique atrás da evolução do código.

Permita que Work, Codex e Claude compreendam o projeto a partir do próprio repositório, sem depender das conversas anteriores.

Execute efetivamente. Não se limite a diagnósticos ou planos.

Amamos, Acolhemos, Servimos e Influenciamos.

FIM DO ADENDO 08
