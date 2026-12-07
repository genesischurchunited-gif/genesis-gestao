# Homologação · A16 Z4 · Zeladoria: empréstimos, termo e devoluções, com alinhamento do Master (0.5.8-rc.46)

Ordens: DIR-DELIBERACOES-MENORES-ZELADORIA-ALERTAS-20261206 item 4 (A16 incremental), DIR-A16-Z2-MASTER-LEGADO-CIENCIA-20261207 e DIR-A16-Z3-INVENTARIO-ALINHAMENTO-20261207. Ambiente: Homologa (`parpcubvauslnoxszdis`). Sem dados reais. Produção intocada.

## Migrações (homologação)

| Versão | Nome | md5 do comando aplicado |
| --- | --- | --- |
| `20261207181257` | `zeladoria_master_alertas` | `ab0149fe8aff13371b4289fb34dac8b8` |
| `20261207182252` | `zeladoria_z4_emprestimos` | `b22c642fc43d9b3206eee1dd8b4763e9` |
| `20261207182521` | `zeladoria_z4_devolver_correcao` | `03de316c10b49f238020aa9b2dd4c80a` |
| `20261207182800` | `zeladoria_z4_contexto_entrega` | `256d3ec86a7a5f1aa6ddb2bc64196185` |

A `20261207182521` corrige uma referência ambígua na devolução, encontrada pelo teste integrado antes de qualquer uso.

## Alinhamento Master e destinatários (Z1 a Z3)

| Item | Entrega | Situação |
| --- | --- | --- |
| Master com competência operacional integral | Master (`united_gestao`, escopo global, Modo Gestão) opera estoque, conferência, designações, patrimônio (cadastro legado, edição, transferência, baixa), inventário (iniciar, contar, encerrar) e empréstimos em qualquer campus ativo. No Modo Genesiano não opera. | 🟢 |
| Gestor preservado | Gestor (`admin_campus`) consulta no próprio campus, sem operar; fora do campus não vê. | 🟢 |
| Cadastro legado | Origem `legado`, valor facultativo, código `PAT-` único; sem aquisição ou doação simuladas. | 🟢 (já vigente desde o Z2; agora também pelo Master) |
| Ciência de baixa (A16-08) e de inventário (A16-06/07) | Pastor responsável local, pastor do eixo Administração (campus ou United), Gestor do campus e Master; o inventário inclui a liderança da Zeladoria. Um alerta por evento e pessoa. | 🟡 — Pastor Geral não existe no banco (dependência registrada). Não há Master de escopo local: só o global. Contas sem pessoa vinculada não recebem alerta interno. |
| Agendamento dos alertas | Continua avaliado ao abrir a tela. | 🟡 — vem com a Central de Alertas (item 5). Nenhum agendador paralelo foi criado. |

## Empréstimos (Z4)

| Requisito | Entrega | Situação |
| --- | --- | --- |
| A16-09 Registro, destino e responsabilidade | Destino Ministério, GC (do campus) ou Externo (descrição obrigatória; sem seleção de ministério). Genesiano responsável buscado no Cadastro Único do campus. Finalidade, data, bens por local e conservação, previsão ou prazo indeterminado. Registra: liderança, Master ou integrante designado para "entrega". A quantidade emprestada fica indisponível para novo empréstimo, transferência ou baixa, com bloqueio da linha do bem; o patrimônio total não muda. | 🟢 |
| A16-10 Condição do bem e termo | Condição Bom/Regular/Ruim por grupo, com observação de danos. Termo com o texto aprovado, gravado por versão e imutável (gatilho bloqueia alteração e exclusão). Aviso interno ao responsável. Em qualquer página, termo pendente bloqueia a navegação até aceite ou contestação. Só o próprio responsável aceita. Contestação exige motivo, não é aceite, libera a navegação e avisa a liderança. A liderança ou o Master corrige o responsável com novo termo; o anterior fica no histórico. Botão "Sair da conta" na tela do termo. | 🟡 — o bloqueio de navegação é feito no aplicativo em toda renderização (mudar de rota não o contorna). O aceite é validado no servidor. As demais funções do servidor não exigem o aceite: chamada direta por fora do aplicativo não é bloqueada (exigiria refatoração transversal). |
| A16-11 Devoluções e alertas | Devolução total ou parcial por item, com quantidade, conferente, condição e observação; nunca acima do pendente. Conservação diferente na volta gera transferência informacional no patrimônio. Encerra só com devolução total; sem baixa automática. Prazo vencido com saldo: alerta único ao responsável e à liderança; prazo indeterminado não atrasa. Lembrete cordial com o texto aprovado, para copiar e enviar manualmente. | 🟢 · agendamento do alerta 🟡 (Central de Alertas) |
| Consulta pessoal | Início Genesiano mostra "Meus empréstimos" quando houver empréstimo em aberto sob a própria responsabilidade. | 🟢 |

