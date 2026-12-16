# Histórico de versões

## 0.5.8-rc.80 · homologação · Intercessão V01 (entrada autenticada)

- Pedido de oração ou Gratidão/testemunho, identificado ou anônimo, pela área autenticada. Atalho **Pedido de oração** no Início Genesiano. Entrada pública fechada até a validação de privacidade.
- Caixa de oração por campus para intercessores ativos, sem autor; registro "Orei por este pedido" individual e idempotente; ciclo de 15 dias calculado no servidor.
- Liderança (Modo Gestão): painel por período e categoria sem ranking, testemunhos, histórico, reativação, extrato anonimizado com aviso literal e encorajamento ao autor identificado.
- Anônimo sem autor e sem auditoria ligada ao pedido. Admin e Master sem acesso ao conteúdo.
- Migração `20261216120000_intercessao_v01`; reversão `supabase/homologacao/reverter-intercessao-v01.sql`. Teste `intercessao_v01.sql` 🟢; Chromium isolado 23/23 🟢; regressões 🟢. Matriz em `docs/homologacao-intercessao-v01.md`.
## 0.5.8-rc.79 · homologação · Botão do ato inaugural 954415a e rótulo Master United

- Somente cliente (`login.js`), sem migração. O contexto consulta `meu_titular_united()`; se a RPC não existir, nada muda para o usuário.
- Com `?ato=954415a`, a operadora designada vê **Confirmar ato inaugural 954415a**; o clique exige o código TOTP e chama `confirmar_ato_954415a`.
- Titular Master United em Modo Gestão: cabeçalho **Modo Gestão · Master United**.
- Origem: pacote 40a02e2 (Engenheiro 02) revisado em r1 (`preparacao/master-inaugural/`, b61a75b). Ensaio isolado com Supabase Auth real e TOTP real 54/54; regressão de login no Chromium 🟢. SQL do Homologa: execução pelo Diretor.
## 0.5.8-rc.78 · homologação · Teatro V01: apresentações, elenco e ensaios

- Apresentação pontual do Teatro, sem escala recorrente: vinculada a culto ou evento existente (sem duplicar a Agenda) ou atividade única interna; edição com controle de versão; cancelamento com motivo (ARQ-TEATRO-INTERCESSAO-PACOTES-V01-20261209).
- Elenco por apresentação com pessoas elegíveis do ministério (vínculo ativo, sem pendência de serviço); saída preservada no histórico.
- Ensaios de Dança e Teatro no motor do Worship: liderança vigente, apresentação opcional, convocados ou elenco, espaço interno com reserva ou local externo. Ensaio conjunto continua só Vocal + Instrumental.
- Tela Teatro (Painel, Apresentações, Elenco, Ensaios, Agenda, Histórico); Minha escala mostra "Minhas apresentações".
- Migração `20261210000731_teatro_apresentacoes_ensaios`. Teste `teatro_v01.sql` 🟢; regressão `worship_b5b_ensaios` 🟢; Chromium 🟢. T05 (menor autorizado) bloqueado por falta de registro de autorização; Safari físico ⚪.
## 0.5.8-rc.77 · homologação · Orientação da busca familiar

- Aviso informa que a pendência pode seguir e que a busca depende da aprovação no campo.

## 0.5.8-rc.76 · homologação · Família no autocadastro

- Pergunta “Familiar em Gênesis?” seguida da relação e dos campos aplicáveis na própria etapa.

## 0.5.8-rc.75 · homologação · Lista suspensa de Aptidões

- Lista múltipla e pesquisável, com seleção facultativa das mesmas 44 opções por ID.

## 0.5.8-rc.74 · homologação · Painel de Genesianos: cadastro direto conta como novo

- Decisão do Diretor (09/12/2026): o cadastro feito já como Genesiano conta como novo ingresso no mês do registro. Transferência e reativação continuam fora; cada pessoa conta uma vez (DIR-PAINEL-GENESIANOS-SERIE-MENSAL-20261209).
- Sai a nota e o campo "sem data de ingresso comprovada" da rc.73; a nota da série explica a nova regra.
- Migração `20261209233330_painel_genesianos_serie_cadastro_direto` (substitui só `painel_genesianos_serie`). Teste `painel_genesianos_serie_filtros.sql` 🟢; Chromium 🟢; reversão ensaiada 🟢.

## 0.5.8-rc.73 · homologação · Painel de Genesianos: série mensal e cards com Relação filtrada

- Duas séries mensais (últimos 12 meses): Genesianos ativos no fechamento do mês e novos Genesianos com ingresso comprovado; transferência e reativação não contam; mês aberto parcial; mês sem histórico = "—" (DIR-PAINEL-GENESIANOS-SERIE-MENSAL-20261209). Cadastros diretos como Genesiano aparecem à parte, sem data de ingresso comprovada (decisão pendente do Diretor).
- Os seis cards abrem a Relação de Genesianos com o filtro do servidor (mesmos critérios do painel), visível e removível, com busca e voltar; sem permissão, o card fica informativo (DIR-PAINEL-GENESIANOS-CARDS-FILTROS-20261209).
- Migração `20261209230930_painel_genesianos_serie_filtros` (duas funções novas, só leitura). Teste `painel_genesianos_serie_filtros.sql` 🟢; Chromium 🟢; reversão ensaiada 🟢.

## 0.5.8-rc.72 · homologação · Consulta da Secretaria no Connect

- Secretaria autorizada do campus (`secretaria_do_campus`) consulta, somente leitura, os contatos e o histórico do acompanhamento, inclusive observações, na própria tela do Connect (DIR-CONNECT-SECRETARIA-CONSULTA-20261209).
- Sem escrita: tentativas, edição, distribuição, encerramento, reabertura, encaminhamentos, biblioteca, indicadores e exportações continuam negados no servidor. Outro campus e perfil sem autorização negados. Em leitura, o telefone não é enviado.
- Integrante que também é Secretaria lê o campus, mas só escreve no próprio contato; seu painel conta só os próprios contatos.
- Migração `20261209225646_connect_secretaria_consulta`. Teste `connect_secretaria_consulta.sql` 🟢; regressões `connect_fechamento` e `adendo15_connect_fluxos` 🟢; Chromium 🟢; reversão ensaiada 🟢.

## 0.5.8-rc.71 · homologação · Divulgação da turma da Escola do Batismo

- Divulgação única por turma, só pela liderança do Batismo no campus, por aviso interno: Genesianos com ficha aprovada e não batizados, menores somente pelo responsável legal, e pastores do campus; sem inscrição automática e sem envio externo (DIR-BATISMO-DIVULGACAO-FINAL-20261209).
- Remarcação ou cancelamento da turma gera novo aviso aos inscritos, com a mesma regra para menores, preservando histórico. Conteúdo padrão: data, horário, campus, local detalhado e ministrante.
- Aba Turmas na Escola do Batismo; avisos em Meus cursos. Migrações `20261209220353`, `20261209220519`, `20261209220644`. Teste `batismo_divulgacao.sql` 🟢; regressão `batismo_fechamento` 🟢 (arquivo corrigido); Chromium 🟢.

## 0.5.8-rc.70 · homologação · Fechamento da Trilha (servidor)

- Inscrição na Trilha só para pessoa com ficha aprovada no campus; contato do Connect não é mais inscrito diretamente; inscrições antigas preservadas (DIR-TRILHA-FECHAMENTO-20261209, decisão 1).
- Mentor designado pela liderança da Trilha, com troca, encerramento, histórico e pendência "sem mentor" no painel; o mentor não ganha acesso (decisão 2).
- Conclusão integral registrada com data e atendimento, uma vez, sem liberar outra etapa (decisão 3). Linha do tempo única para painel, Minha Trilha e Minha Jornada (decisão 4). Extrato para WhatsApp com envio manual (decisão 5).
- Visual aguarda o HTML aprovado (decisão 7). Migração `20261209202329_trilha_fechamento`. Teste `trilha_fechamento.sql` 🟢; regressões Trilha, Cursos, Batismo e Jornada 🟢; Chromium 🟢.

## 0.5.8-rc.69 · homologação · Correção focal de Arte Profética e Dança

- Revisão do Codex na rc.65: com a consulta de acesso indisponível, ministérios com destino em Equipes não viram atalho (menu, card do eixo e Mapa).
- Link do ministério com endereço próprio (`#equipes/<ministério>`): nova aba, abertura direta e voltar abrem o ministério certo; a troca de aba atualiza o endereço.
- Sem mudança no servidor. Chromium (navegador-estabilizacao e suítes de Equipes/Worship) 🟢.

## 0.5.8-rc.68 · homologação · Fechamento da Escola do Batismo

- Inscrição só com ficha aprovada pela Secretaria, pelo próprio Genesiano (inclusive pela turma do curso) ou pela Secretaria; líder e contato sem cadastro não inscrevem mais; candidaturas antigas preservadas (DIR-BATISMO-FECHAMENTO-20261209, decisão 1).
- Liberação por duas aprovações de pessoas distintas (Secretaria, pastor do campus, líder da Escola), com quem e quando; a mesma pessoa conta uma vez; aprovação não realiza o batismo (decisão 3).
- Seleção para a celebração e confirmação exigem aulas concluídas e liberação; a celebração pode ser criada antes (decisão 6).
- Alertas únicos ao líder da Escola do Batismo para cada movimentação, sem alerta da própria ação e sem texto de avaliação de menor (decisão 4). Aprovações e liberação aparecem na Escola e em Meu batismo, da mesma fonte (decisão 5).
- Migração `20261209175724_batismo_fechamento`. Testes `batismo_fechamento.sql` 🟢; regressões Batismo, vinculação e Cursos 🟢; Chromium 🟢.

