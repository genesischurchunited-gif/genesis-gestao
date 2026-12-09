# Homologação · Arte Profética e Dança (rc.65)

Ordem: SOL-ENG01-ADORACAO-ARTE-DANCA-20261209, complemento de DIR-FECHAMENTO-ADORACAO-PRESENCA-20261207 §1 e DIR-ARQ-NAVEGACAO-EQUIPES. Ambiente: Homologa · Dados fictícios · Sem migração.

## 1. Diagnóstico (antes)

| Item | Situação encontrada |
| --- | --- |
| Catálogo | Arte Profética (10 anos) e Dança (idade nula) ativos, natureza ministério |
| Servidor: Equipes | `ministerio_equipes_contexto` e `ministerio_equipe` já eram genéricos por ministério e por liderança vigente no campus |
| Servidor: Escala | `escala_grupo` já dava grupo próprio a cada ministério fora do Worship |
| Servidor: requisitos | `servico_pendencias` já tratava idade mínima nula e autorização do responsável para menor |
| Interface | Arte e Dança apareciam só como nome sem ação; a navegação do Worship abria Equipes no primeiro ministério da lista, não no clicado |

Lacuna comprovada: somente a navegação. O servidor não foi alterado.

## 2. Mudança (interface)

| Ponto | Comportamento |
| --- | --- |
| Destinos | `arte` e `danca` mapeados para Equipes ministeriais (como o Worship) |
| Seleção | O link, o card do eixo e o botão do Mapa abrem Equipes já no ministério clicado |
| Sem atalho vazio | O link só aparece se o servidor liberar o ministério no campus que a tela usará; senão, o nome fica sem ação. Vale também para Worship Vocal e Instrumental |
| Escala do culto | Sem mudança: o servidor mostra a cada liderança só o próprio ministério |
| Fora do escopo | Audições, ensaios novos, Teatro, Intercessão, permissões novas |

## 3. Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/adoracao_arte_danca.sql`: cada liderança vê só o próprio ministério em Equipes e Escala; vínculo, função e designação cruzados recusados (42501); integrante de Arte fora de Dança e do Worship; líder de Arte do Rio sem acesso à Bahia e com acesso no Rio; Genesiano sem papel sem acesso; Dança sem idade mínima e com autorização do responsável para menor de 8 anos; Arte com idade mínima; Worship Vocal isolado | Integrado (Homologa, ROLLBACK) | 🟢 TESTE_OK |
| `navegador-estabilizacao.mjs`: Arte vira link e Dança, sem leitura, fica sem ação; o clique abre Equipes com a aba Arte ativa, sem misturar ministérios; o card do eixo também; menu ML01–ML03 preservado | Simulação (Chromium) | 🟢 |
| Equipes, Escala, Ensaios, Repertório e WhatsApp do Worship, mais 9 suítes | Simulação | 🟢 |

O teste de navegador roda numa cópia sem o bloco do autocadastro público, que já falha na base (frente do Engenheiro 02).

## 4. Roteiro para o Work

1. Entrar como liderança fictícia de Arte (Bahia) → Ministérios → Adoração & Presença → Arte Profética: abre Equipes na aba Arte.
2. Confirmar que Dança aparece sem link para essa conta.
3. Em Escala do culto, ver só Arte.
4. Repetir com liderança de Dança e com liderança do Worship Vocal.
5. Trocar para um campus sem liderança: Arte e Dança ficam sem link.

Limite: não há contas fictícias de Arte ou Dança no Homologa. A criação delas depende de autorização do Diretor, como já registrado para o Master.

## 5. Reversão

Reverter o commit da rc.65. Não há dado nem migração envolvidos.

## 6. Correção focal da revisão do Codex (rc.69)

A revisão independente da rc.65 apontou dois pontos de interface. Nenhum envolvia concessão de acesso no servidor.

| Ponto | Correção |
| --- | --- |
| Consulta de acesso indisponível deixava aparecer atalho sem confirmação | Com falha em `ministerio_equipes_contexto`, nenhum ministério com destino em Equipes vira link (menu, card do eixo e Mapa). O nome fica sem ação. Equipes ministeriais continua acessível pelo submenu de Ministérios, e a tela valida no servidor. |
| Nova aba do menu perdia o ministério | O link passa a ser `#equipes/<componente_id>`. A rota é lida na abertura, em nova aba e no voltar. A troca de aba dentro de Equipes atualiza o endereço. Ministério sem leitura no servidor cai no primeiro liberado (`equipes.js`). |

Testes: `tests/navegador-estabilizacao.mjs` (endereço com o ministério, abertura direta pelo endereço depois de outra aba, troca de aba atualiza o endereço, falha da consulta sem atalho) 🟢; `equipes-ministeriais`, `escala-ministerial`, `ensaios-worship`, `repertorio-worship` e `whatsapp-worship` 🟢. Com API simulada. Sem mudança no servidor.

Reversão: reverter o commit da rc.69.
