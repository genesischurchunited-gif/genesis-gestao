# Homologação · Adendo 15 · Complemento 01 · 0.5.8-rc.5

Cadastro Base, pendências, redes, canais de WhatsApp, contribuições por campus, auditoria e alertas, login, carregamento, início Genesiano e Agenda Pública.

Ambiente: Supabase de homologação `parpcubvauslnoxszdis`. Produção (`qhofpjdqbirwbpdiffnk`) **não alterada**. Requisitos: A15-C01-R001 a R011; decisões ARQ-01 a ARQ-08.

## Migrações (homologação)

| Versão | Conteúdo | MD5 (statements = arquivo) |
| --- | --- | --- |
| `20261205004456_a15c01_cadastro_base` | Tabelas `campus_responsaveis`, `campus_dados`, `campus_redes`, `campus_canais`, `campus_contribuicoes`, `campus_contribuicoes_historico`, `alertas_internos`; RPCs `cadastro_*`, `alertas_meus`, `alerta_marcar_lido`, `campus_publico` (anon), `contribuicoes_campus`; `connect_publico_config` lê o Instagram do Cadastro Base | `d24c5c2f500a7e5a88b341bfa2462ecd` |
| `20261205004942_a15c01_redes_url` | Correção: verificação de URL com repetição de regex inválida (> 255) trocada por `char_length`; recópia idempotente do Instagram do Connect | `7897dea53cbd00d8fb44381fe2e59e3a` |
| `20261205005222_a15c01_alerta_titulo` | Correção de precedência `\|\|` / `->>` no título do alerta | `9cc18e2e9c04b21bede97c87a1994d31` |
| `20261205005839_a15c01_connect_canais` | `base_instagram(campus)`; `connect_modelos` devolve Instagram do Cadastro Base (fallback Connect) e canais ativos de finalidade Connect | `2ee09d238073521342842cb9c179059b` |
| `20261205010605_a15c01_redes_campus` | `campus_redes_ativas(campus)` para usuário autenticado ativo | `34661a7fc82dd03a0101ff2ec109a36c` |

Conferência: `md5(array_to_string(statements,E'\n'))` em `supabase_migrations.schema_migrations` = `md5sum` do arquivo.

### Atenção para a promoção a produção

A migração `20261205004456` contém a verificação de URL com repetição `{4,300}`, que o Postgres recusa ao validar linhas. A cópia do Instagram de `connect_publico` falharia em produção se houver valor preenchido. **Na promoção, consolidar `004456` + `004942` em uma única migração**, com a verificação corrigida, antes da cópia de dados. Não reaplicar as versões de homologação em produção.

## Testes executados

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/a15c01_cadastro_base.sql` | SQL, transação + ROLLBACK, dados fictícios, 2 campi, 7 perfis (admin Bahia, Comunicação líder, Tesouraria, pastor responsável, genesiano, admin Rio, Comunicação integrante) | Aprovado. Revelou os dois defeitos corrigidos em `004942` e `005222`. Resíduo: 0 linhas. |
| `supabase/tests/a15c01_redes_campus.sql` | SQL, ROLLBACK | Aprovado: só redes ativas; sem acesso anon; conta sem usuário ativo recebe vazio |
| `supabase/tests/adendo15_connect_publico.sql` | Regressão SQL, ROLLBACK | Aprovado, incluindo fallback do Instagram do Connect |
| `supabase/tests/adendo14_agenda_e_comunicacao.sql` | Regressão SQL, ROLLBACK | Aprovado: `agenda_publica` só com atividades públicas (R010-T02) |
| `tests/navegador-estabilizacao.mjs` | Chromium, 320/390/1440 px, **API simulada** | Aprovado (Cadastro Base, pendências clicáveis, olho da senha, etapas de carregamento, início Genesiano, navegação inferior, Agenda Pública mensal) |
| `tests/login-toque.mjs` | Playwright, emulação iPhone 13 (Chromium) | Aprovado: toque alterna, traço visível, valor e foco preservados, 16 px, alvo 44 px, sem envio |
| `tests/connect-etapa02.mjs` | Playwright | Aprovado (regressão) |
| Advisors de segurança | Supabase | Somente padrões intencionais. Funções executáveis por `anon`: `agenda_publica`, `campus_publico`, `config_autocadastro`, `connect_publico_config`, `connect_publico_enviar` (todas públicas por decisão) |

## Limitações (não marcadas como concluídas)

| Item | Situação |
| --- | --- |
| Safari iOS real (R007-T01) | Não testado: contêiner sem WebKit e sem aparelho |
| Preenchimento automático, teclado e recuperação (R007-T02) | Não testado em aparelho |
| Testes de navegador | Usam API simulada; a regra de servidor é comprovada pelos testes SQL |
| Prévia Cloudflare | Não acessível a partir do contêiner |
| Produção | Nada aplicado; todas as linhas de produção permanecem "Não verificado" |

## Pendências institucionais (sem bloqueio)

- Classificação das pendências: obrigatório só onde há regra aprovada (Instagram, cultos, pastor responsável); demais itens complementares. Validar.
- Aviso de privacidade e regra de menores do cadastro público: pendentes. Cadastro público **não** ativado em produção.
- O protótipo Cadastro Base é proposta visual: nenhuma obrigatoriedade ou privilégio adicional foi criado a partir dele.

## Reversão

1. Interface: reverter `2de76ca` e `c6b7d52` (assets voltam à rc.4; login, carregamento, início e Agenda Pública anteriores; Cadastro Base sai da navegação).
2. Banco (homologação): migração corretiva que revoga de `authenticated`/`anon` as RPCs `cadastro_*`, `alertas_meus`, `alerta_marcar_lido`, `campus_publico`, `contribuicoes_campus`, `campus_redes_ativas` e recria `connect_publico_config` e `connect_modelos` nas versões anteriores (`20261204231851` e rc.4). Tabelas e histórico permanecem para auditoria; remoção física só com decisão expressa.