## 0.5.8-rc.67 · homologação · Fechamento do Connect

- Retorno da própria pessoa (mesma chave de identidade, pelo acolhimento interno ou pelo QR Code) reabre automaticamente o acompanhamento encerrado sem resposta: sem nova identidade ou ciclo, histórico preservado, contagem zerada, responsável mantido (DIR-CONNECT-FECHAMENTO-20261209, decisão 3).
- Rótulo final do motivo passa a "Encerrado sem resposta"; o histórico identifica a reabertura automática.
- Distribuição manual, observação opcional e restrição das observações à equipe Connect comprovadas por teste; acesso da Secretaria pendente de definição.
- Migração `20261209170112_connect_reabertura_retorno`. Teste integrado `connect_fechamento.sql` 🟢; regressões Connect SQL e Chromium 🟢.

## 0.5.8-rc.66 · homologação · Aptidões V01

- Catálogo facultativo com 44 aptidões por ID no autocadastro e apresentação dos rótulos na fila da Secretaria.
- Campos e histórico existentes preservados. Aprovação com 2FA em sessão hospedada não foi homologada nesta entrega.

## 0.5.8-rc.65 · homologação · Arte Profética e Dança

- Arte Profética e Dança passam a ter destino navegável no eixo Adoração & Presença (menu Gestão, modo Eixos, Visão geral do eixo e Mapa institucional), reaproveitando Equipes ministeriais e Escala do culto.
- O link abre Equipes já no ministério clicado. Liderança, equipe e escala de cada ministério ficam separadas (o servidor já isolava; grupo de escala próprio).
- Sem atalho vazio: o link só aparece quando o servidor libera aquele ministério no campus (`ministerio_equipes_contexto`); sem leitura, o nome fica sem ação.
- Preservados: idade mínima nula em Dança e autorização do responsável para menor; Arte com 10 anos; fluxo Worship. Sem audições, ensaios novos, Teatro ou Intercessão.
- Sem migração. Teste integrado `adoracao_arte_danca.sql` 🟢; navegador simulado 🟢; 14 suítes de regressão, inclusive Worship, 🟢.

## 0.5.8-rc.64 · homologação · Visual do Painel de Genesianos (V02)

- Painel de Genesianos no padrão da referência V02 (System 2.0): abas Visão geral e Relação de Genesianos, resumo em cards com ícone, aniversariantes com o dia em destaque e Qualidade cadastral em cards.
- Mesmos seis indicadores e aniversariantes do RPC `painel_genesianos`; permissões, escopo por campus e busca da rc.63 inalterados.
- Cards sem clique: nenhum indicador tem destino com filtro correspondente.
- Gráfico de evolução com degradê e meses, sem números: a série histórica não tem indicador, fórmula e fonte aprovados (lacuna registrada à Arquitetura).
- Sem migração. Navegador simulado em 320, 390, 768 e 1440 px e modo escuro 🟢; Safari em iPhone real não testado.

## 0.5.8-rc.63 · homologação · Busca interna sem acento

- Busca interna da Gestão ignora acentos e cedilha: “Joao” encontra “João”; “conceicao” encontra “Conceição”. Vale para Genesianos do campus, consolidado United, fila de Autocadastros, contatos do Connect, lista de GC e, no servidor, para candidatos de Cursos, reposição e as buscas de pessoas da Zeladoria (empréstimo, limpeza e Obreiro).
- Sem mudança de escopo por campus, permissões, nomes armazenados ou busca pública de familiares (Engenheiro 02).
- Migração de homologação `20261208193947`. Teste integrado `busca_interna_sem_acento.sql` 🟢; regressão Limpeza 🟢, trechos de busca de Obreiro e Cursos 🟢; navegador (Genesianos) 🟢 simulado; reversão ensaiada 🟢.

## 0.5.8-rc.62 · homologação · Documento no autocadastro público

- A ficha pública exibe “RG (Registro Geral)” no Brasil e “Cédula de Identidad” no Paraguai, preservando os valores gravados.
- A busca familiar antes da aprovação segue dependente de verificação independente de identidade e de autorização no campo escolhido.

## 0.5.8-rc.61 · homologação · Dados institucionais da igreja

- Cadastro Base → Dados institucionais: razão social, CNPJ (Brasil, com validação dos dígitos) ou identificador jurídico do país (exterior, com o nome do identificador), endereço institucional e e-mail institucional opcional. Nome da igreja e país vêm do cadastro do campus. Atendimento à privacidade: Secretaria da igreja.
- Edição por Master e Gestor competente do campus, com controle de versão, histórico antes/depois com autoria e data, e auditoria. Chaves não enviadas por versões antigas da tela preservam os dados já gravados.
- Fonte única interna para documentos futuros (Termo de Uso e Privacidade), sem publicar termo nem alterar aceite, Auth ou autocadastro.
- Migração de homologação `20261208190605`. Teste integrado `campus_dados_juridicos.sql` 🟢; teste de navegador do Cadastro Base 🟢 (simulado, inclui 320/390/1440 px).

## 0.5.8-rc.59 · homologação · Família e batismo no autocadastro

- Sugestões de familiares a partir de três letras no campo escolhido, com acesso restrito e opção de familiar não localizado.
- Removida orientação sobre reconhecimento de batismo da ficha pública.

## 0.5.8-rc.58 · homologação · Ficha do autocadastro público

- Navegação System 2.0, asterisco laranja e identificação obrigatória. Família pergunta a relação e se a pessoa é Genesiana, sem criar vínculo de terceiro.

## 0.5.8-rc.57 · homologação · Tela de criação de conta

- No autocadastro, após a escolha da igreja, a criação de conta pede e-mail, senha e confirmação da senha, com validação antes do envio.

## 0.5.8-rc.56 · homologação · Visual da escolha da igreja no autocadastro

- Seletor e ações passam ao padrão visual aprovado. Continuação e entrada mantêm os destinos vigentes.

## 0.5.8-rc.55 · homologação · Natureza e idade dos ministérios de Adoração & Presença

- Os seis ministérios ativos de Adoração & Presença (Worship Vocal, Worship Instrumental, Arte Profética, Dança, Teatro e Intercessão) passam a ter natureza **ministério** no catálogo (DIR-FECHAMENTO-ADORACAO-PRESENCA-20261207 §1).
- Dança e Teatro continuam sem idade mínima própria, por decisão expressa (DIR-DANCA-TEATRO-IDADE-20261208). A interface mostra "Sem idade mínima específica" em Estrutura institucional, no eixo e no Mapa, em vez de deixar o campo vazio.
- Migração de homologação `20261208151622`. Teste integrado `catalogo_adoracao_natureza.sql` 🟢; regressão `navegacao_equipes_master.sql` 🟢; ensaio da reversão 🟢; testes de navegador 21 🟢 e `estabilizacao-052` 🔴 conhecido.

## 0.5.8-rc.54 · homologação · Navegação de Equipes e Eixos

- Equipes ministeriais: botão **Adicionar integrante** no topo para quem gere a equipe, levando ao mesmo formulário de vínculo (Genesiano batizado do campus, alinhamento e concordância).
- Gestão → Ministérios → eixo: todos os componentes ativos do catálogo aparecem; sem área implantada, o nome aparece sem ação. Worship Vocal e Instrumental abrem Equipes ministeriais.
- Adoração & Presença com seis ministérios, na ordem aprovada: Worship Vocal, Worship Instrumental, Arte Profética, Dança, Teatro e Intercessão (Dança e Teatro incluídos no catálogo de homologação).
- Visão geral do eixo mostra a liderança ministerial de cada componente.
- Migração de homologação `20261208034145`. Teste integrado `navegacao_equipes_master.sql` 🟢; ensaio da reversão 🟢; testes de navegador 🟢 (simulado). Relatório: `docs/homologacao-navegacao-equipes.md`.

## 0.5.8-rc.53 · homologação · A16-19 Painel e indicadores da Zeladoria

- Visão geral com seis indicadores para a liderança e quatro operacionais para o Obreiro, com atalhos do campus e atividades consultadas pela Agenda.
- A manutenção informa o total de pendências além do limite da listagem, com as guardas existentes.

## 0.5.8-rc.52 · homologação · A16-17 Líder funcional e frequência da limpeza

- Zeladoria → Limpeza: a liderança define o **líder de uma data** entre os integrantes daquela data (ou volta ao líder da equipe). Escala, extrato e Início mostram o líder da data.
- O líder da data registra presença, ausência justificada ou ausência não justificada no Início Genesiano ("Frequência das limpezas que você lidera"), só da própria equipe e só em limpeza realizada. Correções ficam no histórico.
- Duas ausências não justificadas seguidas geram alerta interno à liderança da Zeladoria e ao pastor do eixo. Datas canceladas ou sem registro não contam; presença ou justificativa interrompem. Sem punição automática.
- Liderança e supervisão consultam "Frequência · últimos 60 dias" e as sequências abertas.
- Migração de homologação `20261208031024`. Teste integrado `zeladoria_a16_17_frequencia.sql` 🟢; ensaio da reversão 🟢; `tests/zeladoria-z1.mjs` 🟢 (simulado). Relatório: `docs/homologacao-a16-17-zeladoria-frequencia.md`.

