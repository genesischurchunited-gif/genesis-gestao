# Homologação · Adendo 15 · 0.5.8-rc.4 (Etapa 03 · Equipe Pastoral, Sala Pastoral, Café e cuidado pastoral)

Ambiente: Supabase de homologação `parpcubvauslnoxszdis`; prévias `*.genesis-gestao.pages.dev`. Produção não alterada.

## Auditoria do esquema (A15-22)

| Achado | Decisão técnica |
| --- | --- |
| Não há cadastro de pastor/presbítero por campus (só `gc_supervisoes.pastor`). | Nova tabela `pastoral_equipe` com papéis `responsavel`, `participante`, `pastor` e `presbitero`, histórico por `fim_em`. |
| Agenda já tem atividades únicas e o tipo institucional `evento` em todos os campi. | O Café cria uma `agenda_atividades` única com esse tipo. Data e horário vivem só na Agenda. Nenhum tipo novo criado. |
| Identidade e histórico do acolhido já estão em `connect_contatos`/`connect_historico`. | Convites e Trilha usam o mesmo contato e gravam eventos `cafe` e `trilha` no histórico. |
| `eventos_auditoria` guarda só o hash do comando. | O texto confidencial do cuidado pastoral nunca entra na auditoria. |

## Entregas

| Requisito | Implementação | Arquivos |
| --- | --- | --- |
| A15-10 | Equipe por campus, designada pelo administrador do campus (nunca a si mesmo; exige vínculo genesiano). Pastor, presbítero e equipe acolhem na Sala Pastoral com a ferramenta do Connect, sem acesso ao Connect. Fila de interessados só para responsáveis (e administrador), com quem acolheu, origem, responsável do Connect, Café e Trilha. | `20261205002705`, `public/pastoral.js`, `public/app.js` |
| A15-05 | Interesse em integrar gera pendência na fila da equipe, independentemente de quem acolheu. | idem |
| A15-06 | Pastor/presbítero registra contato sem acessar os registros do Connect. | `connect_acolher` recriada |
| A15-11 | Café na Agenda; convites em lote; confirmação; presença só após o início; ausência registrada sem bloqueio; cancelamento cancela a atividade. Encaminhamento à Trilha independente do Café. | `pastoral_cafe_*`, `pastoral_convidar`, `pastoral_convite`, `pastoral_trilha` |
| A15-08 | Cuidado pastoral: solicitado pela liderança do Connect, pelo integrante responsável pelo contato ou pela equipe; lido só por responsáveis e pelo atendente designado; anotações, encerramento e reabertura com versão (40001). O Connect mostra só o formulário de envio. | `pastoral_cuidado_*`, `public/connect.js` |

## Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/adendo15_equipe_pastoral.sql` | SQL em homologação, transação + ROLLBACK, dados fictícios, dois campi, seis perfis | 1ª execução revelou defeito de NULL (integrante encaminhava contato sem responsável), corrigido em `20261205002916`; 2ª execução aprovada. Resíduo: 0 linhas. |
| `supabase/tests/adendo15_connect_fluxos.sql` | Regressão SQL do Connect | Aprovado após a recriação de `connect_acolher` |
| `tests/navegador-estabilizacao.mjs` | Chromium, 320/390/1440 px | Aprovado, incluindo cuidado pelo Connect, fila, convite, Trilha, Sala Pastoral, Café e cuidado restrito; sem rolagem horizontal |
| `tests/connect-etapa02.mjs` | Playwright, formulário público | Aprovado (regressão) |
| Avisos de segurança do Supabase | Advisors | Somente padrões intencionais já registrados (RLS sem política direta, RPCs `security definer`) e proteção de senhas vazadas do Auth |

## Pendências institucionais (sem bloqueio)

- Quem concede e revoga designações pastorais: implementado com o administrador do campus, a validar (A15 §11).
- Quem lê o cuidado pastoral: implementado como responsáveis da equipe e atendente designado; administrador do campus e Connect não leem. Validar.
- Safari/iPhone real: não executado.

## Reversão

1. Interface: reverter `1afd674` (assets voltam à rc.3; o módulo some da navegação).
2. Banco: migração corretiva que revoga as RPCs `pastoral_*` de `authenticated` e restaura `connect_acolher` anterior (`20261204202802`). Não apagar tabelas nem dados; atividades de Café permanecem na Agenda.
