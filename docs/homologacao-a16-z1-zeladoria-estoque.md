# Homologação · A16 Z1 · Zeladoria: estoque, conferência mensal e extrato de compra (0.5.8-rc.40)

Ordem: DIR-DELIBERACOES-MENORES-ZELADORIA-ALERTAS-20261206, item 4 (A16 Zeladoria no Homologa, incremental, a partir do pacote canônico). Ambiente: Homologa (`parpcubvauslnoxszdis`). Sem dados reais. Produção intocada. Sem integração com Compras ou Tesouraria.

## Migrações (homologação)

| Versão | Nome | md5 do comando aplicado |
| --- | --- | --- |
| `20261207134321` | `zeladoria_z1_estoque` | `4d3d243b36aa54981e7b70d24b0b0367` |
| `20261207144300` | `zeladoria_z1_designado_idempotencia` | `cb11ac558dbc29583273484dcf6e7f28` |

A segunda corrige dois pontos achados antes do teste: (1) o integrante designado não é elegível ao Modo Gestão, então a designação passa a ser verificada com a sessão válida, sem exigir Modo Gestão (a gestão continua exigindo); (2) configuração do dia e designação passam a registrar o identificador na auditoria, para que a repetição da mesma operação não grave de novo.

## O que entrou

| Requisito | Entrega | Situação |
| --- | --- | --- |
| A16-02 Estoque de consumo | Cadastro de material (nome único por campus, descrição, unidade, mínimo); entrada, saída e ajuste com motivo; saldo nunca negativo; histórico com responsável; alerta interno à Liderança Principal e Compartilhada, uma vez por episódio. | 🟡 — falta o alerta e a consulta do **obreiro** (sem identificação no banco; dependência da Arquitetura). |
| A16-03 Conferência mensal | Dia configurável de 1 a 31 (meses curtos usam o último dia válido, no fuso do campus); fotografia do saldo ao iniciar; contagem por item; divergência aplicada ao saldo atual na conclusão, preservando movimentos feitos durante a contagem; registro por competência; pendência visível até a conclusão. | 🟡 — o aviso de pendência aparece na tela da liderança; o alerta interno agendado no dia entra com a Central de Alertas (item 5). |
| A16-04 Extrato de necessidade | Na conclusão: material, unidade, saldo, mínimo, quanto repor e campus; texto para copiar ou abrir no WhatsApp, com a ressalva "não é autorização de despesa". Nenhum envio automático. | 🟢 |
| Perfis (A16 §perfis) | Liderança gere no Modo Gestão. Integrante designado só conta, na área pessoal. Supervisão (Gestor/Master do campus, pastor responsável local, pastor do eixo Administração) só consulta. Outro campus não alcança. | 🟢 |

Fora deste incremento: patrimônio e inventário semestral, empréstimos e termo, manutenção, ambientes, limpeza, atividades, painel geral. Obreiro bloqueado até haver identificação.

## Onde clicar

| Perfil | Caminho |
| --- | --- |
| Liderança da Zeladoria | Modo Gestão → Ministérios → eixo Administração → **Zeladoria** → abas Estoque, Conferência, Contagem |
| Integrante designado | Modo Genesiano → Início → atalho **Zeladoria** → Conferência → digitar a contagem → Salvar |
| Supervisão | Modo Gestão → eixo Administração → **Zeladoria** (somente consulta e histórico) |

## Evidências (DEC-012)

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/zeladoria_z1_estoque.sql`: Modo Genesiano sem gestão; principal e compartilhada; cadastro idempotente; nome duplicado e mínimo negativo recusados; saldo negativo, ajuste sem motivo e saída zero recusados; alerta 2 líderes e novo episódio; histórico; desativação só com saldo zero; dia 31 e dia 32; designação só de integrante, idempotente; início único; designado conta e não movimenta nem conclui; não designado, sem vínculo, supervisor e líder do Rio barrados nas escritas; conclusão incompleta recusada; divergência aplicada sobre movimento intermediário; extrato; conclusão idempotente; anônimo e tabela fechados | Integrado no Homologa, dados fictícios, desfeito ao fim | 🟢 TESTE_OK |
| `tests/zeladoria-z1.mjs` (liderança, designado, supervisão, sem perfil; iPhone 13, 320 px, 1440 px; sem overflow; sem rede externa) | Simulado (RPCs simulados) | 🟢 |
| Demais suítes do repositório | Simulado/estático | 21 🟢 · 1 🔴 já conhecido (`estabilizacao-052`, mesma falha anterior) |
| Mês curto real (fevereiro) | Fórmula conferida no teste com o mês corrente (dezembro) | ⚪ — repetir em fevereiro ou com relógio simulado |
| Fluxo na URL oficial com contas fictícias | Não executado nesta sessão | ⚪ — Work |

## Reversão

`supabase/homologacao/reverter-zeladoria-z1.sql` (transação; remove funções, tabelas, alertas do tipo novo, restaura a restrição de tipos e retira as duas versões do histórico). Interface: voltar ao commit da rc.39.

## Encaminhamentos

- **Codex:** revisão das duas migrações, do teste integrado e do módulo `public/zeladoria.js`.
- **Work:** vistoria na URL oficial com contas fictícias de liderança, integrante designado e pastor responsável.
- **Arquitetura:** identificação do obreiro (alerta e consulta do A16-02); confirmar se o integrante designado deve ver o saldo do sistema durante a contagem (hoje vê; contagem cega exigiria regra).
- **Instrução operacional (DIR-CENTRAL-INSTRUCOES-HUMANAS, CI08):** novas ações humanas — cadastrar material, movimentar, definir dia, iniciar/contar/concluir conferência, designar contagem, encaminhar extrato. Os textos entram na Central de Instruções quando ela existir.