## 0.5.8-rc.51 · homologação · A16-16 Mutirões da Zeladoria

- A liderança organiza mutirões em Zeladoria → Mutirões, com ocorrência única na Agenda, horário, ambientes, convite de WhatsApp e registro de presença.
- O convite autenticado abre a inscrição no Modo Genesiano. A inscrição fica vinculada à pessoa e ao campus e aparece no histórico pessoal.

## 0.5.8-rc.50 · homologação · A16-15 Limpeza ordinária

- Zeladoria → **Limpeza**: equipes de limpeza recorrentes com ambientes, integrantes com vigência e líder funcional escolhido entre eles. Programação na Agenda institucional (única, diária, semanal, quinzenal, mensal ou a cada N dias); reprogramar não reescreve o passado; alterar ou cancelar uma única data com motivo.
- Qualquer Genesiano do campus participa, sem vínculo ministerial, batismo ou Trilha; sem escala de serviço nem autoescala. Menores com nascimento informado ficam fora nesta etapa (ponto para a Arquitetura).
- Participante vê "Minha escala de limpeza" no Início Genesiano; Obreiro e supervisão consultam; extrato para WhatsApp com compartilhamento manual.
- Migração de homologação `20261207215944`. Teste integrado `zeladoria_a16_15_limpeza.sql` 🟢; ensaio da reversão 🟢; `tests/zeladoria-z1.mjs` 🟢 (simulado). Relatório: `docs/homologacao-a16-15-zeladoria-limpeza.md`.

## 0.5.8-rc.49 · homologação · A16-14 Espaços, suspensões e reservas

- Zeladoria → **Ambientes**: a liderança da Zeladoria e o Master suspendem ambiente com justificativa e período (fim opcional) e liberam com motivo, mantendo o histórico. O Obreiro solicita suspensão e acompanha os próprios pedidos; a liderança atende ou recusa com motivo. A supervisão consulta.
- Bloqueio no servidor: durante a suspensão, nova reserva do ambiente é recusada, sem exceção. Reservas existentes não são canceladas: aparecem como remanejamento pendente na Zeladoria e na ocupação da Agenda.
- Avisos internos às lideranças da Zeladoria, à Secretaria do campus, ao pastor responsável e ao eixo Administração, e aos responsáveis das atividades afetadas; aviso ao Obreiro sobre a decisão do pedido.
- Indicação "Suspenso pela Zeladoria" em Igrejas → Espaços e no formulário de reserva da Agenda.
- Migrações de homologação `20261207211336` e `20261207211912`. Teste integrado `zeladoria_a16_14_ambientes.sql` 🟢; ensaio da reversão 🟢; `tests/zeladoria-z1.mjs` 🟢 (simulado). Relatório: `docs/homologacao-a16-14-zeladoria-ambientes.md`.

## 0.5.8-rc.48 · homologação · A16 Z5 alinhamento e Obreiro

- COMPLEMENTO OBREIRO: atribuição institucional por campus (função `obreiro` em `campus_responsaveis`), designada e destituída pelo pastor responsável local, pelo Gestor ou pelo Master, sem autodesignação, com 2FA, vigência, histórico e auditoria. O Obreiro consulta o estoque, recebe o alerta de mínimo, vê a manutenção do campus, registra inspeção e recebe os alertas de manutenção, em qualquer modo. Destituição revoga na hora. Aba **Obreiros** na Zeladoria.
- DIR-A16-Z5-MANUTENCAO-RC47: reincidência como novo registro ligado ao encerrado; preventiva vencida após intervalo sem acesso gera uma pendência representativa com as datas vencidas, sem mudar a âncora; Master opera integralmente.
- Cadastro Base: a lista "Pastor responsável e Tesouraria" deixa de mostrar designações de Obreiro.
- Migração de homologação `20261207203715`. Testes integrados `zeladoria_z5_alinhamento_obreiro.sql` 🟢 e regressão `zeladoria_z5_manutencao.sql` 🟢; ensaio da reversão 🟡 parcial; `tests/zeladoria-z1.mjs` 🟢 (simulado). Relatório: `docs/homologacao-a16-z5-alinhamento-obreiro.md`.

## 0.5.8-rc.47 · homologação · A16 Z5 Zeladoria: inspeções, solicitações e manutenção preventiva

- A16-12/13: aba **Manutenção**. Liderança da Zeladoria e Master registram inspeções; lideranças dos demais ministérios do campus solicitam e acompanham as próprias (A10 §20). Prioridade Normal/Urgente/Crítica, triagem, encaminhamento, situações Pendente/Encaminhada/Em execução/Concluída/Cancelada com histórico permanente e aviso ao solicitante no encerramento. Recorrências preventivas geram manutenção e alerta na data, uma vez por data.
- Migração de homologação `20261207200536`. Teste integrado `zeladoria_z5_manutencao.sql` 🟢; `tests/zeladoria-z1.mjs` 🟢 (simulado).
- Limitações: Obreiro sem identificação no banco; alerta avaliado ao abrir a tela até a Central de Alertas; ocupação na Agenda vem com A16-14. Relatório: `docs/homologacao-a16-z5-zeladoria-manutencao.md`.

## 0.5.8-rc.46 · homologação · A16 alinhamento Master/alertas e Z4 empréstimos, termo e devoluções

- Master (`united_gestao`, Modo Gestão) opera integralmente a Zeladoria (Z1 a Z4) em qualquer campus; Gestor consulta no próprio campus. Ciência de baixa e inventário para pastor responsável, pastor do eixo Administração, Gestor e Master, deduplicada (DIR-A16-Z2/Z3).
- Z4 (A16-09 a 11): empréstimos para Ministério, GC ou Externo; responsável do Cadastro Único; bens por local e conservação; designação "entrega"; termo versionado e imutável com aceite ou contestação; bloqueio de navegação por termo pendente; correção de responsável; devoluções parciais com transferência informacional; alerta único de atraso; lembrete para copiar; "Meus empréstimos" no Início Genesiano.
- Migrações de homologação: `20261207181257`, `20261207182252`, `20261207182521`, `20261207182800`. Testes integrados `zeladoria_master_alertas.sql` e `zeladoria_z4_emprestimos.sql` 🟢; regressões Z1 a Z3 🟢; `tests/zeladoria-z1.mjs` 🟢 (simulado).
- Limitações: bloqueio do termo só no aplicativo (🟡); alertas avaliados ao abrir a tela até a Central de Alertas; Pastor Geral sem identificação no banco; regularização sem devolução sem regra aprovada. Relatório: `docs/homologacao-a16-z4-zeladoria-emprestimos.md`.
- Numeração: a rc.44 foi usada em paralelo por outra sessão (Minha Jornada V04) e a rc.45 por outra (Nomeações · complemento da Secretaria); esta entrega passa a rc.46 e incorpora ambas.

## 0.5.8-rc.45 · homologação · Nomeações: complemento da Secretaria (elegibilidade e revogação automática)

- DIR-NOMEACOES-GESTAO-20261207, complemento aprovado pelo Diretor (ARQUITETURA.txt 5d4f9d4). Podem receber a permissão específica quem tem vínculo ativo **ou** liderança vigente (principal ou compartilhada) na Secretaria do campus; nenhuma das duas condições nomeia sozinha. Perder a última condição revoga a permissão automaticamente, com data e causa. O retorno não reativa: exige nova concessão por Master ou Gestor com autenticador. Troca de função interna não revoga. A tela mostra o histórico recente com a causa.
- Servidor: migração `20261207191914` (Homologa). Testes integrados `supabase/tests/nomeacoes_secretaria_revogacao.sql` 🟢, regressões `nomeacoes_secretaria.sql` e `nomeacoes_gestao.sql` 🟢; navegador `tests/nomeacoes-gestao.mjs` 🟢 (simulado). Reversão: `supabase/homologacao/reverter-nomeacoes-secretaria-revogacao.sql`. Relatório: `docs/homologacao-rc45-nomeacoes-secretaria-complemento.md`.

## 0.5.8-rc.44 · homologação · Minha Jornada V04: caminhada e Minha Formação

- DIR-MINHA-JORNADA-PACOTE-V04-20261207: **Minha jornada** passa a ter as abas **Minha caminhada**, com o percurso V04 em zigue-zague, e **Minha Formação**. A caminhada vai do Cadastro Único à conclusão (Termo antes do Gabinete), mostra o momento atual e abre o detalhe por toque ou teclado. O Termo continua pelo fluxo existente da Trilha. Formação mostra cursos, atuações e turmas abertas; inscrições seguem em Meus cursos. Erro com nova tentativa e "sem ficha" passam a ser estados distintos. Certificados, pontos e medalhas aparecem como ainda sem registro.
- Sem migração. Navegador `tests/navegador-estabilizacao.mjs` 🟢 (simulado, 320/390/768/1440 px). Relatório e instrução humana: `docs/homologacao-minha-jornada-v04.md`. Reversão: `git revert` do recorte.

## 0.5.8-rc.43 · homologação · A16 Z3 Zeladoria: inventário semestral e PDF

