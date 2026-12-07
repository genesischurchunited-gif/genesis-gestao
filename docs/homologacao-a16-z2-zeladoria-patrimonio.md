# Homologação · A16 Z2 · Zeladoria: patrimônio, transferência e baixa (0.5.8-rc.41)

Ordem: DIR-DELIBERACOES-MENORES-ZELADORIA-ALERTAS-20261206, item 4 (A16 incremental). Ambiente: Homologa (`parpcubvauslnoxszdis`). Sem dados reais. Produção intocada. Sem integração com Compras.

## Migração (homologação)

| Versão | Nome | md5 do comando aplicado |
| --- | --- | --- |
| `20261207150234` | `zeladoria_z2_patrimonio` | `02d01efde1b5bc06cc7bd68e3bc3fa01` |

## O que entrou

| Requisito | Entrega | Situação |
| --- | --- | --- |
| A16-05 Identidade dos bens | Bem por tipo e quantidade; código automático estável `PAT-000001`; descrição única por campus (distinguir modelo); valor de aquisição facultativo (sem valor fictício); marca de bem novo; saldos por local (ambiente de `igrejas_espacos` ou Templo) e conservação Bom/Regular/Ruim; total. | 🟡 — entrada por aquisição/doação depende do futuro Setor de Compras; nesta etapa só cadastro de bens já existentes, com origem "legado" (proposta da engenharia prevista no A16-05, para a Arquitetura confirmar). |
| A16-08 Movimentações e baixas | Transferência interna informacional (local e/ou conservação), sem novo código nem aprovação. Baixa direta pela liderança, com justificativa obrigatória, quantidade, local, conservação, data e autor; ciência por alerta interno ao pastor responsável local e ao pastor do eixo Administração (campus ou United); registro permanente visível à supervisão. Sem baixa automática. Saldo nunca negativo, com bloqueio da linha do bem. | 🟡 — Pastor Geral sem identificação no banco; Gestor e Master têm consulta, não alerta (o destinatário por papel será consolidado na Central de Alertas, item 5). |

Fora deste incremento: inventário semestral e PDF (A16-06/07), empréstimos (A16-09 a 11), manutenção, ambientes, limpeza, atividades e painel.

## Correção no Z1 (já no ar na rc.40)

O seletor **Tipo** do formulário Movimentar não tinha valor marcado. Se a pessoa não escolhesse, o servidor recusava ("Movimento inválido"). Agora vem marcado **Entrada**. O mesmo cuidado foi aplicado aos seletores novos de origem e conservação. O teste de navegador passou a conferir o padrão.

## Onde clicar

| Perfil | Caminho |
| --- | --- |
| Liderança | Modo Gestão → eixo Administração → **Zeladoria** → aba **Patrimônio** → Cadastrar bem existente; em cada bem: Transferir, Baixar, Editar, Histórico |
| Supervisão | Mesmo caminho, somente consulta, histórico e baixas registradas |

## Evidências (DEC-012)

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/zeladoria_z2_patrimonio.sql`: Modo Genesiano sem gestão; cadastro com quantidades por local e Templo, idempotente; código PAT; descrição duplicada, ambiente de outro campus, total zero, valor negativo e conservação inválida recusados; edição de valor e bem novo; transferência idempotente; acima do saldo, origem igual destino e destino de outro campus recusados; baixa sem justificativa e acima do saldo recusadas; baixa idempotente com ciência única ao pastor responsável; histórico com 4 movimentos; supervisor lê e não baixa; sem vínculo barrado; líder do Rio barrado; anônimo e tabela fechados | Integrado no Homologa, dados fictícios, desfeito ao fim | 🟢 TESTE_OK |
| `tests/zeladoria-z1.mjs` (agora Z1 e Z2: transferir, baixar, cadastrar, supervisão só consulta; iPhone 13, 320 px, 1440 px; sem overflow) | Simulado | 🟢 |
| Demais suítes | Simulado/estático | 21 🟢 · 1 🔴 já conhecido (`estabilizacao-052`) |
| Concorrência real de duas baixas simultâneas | Bloqueio `FOR UPDATE` no bem; não exercitado com duas sessões | ⚪ |
| Fluxo na URL oficial com contas fictícias | Não executado nesta sessão | ⚪ — Work |

Observação: o teste usa a sequência do código; números consumidos em transações desfeitas não voltam (lacunas no `PAT-` são esperadas e não afetam a estabilidade do código).

## Reversão

`supabase/homologacao/reverter-zeladoria-z2.sql` (mantém o Z1). Interface: voltar ao commit da rc.40.

## Encaminhamentos

- **Codex:** revisão da migração, do teste integrado e da aba Patrimônio em `public/zeladoria.js`.
- **Work:** vistoria com conta fictícia de liderança (cadastrar, transferir, baixar) e de pastor responsável (ciência e consulta).
- **Arquitetura:** confirmar o cadastro de bens existentes com origem "legado" pela liderança enquanto Compras não existe; destinatários da ciência de baixa (Pastor Geral, Gestor, Master).
- **Instrução operacional (CI08):** cadastrar bem existente, transferir, baixar, consultar histórico.
