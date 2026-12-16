# Homologação · Intercessão V01

Pacote ARQ-TEATRO-INTERCESSAO-PACOTES-V01-20261209 (especificação I01–I19), aceite visual DIR-ACEITE-VISUAL-TEATRO-INTERCESSAO-V01-20261209 e ordem da fila na Central (1ef2b2b): "Deixa a entrada pública de Intercessão fechada até a validação de privacidade". Versão 0.5.8-rc.80 · Homologa (`homologacao-adendo-15`) · Supabase de homologação · dados fictícios · R$ 0. Sem produção.

## 1. O que entra

| Item | Regra implementada |
| --- | --- |
| Entrada | Só autenticada (Modo Genesiano e Modo Gestão). Atalho **Pedido de oração** no Início Genesiano e item **Intercessão** no menu; no Modo Gestão, o ministério Intercessão abre a mesma área. **Entrada pública fechada:** nenhuma RPC para `anon`, nenhum link público. |
| Envio | `intercessao_enviar`: Pedido de oração ou Gratidão/testemunho; identificado (próprio nome) ou anônimo. Categoria do catálogo obrigatória só no pedido; relato de 3 a 2000 caracteres. Recusa `nome`, `nome_externo` e `pessoa_id` (sem cadastro por terceiros). Idempotente por operação; limite de 10 envios por usuário e dia. |
| Privacidade do anônimo | O pedido anônimo não guarda autor nem evento de auditoria ligado a ele. A idempotência fica no próprio pedido (`envio_op`, `envio_hash`). O limite diário usa `intercessao_envios_dia` (usuário, dia, quantidade), sem ligação com o pedido, guardado por 2 dias. |
| Caixa de oração | `intercessao_caixa`: intercessor com vínculo ativo no ministério do campus, ou liderança vigente. Mostra categoria, texto e ciclo, **sem autor**. Testemunho não entra. |
| Registro | `intercessao_registrar`: "Orei por este pedido". Um registro por pessoa e ciclo (repetição não duplica); retira o pedido só da caixa dessa pessoa. Recusado em pedido arquivado. |
| Ciclo de 15 dias | Arquivamento calculado no servidor (`ciclo_inicio + 15 dias`), sem agendador. `intercessao_reativar`: só liderança, só pedido arquivado; abre novo ciclo de 15 dias e preserva o histórico. |
| Painel da liderança | `intercessao_painel` (Modo Gestão + liderança vigente da Intercessão no campus): recebidos, com e sem registro, percentual, por categoria e período; participação individual em ordem alfabética, sem ranking; testemunhos à parte dos indicadores; histórico sem autor; escalas da Intercessão nos próximos 30 dias. |
| Extrato | `intercessao_extrato`: só liderança. Texto de 10 a 600 caracteres escrito pela liderança; recusa @, sequência de dígitos de telefone, links e qualquer parte do nome do autor com 3 letras ou mais (sem acento). Saída: "Pedido de oração · {categoria}", o texto e o aviso literal. Cópia manual; sem envio pela plataforma. |
| Encorajamento | `intercessao_encorajar`: só liderança, só pedido identificado. Mensagem e versículo. Unidirecional, sem chat. |
| Área pessoal | `intercessao_meus_pedidos`: só os próprios pedidos identificados; registros como data e hora, sem nomes; encorajamentos com marca de novo. `intercessao_marcar_lidos` limpa a marca. |
| Administração | Admin e Master não recebem acesso ao conteúdo por competência administrativa. |
| Segurança | Tabelas novas em `genesis_private`, com RLS e sem privilégio direto. RPCs só para `authenticated`; `anon` revogado. Auditoria e idempotência nas escritas identificadas. |

Migração `supabase/migrations/20261216120000_intercessao_v01.sql`. Reversão `supabase/homologacao/reverter-intercessao-v01.sql` (para se houver pedido, registro ou encorajamento).

## 2. Matriz I01–I19

