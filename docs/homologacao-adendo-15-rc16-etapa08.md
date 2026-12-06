# 0.5.8-rc.16 · Etapa 08 do A15 · primeira entrega

Início autorizado pelo diretor no chat em 06/12/2026 ("Sim"), após DIR-VISTORIA-WORK-SEM-BLOQUEIO-HOMOLOGA-20261206 retirar o aceite prévio do Work. Escopo: pendências do A15 que não dependem de decisão em aberto.

| Requisito | Entrega | Situação |
| --- | --- | --- |
| A15-09 · visão United | RPC `connect_indicadores_consolidado(de, ate)` (migração `20261206101339`, aplicada em homologação). Percorre os campus ativos e soma só aqueles em que `connect_indicadores` já autoriza o usuário (liderança do Connect no campus ou administração de pessoas do campus, inclusive `united_gestao`). Remove `por_responsavel`. Não cria permissão nova. Interface: painel "Visão United · campus autorizados" quando há mais de um campus. | 🟡 |
| A15-09 · PDF | Botão "Exportar indicadores (PDF)": imprime só o relatório agregado (cabeçalho com campus e período, indicadores, distribuição e visão United). A lista por integrante fica fora do PDF. A regra de impressão do QR Code passou a não esconder o relatório. | 🟡 |
| A15-09 · filtros | rc.17: categoria e celebração (texto informado no primeiro acolhimento, mesma regra da origem). Migração `20261206103756` (MD5 `92e0e6d4105135115fe0b879de23b83d`). Aplicados aos indicadores, à visão United e ao PDF; o cabeçalho do PDF e o CSV registram os filtros. Integração, GC, Café e Trilha aguardam definição da Arquitetura. | 🟡 |
| A15-06 · funções de escala | O motor institucional aceita "Recepção e coleta de dados" e "Acompanhamento dos contatos" no componente Connect do catálogo. Sem código novo: o cadastro é operação da gestão United na tela Funções ministeriais (2FA). | 🟡 aguarda cadastro pela gestão |
| A15-13/A15-22 · concorrência | `curso_inscrever` bloqueia a turma (`FOR UPDATE`) antes de contar as vagas (verificado no catálogo). Lotação sequencial já testada em `adendo15_cursos.sql`. | 🟡 teste paralelo real pendente |

## Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/adendo15_connect_indicadores_consolidado.sql` | Integrado, homologação, ROLLBACK, 5 perfis fictícios, 2 campus | Aprovado antes e depois da migração. Líder vê só o próprio campus; gestão United vê todos os ativos; total = soma; sem `por_responsavel`; integrante, visualizador, Modo Genesiano, sessão inválida e período inválido recusados. |
| `supabase/tests/adendo15_connect_funcoes_escala.sql` | Integrado, ROLLBACK | Aprovado. Admin de campus recusado; gestão United cadastra as duas funções, com nome normalizado e auditoria. |
| `navegador-estabilizacao` (novo bloco Etapa 08) | Simulado (API simulada) | 28 blocos OK: tabela United com total, visão United dentro do PDF, lista por integrante fora, impressão aciona e remove o modo dos indicadores. |
| `connect-etapa02`, `login-toque`, `meu-cadastro-053`, `browser-voluntario`, `config-ambientes`, `calendario-gregoriano`, `sem-null-dom` | Simulado/estático | OK |

## Limitações

- Teste paralelo de inscrições não executado: precisa de duas conexões simultâneas ao banco, indisponíveis no contêiner.
- Interface testada com API simulada; sem teste ponta a ponta autenticado no Homologa.
- A RPC consolidada, como `connect_indicadores`, exige usuário com pessoa vinculada.

## Integração ao Homologa oficial

Merge `550dfb1` em `homologacao-adendo-15` (sobre `38e43ec`). Cloudflare "success"; link fixo https://b1479eac.genesis-gestao.pages.dev; o endereço oficial serve rodapé 0.5.8-rc.16 e `index.html`, `app.js`, `connect.js`, `connect.css` e `config.js` iguais ao Git.

## Migração e reversão

- `20261206101339_adendo15_connect_indicadores_consolidado.sql`, MD5 `7a8042053e853fba6a419b9554d17709` igual à cópia no banco de homologação. Produção não alterada.
- Reversão do banco: `drop function public.connect_indicadores_consolidado(date,date);`
- Reversão do Homologa: voltar `homologacao-adendo-15` para `38e43ec` (rc.15).

## rc.17 · filtros de categoria e celebração

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/adendo15_connect_indicadores_filtros.sql` | Integrado, ROLLBACK, contatos fictícios | Aprovado antes e depois da migração: total por categoria igual à contagem sem filtro; celebração de chegada (com espaços nas pontas); filtros combinados; retorno em outra celebração não entra; categoria e texto inválidos recusados; consolidado aplica os filtros sem `celebracoes`, `filtros` e `por_responsavel`; Modo Genesiano recusado. |
| `adendo15_connect_indicadores_consolidado.sql` | Integrado, ROLLBACK | Reaprovado com a nova assinatura (chamadas de três argumentos continuam válidas). |
| `navegador-estabilizacao` | Simulado | 29 blocos OK; filtros enviados ao servidor, preservados após recarregar e identificados no cabeçalho do PDF. |

Limite: a lista nominal (CSV) continua sem filtros. Reversão do banco: recriar as funções de três e dois argumentos a partir de `20261204231851` e `20261206101339`.

Integração rc.17: merge `fcb7069` em `homologacao-adendo-15` (sobre `550dfb1`); Cloudflare "success"; link fixo https://8a745a10.genesis-gestao.pages.dev; endereço oficial com rodapé 0.5.8-rc.17 e 5 ativos iguais ao Git. Reversão do Homologa: voltar para `550dfb1`.
