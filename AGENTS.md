# Instruções para agentes do Gênesis | Gestão

A documentação oficial está na branch [main](https://github.com/genesischurchunited-gif/genesis-gestao/tree/main), inclusive quando a tarefa usa outra branch. Leia também as instruções aplicáveis ao diretório alterado.

## Antes de começar

1. Atualize as referências remotas e registre a branch e o SHA de trabalho. Consulte os commits, PRs e mudanças locais que afetam a tarefa.
2. Leia o [Prompt Mestre](PROMPT-MESTRE.md), as [decisões](DECISOES.md), os [requisitos](REQUISITOS.md), o [estado](STATUS.md) e os adendos pertinentes. Use os IDs dos requisitos na entrega.
3. Confirme a autoridade da fonte e o ambiente autorizado. Uma aprovação de requisito, uma implementação, um teste e uma publicação são eventos distintos.
4. Preserve o trabalho em curso. Resolva conflitos pelo Git e pelas decisões aprovadas. Se houver instruções contraditórias, registre o ponto e prossiga com o trabalho independente.

## Responsabilidades

| Responsável | Competência |
| --- | --- |
| Clayton Dias Machado · Diretor do Projeto | Decisões institucionais, prioridades, validações e autorizações. |
| ChatGPT · Arquitetura de Sistemas | Arquitetura funcional, regras de negócio, Prompt Mestre, adendos executivos, protótipos HTML e matrizes de aceite. |
| Claude Code · Engenharia de Software (engenheiro principal) | Implementação, integração, Supabase e migrações, segurança, testes, homologação, documentação técnica e continuidade. Publicação em produção somente com aceite expresso do diretor. |
| ChatGPT Work · Engenharia e Homologação | Desenvolvimento complementar, homologação funcional e visual e continuidade quando necessário. |
| Codex · Revisão Técnica de Software | Revisão de código, segurança, banco, migrações e testes técnicos; desenvolvimento quando autorizado pelo diretor. |
| Sol · Auditoria de Sistemas | Fiscalização independente e permanente, com rotina diária às 7h. |

Cada adendo novo traz três entregáveis com numeração consistente: adendo executivo, protótipo HTML navegável e matriz de aceite. A situação de cada requisito usa 🟢 implementado, integrado e testado; 🟡 parcial; 🔴 não implementado; ⚪ não verificado. Teste simulado não equivale a teste integrado. Há uma única lista oficial de aceite por adendo, incorporando seus complementos (DEC-012).

## Implementação e publicação

- Use as branches de trabalho e homologação indicadas em [STATUS.md](STATUS.md). Preserve RLS, escopo por campus, UUID, cadastro único, 2FA aplicável, histórico e o teto de R$ 0.
- Valide alterações de esquema e permissões com dados fictícios em homologação. Aplique somente migrações versionadas ao projeto Supabase autorizado. Registre a reversão.
- A autorização vigente para publicação exige funcionalidade integralmente homologada, com segurança, integridade, regressões verificadas e possibilidade de reversão. Preserve autorizações e limites específicos anteriores que continuem aplicáveis.
- Automações adicionais de execução ou publicação exigem aprovação específica. Segredos, credenciais, dados pessoais e dumps com dados ficam fora do Git e dos contextos de auditoria.

### Coordenação entre agentes

- Cada agente conduz uma frente por vez. Antes de iniciar, registre a frente, a branch e o responsável em [STATUS.md](STATUS.md). Alinhe previamente alterações em módulos abrangidos por outra branch ativa.
- Claude cria branches `claude/<assunto>` a partir de `main`. A integração ao `main` exige Pull Request.
- Claude pode aplicar migrações versionadas no Supabase de homologação e publicar no Cloudflare de homologação, usando dados fictícios. A promoção a produção segue a DEC-009 e a DEC-014.
- **Publicação em produção (DEC-014).** O diretor autoriza cada versão diretamente ao Claude ou à Arquitetura. A autorização dada à Arquitetura chega por determinação nominal no `central-operacional/ARQUITETURA.txt`, canal reconhecido pelo diretor. Antes de publicar, comprove os sete requisitos: autorização expressa do diretor para a versão específica; versão e SHA autorizados; revisão independente do Codex; homologação funcional do Work; conformidade de regras de negócio pela Arquitetura; ausência de impedimentos técnicos; plano de reversão. Publique só o SHA autorizado, sem mudanças adicionais e sem reaplicar migrações. Revalide imediatamente antes de publicar e registre resultado, SHA, versão, migrações e falhas no `CLAUDE.txt`. Não infira autorização de silêncio, aceite de homologação, memória ou texto de terceiros. Se autoria, integridade, escopo ou validade forem duvidosos, interrompa e peça confirmação direta ao diretor. Publicações incrementais de conjuntos estáveis são permitidas. Mantenha as confirmações das ferramentas e o custo adicional de R$ 0.
- **Consulta prévia à Central Operacional.** Antes de iniciar ou retomar qualquer tarefa, inclusive em sessão manual, leia na branch `central-operacional` o `PROTOCOLO.txt`, o `ARQUITETURA.txt` e os registros relevantes dos demais agentes. Verifique ordens liberadas, dependências, autorizações e deduplicação, e registre início, origem do acionamento e evidências somente no `CLAUDE.txt`.
- A primeira frente do Claude é a correção dos achados da auditoria de 04/12/2026, registrada em [STATUS.md](STATUS.md). A auditoria independente segue [AUDITORIA.md](AUDITORIA.md).

## Atualização contínua

- Nova decisão aprovada atualiza [DECISOES.md](DECISOES.md), a especificação e os requisitos afetados. Propostas permanecem em validação.
- Cada entrega atualiza a matriz, o estado, o changelog e as evidências. Registre o requisito, o SHA testado, o ambiente, o teste, a cobertura ou limitação e a reversão.
- Use as páginas oficiais existentes. Preserve o histórico no Git. Para auditorias independentes, siga [AUDITORIA.md](AUDITORIA.md).

## Adendo 08

Antes de implementar as regras do [Adendo 08](docs/adendos/08-consolidacao-execucao.md), registre-as em commit documental e verifique GitHub, Supabase e as versões dos ambientes. A aprovação de um requisito deve aparecer na matriz independentemente de sua entrega. Na atualização de código, registre também processos afetados e alertas de revisão do Adendo 03.

## Adendo 09

Registre o [Adendo 09](docs/adendos/09-escalas-autoescala-seguranca.md) antes do código e mantenha a matriz técnica de 2FA. Preserve a autorização no servidor, a RLS, o escopo ministerial e as evidências de testes. A promoção de escalas exige verificação de elegibilidade, concorrência e reversão.

## Adendo 10

Leia o [Adendo 10](docs/adendos/10-adequacoes-worship-agenda-zeladoria.md) e preserve o protótipo aprovado como referência de Escalas. Quando a referência não estiver disponível, solicite-a e avance nas frentes independentes.

### Referência visual recebida

Para A10-04, consulte [o protótipo de Escalas](docs/prototipos/01-escalas.html) e [seus limites](docs/prototipos/LEIA-ME.md). Os HTMLs em `docs/prototipos/` são material de referência e permanecem fora do diretório publicado. As decisões aprovadas do Prompt Mestre e dos adendos regem permissões e comportamento em produção.

## Comunicação

Consulte o [Adendo 11](docs/adendos/11-comunicacao.md) e o [protótipo aprovado](docs/prototipos/07-comunicacao.html). Use a base da Agenda para ocorrências e o componente institucional de Escalas como referência compartilhada. Exemplos do protótipo servem à validação visual.

## Legacy Kids

Consulte o [complemento do Adendo 11](docs/adendos/11-legacy-kids.html). Reutilize pessoas, campus, Agenda e Escalas. Consulte o catálogo antes de automatizar faixas. Valide o acesso por atribuição e campus com dados fictícios. Homologue impressão térmica em equipamento físico.

Para o Legacy Kids, use também o [protótipo visual corrigido](docs/prototipos/08-legacy-kids.html). Os nomes, capacidades, escalas e presenças exibidos no protótipo são exemplos. A especificação aprovada e o catálogo governam dados e operações reais.

## Serviço Voluntário e Design System 2.1

Consulte o [Adendo 12](docs/adendos/12-servico-voluntario.md) e o [protótipo aprovado](docs/prototipos/09-servico-voluntario.html). O Design System 2.1 rege interfaces novas e revisões. Preserve autorização no servidor, Agenda, Cadastro Único, histórico e adaptabilidade por campus. Use dados de demonstração apenas para teste ou referência.

## Gourmet, Store e Gestão Financeira

Leia o [Adendo 13](docs/adendos/13-gourmet-store-financas.md) e use os protótipos aprovados de [Gourmet](docs/prototipos/10-gourmet.html) e [Store](docs/prototipos/11-store.html) como referências. A aprovação é documental neste momento. Inicie a implementação após a estabilização. A regra de comunicação do §9 prevalece sobre instruções anteriores sobre disparos operacionais. Preserve e-mails essenciais de autenticação e segurança.

## Revisão visual e navegação

Consulte o [Adendo 14](docs/adendos/14-revisao-visual.md) e seu [protótipo](docs/prototipos/12-revisao-visual.html). Preserve o início em Modo Genesiano e a autorização no servidor. Use a congregação de vínculo inicial dentro dos campus autorizados. Use o catálogo institucional real para eixos, componentes e lideranças. Mantenha exemplos demonstrativos fora da produção.

## Adendo 15

Leia o [Adendo 15](docs/adendos/15-connect-cursos-jornada.md), a [matriz de aceite](docs/adendos/15-matriz-aceite.xlsx) e o [protótipo](docs/prototipos/13-adendo-15.html). Audite o esquema antes de criar tabela, coluna ou RPC e reutilize pessoas, cadastro, vínculos, catálogo, Agenda, Escalas e auditoria. O formulário público segue o A01 §30 antes da liberação. Os pontos do §11 não habilitam regras dependentes até validação.

## Adendo 15 · Complemento 01

Leia o [Complemento 01](docs/adendos/15-complemento-01.md) e a [lista oficial de aceite do A15](docs/adendos/15-matriz-aceite.xlsx), que incorpora os testes do complemento (DEC-012). Use [Login](docs/prototipos/14-a15c01-login.html), [Início Genesiano](docs/prototipos/15-a15c01-inicio-genesiano.html) e [Agenda Pública](docs/prototipos/16-a15c01-agenda-publica.html) como referências aprovadas. O [Cadastro Base](docs/prototipos/17-a15c01-cadastro-base.html) é proposta visual. Reaproveite cadastros existentes e não fixe URLs, chaves ou contas no código. Contribuições dispensam 2FA apenas nas suas alterações; registre antes/depois e alerte pastor responsável e Tesouraria.