- DIR-DELIBERACOES-MENORES-ZELADORIA-ALERTAS-20261206 item 4: aba **Inventário**. Competências de junho e dezembro, contagem por bem e local em Bom/Regular/Ruim, inclusão de bem em outro local, situações (não iniciado, em andamento, encerrado, atraso) e alertas deduplicados (A16-06). Encerramento imutável com comparação ao sistema e ao inventário anterior, sem ajuste de saldo nem baixa automática, e PDF pela impressão (A16-07).
- Servidor: migração `20261207175050` (Homologa). Teste integrado `supabase/tests/zeladoria_z3_inventario.sql` 🟢; navegador `tests/zeladoria-z1.mjs` 🟢 (simulado). Alertas avaliados na abertura da tela (agendamento com a Central de Alertas). Reversão em `supabase/homologacao/reverter-zeladoria-z3.sql`. Relatório: `docs/homologacao-a16-z3-zeladoria-inventario.md`.
- Numeração: a rc.42 foi usada em paralelo por outra sessão (Nomeações · Secretaria); esta entrega passa a rc.43 e incorpora a rc.42.

## 0.5.8-rc.42 · homologação · Nomeações: Secretaria com permissão específica

- DIR-NOMEACOES-GESTAO-20261207 (quarto perfil, decisões do Diretor de 07/12 reconciliadas pela Sol): Master ou Gestor do campus concede e revoga à Secretaria do campus a permissão de nomear liderança, com autenticador e auditoria. A permissão não cria atribuição administrativa. Vale enquanto a pessoa integrar a Secretaria do campus e não abrange o United. Bloco **Secretaria autorizada a nomear** no painel Nomear liderança.
- Servidor: migração `20261207161939` (Homologa). Testes integrados `supabase/tests/nomeacoes_secretaria.sql` 🟢 e `nomeacoes_gestao.sql` 🟢. Navegador `tests/nomeacoes-gestao.mjs` 🟢 (simulado). Reversão em `supabase/homologacao/reverter-nomeacoes-secretaria.sql`. Relatório e instrução humana em `docs/homologacao-rc42-nomeacoes-secretaria.md`.

## 0.5.8-rc.41 · homologação · A16 Z2 Zeladoria: patrimônio, transferência e baixa

- DIR-DELIBERACOES-MENORES-ZELADORIA-ALERTAS-20261206 item 4: aba **Patrimônio** na Zeladoria. Bens por tipo e quantidade com código automático `PAT-`, saldos por local e conservação (A16-05); transferência interna informacional e baixa direta com justificativa e ciência ao pastor responsável e ao pastor do eixo (A16-08). Cadastro só de bens existentes (origem legado); aquisição e doação aguardam Compras.
- Correção do Z1: seletor Tipo do Movimentar passa a vir marcado (Entrada).
- Servidor: migração `20261207150234` (Homologa). Teste integrado `supabase/tests/zeladoria_z2_patrimonio.sql` 🟢; navegador `tests/zeladoria-z1.mjs` 🟢 (simulado). Reversão em `supabase/homologacao/reverter-zeladoria-z2.sql`. Relatório: `docs/homologacao-a16-z2-zeladoria-patrimonio.md`.

## 0.5.8-rc.40 · homologação · A16 Z1 Zeladoria: estoque, conferência e extrato de compra

- DIR-DELIBERACOES-MENORES-ZELADORIA-ALERTAS-20261206 item 4: página **Zeladoria** (eixo Administração, Modo Gestão) com estoque de consumo (A16-02), conferência mensal com dia configurável e divergências (A16-03) e extrato de necessidade de compra para WhatsApp, sem envio automático (A16-04). Integrante designado conta pela área pessoal (atalho no Início Genesiano); supervisão só consulta.
- Servidor: migrações `20261207134321` e `20261207144300` (Homologa). Teste integrado `supabase/tests/zeladoria_z1_estoque.sql` 🟢; navegador `tests/zeladoria-z1.mjs` 🟢 (simulado). Obreiro e alerta agendado ficam pendentes (A16-02 e A16-03 🟡). Reversão em `supabase/homologacao/reverter-zeladoria-z1.sql`. Relatório: `docs/homologacao-a16-z1-zeladoria-estoque.md`.

## Homologação · Quero participar de GC aceita menores (sem nova versão de cliente)

- DIR-DELIBERACOES-MENORES-ZELADORIA-ALERTAS-20261206 item 3: o interesse em GC deixa de exigir representação legal para menores com conta própria. Demais guardas mantidas (liderança habilitada, vínculo único, data de nascimento, sem vínculo automático nem candidatura ministerial). Migração `20261207132816`. Teste integrado `supabase/tests/gc_quero_participar.sql` 🟢. Relatório em `docs/homologacao-gc-menores-quero-participar.md`.

## Preparação · isolamento de dados fictícios na promoção (sem nova versão de cliente)

- DIR-ISOLAMENTO-DADOS-FICTICIOS-PRODUCAO-20261207: inventário do marcador no Homologa (117 marcas, 16 tabelas, derivados todos marcados). Achado crítico: a migração `20261207110523` executa carga fictícia e a `20261207110847` a remove; as duas e a `20261207115052` (credenciais de teste) ficam fora de todo pacote de promoção. Ensaio em transação desfeita confirmou efeito líquido zero e risco de dados fictícios em produção caso a promoção pare entre as duas. Verificadores `supabase/isolamento/verificar-migracoes.py` e `verificar-pacote.mjs` (teste `tests/isolamento-promocao.mjs`), com lista única `lista-somente-homologacao.txt`, e conferência somente leitura `supabase/isolamento/conferir-pos-promocao.sql`. Duas sessões atenderam a ordem em paralelo; resultados unificados. Seis contas antigas de domínio de teste fora do marcador encaminhadas à Arquitetura. Relatório em `docs/isolamento-dados-ficticios-producao.md`. Produção não lida nem alterada.

## 0.5.8-rc.39 · homologação · Login, autocadastro e recuperação de senha

- DIR-LOGIN-CADASTRE-SE: botão secundário **Cadastre-se** no login. DIR-AUTOCADASTRO-ENTRADA-LOGIN: faixa **Já sou cadastrado · Entrar** abaixo de Continuar; **Trocar igreja** só após a escolha; faixa **Voltar ao login** na recuperação; Agenda Pública com "Todos os campos". DIR-ARQ-MENU-GESTAO-E-LOGIN: "Lembrar meu e-mail" testa a gravação e avisa quando o navegador recusa. Sem migração. Catálogo de habilidades pendente de itens (Arquitetura). Relatório em `docs/homologacao-rc39-login-autocadastro.md`.

## 0.5.8-rc.38 · homologação · Nomeações na Gestão (DIR-NOMEACOES-GESTAO-20261207)

- Painel **Nomear liderança** na visão do eixo (Modo Gestão): pastor(a) de eixo (campus ou United) e liderança de ministério, com ficha existente, confirmação e encerramento com histórico. Painel **Liderados** leva a Equipes ministeriais.
- Servidor: `lideranca_nomeador` (Master, Gestor, Pastor local), `eixo_lideranca_definir`, `nomeacoes_contexto`; `ministerio_lideranca_definir` e `cursos_contexto` passam a usar a nova competência; Pastor local elegível ao Modo Gestão. Migração `20261207124310`. Pastor de eixo deixa de nomear líder (divergência com a matriz CO-0006 registrada). Secretaria autorizada pendente de regra. Relatório em `docs/homologacao-rc38-nomeacoes-gestao.md`.

## Homologação · piloto Worship: contas temporárias de teste (sem nova versão de cliente)

- DIR-WORSHIP-DESBLOQUEIO-PILOTO-20261207 item 3: cinco contas `teste.*@example.com` ligadas a fichas fictícias, sem atribuição de acesso. Lucas Teste e Ed Teste viram lideranças compartilhadas fictícias (escala e ensaio, sem homologar repertório). Credenciais só na tabela privada `genesis_private.contas_teste_credenciais` (migração `20261207115052`). Revogação seletiva preserva auditoria. Teste `supabase/tests/contas_teste_worship.sql`.

## Homologação · piloto Worship: requisitos simulados das fichas fictícias (sem nova versão de cliente)

- DIR-WORSHIP-DESBLOQUEIO-PILOTO-20261207 item 1: Termo do Genesiano (versão fictícia nunca publicada), Trilha e Gabinete simulados só para as nove fichas fictícias, no marcador único da rc.37. As fichas passam nos requisitos pelas regras normais; pessoa real continua recusada. Exclusão seletiva ampliada às novas tabelas e às contas de teste. Teste `supabase/tests/piloto_worship_desbloqueio.sql`.

## Homologação · piloto Worship: cenário fictício populado e relatório W01–W24 (cliente rc.37)

- Cenário TESTE/FICTÍCIO da Bahia populado com o roteiro oficial da rc.37: nove fichas (Pedro no Vocal e na bateria) e Mariana como líder fictícia de Comunicação, sem conta de acesso. Teste integrado com exclusão seletiva aprovado. Um segundo marcador criado em paralelo (`20261207110523`) foi removido pela corretiva `20261207110847`. As fichas não são elegíveis à escala até decisão sobre o Termo do Genesiano em homologação. Rodapé e hashes da rc.37 conferidos na URL oficial. Relatório em `docs/homologacao-piloto-worship-cenario-e-matriz.md`.