| ID | Critério | Situação | Evidência |
| --- | --- | --- | --- |
| I01 | Duas entradas e tipos | 🟡 | Entrada autenticada e os dois tipos 🟢 (`intercessao_v01.sql`; Chromium). Entrada pública **fechada por ordem** até a validação de privacidade. |
| I02 | Identificação opcional, três modalidades | 🟡 | Identificado e anônimo 🟢. Externo com nome depende da entrada pública (fechada). |
| I03 | Categoria só no pedido; relato obrigatório | 🟢 | `intercessao_v01.sql`; Chromium (categoria some em Gratidão) |
| I04 | Confirmação após sucesso; erro tratado | 🟢 | Chromium (mensagem acolhedora, sem afirmar oração feita); erro do servidor aparece no aviso |
| I05 | Testemunho separado e restrito | 🟢 | `intercessao_v01.sql`; Chromium (fora da caixa e dos indicadores; só aba Testemunhos da liderança) |
| I06 | Sem cadastro por terceiros | 🟢 | `intercessao_v01.sql` (recusa `nome`, `nome_externo`, `pessoa_id`) |
| I07 | Caixa por campus e intercessor ativo; negativa fora | 🟢 | `intercessao_v01.sql` (outro campus e sem papel: 42501) |
| I08 | Registro individual com autoria e hora; outros preservados | 🟢 | `intercessao_v01.sql`; Chromium (sai só da caixa de quem registrou) |
| I09 | Repetição e concorrência sem duplicar | 🟢 | `intercessao_v01.sql` (envio e registro repetidos; operação reutilizada com outro conteúdo recusada) |
| I10 | Arquivar em 15 dias sem perder histórico | 🟢 | `intercessao_v01.sql` (ciclo retroagido; some da caixa; histórico mantido) |
| I11 | Reativar novo ciclo só liderança | 🟢 | `intercessao_v01.sql` |
| I12 | Indicadores coerentes por período e categoria, sem ranking | 🟢 | `intercessao_v01.sql`; Chromium (2 recebidos, 1 com registro, 50%) |
| I13 | Extrato só liderança, aviso literal, anonimizado, sem envio | 🟢 | `intercessao_v01.sql`; Chromium (texto com nome do autor recusado; aviso literal no fim) |
| I14 | Titular vê só os próprios registros | 🟢 | `intercessao_v01.sql`; Chromium |
| I15 | Encorajamento e notificação unidirecional | 🟢 | `intercessao_v01.sql`; Chromium ("Meus pedidos (1)", marca de novo) |
| I16 | Anônimo e externo sem acompanhamento por nome | 🟢 | `intercessao_v01.sql`; Chromium (anônimo fora de Meus pedidos, sem autor e sem auditoria ligada) |
| I17 | Escalas e Agenda/reserva existentes | 🟡 | O painel lê as designações da Intercessão em `escala_designacoes` (próximos 30 dias). O grupo de escala da Intercessão no módulo Escalas ainda não está habilitado: depende de alinhamento com a frente de Escalas. Momentos de oração usam a Agenda existente. |
| I18 | Privacidade, abuso, isolamento e auditoria | 🟡 | Isolamento, limite diário, auditoria só do identificado e privilégios 🟢 (`intercessao_v01.sql`). Abuso da entrada pública: não se aplica enquanto fechada. Controles jurídicos de dado sensível antes de uso real: pendentes. |
| I19 | Responsividade, CI08, regressão, reversão | 🟡 | Chromium 390 e 1280 px sem rolagem horizontal 🟢; regressões 🟢; reversão 🟢 no isolado. Safari físico ⚪ e CI08 humano ⚪ (Work). |

## 3. Testes (ambiente isolado, réplica com base 0.4.1 + catálogo + migrações ≥ 20261201)

| Teste | Resultado |
| --- | --- |
| `supabase/tests/intercessao_v01.sql` (8 usuários fictícios, rollback por exceção) | 🟢 TESTE_OK |
| Suíte SQL completa com e sem a migração (réplica nova) | 🟢 sem regressão; única diferença é o novo teste. Falhas anteriores iguais nos dois lados. |
| Reversão: aplicar → reverter → catálogo idêntico (713 itens) → reaplicar → teste | 🟢; reversão recusada com pedido existente 🟢 |
| `tests/isolado/intercessao-v01-ui.mjs` (Chromium, Supabase Auth real, app real) | 🟢 23/23 |
| `tests/navegador-estabilizacao.mjs` (cópia sem o bloco do autocadastro do 02) | 🟢 |
| `tests/teatro-v01.mjs`, `equipes-ministeriais.mjs`, `escala-ministerial.mjs`, `atualizacao-versao.mjs`, `sem-null-dom.mjs` | 🟢 |
| Migração no Supabase de homologação | ⚪ a ferramenta do Supabase desta sessão recusa a operação; execução pelo Diretor ou após a permissão voltar |

## 4. Limites

- Entrada pública e modalidade externa fechadas até a validação de privacidade.
- O painel da liderança exige Modo Gestão; no Modo Genesiano a pessoa vê Enviar, Meus pedidos e, se intercessora, a Caixa.
- Escalas da Intercessão: leitura pronta; habilitação do grupo de escala pendente (I17).
- Sem notificação externa (e-mail, WhatsApp, push). O encorajamento aparece na própria área.
- Safari físico e CI08 humano ficam com o Work.
