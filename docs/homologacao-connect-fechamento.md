# Homologação · Fechamento do Connect (DIR-CONNECT-FECHAMENTO-20261209)

Versão 0.5.8-rc.67 · Homologa (`homologacao-adendo-15`) · Supabase de homologação · dados fictícios · R$ 0. Requisitos A15-05 a A15-09.

## 1. Diagnóstico (HEAD 7365bc2, rc.65)

| Decisão | Situação encontrada | Ação |
| --- | --- | --- |
| (1) Distribuição só manual | Atendida. `connect_atribuir` (líder/auxiliar, individual ou lote até 100) é a única função que altera o responsável. Acolhimento entra sem responsável. | Nenhuma alteração; teste novo. |
| (2) Encerrado sem resposta | Regra atendida no servidor (`connect_marcar_tentativa`, `connect_aplicar_tentativas`, âncora em `connect_ancora`). Rótulo na tela era "Sem retorno". | Rótulo trocado para **Encerrado sem resposta**. |
| (3) Reabertura por retorno | **Lacuna.** `connect_acolher` e `connect_publico_enviar` deduplicam pela chave campus + nome + nascimento + telefone e gravam o acolhimento, mas não reabriam o caso. | Migração `20261209170112_connect_reabertura_retorno`. |
| (4) Observação opcional | Atendida (`observacao` opcional, até 500 caracteres). | Teste novo. |
| (5) Observações restritas | Atendida para a equipe Connect: só `connect_detalhes` devolve observações (liderança ou integrante atribuído, no campus). Painel, indicadores, exportação e painel pastoral não leem observações. | Teste novo. Acesso da Secretaria **não implementado** (ver §4). |

## 2. Mudança

- Gatilho `connect_retorno_reabrir` (AFTER INSERT em `connect_historico`, só `tipo='acolhimento'`) chama `genesis_private.connect_reabrir_retorno()`.
- Se o contato está encerrado com motivo `sem_retorno`, ele reabre: `iniciado_em` e prazo de 21 dias novos, encerramento limpo, `versao+1`. Grava o evento `reabertura` com `automatico`, `origem: retorno` e o motivo anterior.
- O responsável não muda. Nenhuma identidade nova é criada, porque a deduplicação continua nas funções de origem. A contagem zera porque a âncora passa a ser o novo `iniciado_em`.
- A função não tem `execute` para `public`, `anon` ou `authenticated`.
- Na interface (`connect.js`), o motivo aparece como "Encerrado sem resposta". O histórico mostra "Reaberto automaticamente pelo retorno da pessoa · contagem de tentativas zerada".

## 3. Testes (SHA da entrega no registro da Central)

| Teste | Ambiente | Resultado |
| --- | --- | --- |
| `supabase/tests/connect_fechamento.sql`: distribuição manual, integrante não distribui, observação com e sem texto, limite de 500, leitura negada (integrante não atribuído, perfil sem Connect, outro campus), três tentativas com janela de 24 h e reinício por efetivo, reabertura interna e pelo QR Code, ausência de duplicação, histórico preservado (+2 eventos), responsável mantido, contagem zerada, ciclo ativo sem reabertura, outro motivo não reabre, outro campus e telefone diferente não reabrem | Supabase de homologação, SQL real, ROLLBACK | 🟢 |
| Regressão `adendo15_connect_fluxos.sql` (asserção de GC tornada independente de outros GCs fictícios do Homologa) | idem | 🟢 |
| Regressão `adendo15_connect_publico.sql` | idem | 🟢 |
| `tests/connect-etapa02.mjs` | Chromium com API simulada | 🟢 |
| `tests/navegador-estabilizacao.mjs` (sem o bloco de autocadastro da frente do Engenheiro 02) | Chromium com API simulada | 🟢 |

Limites: os testes de navegador usam API simulada. Não houve vistoria com perfis fictícios autenticados nem teste em iPhone real.

## 4. Pontos residuais

- **Secretaria autorizada (decisão 5).** Hoje não existe competência da Secretaria no Connect. `secretaria_do_campus` não aparece em nenhuma função do Connect. A decisão limita quem pode ver as observações, mas não define qual papel da Secretaria lê nem por qual tela. Pela regra "não ampliar competências por inferência", a leitura não foi criada. Depende de definição da Arquitetura.
- Encerramento manual com motivo "Encerrado sem resposta" também reabre no retorno, porque o motivo gravado é o mesmo (`sem_retorno`).

## 5. Reversão

`supabase/homologacao/reverter-connect-reabertura-retorno.sql` remove o gatilho e a função. Os eventos de reabertura já gravados ficam no histórico. Para a interface, reverter o commit da rc.67.
