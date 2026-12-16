# Decisões institucionais e técnicas

| ID | Decisão vigente | Fonte |
| --- | --- | --- |
| DEC-001 | Manter Supabase Free, PostgreSQL, Supabase Auth, RLS, GitHub e Cloudflare Pages, a R$ 0. | Prompt Mestre e A04 §2 |
| DEC-002 | Preservar quatro campus, United global, cadastro único, UUID permanente e Design System 2.0. | Prompt Mestre, A01, A04 e A06 |
| DEC-003 | Aplicar competências no servidor, com 2FA nas operações protegidas. Separar papel administrativo de cargo eclesiástico. | A01 e A02, conforme referências posteriores |
| DEC-004 | Dar ao Master alternância de sessão entre Gestão e Genesiano com mesma identidade e redução de permissões efetiva. | A06 §17 |
| DEC-005 | GC tem um vínculo ativo formal por pessoa. Visita é participação. As ocorrências ficam na área de GC. | A06 §§6, 12 e 14 |
| DEC-006 | A capacidade de 16 é referência com alerta. Multiplicação depende de competência e gera aviso obrigatório aos transferidos. | A06 §§8 e 13 |
| DEC-007 | Usar a Agenda como fonte de ocorrências e as funções institucionais para necessidades de Escalas. | A04 e A05, com a regra de visibilidade de A06 §14 |
| DEC-008 | Manter o GitHub como fonte oficial. Seguir [AGENTS.md](AGENTS.md) e [AUDITORIA.md](AUDITORIA.md). A limitação do Claude à leitura foi substituída pela DEC-011. | A07 §§1, 4–7 e DEC-011 |
| DEC-009 | Publicar somente funcionalidade integralmente homologada, com segurança, integridade, regressões verificadas e reversão. A autorização de 02/12/2026 permanece condicionada a esses critérios. | Autorização expressa de continuidade anterior ao A07 |
| DEC-010 | Registros técnicos das entregas continuam junto aos commits correspondentes. A documentação canônica fica em `main`. | Organização documental do A07 |
| DEC-011 | Claude atua em implementação, testes, homologação e auditoria independente. Substitui a parte da DEC-008 que limitava Claude à leitura. O GitHub permanece como fonte oficial. Claude trabalha em `claude/<assunto>` a partir de `main`, integra por Pull Request e publica em produção somente com aceite expresso do responsável para cada publicação, conforme DEC-009. | Decisão de Clayton, responsável pelo projeto, em 04/12/2026 |
| DEC-012 | Estrutura de governança: Diretor do Projeto (Clayton), Arquitetura de Sistemas (ChatGPT), Engenharia de Software principal (Claude Code), Engenharia e Homologação (ChatGPT Work), Revisão Técnica (Codex) e Auditoria de Sistemas (Sol, rotina diária às 7h). Claude tem autonomia técnica em desenvolvimento e homologação; produção segue a DEC-009/DEC-011. Classificação de aceite 🟢/🟡/🔴/⚪, separando teste simulado de integrado, e uma única lista de aceite por adendo, incorporando complementos. Complementa a DEC-011. | Decisão de Clayton, diretor do projeto, em 05/12/2026 |
| DEC-013 | Ordem de Execução nº 02, a partir da revisão técnica do Codex: autorização positiva e explícita no servidor; produção somente nos domínios oficiais expressamente autorizados, sem conexão automática de ambientes desconhecidos; Cadastro Base como única fonte oficial do Instagram, com a inativação retirando a rede de todas as interfaces; alertas de contribuição ao pastor responsável e à Tesouraria inclusive quando um deles é o autor; matriz oficial única por adendo em Excel, incorporando complementos; Adendo 15 atualizado com a regra das três tentativas. | Decisão de Clayton, diretor do projeto, em 05/12/2026 |
| DEC-014 | Fluxo permanente de autorização e publicação em produção. O diretor autoriza cada publicação diretamente ao Claude ou à Arquitetura de Sistemas; a autorização dada à Arquitetura é transmitida por determinação nominal no `ARQUITETURA.txt` da Central Operacional, canal reconhecido pelo diretor. O Claude executa a publicação somente com: (1) autorização expressa do diretor para a versão específica; (2) versão e SHA autorizados identificados; (3) revisão técnica independente do Codex; (4) homologação funcional do Work; (5) conformidade com as regras de negócio pela Arquitetura; (6) ausência de impedimentos técnicos; (7) plano de reversão. Publicações incrementais de conjuntos estáveis são permitidas, sem aguardar todos os adendos. Responsabilidades: Arquitetura consolida pareceres, apresenta candidatas e transmite autorizações; Claude executa; Codex revisa; Work homologa e verifica após a publicação; Sol fiscaliza. Não é autorização genérica: nenhuma versão é publicada sem aprovação expressa e específica do diretor. Substitui a exigência de autorização recebida exclusivamente no chat do Claude (DEC-009/DEC-011 permanecem nos demais critérios). Preserva segurança, integridade, confirmações das ferramentas e orçamento adicional de R$ 0. | Determinação de Clayton, diretor do projeto, em 05/12/2026 |