## 0.5.8-rc.37 · homologação · Selo TESTE/FICTÍCIO em Equipes e Escala

- Selo visível "TESTE · FICTÍCIO" nas fichas marcadas no registro estruturado `genesis_private.registros_ficticios` (DIR-PILOTO-WORSHIP-DADOS-TESTE-E-MIGRACAO). A marca vem do ID consultado em `pessoas_ficticias(campus)`, não do nome. Aparece em Equipes ministeriais (integrantes e seleção para vínculo) e na Escala do culto (designações, seleção, pendentes e extrato do WhatsApp com `[TESTE]`). Se a consulta falhar, a tela segue sem o selo.
- Usa a migração `20261207051706_registros_ficticios_marca`, já aplicada só em homologação, e o roteiro e o teste do cenário 5+5 da Bahia. O cenário ainda não foi populado. Detalhes em `docs/homologacao-rc37-selo-ficticio.md`.

## 0.5.8-rc.36 · homologação · Worship B6: extrato para WhatsApp

- "Compartilhar no WhatsApp" na Escala do culto e no Repertório (A10 §§7 e 12, W19). A liderança gera o texto do próprio ministério: cabeçalho institucional, campus, situação parcial, definitiva ou atualizada, culto, data e horário, funções agrupadas com nomes, EM ABERTO só nas funções marcadas e link para Minha escala. O repertório homologado sai numerado, com medleys, tons e links. Compartilhamento pelo menu do aparelho, pelo WhatsApp com mensagem preenchida ou por cópia, sem API paga. Escala Geral do pastor (🔴) e extrato por período (🟡) pendentes.
- Sem migração. Detalhes em `docs/homologacao-rc36-worship-b6-whatsapp.md`.

## 0.5.8-rc.35 · homologação · Worship B5b: ensaios

- "Ensaios do Worship" em Ministérios (A10 §§14–15 e 17, W16–W17). A liderança cadastra ensaios já homologados, únicos ou semanais, com culto vinculado, local e observações. Ensaio conjunto gera um só evento interno na Agenda e uma só reserva, com verificação de conflito. O Condutor escalado propõe o ensaio do próprio culto em Minha escala; a liderança do Vocal homologa ou recusa com motivo. Convocação sem duplicidade em "Meus ensaios", com justificativa antecipada e acesso ao repertório. A liderança registra presença a partir do dia do ensaio. A ausência não altera a escala.
- Migração `20261206165906_worship_b5b_ensaios` (homologação). Detalhes em `docs/homologacao-rc35-worship-b5b-ensaios.md`.

## 0.5.8-rc.34 · homologação · Worship B5a: catálogo musical e repertório

- Catálogo musical por campus (A10 §8, W12) e "Repertório do culto" em Ministérios (A10 §§10–13, W13–W15, W18). A liderança do Vocal gere o catálogo e monta repertórios com antecedência. O Condutor do Culto escalado propõe o repertório e acrescenta músicas. Medley com repetição e ordem interna, tom de execução por item e versões com histórico. Só a liderança principal do Vocal homologa; a versão anterior vale até nova homologação. Escalados do Worship e da Mídia veem a versão homologada pelo botão "Repertório" em Minha escala. Selo de urgência a 24 horas. Ordem por botões, sem arraste (🟡).
- Migrações `20261206163618_worship_b5a_catalogo_repertorio` e `20261206164043_worship_b5a_homologar_parametro` (homologação). Detalhes em `docs/homologacao-rc34-worship-b5a-repertorio.md`.

## 0.5.8-rc.33 · homologação · Worship B3: permutas

- Permuta entre Genesianos (A09 §14, W11) em "Minha escala", também no Modo Genesiano. A pessoa propõe a troca a partir de opções já validadas nos dois sentidos, e a outra aceita ou recusa. Na aceitação, o servidor confere de novo requisitos, funções, horários e indisponibilidade, e troca as duas designações numa só transação, sem aprovação da liderança. A original vale até a efetivação, o histórico é preservado e as pendentes concorrentes ficam sem efeito.
- Migração `20261206161904_worship_b3_permutas` (homologação). Detalhes em `docs/homologacao-rc33-worship-b3-permutas.md`.

## 0.5.8-rc.32 · homologação · Worship B2: escala por ministério

- Escala do culto por ministério, a partir da Agenda (A05 §§13–18, 20, 26, 33, 45–46, 50–57). Cada liderança designa só integrantes aptos com função atribuída e publica a própria parte, com estado e versão independentes (deliberação 4). No Worship, Vocal e Instrumental formam uma escala integrada: a parte publicada do outro ministério aparece só para leitura (deliberação 5). A mesma pessoa pode servir nos dois ministérios no mesmo culto (deliberação 7). O servidor bloqueia conflito de horário, indisponibilidade e requisitos pendentes, e revalida tudo na publicação.
- "Minha escala": a pessoa escalada confirma ou recusa antes do início, também no Modo Genesiano. Migrações `20261206155612_worship_b2_escala_ministerial` e `20261206160129_worship_b2_escala_modo_genesiano` (homologação). Detalhes em `docs/homologacao-rc32-worship-b2-escala.md`.

## 0.5.8-rc.31 · homologação · Worship B1: equipes ministeriais

- Vínculo ministerial e funções atribuídas por ministério (A05 §§21–24, A01 §15). Quem vincula é o líder principal ou a liderança competente, com alinhamento pastoral e concordância registrados. O batismo reconhecido é obrigatório. Uma pessoa pode ter várias funções e servir no Vocal e no Instrumental. O histórico é preservado.
- A tela "Equipes ministeriais" fica dentro do grupo Ministérios. Migração `20261206154143_worship_b1_vinculos_funcoes` (homologação). Detalhes em `docs/homologacao-rc31-worship-b1-equipes.md`.

## 0.5.8-rc.30 · homologação · Worship B4: catálogo Vocal e Instrumental

- A10 Complemento Worship integrado v1.0 §1: os ministérios Worship Vocal e Worship Instrumental têm IDs estáveis no eixo Adoração & Presença. O legado "Genesis Worship" foi preservado e saiu das novas operações (coluna `ativo`). O mapa mostra 25 componentes. A mesma pessoa pode liderar os dois ministérios.
- Migração `20261206153049_worship_b4_catalogo_vocal_instrumental` (homologação). Detalhes em `docs/homologacao-rc30-worship-b4-catalogo.md`.

## 0.5.8-rc.29 · homologação · autocadastro sem interesse ministerial

- DIR-WORSHIP-ESCALA-INTEGRADA-APTIDOES-20261206: o autocadastro público não pede mais "Ministérios de interesse" (sem candidatura). Seleção de aptidões por catálogo aguarda o catálogo, que não existe hoje. Sem banco. Detalhes em `docs/homologacao-rc29-autocadastro-sem-interesse.md`.

## 0.5.8-rc.28 · homologação · autocadastro e fila da Secretaria

- Aceite de privacidade em bloco visível junto ao envio; erros em texto e vermelho no campo, abrindo a etapa certa sem apagar dados; falha de envio com próximo passo verdadeiro.
- Fila de autocadastros: aprovação só anunciada após confirmação, volta à mesma fila com busca e aviso; falha mantém a ficha aberta; sem clique duplo.
- Migração `20261206134806_autocadastro_conta_sem_ficha` (homologação): conta existente sem ficha é reaproveitada na aprovação; duplicidade real continua recusada. Detalhes em `docs/homologacao-rc28-autocadastro-aprovacao.md`.

## 0.5.8-rc.27 · homologação · atalho do iPhone em versão antiga

- DIR-ENG-ENTREGA-EFETIVA-HOMOLOGA-20261206: o app instalado na Tela de Início retomava a página antiga (rc.19). Agora, ao voltar ao app, o sistema compara a versão publicada: na tela de login recarrega sozinho; com sessão aberta oferece "Atualizar agora". Documento inicial com `Cache-Control: no-store`; CSP `connect-src` com `'self'`. Sem banco. Detalhes em `docs/homologacao-rc27-atalho-iphone.md`.

## 0.5.8-rc.26 · homologação · organograma de GC

- DIR-GC-ORGANOGRAMA-ESTILO-EIXOS-20261206 (GC11–GC17): organograma navegável Pastor responsável → Supervisões → Coordenações → GCs, no padrão CO-0007 V01, com a mesma fonte e campus do Painel. Raízes pelo ID pastoral, GC10 com dois papéis sobre uma ficha, entidades sem pai fora da árvore, lista no celular e diagrama no desktop. Migração `20261206130608_gc_organograma_ids_papel` em homologação (IDs de papel em `gc_estrutura`). Detalhes em `docs/homologacao-rc26-organograma-gc.md`.

## 0.5.8-rc.25 · homologação · mapa do GC

- Pacote Menu/GC/Autocadastro, Parte E (GC06–GC09): seleção do ponto do GC num mapa prateado (OpenStreetMap, atribuição visível, referer só da origem, sem pré-carga, sem busca de endereço), aberto sempre em região pública e carregado só sob demanda. Coordenadas manuais e validações do servidor preservadas. Sem banco. Detalhes em `docs/homologacao-rc25-mapa-gc.md`.

## 0.5.8-rc.24 · homologação · autocadastro: orientação de confirmação e reenvio