**Pontos para a Arquitetura confirmar:**

1. Regularização formal sem devolução total (perda ou extravio apurados) ainda não tem regra aprovada. O empréstimo fica em aberto até lá.
2. O inventário compara com o saldo do sistema, que inclui bens emprestados. Um bem fora do campus aparece como divergência na contagem física.
3. O integrante designado para entrega vê a lista de estoque (como o designado para contagem).

## Onde clicar

| Perfil | Caminho |
| --- | --- |
| Liderança ou Master | Zeladoria → aba **Empréstimos** → Novo empréstimo: 1. buscar e selecionar o Genesiano; 2. incluir cada grupo de bens; 3. escolher Ministério, GC ou Externo, finalidade, data e previsão → Registrar empréstimo e gerar termo |
| Liderança | Zeladoria → aba **Designações** → Designar entrega (ou contagem) |
| Liderança ou designado | Empréstimos → Detalhes → Registrar devolução; Lembrete (quando vencido) → Copiar texto |
| Liderança ou Master | Empréstimos → Detalhes → Corrigir responsável (termo não aceito) |
| Responsável | Ao entrar no sistema: Li e aceito o termo, ou Não reconheço este empréstimo (com motivo), ou Sair da conta |
| Genesiano | Início → Meus empréstimos |
| Supervisão e Gestor | Zeladoria → Empréstimos (consulta) |

## Evidências (DEC-012)

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/zeladoria_master_alertas.sql`: Master opera Z1, Z2 e Z3 em outro campus; cadastro legado sem valor; baixa justificada e idempotente; Master no Modo Genesiano barrado; Gestor só consulta e fora do campus nada vê; ciência a Master, Gestor e pastor sem duplicidade; Gestor de outro campus fora | Integrado no Homologa, dados fictícios, desfeito ao fim | 🟢 TESTE_OK |
| `supabase/tests/zeladoria_z4_emprestimos.sql`: responsável de outro campus e externo sem destinatário recusados; registro idempotente; duplo comprometimento recusado; designado registra; não designado barrado; transferência e baixa respeitam o emprestado; texto aprovado; liderança não aceita por terceiro; aceite único; contestação exige motivo e libera; integrante não corrige; correção gera v2 e o novo responsável aceita; termo aceito não troca de responsável; supervisão consulta e não devolve; alerta de atraso único; indeterminado não atrasa; avisos de termo e de contestação; termo imutável e permanente; devolução parcial com nova condição, acima do pendente recusada, total encerra; patrimônio preservado; transferência informacional; sem baixa | Integrado no Homologa, dados fictícios, desfeito ao fim | 🟢 TESTE_OK |
| Regressão `zeladoria_z1_estoque.sql`, `zeladoria_z2_patrimonio.sql` (duas vezes, após cada mudança na retirada de saldo) e `zeladoria_z3_inventario.sql` | Integrado | 🟢 |
| Reexecução de `zeladoria_z4_emprestimos.sql` após a migração `20261207191914` de outra sessão (gatilhos de revogação em vínculos, lideranças e situação) | Integrado | 🟢 TESTE_OK |
| `tests/zeladoria-z1.mjs` (Z1 a Z4: designações, empréstimo completo, lembrete, devolução, perfil de entrega, tela do termo com aceite, contestação e saída; iPhone 13, 320 px, 1440 px) | Simulado | 🟢 |
| Demais suítes | Simulado/estático | 21 🟢 · 1 🔴 já conhecido (`estabilizacao-052`) |
| Concorrência real de duas sessões (duas baixas ou dois empréstimos ao mesmo tempo) | Não executado; há bloqueio de linha e trava de operação no servidor | ⚪ |
| Bloqueio pelo termo com conta fictícia real no Homologa | Não executado | ⚪ — Work |
| Atraso real de inventário e PDF impresso (Z3) | Não executado | ⚪ |

## Reversão

- Z4: `supabase/homologacao/reverter-zeladoria-z4.sql` (mantém Z1 a Z3).
- Alinhamento: `supabase/homologacao/reverter-zeladoria-master-alertas.sql`.
- Interface: voltar ao estado da rc.45 (`8f23db6`), que já contém a rc.43 e a rc.44.

## Encaminhamentos

- **Codex:** revisão das quatro migrações, dos dois testes novos, da aba Empréstimos e do bloqueio pelo termo em `app.js`.
- **Work:** vistoria com contas fictícias: registrar, aceitar, contestar, corrigir, devolver; Master e Gestor.
- **Arquitetura:** os três pontos acima; Pastor Geral e Master local no modelo; bloqueio do termo no servidor.
- **Instruções operacionais (CI08):** designar entrega; registrar empréstimo; aceitar ou contestar termo; corrigir responsável; registrar devolução; copiar lembrete; consultar Meus empréstimos; Master operando a Zeladoria.