## Precedência e histórico

- Aplicar a decisão institucional aprovada mais recente ao assunto. No conflito entre Agenda geral e encontros de GC, aplicar A06 §14. A dispensa de aceite da multiplicação vale só para transferência decorrente de multiplicação aprovada.
- O [registro histórico de decisões em develop](https://github.com/genesischurchunited-gif/genesis-gestao/tree/develop/docs/decisoes) contém a rodada inicial, 01–23, e os complementos de GC, Master, MFA, documentos e segurança. Essas fontes preservam sua redação. Conferir os adendos posteriores em particular para situação de frequentador, segundo fator, documentos e autorização de GC.
- O [registro inicial de Master](https://github.com/genesischurchunited-gif/genesis-gestao/blob/develop/docs/implantacao/027-primeiro-master.md) é referência histórica de implantação. A elegibilidade técnica da rc.10 em `united_gestao` não comprova que o papel Master esteja implementado.
- As decisões residuais do A01 §32, A05 §129 e A06 §21 permanecem em validação. A redação sobre autorização geral de menores é aprovada. A comprovação da abrangência jurídica da versão vigente do documento continua pendente.

## Decisões aprovadas · A08

| ID | Decisão | Fonte |
| --- | --- | --- |
| DEC-08-02 | Elegibilidade por atribuição, sessão inicial Genesiano e competências concedidas. | [A08 §2](docs/adendos/08-consolidacao-execucao.md) |
| DEC-08-03 | Garimpo facultativo, contato humano e vínculo formal separado. | [A08 §3](docs/adendos/08-consolidacao-execucao.md) |
| DEC-08-04 | Visitantes externos agregados ou identificação facultativa com privacidade. | [A08 §4](docs/adendos/08-consolidacao-execucao.md) |
| DEC-08-05 | Visitantes Genesianos entre congregações e preservação do vínculo. | [A08 §5](docs/adendos/08-consolidacao-execucao.md) |
| DEC-08-06 | Avisos deduplicados à origem após registro de presença. | [A08 §6](docs/adendos/08-consolidacao-execucao.md) |
| DEC-08-07 | Prazo de 24 h para realização e frequência e cobrança. | [A08 §7](docs/adendos/08-consolidacao-execucao.md) |
| DEC-08-08 | Alerta de três ausências consecutivas. | [A08 §8](docs/adendos/08-consolidacao-execucao.md) |
| DEC-08-09 | Hierarquia e competências de nomeação. | [A08 §9](docs/adendos/08-consolidacao-execucao.md) |
| DEC-08-10 | Anfitrião, auxiliar e líder em formação opcionais. | [A08 §10](docs/adendos/08-consolidacao-execucao.md) |
| DEC-08-11 | Perfis e classificações locais. | [A08 §11](docs/adendos/08-consolidacao-execucao.md) |
| DEC-08-12 | Faixas etárias e idade no encontro. | [A08 §12](docs/adendos/08-consolidacao-execucao.md) |
| DEC-08-13 | Frequência principal, crianças, adolescentes e total. | [A08 §13](docs/adendos/08-consolidacao-execucao.md) |
| DEC-08-14 | Capacidade de 16 entre vinculados a partir de 12 anos. | [A08 §14](docs/adendos/08-consolidacao-execucao.md) |
| DEC-08-15 | Indicadores e filtros por competência. | [A08 §15](docs/adendos/08-consolidacao-execucao.md) |

O A09 §3 encerrou a validação: a alternância dispensa novo 2FA. A08 resolve os pontos sobre elegibilidade e modo inicial, prazo semanal, ausências consecutivas, autoridades de nomeação, funções opcionais e perfis locais antes listados como residuais no A06.

## Decisões aprovadas · A09

| Substitui | Regra vigente | Fonte |
| --- | --- | --- |
| Ampliação de 2FA para operações ordinárias e pendência do A08 §2 | Cinco grupos críticos. Alternância sem novo desafio. | [A09 §§2–3](docs/adendos/09-escalas-autoescala-seguranca.md) |
| Funções operacionais criadas individualmente pela United | Autonomia do líder competente, habilitações múltiplas e funções com histórico preservadas. | [A09 §§6–8](docs/adendos/09-escalas-autoescala-seguranca.md) |
| Confirmação obrigatória em 48 horas do A05 | Autoescala por adesão e designação direta sem confirmação adicional. Autorizações legais permanecem. | [A09 §§9–11](docs/adendos/09-escalas-autoescala-seguranca.md) |
| Bloqueios por vacâncias ou limites quantitativos de serviços | Vacâncias podem ser publicadas. Conflitos, deslocamento e demais condições obrigatórias permanecem. | [A09 §§12–13](docs/adendos/09-escalas-autoescala-seguranca.md) |
| Aprovação adicional da liderança em trocas elegíveis e consensuais | Efetivação automática e transacional, com histórico e notificação. | [A09 §§14–15](docs/adendos/09-escalas-autoescala-seguranca.md) |

O horário técnico de transição será registrado na evidência da implementação. O prazo para classificar presença como atrasada (A09 §17) e as particularidades de Gestão Ministerial do §25 permanecem em validação.

A [matriz técnica de 2FA da rc.12](https://github.com/genesischurchunited-gif/genesis-gestao/blob/c7fb9a7b94702b6b44049488ac24ac422ab4d1eb/docs/homologacao-0.5.0-rc.12.md#matriz-de-2fa) classifica os endpoints existentes e distingue as operações críticas que ainda não têm API.

## Decisões aprovadas · A10

Profissões facultativas em seleção pesquisável e múltipla. A Trilha passa a usar situação oficial de turmas e frequência, com validação histórica auditada. Escalas seguem o protótipo aprovado, com referência facultativa, composição flexível, necessidades expressamente EM ABERTO e extratos do WhatsApp com escopo. Worship terá catálogo por campus, repertórios versionados, medleys, homologação, integração com Projeção e ensaios. Agenda e Zeladoria compartilham ocupações, reservas e suspensões por espaço e horário, com notificações e histórico.

O A10 substitui a autodeclaração da Trilha no autocadastro e a lista extensa de profissões. A expressão EM ABERTO e a abertura deliberada de necessidades prevalecem sobre a apresentação de vacâncias do A09. Preserva-se o controle concorrente das vagas efetivamente abertas. Os critérios detalhados de prioridade, prazos, classificação e responsabilidades de manutenção continuam em validação. [Adendo 10](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md).

## Adendo 11 — Comunicação

Aprovados o reaproveitamento da escala Worship, as seis funções iniciais, o acúmulo permitido, a necessidade real ajustável, a triagem de demandas pela Comunicação, a integração de necessidades com Eventos, a biblioteca intercampus restrita e as diretrizes de Formação. A unidade do prazo mínimo (dias úteis ou corridos), as regras finais de automação de Eventos e os parâmetros de Formação permanecem em deliberação. [Fonte](docs/adendos/11-comunicacao.md).

## Legacy Kids

Em 03/12/2026, o responsável aprovou o registro e a execução do [Legacy Kids como complemento do Adendo 11](docs/adendos/11-legacy-kids.html), com o texto de Comunicação preservado. O catálogo institucional de homologação confirma idade mínima de 14 anos para servir. As três faixas de atendimento do documento devem ser confrontadas com o catálogo antes da ativação de classificação automática.

## Serviço Voluntário

O [Adendo 12](docs/adendos/12-servico-voluntario.md) foi aprovado em 03/12/2026. Design System 2.1 substitui o padrão visual anterior nas revisões previstas. Os adendos de Comunicação e Legacy Kids permanecem preservados. A contagem manual oficial do Serviço Voluntário e as auditorias de Kids e Connect são fontes distintas, relacionadas à mesma ocorrência da Agenda.

## Adendo 13 — Gourmet, Store e Finanças

Em 03/12/2026, Clayton aprovou incorporar o [Adendo 13](docs/adendos/13-gourmet-store-financas.md) ao Prompt Mestre e iniciar sua implementação após estabilização. Foram preservados os Adendos 01–12, observadas as substituições expressas do Adendo 13, inclusive a suspensão transversal do e-mail operacional. E-mails essenciais de autenticação e segurança permanecem previstos.

## Adendo 14 · 03/12/2026

- Priorizar o campus de vínculo em cada novo acesso. Preservar a seleção dos demais campus autorizados e o início em Modo Genesiano.
- Exibir a identificação dos modos e tornar acessível a entrada no Modo Gestão para quem tem atribuição vigente. Preservar Gestão e Eixos como navegações do Modo Gestão.
- Atualizar menu, organograma e PDF institucional, Agenda e Comunicação conforme o [adendo aprovado](docs/adendos/14-revisao-visual.md).

## Adendo 15 · 04/12/2026

Clayton enviou o [Adendo 15](docs/adendos/15-connect-cursos-jornada.md) para implementação, com protótipo e matriz de aceite. Preservam-se os Adendos 01–14, inclusive a suspensão de e-mails operacionais do A13 (A15-02) e o campus de vínculo inicial do A14.

- Cadastro inicial público sem login, com telefone obrigatório, quatro categorias, intenção e origem separadas. Não pergunta batismo nem GC e não cria conta nem situação de Genesiano.
- Connect com integrante de referência por contato, primeiro contato em 24 h, acompanhamento de três semanas prorrogável e encerramento automático após três tentativas sem resposta.
- Equipe Pastoral de Acolhimento e Integração paralela, não ministério. Café de Recepção facultativo e sem bloqueio.
- Motor único de Cursos para Trilha, Escola do Batismo e cursos futuros, gratuito, com inscrição por turma e presença por aula.
- Trilha: três aulas sem pré-requisito entre si, Termo e Gabinete Pastoral com parecer opcional. A conclusão é só um dos requisitos para servir.
- Escola do Batismo: a celebração pode ser agendada antes, mas a confirmação exige todas as aulas do currículo. Menores com avaliação individual e autorização eletrônica do responsável.

**Regra das três tentativas, decidida por Clayton em 04/12/2026:** contam três tentativas sem resposta **consecutivas** (um contato efetivo zera a contagem); tentativas com menos de **24 horas** entre si contam como uma; a **reabertura** inicia novo ciclo com contagem zerada, preservando o histórico.

**Fechamento do Connect, decidido por Clayton em 09/12/2026 (DIR-CONNECT-FECHAMENTO-20261209):** (1) distribuição exclusivamente manual pela liderança, individual ou em lote; (2) rótulo final **Encerrado sem resposta** após três tentativas consecutivas válidas, com intervalo mínimo de 24 h e reinício após contato efetivo; (3) novo contato da própria pessoa, identificado com segurança, reabre automaticamente o encerrado sem resposta, sem duplicar identidade ou ciclo, preservando histórico, zerando a contagem e mantendo a atribuição manual; (4) observação opcional; (5) observações só para a equipe Connect e a Secretaria autorizadas, no recorte de campus e atribuição.

**Fechamento da Escola do Batismo, decidido por Clayton em 09/12/2026 (DIR-BATISMO-FECHAMENTO-20261209):** (1) inscrição somente para pessoa com ficha aprovada pela Secretaria, feita pelo próprio Genesiano ou pela Secretaria autorizada, sem exigir Trilha, preservando histórico e inscritos antigos, sem regra de migração; (2) a liderança do Batismo valida a presença nas aulas, preservando todas as aulas obrigatórias, reposições e regras de menores; (3) a liberação exige duas aprovações de pessoas distintas entre Secretaria, pastor do campus e líder da Escola do Batismo, com registro de quem e quando; a mesma pessoa conta uma vez; aprovação não equivale a realização; (4) Central de Alertas única: o líder da Escola do Batismo recebe os alertas de todas as movimentações do Batismo no campus, com confidencialidade e deduplicação; (5) a decisão final, com datas e responsáveis, é registrada na Escola e na ficha pessoal a partir da mesma fonte; (6) a seleção para a data da celebração é exclusivamente manual pela liderança, depois das aulas e das duas aprovações; a celebração pode ser criada antes.

**Fechamento da Trilha, decidido por Clayton em 09/12/2026 (DIR-TRILHA-FECHAMENTO-20261209):** (1) inscrição restrita a pessoa com ficha aprovada, sem exigir passagem pelo Connect, preservando históricos e exceções expressamente autorizadas; (2) mentor designado obrigatório para acompanhamento, sem inventar atribuições, impedimentos de inscrição ou regras de designação; (3) conclusão integral registrada, sem liberar automaticamente outra etapa, preservando a pendência de Gabinete após três aulas, o Termo antes do Gabinete e o atendimento efetivo; (4) histórico na ficha e na Jornada a partir da mesma fonte; (5) extrato para WhatsApp pronto para envio manual, sem disparo automático; (6) Trilha e Escola do Batismo usam exatamente o motor de Cursos, com os mesmos IDs; (7) visual condicionado ao HTML aprovado. Interpretações de engenharia em validação: ficha aprovada = Cadastro Único e vínculo ativo no campus; quem inscreve não muda; a liderança da Trilha designa o mentor, que é Genesiano do campus; "obrigatório" = pendência visível, não bloqueio ([homologação](docs/homologacao-trilha-fechamento.md)).

**Divulgação da turma da Escola do Batismo, decidida por Clayton em 09/12/2026 (DIR-BATISMO-DIVULGACAO-FINAL-20261209):** (1) destinatário menor recebe a comunicação institucional da turma exclusivamente pelos responsáveis legais cadastrados, nunca diretamente; (2) remarcação ou cancelamento da turma sempre geram novo aviso aos inscritos, com a mesma regra para menores, preservando histórico e sem duplicar a publicação; (3) a divulgação padrão informa data, horário, campus, local detalhado e nome do ministrante. Sem disparo externo automático, sem destinatários adultos além da proposta delimitada e sem competência nova. Lacunas em aberto: integração com Comunicação e fonte de início efetivo das turmas ([homologação](docs/homologacao-batismo-divulgacao.md)).

**Consulta da Secretaria no Connect, liberada em 09/12/2026 (DIR-CONNECT-SECRETARIA-CONSULTA-20261209):** a Secretaria autorizada do campus consulta o histórico de acompanhamento do Connect, inclusive observações, somente no próprio campus e somente leitura, dentro da tela existente. Não registra, edita, exclui, faz tentativas, distribui, reabre nem encerra. Quem acumula outro papel mantém as competências distintas, sem ampliar o recorte do integrante. Sem acesso geral à Gestão e sem exposição em outros painéis ou exportações ([homologação](docs/homologacao-connect-secretaria-consulta.md)).

**Painel de Genesianos · série mensal e cards, decididos por Clayton em 09/12/2026 (DIR-PAINEL-GENESIANOS-SERIE-MENSAL-20261209, opção C; DIR-PAINEL-GENESIANOS-CARDS-FILTROS-20261209, opção B):** duas séries mensais distintas — Genesianos ativos no fechamento de cada mês e novos Genesianos ingressantes no mês — a partir do histórico persistido de situação e vínculos, sem estimativa nem retropreenchimento; os seis cards abrem a Relação de Genesianos com o filtro correspondente, nos mesmos critérios do painel. Decidido por Clayton em 09/12/2026: cadastro feito já como Genesiano conta como novo ingresso no mês do registro; transferência e reativação continuam fora ([homologação](docs/homologacao-painel-genesianos-serie-filtros.md)).

**Teatro V01, liberado em Homologa em 09/12/2026 (ARQ-TEATRO-INTERCESSAO-PACOTES-V01-20261209; DIR-ACEITE-VISUAL-TEATRO-INTERCESSAO-V01-20261209; SOL-ENG01-FILA-CONTINUA-20261209):** apresentação pontual sem escala recorrente, ligada a atividade existente da Agenda ou como atividade única interna; elenco por apresentação com pessoas elegíveis do ministério; ensaios com reserva de espaço interno ou local externo, convocados ou elenco. Sem audição. Habilitação de ensaios: Worship Vocal, Worship Instrumental, Dança e Teatro. Menor só entra com a autorização do responsável para serviço, que ainda não tem registro na plataforma (pendência para a Arquitetura).

**Intercessão V01, implementada para o Homologa em 16/12/2026 (ARQ-TEATRO-INTERCESSAO-PACOTES-V01-20261209; DIR-ACEITE-VISUAL-TEATRO-INTERCESSAO-V01-20261209; ordem 1ef2b2b):** entrada só autenticada, com a entrada pública e a modalidade externa fechadas até a validação de privacidade. Pedido anônimo sem autor e sem evento de auditoria ligado a ele. Arquivamento em 15 dias calculado no servidor, sem agendador. Painel, extrato, reativação e encorajamento só para a liderança vigente em Modo Gestão. Admin e Master sem acesso ao conteúdo. Matriz em `docs/homologacao-intercessao-v01.md`.

**Em validação (A15 §11):** URLs oficiais de Instagram por campus; design e concessão de medalhas; equivalência curricular entre versões; texto de privacidade e demais campos do cadastro inicial.

**Condição de publicação do formulário público:** por coletar dados pessoais e religiosos sem login, aplicam-se as condições do A01 §30 (aviso oficial de privacidade, testes de abuso, tratamento de menores e autorização específica) antes da liberação em produção.

## Arquitetura de Sistemas · decisões complementares · 05/12/2026

Aprovadas pelo responsável e enviadas ao Claude em 05/12/2026. Protótipos revisados serão encaminhados como referência visual; o Design System 2.1 e as regras aprovadas anteriores permanecem.

- **ARQ-01.** Cadastro Base institucional por campus.
- **ARQ-02.** Gestão de redes sociais, múltiplos canais de WhatsApp e formas de contribuição no Cadastro Base. O Instagram por campus do A15-02 passa a residir nesta configuração única.
- **ARQ-03.** Painel de pendências do Cadastro Base, com acesso direto à regularização.
- **ARQ-04.** Cadastro de contribuições **sem exigência de 2FA**, restrito aos perfis autorizados, com auditoria e notificação ao pastor responsável e à Tesouraria quando houver alteração de dados bancários. (Especialização do A09 §2: não se trata de exportação de dados pessoais nem de permissão administrativa crítica.)
- **ARQ-05.** Revisão da tela de login.
- **ARQ-06.** Página inicial própria do Modo Genesiano.
- **ARQ-07.** Contribuições como mais um ícone de acesso rápido.
- **ARQ-08.** Preservação do modelo de Agenda Pública anteriormente aprovado.

**Protótipos recebidos em 05/12/2026** no [Adendo 15 · Complemento 01](docs/adendos/15-complemento-01.md) (A15-C01-R001 a R011). Login, início Genesiano e Agenda Pública são referências aprovadas; o Cadastro Base é proposta visual. Tesouraria, pastor responsável local, Gestor e Master editam contribuições no seu escopo; a Liderança de Comunicação só com atribuição financeira expressa (R005). Perfis autorizados a editar contribuições e identificação da Tesouraria por campus seguem as atribuições vigentes até definição específica.