- Pacote Menu/GC/Autocadastro, Parte D (AC01–AC05): orientação neutra aprovada após criar conta, reenvio do e-mail de confirmação por pedido explícito com resposta neutra e limite do servidor, falhas reais identificadas. Sem banco. Detalhes em `docs/homologacao-rc24-autocadastro.md`.

## 0.5.8-rc.23 · homologação · estrutura do menu Gestão

- Pacote Menu/GC/Autocadastro, Parte C (ML01–ML03): menu Gestão agrupado em Genesianos, Área Pastoral, Estrutura Institucional, Grupos de Crescimento e Ministérios por eixo, com as mesmas rotas e guardas. Trilha e Batismo abrem suas rotas no contexto do eixo. Sem banco. Detalhes em `docs/homologacao-rc23-menu-gestao.md`.

## 0.5.8-rc.22 · homologação · Quero participar (GC) e Meu GC sem vínculo

- DIR-GC-ENTREGA-FUNCIONAL-20261206, item 2, e Quero participar v1.0 (281c36c), somente GC. No diretório, o Genesiano sem vínculo formal vê "Quero participar" apenas nos GCs com liderança habilitada e confirma antes de enviar. O interesse privado vai só ao líder vigente do GC. Não cria vínculo, fila, prazo, e-mail ou push, e o Genesiano não tem acompanhamento nem retirada.
- A liderança vê "Interesses de participação recebidos" em Pendências de GC, no Modo Gestão, e registra ciência ou encerra. Envio por menor de 18 anos e sem data de nascimento é recusado com orientação, pois não há modelo de representação legal.
- "Meu GC" passa a constar do menu do Modo Genesiano. A tela traz estados para quem está sem vínculo e para quem não tem campus de Genesiano.
- Migração `20261206122523_gc_quero_participar` em homologação: tabela privada, três RPCs e campos novos em `gc_diretorio`. Ministérios ficam sem interesse ou candidatura. Detalhes em `docs/homologacao-rc22-quero-participar.md`.

## 0.5.8-rc.21 · homologação · entrada dos GCs no menu Gestão

- DIR-GC-ENTREGA-FUNCIONAL-20261206, item 1: no Modo Gestão, o menu não levava ao painel de GCs, que só abria pelos Eixos. Quem buscava GC caía na tela antiga de cadastro, sem o layout da rc.18. Novo grupo "Grupos de Crescimento" no menu Gestão (Painel de GCs, Cadastro e relação de GCs, Buscar GCs), com as mesmas rotas e guardas. O painel foi verificado a 320 e 390 px. Sem banco. Detalhes em `docs/homologacao-rc21-gc-menu.md`.

## 0.5.8-rc.20 · homologação · botão de fechar do menu móvel

- ML04 (correção focal sobre a rc.19): o botão de fechar dentro da lateral móvel tinha ícone branco sobre fundo claro (invisível) e 37×42 px. Agora tem fundo preto, ícone X branco, 44×44 px e foco visível, no mesmo padrão do botão de abrir. Login da rc.19 inalterado. Sem banco. Detalhes em `docs/homologacao-rc20-fechar-menu.md`.

## 0.5.8-rc.19 · homologação · login e botão do menu móvel

- Pacote Menu/GC/Autocadastro, Parte B (ML04–ML06): opção "Lembrar meu e-mail neste dispositivo" (desmarcada por padrão, só o e-mail, após login bem-sucedido; desmarcar remove) e botão do menu com fundo preto, ícone visível e alvo de 44 px. Sem banco. Detalhes em `docs/homologacao-rc19-login-menu.md`.

## 0.5.8-rc.18 · homologação · painel do GC e inclusão sem concordância

- Pacote Menu/GC/Autocadastro, Parte A (GC01–GC05): indicadores antes dos filtros, filtros recolhidos, relação de GCs em painel próprio e inclusão inicial sem campo de concordância (migração `20261206105907` em homologação).
- GC10: a mesma ficha pode ser Pastor responsável e Supervisor. O servidor já aceitava; a mensagem do requisito de 18 anos do Supervisor agora indica a causa (migração `20261206110754`). Tabela de supervisões com os dois papéis. Detalhes em `docs/homologacao-rc18-pacote-gc.md`.

## 0.5.8-rc.17 · homologação · filtros dos indicadores do Connect

- A15-09: filtros por categoria e por celebração nos indicadores, na visão United e no PDF (migração `20261206103756` em homologação). Integração, GC, Café e Trilha aguardam definição da Arquitetura.

## 0.5.8-rc.16 · homologação · Etapa 08 do A15 (primeira entrega)

- A15-09: visão United consolidada e agregada dos indicadores do Connect (migração `20261206101339` em homologação) e exportação em PDF dos indicadores agregados.
- A15-06: motor de Escalas comprovado para as funções do Connect; cadastro pela gestão United.
- A15-13: bloqueio da turma verificado; teste paralelo real pendente.
- Detalhes em `docs/homologacao-adendo-15-rc16-etapa08.md`.

## 0.5.8-rc.15 · homologação · "Ver agenda pública" no estilo institucional

- DIR-GENESIANO-SEM-NULL-AGENDA-VISUAL-20261206: o link "Ver agenda pública" do Início Genesiano deixa o azul sublinhado padrão e usa o estilo do botão institucional. Destino, visibilidade e acessibilidade preservados. Sem banco. Detalhes em `docs/homologacao-rc15-link-agenda.md`.

## 0.5.8-rc.14 · homologação · "null" na Agenda e no Connect

- Integrada ao Homologa oficial em 06/12/2026 (`homologacao-adendo-15` = `cb94c77`), por autorização do diretor.

- O painel do dia da Agenda (Mês e Semana) deixou de mostrar "null" abaixo do último cartão; a lista de contatos do Connect também. Linha de detalhes vazia mostra "Sem informações adicionais para este culto".
- Varredura estática `tests/sem-null-dom.mjs` contra o padrão em todo o `public/`.
- Recorte 0.5.8-rc.7.1 preparado para o Homologa oficial: rc.7 + Espaços em linha + correções de "null". Sem migração. [Detalhes e caminho de integração](docs/homologacao-rc14-null-e-recorte.md).

## Banco de homologação · 06/12/2026 · Comunicação para a Gestão sem pessoa vinculada

- O painel de Comunicação e as necessidades da Agenda passam a abrir para a Gestão sem pessoa vinculada. Antes, o menu mostrava a Comunicação e a abertura falhava com "Painel indisponível".
- Mantidos sessão, modo, campus e autorização; indicadores e abertura de demanda inalterados. Sem mudança de tela.
- Migração `20261206042756` aplicada em homologação. Teste integrado e regressão do A14 aprovados com ROLLBACK. Produção não alterada. [Evidências e reversão](docs/homologacao-comunicacao-gestao.md).

## 0.5.8-rc.13 · homologação · CO-0007 V01, V03, V04 e V05

- **Organograma (V01).** Linhas por relação pai-filho em todos os eixos e no PDF: irmãos numa única linha, linha comum do centro do primeiro ao centro do último filho, rolagem horizontal com aviso quando falta espaço.
- **Visão geral (V03).** Rosca da situação eclesiástica, com percentuais sobre o total de vinculados, e barras dos 5 últimos cultos. Estado vazio sem gráfico fictício.
- **Agenda (V04).** Ferramentas com ícones; "Exportar calendário" no lugar de "Exportar ICS"; todas as datas formatadas no calendário gregoriano, para evitar a exibição no calendário hebraico ("21 de Kislev") em aparelhos com essa preferência.
- **Espaços (V05).** Lista vertical, um ambiente por linha, com uso, ocupação de hoje e situação.
- Só interface. Sem migração e sem mudança de regra. Testes de navegador a 320, 390, 768 e 1440 px. [Evidências, antes/depois e reversão](docs/homologacao-co0007.md).

## 0.5.8-rc.12 · homologação · CO-0007 V02 · Percurso gráfico da Jornada

- Jornada em percurso gráfico, conforme o protótipo da CO-0007:
  - Etapas com ícones vetoriais e setas.
  - Tronco com junção na etapa comum.
  - Café destacado como facultativo.
  - Ramos em paralelo ligados a uma linha comum: numa única linha no desktop e num trilho vertical no celular, sem grade quebrada.
- Regras e conteúdo inalterados. Sem migração.
- PDF de processos só com o processo aberto, sem o painel de GC e sem o contorno de foco (defeitos anteriores).
- Testes de navegador com geometria das linhas a 320, 390 e 1440 px. [Evidências, antes/depois e reversão](docs/homologacao-co0007.md).

## 0.5.8-rc.11 · homologação A15 · Etapa 07 · Jornada

- Jornada (A15-21):
  - Versão de referência com fluxo vertical: Acolhimento e entrada pelo QR geral, seguidos dos ramos em paralelo (Acompanhamento, Café facultativo, Trilha, Escola do Batismo e GC). Os 3 caminhos do A01 seguem como complementares, com alerta de revisão à Gestão United.
  - Etapas clicáveis: tipo do caminho, responsáveis, próximas etapas, orientações e processos relacionados.
  - PDF vertical com logo e sem dados individuais. A barra de ferramentas deixou de sair na impressão de processos.
  - Editor com tipo e componentes por caminho, validados no servidor.
  - "Minha jornada": histórico da própria pessoa, sem Sala Pastoral nem dispensa de Gabinete.
