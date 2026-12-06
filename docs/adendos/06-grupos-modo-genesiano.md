# GÊNESIS | GESTÃO

# ADENDO 06 — GRUPOS DE CRESCIMENTO E MODO GENESIANO

Data: 02/12/2026

## 1. DIRETRIZES DE IMPLEMENTAÇÃO

Prossiga com a implementação evolutiva do Gênesis | Gestão, preservando o Prompt Mestre e os Adendos 01 a 05.

As decisões expressamente aprovadas neste adendo prevalecem sobre regras anteriores incompatíveis.

Preservar a infraestrutura existente, o Design System 2.0, a estrutura multicampus, o cadastro único de Genesianos, a matriz de permissões, a segurança e o custo de infraestrutura de R$ 0.

Não reconstruir o sistema nem duplicar registros.

## 2. GRUPOS DE CRESCIMENTO

Implementar o módulo Grupos de Crescimento, integrado ao eixo Conexão & Discipulado.

Organizar suas funcionalidades em:

* Painel de GCs.
* Cadastro e relação de grupos.
* Supervisões.
* Coordenações.
* Lideranças.
* Participantes.
* Encontros e frequência.
* Multiplicações.
* Alertas e pendências.
* Indicadores.

Utilizar os registros existentes de Genesianos, Igrejas, Ministérios e demais estruturas institucionais.

## 3. HIERARQUIA DOS GCs

Implementar a seguinte estrutura:

Pastor responsável → Supervisores → Coordenadores → Líderes de GCs → Participantes.

* Cada pastor poderá acompanhar várias supervisões.
* Cada supervisor poderá acompanhar várias coordenações.
* Cada coordenador poderá acompanhar vários GCs.
* Cada líder acompanhará seu respectivo grupo.
* O campus poderá possuir vários supervisores e coordenadores.
* Preservar a possibilidade de liderança compartilhada.
* Preservar as competências da liderança do eixo Conexão & Discipulado.

Não estabelecer quantidade fixa de grupos, coordenações ou supervisões.

Preservar o histórico das atribuições.

## 4. PERMISSÕES

Coordenadores e supervisores deverão visualizar indicadores agregados e informações nominais dos participantes, respeitando suas respectivas abrangências.

O coordenador visualizará os GCs sob sua coordenação.

O supervisor visualizará todas as coordenações e respectivos GCs sob sua supervisão.

Pastores e demais autoridades visualizarão as informações conforme suas competências institucionais.

Preservar a confidencialidade pastoral e aplicar efetivamente as permissões no servidor, nas APIs e nas políticas RLS.

## 5. CADASTRO DOS GCs

Prever:

* Nome e identificador único.
* Campus.
* Perfil do grupo.
* Situação.
* Lideranças.
* Coordenação.
* Supervisão correspondente.
* Endereço e localização.
* Dia e horário semanal.
* Data de início.
* Capacidade de referência.
* Histórico e origem do grupo.

Preservar as regras anteriores de implantação, funcionamento ativo e encerramento.

Não excluir grupos com histórico de funcionamento.

## 6. VÍNCULO DOS GENESIANOS

Cada Genesiano poderá possuir somente um vínculo formal ativo com GC.

Permitir visitas a outros GCs, sem constituição de vínculo adicional.

Exemplo: um Genesiano vinculado ao GC A poderá participar de um encontro do GC B como visitante, preservando seu vínculo original.

Não criar cadastros pessoais duplicados.

Preservar o histórico de vínculos e transferências.

A ausência de vínculo com GC gera acompanhamento, mas não impede automaticamente o serviço ministerial.

## 7. PARTICIPAÇÃO DE MENORES

Permitir a participação de menores, inclusive em GCs específicos, como GC Teens.

Utilizar a autorização geral concedida pelo responsável legal no cadastro.

Não exigir autorização adicional específica para ingresso em GC ou participação em cada encontro regular.

Verificar a abrangência jurídica da autorização existente e identificar eventual necessidade de adequação documental.

Não confundir participação em GC com serviço ministerial.

Preservar a idade mínima de 18 anos para serviço no componente GC, conforme as regras anteriores.

## 8. CAPACIDADE DOS GCs

Estabelecer 16 participantes formalmente vinculados como capacidade de referência inicial.

Permitir grupos com mais de 16 participantes.

Gerar alerta quando esse quantitativo for ultrapassado, sem bloquear novos vínculos ou determinar multiplicação automática.

Considerar exclusivamente participantes formalmente vinculados.

Não incluir visitantes no cálculo da capacidade.

Exemplos:

* 14 participantes vinculados e 6 visitantes: grupo abaixo da capacidade de referência.
* 20 participantes vinculados e 2 visitantes: grupo acima da capacidade de referência.

Disponibilizar os alertas às lideranças competentes.

## 9. LOCALIZAÇÃO

Permitir que qualquer Genesiano autenticado do respectivo campus consulte o endereço completo dos GCs.

Não restringir essa informação exclusivamente aos integrantes do grupo.

Não divulgar automaticamente endereços residenciais em páginas públicas.

Preservar a privacidade e as autorizações aplicáveis aos anfitriões.

Permitir busca por nome, bairro, região, dia e horário.

## 10. ENCONTROS SEMANAIS

Cada GC deverá possuir programação semanal de encontros, com dia e horário definidos.

Gerar automaticamente as ocorrências previstas.

Para cada ocorrência, permitir ao líder informar:

* Encontro realizado.
* Encontro não realizado.
* Encontro reagendado.
* Frequência dos participantes.
* Quantidade de visitantes.
* Justificativa obrigatória quando o encontro não for realizado.

Distinguir encontro não realizado de ausência de lançamento.

Não presumir que um encontro deixou de acontecer apenas porque o líder ainda não registrou sua realização.

Preservar o histórico das ocorrências.

## 11. CONTROLE SEMANAL E PENDÊNCIAS

Não aguardar 30 dias para identificar ausência de registros.

Após a data prevista de cada encontro, identificar a ausência de lançamento e gerar pendência para o líder responsável.

O líder deverá receber notificação para informar a realização ou não realização do encontro.

Caso não tenha ocorrido, deverá registrar a justificativa.

Na área do coordenador, disponibilizar uma rotina específica de acompanhamento e cobrança das pendências dos líderes sob sua responsabilidade.

O coordenador deverá conseguir identificar:

* GCs com encontros previstos.
* Encontros realizados.
* Encontros não realizados.
* Encontros sem registro.
* Justificativas pendentes.
* Líderes com registros pendentes.

Os supervisores deverão visualizar essas informações consolidadas por coordenação, com possibilidade de detalhamento.

Preservar adicionalmente o alerta de 30 dias como indicador de interrupção prolongada do funcionamento.

Não inativar automaticamente um GC pela ausência de encontros.

## 12. FREQUÊNCIA E VISITANTES

Preparar registro individual de frequência dos participantes vinculados.

Distinguir presenças, ausências, justificativas e registros pendentes.

Permitir registro de visitantes separadamente.

Quando o visitante já for Genesiano, utilizar seu cadastro existente.

Não criar automaticamente cadastro de Genesiano para visitantes externos.

Não contabilizar ausência individual em encontro não realizado.

Disponibilizar informações nominais e agregadas conforme as competências da liderança.

## 13. MULTIPLICAÇÃO DOS GCs

Permitir planejamento e efetivação de multiplicações.

As autoridades competentes para aprovação incluem:

* Coordenador de GCs.
* Supervisor de GCs, dentro de sua abrangência.
* Líder do eixo Conexão & Discipulado, dentro de sua competência.
* Pastor responsável pelo campus.
* Autoridades hierarquicamente superiores, respeitando suas atribuições.

O líder do GC multiplicador também poderá participar da definição da distribuição dos integrantes.

Permitir que as lideranças competentes definam quais participantes permanecerão no grupo de origem e quais serão direcionados aos novos grupos.

A transferência decorrente de multiplicação aprovada não exigirá aceite individual do participante.

Entretanto, cada Genesiano afetado deverá receber notificação obrigatória informando a mudança de GC.

Preservar a identidade pessoal, o histórico dos vínculos e a genealogia dos grupos.

Permitir que um GC origine mais de um novo grupo.

Não determinar multiplicação exclusivamente pela quantidade de participantes.

A regra de dispensa de aceite aplica-se especificamente às transferências decorrentes de multiplicações aprovadas, não alterando automaticamente as regras gerais de ingresso e vinculação.

## 14. AGENDA DOS GCs

Os encontros dos GCs deverão aparecer exclusivamente na área própria de Grupos de Crescimento.

Não exibir automaticamente os encontros na Agenda geral do campus.

Reutilizar, quando tecnicamente compatível, a estrutura de ocorrências e recorrências da Agenda institucional, sem duplicar registros.

A integração técnica não implica exibição na Agenda geral.

Não alterar as regras de visibilidade dos demais tipos de atividades.

## 15. INDICADORES

Desenvolver painel com indicadores de:

* GCs ativos.
* GCs em implantação.
* GCs interrompidos.
* Supervisões.
* Coordenações.
* Lideranças.
* Genesianos vinculados.
* Genesianos sem GC.
* Percentual de integração.
* Encontros previstos.
* Encontros realizados.
* Encontros não realizados.
* Encontros sem registro.
* Frequência individual e agregada.
* Visitantes.
* GCs acima de 16 participantes vinculados.
* Multiplicações.
* Evolução histórica.
* Pendências de registro.

Permitir filtros por campus, supervisão, coordenação, GC, liderança e período.

Os indicadores deverão permitir acesso ao detalhamento correspondente, conforme as permissões.

Distinguir pessoas únicas, vínculos e participações.

Não utilizar dados fictícios em produção.

## 16. ACOMPANHAMENTO PASTORAL

Preservar a possibilidade de acompanhamento dos participantes pelas lideranças competentes.

Separar informações operacionais de informações pastorais confidenciais.

Não conceder automaticamente acesso a registros de gabinete.

Não permitir que líderes de GC determinem impedimentos ministeriais.

Não transformar ausências em punições, desligamentos ou avaliações espirituais automáticas.

## 17. MODO GESTÃO E MODO GENESIANO

Implementar, prioritariamente, a possibilidade de o Master alternar entre a experiência administrativa e a experiência de um Genesiano comum.

Disponibilizar a opção diretamente no menu do usuário, no computador e no celular.

### Modo Gestão

Preservar as competências administrativas, pastorais e ministeriais concedidas.

Manter as modalidades de navegação Gestão e Eixos.

### Modo Genesiano

Apresentar a experiência efetiva de usuário comum, incluindo, conforme funcionalidades implementadas:

* Meu cadastro.
* Minha jornada.
* Minha Agenda.
* Minhas escalas.
* Minha disponibilidade.
* Meus ministérios.
* Meu GC.
* Meus documentos.
* Mapa Institucional.
* Notificações pessoais.

Utilizar a mesma conta, o mesmo UUID e os mesmos vínculos.

Permitir retorno ao Modo Gestão.

Não criar conta adicional.

Restringir efetivamente as permissões administrativas durante a utilização do Modo Genesiano.

Não realizar apenas ocultação visual dos menus.

Aplicar restrições no servidor, nas APIs e nas políticas de acesso.

Preservar o segundo fator nas operações protegidas.

Testar múltiplas abas, sessões simultâneas e tentativas de acesso direto às funcionalidades administrativas.

Não confundir alternância de modo com simulação de permissões ou utilização da identidade de outra pessoa.

## 18. DESIGN SYSTEM 2.0

Preservar:

* Cabeçalho preto.
* Identidade visual da Gênesis.
* Menu lateral compacto e expansível.
* Seletor único de campus.
* Indicadores compactos.
* Filtros combináveis.
* Tabelas pesquisáveis.
* Gráficos interativos.
* Aproveitamento integral da área útil.
* Responsividade para celular e computador.

Utilizar a referência funcional do Eklesia quanto à densidade e organização das informações, sem copiar sua identidade visual.

Preservar a nomenclatura Genesianos em substituição ao módulo Pessoas.

## 19. MAPA INSTITUCIONAL E PROCESSOS

Atualizar o Mapa Institucional com:

* Estrutura hierárquica dos GCs.
* Pastores.
* Supervisores.
* Coordenadores.
* Lideranças.
* Fluxo de vinculação.
* Fluxo de encontros semanais.
* Fluxo de acompanhamento de pendências.
* Fluxo de multiplicação.
* Documentos institucionais relacionados.

Não exibir relações nominais de participantes no Mapa Institucional.

Toda alteração no sistema que afete um processo institucional deverá gerar alerta de necessidade de revisão ou registro de atualização efetivamente realizada.

Preservar os lembretes de revisão a cada sete dias, conforme o Adendo 03.

## 20. ORDEM DE IMPLEMENTAÇÃO

Priorizar:

1. Alternância entre Modo Gestão e Modo Genesiano.
2. Estrutura hierárquica dos GCs.
3. Cadastro e organização dos grupos.
4. Vínculo único dos participantes.
5. Programação semanal.
6. Registro de encontros e frequência.
7. Central de pendências dos coordenadores.
8. Supervisão consolidada.
9. Capacidade de referência e alertas.
10. Multiplicação e notificações.
11. Indicadores.
12. Mapa Institucional e processos.

Continuar paralelamente as funcionalidades pendentes dos Adendos 01 a 05, conforme dependências técnicas e autorizações existentes.

## 21. DECISÕES AINDA NÃO VALIDADAS

Não considerar automaticamente aprovadas todas as 65 propostas do questionário preliminar do Adendo 06.

