# Homologação · A16 Z3 · Zeladoria: inventário semestral e PDF (0.5.8-rc.43)

Ordem: DIR-DELIBERACOES-MENORES-ZELADORIA-ALERTAS-20261206, item 4 (A16 incremental). Ambiente: Homologa (`parpcubvauslnoxszdis`). Sem dados reais. Produção intocada.

Numeração: a rc.42 foi publicada em paralelo por outra sessão (Nomeações · Secretaria, 5be8d65). Esta entrega passou a rc.43 e incorpora a rc.42 sem descartar nada.

## Migração (homologação)

| Versão | Nome | md5 do comando aplicado |
| --- | --- | --- |
| `20261207175050` | `zeladoria_z3_inventario` | `cf6f10ba54f38967766f6bad1fdd5783` |

## O que entrou

| Requisito | Entrega | Situação |
| --- | --- | --- |
| A16-06 Inventário semestral | Competências de junho e dezembro (a vigente é a mais recente cujo mês já começou). Liderança inicia e encerra; integrante designado para contagem auxilia. Itens por bem e local, com Bom/Regular/Ruim; contagem pode incluir bem encontrado em outro local. Situações: não iniciado, em andamento, encerrado, em atraso. Alertas deduplicados à liderança, ao pastor responsável e ao pastor do eixo: chegada da competência, 10 e 20 dias em andamento, atraso (um por semana) e encerramento. | 🟡 — sem agendador no banco: os alertas são avaliados quando alguém abre a tela (o agendamento vem com a Central de Alertas, item 5). Pastor Geral, Gestor e Master: só consulta. |
| A16-07 Fechamento, diferenças e PDF | Encerramento preserva competência, contagens, autor, data, comparação com o sistema no início e com o inventário encerrado anterior; divergências marcadas. Encerrado não pode ser alterado. Nenhum saldo muda e nenhuma baixa é automática. PDF pela impressão do navegador com campus, competência, código, descrição, local, Bom/Regular/Ruim, total, valor, comparativos e divergência. | 🟢 |

**Decisão de engenharia para a Arquitetura confirmar:** o encerramento não ajusta os saldos do patrimônio. O texto proíbe baixa automática por divergência; ajustar o saldo para baixo teria o mesmo efeito. A liderança regulariza pelo Patrimônio (transferência ou baixa com justificativa). O PDF de patrimônio não leva 2FA: não contém dados pessoais.

## Onde clicar

| Perfil | Caminho |
| --- | --- |
| Liderança | Zeladoria → aba **Inventário** → Iniciar inventário → Contar em cada item → "Bem encontrado em outro local" → Encerrar inventário → Exportar PDF |
| Integrante designado | Início Genesiano → Zeladoria → aba Inventário → Contar |
| Supervisão | Zeladoria → aba Inventário (consulta, inventários anteriores, PDF) |

## Evidências (DEC-012)

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/zeladoria_z3_inventario.sql`: competências jun/dez; não iniciado e alerta de chegada único; início idempotente e único; fotografia de 3 itens; designado conta e não encerra; não designado barrado; local novo incluído; contagem incompleta recusada; encerramento com pendência recusado; encerramento com 2 divergências, templo sem divergência; idempotente; encerrado imutável; saldo inalterado e nenhum movimento automático; ciência com o número de divergências; supervisor consulta e não inicia; sem vínculo barrado; marcos de 10 e 20 dias únicos (Rio, 21 dias) | Integrado no Homologa, dados fictícios, desfeito ao fim | 🟢 TESTE_OK |
| `tests/zeladoria-z1.mjs` (Z1 a Z3: contar, incluir local, encerrar; consulta encerrada; PDF com relatório só na impressão; iPhone 13, 320 px, 1440 px) | Simulado | 🟢 |
| Demais suítes | Simulado/estático | 21 🟢 · 1 🔴 já conhecido (`estabilizacao-052`) |
| Atraso real (após o último dia de junho/dezembro) | Depende da data real; não simulado | ⚪ |
| PDF impresso em navegador real | Não executado | ⚪ — Work |

## Reversão

`supabase/homologacao/reverter-zeladoria-z3.sql` (mantém Z1 e Z2). Interface: voltar ao commit da rc.42 (5be8d65).

## Encaminhamentos

- **Codex:** revisão da migração, do teste e da aba Inventário.
- **Work:** vistoria com contas fictícias, incluindo o PDF impresso.
- **Arquitetura:** confirmar que o encerramento não ajusta saldos; destinatários de alerta por papel (Pastor Geral, Gestor, Master); agendamento dos alertas na Central.
- **Instrução operacional (CI08):** iniciar, contar, incluir bem em outro local, encerrar, exportar PDF.