- Migração `20261205204736` aplicada em homologação. Teste integrado e regressão do organograma aprovados com ROLLBACK. Interface testada com API simulada a 320, 390 e 1440 px. Produção não alterada. [Evidências e reversão](docs/homologacao-adendo-15-rc11.md).

## 0.5.8-rc.10 · homologação A15 · CO-0006 · Designações institucionais

- Dicionário institucional 1.0 e matriz de competências, com fontes normativas: 24 componentes, 6 eixos, 4 campus, United como escopo distinto e os aliases Batismo/Escola do Batismo e Mídia/Comunicação.
- Resolvedor comum de designações no servidor:
  - Liderança principal ou compartilhada explícita, com no máximo um principal vigente por componente e campus.
  - Legado sem classe preservado.
  - Auxiliar e integrante não contam como liderança.
- Organograma e PDF com liderança ministerial e do Connect. A Agenda "Somente lideranças" reconhece lideranças vigentes com vínculo ativo, sem ampliar a integrantes, outros campus ou designações encerradas.
- Correções do iPhone: "null" e "nullnull", título "Cadastro de Pessoas" e toque descartado no retorno Gestão/Genesiano.
- Migrações `20261205202136` e `20261205202556` aplicadas em homologação. Teste integrado e regressões de Cursos e Agenda aprovados com ROLLBACK. Produção não alterada. [Evidências e reversão](docs/homologacao-adendo-15-rc10.md).

## 0.5.8-rc.9 · homologação A15 · Etapa 06 · Escola do Batismo

- Escola do Batismo (A15-18/19/20):
  - Participação de contato do Connect sem cadastro e sem Trilha. "Não informado" é distinto de "não batizado". Batismo anterior registrado sem impor novo batismo.
  - Currículo versionado sobre o motor de Cursos, com reposição em qualquer turma e equivalência explícita.
  - Celebração na Agenda com pastores da Equipe Pastoral. Confirmação individual pela liderança após o início da celebração e com todas as aulas.
  - Menores: avaliação restrita à liderança e autorização eletrônica revogável do responsável legal.
  - Transporte ao Cadastro Único.
  - "Meu batismo" em Meus cursos.
- Migração `20261205160001` aplicada em homologação. Dois testes integrados aprovados com ROLLBACK. Interface testada com API simulada. Regra de menores e Secretaria pendentes. Produção não alterada. [Evidências e reversão](docs/homologacao-adendo-15-rc9.md).

## 05/12/2026 · Governança de publicação (DEC-014)

- Registra a determinação do diretor sobre autorização nominal de publicação em produção, inclusive transmitida pela Arquitetura no `ARQUITETURA.txt`, com os sete requisitos e publicações incrementais. Incorporada ao `AGENTS.md`, junto da consulta prévia obrigatória à Central Operacional. Nenhuma publicação realizada.

## 0.5.8-rc.8 · homologação A15 · Etapa 05 · Trilha e Gabinete

- Trilha (A15-15): currículo de três aulas sobre o motor de Cursos, contagem em qualquer ordem e turma sem dupla contagem, equivalência para turmas montadas do zero e painel por fase. Gabinete Pastoral (A15-16): pendência automática na terceira aula, pastores designados, agendamento na Agenda e no calendário do pastor, cancelamento sem conclusão, realização condicionada ao Termo do Genesiano e parecer confidencial. Requisitos para servir (A15-17) e autorizações excepcionais com 2FA. "Minha Trilha" com assinatura do Termo.
- Migração `20261205133702` aplicada em homologação; teste integrado e regressão de Cursos aprovados com ROLLBACK. Secretaria, Termo de menores e texto oficial do Termo pendentes. Produção não alterada. [Evidências e reversão](docs/homologacao-adendo-15-rc8.md).

## 0.5.8-rc.7 · homologação A15 · Ordem de Execução nº 02

- Correções da revisão Codex (CDX-01 a CDX-08). Somente o domínio oficial seleciona produção, e endereços desconhecidos não conectam. Autorização positiva em `connect_publico_definir` e `curso_inscricao_cancelar`. Preparo `004455` da sequência do Cadastro Base, já aplicado. Instagram com fonte única no Cadastro Base. Alerta de contribuição também ao autor. Matriz oficial única em Excel. Adendo 15 com a regra das três tentativas.
- Migração corretiva `20261205131013` aplicada em homologação com autorização do diretor. Seis testes SQL integrados aprovados com ROLLBACK. Produção não alterada. [Evidências e reversão](docs/homologacao-adendo-15-rc7.md).

## 0.5.8-rc.6 · homologação A15 · Etapa 04 · Cursos

- Motor de Cursos (A15-12/13/14): liderança ministerial por campus, catálogo por ministério, turmas com identificação sugerida e importação de aulas, aulas como atividades de Formação na Agenda, atuações com confirmação após o início, inscrições própria e pela coordenação com celular obrigatório e lotação atômica, presença por aula, reposição, QR/link da turma e "Meus cursos". Teste ponta a ponta da interface contra o banco ainda pendente. [Evidências e reversão](docs/homologacao-adendo-15-rc6.md).
- Lista única de aceite do A15 (DEC-012): os 16 testes do Complemento 01 foram incorporados a `15-matriz-aceite.csv` com classificação 🟢/🟡; a matriz separada foi retirada. Corrige colunas deslocadas no registro anterior do complemento.

## 0.5.8-rc.5 · homologação A15 · Complemento 01

- Cadastro Base institucional por campus com pendências clicáveis, redes sociais, múltiplos canais de WhatsApp e contribuições (Pix/conta) sem 2FA, com histórico antes/depois e alerta interno ao pastor responsável e à Tesouraria. Login com olho no campo, carregamento real, início Genesiano e Agenda Pública mensal. Safari iOS real pendente. [Evidências e reversão](docs/homologacao-adendo-15-rc5.md).

## 05/12/2026 · Adendo 15 · Complemento 01

- Registra o complemento oficial (A15-C01-R001 a R011), a matriz complementar de 16 testes e os protótipos de Login, Início Genesiano, Agenda Pública e Cadastro Base (proposta), antes do código.

## 0.5.8-rc.4 · homologação A15 · Etapa 03

- Equipe Pastoral de Acolhimento e Integração: designações por campus, acolhimento na Sala Pastoral por pastores e presbíteros, fila de interessados, Café de Recepção na Agenda com convites e presenças, encaminhamento à Trilha e cuidado pastoral confidencial a partir do Connect. [Evidências e reversão](docs/homologacao-adendo-15-rc4.md).

## 0.5.8-rc.3 · homologação A15 · Etapa 02

- Connect: formulário público "Queremos te conhecer" com QR Code local por origem, aviso de privacidade com ciência, alertas no servidor, ciência da liderança, biblioteca United/local, indicadores, exportações (nominal com 2FA) e WhatsApp manual. [Evidências e reversão](docs/homologacao-adendo-15-rc3.md).

## 05/12/2026 · Arquitetura de Sistemas

- Registra as decisões complementares ARQ-01 a ARQ-08 (Cadastro Base, canais e contribuições, pendências, login, início do Modo Genesiano, acesso rápido e preservação da Agenda Pública) antes do código.

## 0.5.8-rc.2 · homologação A15

- Consolida os dois agentes, recupera as migrações e integra encaminhamento e devolutiva entre Connect e GCs. [Evidências](docs/homologacao-adendo-15-rc2.md).

## 04/12/2026 · Adendo 15

- Registra o Adendo 15 (Connect, Acolhimento, Cursos, Trilha, Escola do Batismo e Jornada), o protótipo de referência e a matriz de aceite A15-01 a A15-22, antes de qualquer implementação.

## 0.5.7 · candidata · 04/12/2026

- AUD-006. A biblioteca `supabase-js` 2.119.2 passa a ser servida pelo próprio domínio (`public/vendor/`), obtida do pacote oficial do npm. O script da tela de login sai do HTML para `login.js`. A CSP das quatro páginas deixa de liberar `cdn.jsdelivr.net`, e a tela de login deixa de aceitar scripts embutidos. [Evidências e reversão](docs/homologacao-0.5.7.md).
- AUD-007. As 15 migrações registradas no Supabase de produção passam a constar em `supabase/migrations/` com identificadores e conteúdo exatos.
- AUD-008. Documentação de ambientes corrigida e índice de adendos completado até o A14.
- Achados da auditoria de 04/12/2026 registrados em [AUDITORIA.md](AUDITORIA.md).

## 04/12/2026 · DEC-011

- Claude passa a implementar, testar e homologar, mantendo a função de auditoria independente. Integração ao `main` por Pull Request e publicação em produção mediante aceite expresso para cada publicação.
- Registra a primeira frente do Claude na auditoria de 04/12/2026 e a coordenação de frentes em [STATUS.md](STATUS.md).

## 0.5.6 · 03/12/2026

- Promove o menu compartilhado, o organograma e a exportação em PDF, a Agenda e as abas da Comunicação após aceite do responsável em homologação. [Publicação e reversão](docs/producao-0.5.6.md).

## 0.5.5 · 03/12/2026

- Seleciona inicialmente o campus de vínculo quando autorizado no contexto atual.

## 0.5.4 · 03/12/2026

