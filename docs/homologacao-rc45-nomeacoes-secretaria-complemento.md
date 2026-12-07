# Homologação 0.5.8-rc.45 · Nomeações: complemento da Secretaria (DIR-NOMEACOES-GESTAO-20261207)

Ordem: DIR-NOMEACOES-GESTAO-20261207, **COMPLEMENTO SECRETARIA RC42** (ARQUITETURA.txt, commit 5d4f9d4 da Central; regras aprovadas expressamente pelo Diretor). Base: rc.42 / `5be8d65`. Origem: rodada automática da rotina horária. Ambiente: Homologa (`parpcubvauslnoxszdis`, https://homologacao-adendo-15.genesis-gestao.pages.dev/). Só fichas fictícias. Produção intocada.

## 1. Delta sobre a rc.42

| Regra aprovada | Implementação |
| --- | --- |
| Elegível: vínculo ativo **ou** liderança vigente (principal ou compartilhada) na Secretaria do campus. Nenhuma sozinha nomeia. | `genesis_private.secretaria_do_campus` passa a exigir `classe in ('principal','compartilhada')` na via da liderança. A nomeação continua exigindo a permissão específica vigente (`secretaria_nomeadora`). |
| Perder a última condição revoga a permissão, com histórico, data e causa. | Nova coluna `nomeacao_permissoes.revogacao_causa` (`manual` ou `perda_elegibilidade`). Gatilhos adiados (fim da transação) em `ministerio_vinculos`, `ministerio_liderancas`, `vinculos_pessoa_campus` e `historico_situacao_eclesiastica` chamam `secretaria_revogar_inelegiveis`, que grava `revogado_em` e a causa e audita quando há ator. |
| O retorno não reativa: exige nova concessão de Master/Gestor com autenticador. | A revogação é definitiva. A concessão sempre cria nova linha (`secretaria_nomeacao_definir`, TOTP recente, auditoria, autoconcessão bloqueada). |
| Troca de função interna sem perda de elegibilidade não é saída. | Funções (`ministerio_vinculo_funcoes`) não disparam nada. Encerrar e reabrir o vínculo ou trocar a classe da liderança na mesma transação também não revoga, porque a conferência roda no fim da transação. |
| Impedir reativação por corrida. | Concessão e revogação automática tomam a mesma trava consultiva por pessoa (`secretaria_trava`). Quem chega depois vê o que o outro gravou. A concessão também revoga antes as permissões já sem efeito da pessoa. |
| Preservar histórico e nomeações legítimas anteriores. | Nada é apagado. As lideranças nomeadas pela Secretaria seguem válidas. |
| Validar na interface. | O bloco "Secretaria autorizada a nomear" explica a revogação automática e mostra o **Histórico recente**, com datas e a causa, sem botão de reativar. |

Pastor local, Gestor e Master seguem como antes. A vinculação de liderados (pastor de eixo) continua separada da nomeação. Nenhuma atribuição administrativa é criada.

Observação para a Arquitetura: liderança sem classe (`classe` nula, legado) não torna ninguém elegível. Hoje o Homologa não tem nenhuma linha assim.

## 2. Instrução humana (CI08), atualização

> **Conceder à Secretaria permissão para nomear liderança**
> *Quem:* Master ou Gestor do campus. *Caminho:* Modo Gestão → seletor de campus → **Estrutura institucional** → **Abrir visão do eixo** → **Nomear liderança** → **Secretaria autorizada a nomear**.
> 1. Em **Integrante da Secretaria**, escolha a ficha. Aparecem quem integra ou lidera (principal ou compartilhada) a Secretaria deste campus.
> 2. Toque em **Conceder permissão**, confirme e informe o código do autenticador.
> *Resultado:* "Permissão concedida."
>
> **Saída e retorno.** Se a pessoa deixar a Secretaria (encerrado o vínculo e a liderança) ou o campus, ou deixar de ser genesiana, a permissão é revogada automaticamente. Ela aparece em **Histórico recente** como "Revogada automaticamente: saiu da Secretaria". Se a pessoa voltar, a permissão **não** volta: repita a concessão acima. Mudar só a função interna dentro da Secretaria não revoga nada.
>
> **Revogar manualmente:** toque em **Revogar** na lista e confirme com o autenticador. Fica no histórico como "Revogada por Master ou Gestor".

## 3. Evidências

| Requisito | Teste | Tipo | Situação |
| --- | --- | --- | --- |
| Migração `20261207191914_nomeacoes_secretaria_revogacao_automatica` (MD5 `cedfc528afdb3726deb3c70c48710f1c`) aplicada só no Homologa | `apply_migration`; versão conferida em `supabase_migrations.schema_migrations` | Integrado | 🟢 |
| Vínculo ativo e liderança vigente elegíveis separadamente; ambos sem permissão negados; outro campus não elegível | `supabase/tests/nomeacoes_secretaria_revogacao.sql` (ROLLBACK; ensaio com a migração na mesma transação) | Integrado | 🟢 |
| Concessão com TOTP habilita só no campus; United, outro campus e concessão pela Secretaria negados; autoelevação negada | idem | Integrado | 🟢 |
| Troca interna (vínculo encerrado e reaberto; classe compartilhada → principal) preserva | idem | Integrado | 🟢 |
| Saída revoga com causa; retorno continua negado na tela e no servidor; nova concessão (Master) habilita com nova linha; nomeação anterior preservada | idem | Integrado | 🟢 |
| Fim da liderança revoga; desligamento revoga; volta a genesiano não reativa | idem | Integrado | 🟢 |
| Revogação manual com autor e causa; Pastor local não revoga; auditoria; nenhuma atribuição administrativa; nenhuma pessoa real | idem | Integrado | 🟢 |
| Regressão rc.42 e rc.38 (com os gatilhos disparados ao final) | `nomeacoes_secretaria.sql`, `nomeacoes_gestao.sql` sobre o banco migrado | Integrado | 🟢 |
| Histórico com causa, texto da revogação automática, sem botão de reativar; 320/390/1440/iPhone 13 | `tests/nomeacoes-gestao.mjs` | Simulado (Chromium) | 🟢 |
| Suítes de navegador | 21 de 22 | Simulado | 🟢 |
| `tests/estabilizacao-052.mjs` | Falha conhecida desde a rc.37 | Simulado | 🔴 pré-existente |
| Corrida real com duas sessões simultâneas | Não executada; garantida por trava consultiva | — | ⚪ |
| Ensaio do script de reversão | O Supabase pediu confirmação e ninguém respondeu na rodada automática | — | ⚪ |
| Rodapé rc.45 e sha256 na URL oficial | Ver registro no CLAUDE.txt | — | conforme registro |
| Clique real com contas fictícias | — | — | ⚪ Work |

## 4. Reversão

- Banco: `supabase/homologacao/reverter-nomeacoes-secretaria-revogacao.sql` remove os gatilhos, a trava e a causa e restaura `secretaria_do_campus`, `secretaria_nomeacao_definir` e `nomeacoes_contexto` da rc.42. As permissões e o histórico são preservados. Se houver revogação automática sem autor, o script para e pede decisão, porque a regra da rc.42 exige autor.
- Para voltar além da rc.42, rode este script **antes** de `reverter-nomeacoes-secretaria.sql`.
- Cliente: `git revert` do commit da rc.45. A interface da rc.42 ignora o campo `historico`.