Manter identificadas as decisões residuais, especialmente:

* Catálogo de perfis de GCs.
* Atribuições complementares de anfitriões e auxiliares.
* Regras de nomeação das lideranças.
* Prazo exato para lançamento semanal.
* Alertas por ausências individuais consecutivas.
* Fórmulas definitivas de alguns indicadores.
* Extensão do Modo Genesiano aos demais perfis privilegiados.
* Comportamento inicial do modo após login.
* Requisitos adicionais de autenticação na alternância.

Apresentar essas questões de forma consolidada para validação, sem interromper funcionalidades independentes já aprovadas.

## 22. SEGURANÇA, TESTES E HOMOLOGAÇÃO

Inspecionar as estruturas existentes no Supabase e GitHub antes de criar migrações.

Reutilizar tabelas, funções e relacionamentos compatíveis.

Testar:

* Hierarquia e abrangência das lideranças.
* Isolamento entre campus.
* RLS e APIs.
* Vínculo único com GC.
* Participação como visitante.
* Proteção de menores.
* Controle semanal.
* Alertas e pendências.
* Justificativas.
* Capacidade de referência.
* Multiplicação.
* Notificação de transferência.
* Preservação de históricos.
* Alternância segura entre modos.
* Responsividade.
* Integração entre módulos.

Utilizar dados fictícios em homologação.

Preservar autorizações de execução já concedidas dentro de seus respectivos escopos.

Caso sejam necessárias autorizações complementares, reuni-las em uma única solicitação.

Não publicar em produção sem autorização específica.

## 23. ENTREGÁVEIS

Apresentar:

* Diagnóstico atualizado.
* Matriz de aderência aos adendos.
* Funcionalidades implementadas.
* Versão e commit.
* Link de homologação.
* Migrações realizadas.
* Evidências dos testes.
* Evidências de segurança.
* Processos afetados.
* Alertas de revisão.
* Pendências efetivas.
* Decisões ainda necessárias.
* Estratégia de reversão.
* Confirmação de custo zero.

## 24. DIRETRIZ FINAL

Execute todas as funcionalidades tecnicamente viáveis dentro do escopo autorizado.

Não interrompa a execução a cada etapa concluída.

Não solicite novamente decisões já aprovadas.

Não invente regras institucionais.

Não apresente funcionalidades incompletas como concluídas.

Preserve a identidade, a segurança, a integração e a simplicidade do Gênesis | Gestão.

Amamos, Acolhemos, Servimos e Influenciamos.

FIM DO ADENDO 06


## Complemento de 06/12/2026 — supervisão e pastor responsável

**GC10 — Acúmulo de Pastor responsável e Supervisor.** A mesma pessoa, identificada pelo mesmo ID do Cadastro Único, pode exercer os dois papéis na mesma supervisão, desde que satisfaça os requisitos e o escopo autorizado de ambos. Os papéis permanecem distintos na hierarquia lógica, nas atribuições, permissões e no histórico; não duplicar ficha nem atribuição idêntica. Preservar todas as demais validações, inclusive campus e competência; não generalizar o acúmulo a outros cargos. Não presumir a causa da restrição relatada: a Engenharia deve localizar a validação no formulário e/ou servidor e corrigir apenas a incompatibilidade. Organogramas e relatórios devem mostrar os dois papéis sem autorreferência hierárquica de pessoa ou duplicação da fonte de cadastro. Testar selecionar a mesma pessoa nos dois campos, salvar e reabrir a supervisão, confirmar os dois papéis e o mesmo ID, repetir o salvamento sem duplicação, testar pessoas distintas e rejeitar perfis/campi não autorizados. Fonte: DIR-GC-ACUMULO-SUPERVISAO-PASTOR-20261206, SOL.txt no commit a350d4f, blob 0bcc49c0d5bc0dd3b648371c2d567493dfd8e483.


## Complemento — Quero participar no Modo Genesiano (06/12/2026)

Conforme DIR-GENESIANO-PARTICIPACAO-GC-MINISTERIO-20261206, o Genesiano pode manifestar interesse de contato exclusivamente em GC com liderança habilitada do campus autorizado, sem acompanhamento do pedido pelo autor e sem vínculo automático. Sem líder habilitado, não permitir envio. Menor pode manifestar conforme autorização legal existente; caso contrário, pelo responsável legal autorizado. Preservar ficha única, visita, transferência, concordância e vínculo formal único. Meus ministérios permite descoberta e consulta de vínculos próprios, sem pedidos de ingresso ou interesse ministerial, mantendo A01 §15. Ver especificação v1.0 e matriz correspondentes.