- Exibe o atalho para o Modo Gestão quando a sessão restrita tem atribuição elegível. As opções Gestão e Eixos ficam dentro do Modo Gestão. [Testes e reversão](docs/producao-0.5.4.md).

## 03/12/2026 · Adendo 14

- Registra a revisão visual de navegação, campus inicial, Mapa Institucional, Agenda e Comunicação.

## 03/12/2026 · Adendo 10

- Consolida cadastro, Trilha, padrão visual de Escalas, Worship, Agenda e Zeladoria.


## 02/12/2026 · Adendo 09

- Registra simplificação de 2FA, Autoescala, ciclo mensal, designação, vacâncias, permutas, substituições, presença e compartilhamento. Evidências de implantação ficam por versão.

## 02/12/2026 · Adendo 08

- Registro integral das decisões aprovadas sobre Modo Genesiano, Garimpo, visitantes, notificações, prazo, ausências, lideranças, frequência e indicadores.
- Matriz e documentação atualizadas antes do código.

## 02/12/2026 · Adendo 07

- Estrutura oficial de governança, requisitos e auditoria, com histórico dos adendos disponíveis.
- Registro de decisões históricas e de evidências por branch. Esta entrega é documental.

## Aplicação

| Versão | Ambiente | Entrega registrada |
| --- | --- | --- |
| [0.5.0-rc.14](https://github.com/genesischurchunited-gif/genesis-gestao/blob/a4d18d911e7bad24317ff6651aa199997bf5912d/docs/homologacao-0.5.0-rc.14.md) | Homologação | Profissões em seletor pesquisável; retirada da autodeclaração de Trilha e dois alertas de revisão |
| [0.5.0-rc.13](https://github.com/genesischurchunited-gif/genesis-gestao/blob/a19a3a812d5245cada8a16ba936e412ce80b8f6c/docs/homologacao-0.5.0-rc.13.md) | Homologação | Visitas entre congregações, histórico, avisos e acompanhamento de ausências em GCs |
| [0.5.0-rc.12](https://github.com/genesischurchunited-gif/genesis-gestao/blob/c7fb9a7b94702b6b44049488ac24ac422ab4d1eb/docs/homologacao-0.5.0-rc.12.md) | Homologação | Simplificação de 2FA nas operações existentes e cálculo do calendário mensal de Escalas pelo fuso da congregação |
| [0.5.0-rc.11](https://github.com/genesischurchunited-gif/genesis-gestao/blob/e123b57632a6dc6ce8bc35311125ecff40e4bbd8/docs/homologacao-0.5.0-rc.11.md) | Homologação | Sessão inicial restrita, prazo dos GCs, frequência por faixa dos vinculados, capacidade de referência e dois alertas de revisão |
| [0.5.0-rc.10](https://github.com/genesischurchunited-gif/genesis-gestao/blob/7fa3bffc2f5f8007c07907a472a38d769bfe9a21/docs/homologacao-0.5.0-rc.10.md) | Homologação | Contexto único de sessão, lembretes de GC no sistema e histórico de cobranças |
| [0.5.0-rc.9](https://github.com/genesischurchunited-gif/genesis-gestao/blob/0fcee87e95b45b4c0047479db38d2adca691c7f0/docs/homologacao-0.5.0-rc.9.md) | Homologação | Hierarquia de GCs, vínculo único, encontros, frequência, multiplicação e Mapa |
| [0.5.0-rc.8](https://github.com/genesischurchunited-gif/genesis-gestao/blob/b886a614d0981389aa8481fc53acc33b1a875405/docs/homologacao-0.5.0-rc.8.md) | Homologação | Modo por sessão, funções, vagas e disponibilidade |
| [0.5.0-rc.7](https://github.com/genesischurchunited-gif/genesis-gestao/blob/7fa3bffc2f5f8007c07907a472a38d769bfe9a21/docs/homologacao-0.5.0-rc.7.md) | Homologação | Reservas, celebrações, Agenda pública e Minha Agenda |
| [0.5.0-rc.6](https://github.com/genesischurchunited-gif/genesis-gestao/blob/7fa3bffc2f5f8007c07907a472a38d769bfe9a21/docs/homologacao-0.5.0-rc.6.md) | Homologação | Mapa, Jornada, Agenda inicial e interface de Genesianos |
| [0.5.0-rc.5](https://github.com/genesischurchunited-gif/genesis-gestao/commit/acdbc353743d2e6ec23918bae0de485771481902) | Produção | Promoção da rc.5 |
| [0.5.0-rc.1 a rc.4](https://github.com/genesischurchunited-gif/genesis-gestao/tree/7fa3bffc2f5f8007c07907a472a38d769bfe9a21/docs) | Homologação histórica | Candidatas anteriores e relatórios individuais |
| [0.4.1](docs/historico/auditoria-0.4.1.md) | Produção histórica | Base auditada anterior à série 0.5 |
| 0.3.0 a 0.4.x | Releases históricas | Cadastro, autocadastro, Design System 2.0 e fidelidade visual. Consultar [branches](STATUS.md#branches-inspecionadas). |

## Referências de interface · 03/12/2026

- Arquivados seis protótipos HTML, com Escalas como referência visual prioritária do Adendo 10. Registro documental sem alteração do aplicativo.

## 03/12/2026 — Registro do Adendo 11

Registradas as decisões de Comunicação, Eventos e Formação, o protótipo 07 e os requisitos correspondentes.

## 0.5.0-rc.15 · Homologação

Central de Demandas da Comunicação com solicitação interna e liderança local de eixo, fila por campus, triagem, atribuição, aprovação pela liderança e histórico. [Evidências](https://github.com/genesischurchunited-gif/genesis-gestao/blob/ce9500586eee983e587dd25e71a989c8286c5676/docs/homologacao-0.5.0-rc.15.md).

## 03/12/2026 — Pacote consolidado do Adendo 11

Conferidos os sete protótipos do pacote autorizado. Atualizadas a referência da Comunicação e a página de acesso às referências visuais.

## 0.5.0-rc.16 · Homologação

Visão geral e Demandas da Comunicação com indicadores, filtros e diálogo de complemento auditado. A versão usa o protótipo consolidado como referência visual. [Evidências](https://github.com/genesischurchunited-gif/genesis-gestao/blob/ef35b9dcf715e8c41d9e9a9e5394ea93ee4a527b/docs/homologacao-0.5.0-rc.16.md).

## 03/12/2026 — Complemento do Adendo 11 · Legacy Kids

Registrados o documento integral aprovado e os requisitos de núcleos, escalas, cadastro, check-in, etiquetas, check-out e acompanhamento.

## 0.5.0-rc.17 · Homologação

Configuração de núcleos do Legacy Kids por campus, com faixas etárias, limite por ministro e auditoria. [Testes e reversão](https://github.com/genesischurchunited-gif/genesis-gestao/blob/0b68274df567126c6518fc368938b8bb940063f7/docs/homologacao-0.5.0-rc.17.md).

## 03/12/2026 — Protótipo corrigido do Legacy Kids

Registrada a referência visual para Painel, Escalas, Núcleos, Crianças, Check-in, Frequência, Ocorrências e Check-out.

## 0.5.0-rc.18 · Homologação

Cartões de núcleos do Legacy Kids e ajuste auditado do limite por ministro. [Evidências](https://github.com/genesischurchunited-gif/genesis-gestao/blob/0be694a6572d71ef4e23c9be5a7d63d5d225846a/docs/homologacao-0.5.0-rc.18.md).

## 0.5.0 · Produção

Promovida a candidata rc.18 com a configuração oficial. Migração `20261203185258`. [Publicação, verificações e reversão](https://github.com/genesischurchunited-gif/genesis-gestao/blob/2d2602e412e188bbd6d33bab3f02a5026fb6b918/docs/releases/0.5.0.md).

## 03/12/2026 — Adendo 12

Registrados Serviço Voluntário, Design System 2.1, contagem oficial do culto e auditorias comparativas de Legacy Kids e Connect.

## 0.5.1 · Produção

Etapa operacional do Serviço Voluntário, contagem oficial integrada à Agenda, nomenclatura Turmas e navegação interna do Design System 2.1 em Serviço Voluntário e Comunicação. [Testes](https://github.com/genesischurchunited-gif/genesis-gestao/blob/10a0fe6fae59bed52321f1b8c7fbadbb13f0fcda/docs/releases/0.5.1.md).

## 0.5.2 · Estabilização

Corrigida a configuração Supabase de Autocadastro e Recuperação de Senha e acrescentada nova tentativa de carregar permissões. O Autocadastro consultou Bahia no site oficial e exibiu o estado de envio desativado. A página de Recuperação carregou no domínio oficial. A confirmação de entrega de e-mail, a navegação autenticada no site e a auditoria integral continuam pendentes. [Evidências e matriz de critérios prioritários](https://github.com/genesischurchunited-gif/genesis-gestao/blob/dfb2ebbbe8b02d9254a324e46d122a3d0c035691/docs/auditoria-estabilizacao-0.5.2.md).

## 0.5.3 · Meu cadastro

Listas institucionais de escolaridade e profissões múltiplas no cadastro pessoal, com salvamento por campo alterado.

## 03/12/2026 — Registro do Adendo 13

Incorporados o Adendo 13 e as referências Gourmet e Store. Implementação após estabilização.
