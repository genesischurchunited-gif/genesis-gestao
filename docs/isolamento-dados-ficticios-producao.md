# Isolamento de dados fictícios na promoção (DIR-ISOLAMENTO-DADOS-FICTICIOS-PRODUCAO-20261207)

Regra do Diretor: **migram as funcionalidades, não os dados fictícios usados nos testes.**
A ordem libera preparação e verificação. Ela não libera exclusão de dados, alteração de produção nem publicação.
Ambiente lido: Homologa (`parpcubvauslnoxszdis`), só com contagens agregadas. Produção não foi lida nem alterada: a ferramenta recusou a leitura dos metadados de migração de produção, e a recusa foi respeitada.

## 1. Como a promoção funciona hoje

| Canal | O que leva para produção | Risco de dado fictício |
| --- | --- | --- |
| Migrações versionadas (`supabase/migrations/`) | Esquema, funções, catálogos e ajustes de dados existentes | **Sim, em 2 arquivos** (§3) |
| Pacotes de versão (`supabase/releases/<versão>/`) | Mesmo conteúdo, consolidado por versão (0.5.0, 0.5.1, 0.5.3) | Não: verificados, sem registro fictício |
| Roteiros `supabase/homologacao/` | Nada: só no Homologa | Sim, se alguém os executar em produção |
| Cloudflare Pages (`public/`) | Interface | Não: nenhum e-mail, nome ou conta fictícia no diretório publicado |
| Automações (GitHub Actions, seeds) | Não existem no repositório | — |
| Cópia de banco Homologa → produção | Proibida; nenhum procedimento a prevê | — |

## 2. Inventário por categoria (Homologa, contagens)

Marcador estruturado único: `genesis_private.registros_ficticios`, cenário `worship-bahia-20261206`.

| Categoria | Tabela | Marcados | Linhas que apontam para fictícios | Situação |
| --- | --- | --- | --- | --- |
| Pessoas | `public.pessoas` | 9 | 9 | 🟢 todas marcadas |
| Cadastro | `cadastro_pessoal` | 9 | 9 | 🟢 |
| Vínculo com campus | `vinculos_pessoa_campus` | 9 | 9 | 🟢 |
| Situação eclesiástica | `historico_situacao_eclesiastica` | 9 | 9 | 🟢 |
| Batismo | `batismos` | 9 | 9 | 🟢 |
| Termo e aceites | `termos_lgpd` / `aceites_lgpd` | 1 / 9 | 9 | 🟢 |
| Trilha e Gabinete | `trilha_excecoes` | 18 | 18 | 🟢 |
| Vínculos ministeriais | `ministerio_vinculos` | 10 | 10 | 🟢 |
| Funções | `funcoes_ministeriais` / `ministerio_vinculo_funcoes` | 5 / 10 | 10 | 🟢 |
| Nomeações | `ministerio_liderancas` | 2 | 2 | 🟢 |
| Comunicação | `comunicacao_equipe` | 1 | 1 | 🟢 |
| Usuários técnicos e de teste | `usuarios` | 6 | 6 | 🟢 |
| Contas de acesso | `auth.users` (identidades derivadas em cascata: 5) | 5 | — | 🟢 |
| Credenciais de teste | `contas_teste_credenciais` | 5 | — | 🟢 |
| Escalas, permutas, ensaios, alertas | `escala_designacoes`, `escala_permutas`, `ensaio_frequencia`, `alertas_internos` | 0 | 0 | 🟢 nada criado |
| Auditoria sobre registros fictícios | `eventos_auditoria` | 0 | 3 (atores reais da homologação) | 🟢 rastreável por `registro_id`; preservada |
| **Contas de domínio de teste fora do marcador** | `auth.users` + `usuarios` + `pessoas` | 0 | 6 contas (01–04/12), 6 fichas, 4 ativas | 🟡 **classificação ambígua → Arquitetura** |

Total do marcador: **117 marcas** em 16 tabelas. Toda linha que aponta para pessoa ou usuário fictício, nas colunas de pessoa, autoria e registro, está marcada (contagens iguais por tabela).

As 6 contas antigas são fixtures de homologação anteriores ao marcador. Não foram marcadas por heurística, pois a ordem proíbe depender de nome ou domínio. Elas ficam no Homologa e não migram, porque a promoção não copia dados. A Arquitetura decide se entram no marcador.

## 3. Achado crítico: migração que executa carga fictícia

| Migração | O que faz ao ser aplicada | Classificação |
| --- | --- | --- |
| `20261207110523_piloto_worship_cenario_ficticio` | Cria marcador paralelo e **executa** `cenario_worship_bahia_aplicar()`: grava 10 pessoas e 93 linhas fictícias | 🔴 somente Homologa |
| `20261207110847_piloto_worship_unifica_marcador_ficticio` | Remove a carga e a estrutura da anterior | 🔴 somente Homologa |
| `20261207115052_contas_teste_credenciais` | Cria a tabela das credenciais de teste (vazia fora do Homologa) | 🔴 somente Homologa (nenhum código depende dela) |
| `20261207051706_registros_ficticios_marca` | Cria o marcador e `pessoas_ficticias()`, usados pelo selo de `equipes.js` e `escala.js` | 🟢 promovível: estrutura vazia em produção |

**Ensaio não destrutivo.** No Homologa, dentro de transação sempre desfeita (`raise exception` no fim), reapliquei `110523` e depois `110847`. Contei 21 tabelas em três momentos:

| Tabela | Antes | Após 110523 | Após 110847 |
| --- | --- | --- | --- |
| `public.pessoas` | 19 | 29 | 19 |
| `trilha_excecoes` | 18 | 36 | 18 |
| `ministerio_vinculo_funcoes` | 10 | 21 | 10 |
| `aceites_lgpd`, `batismos`, `cadastro_pessoal`, `vinculos_pessoa_campus`, `historico_situacao_eclesiastica` | — | +9 cada | igual ao início |
| `dados_ficticios` (marcador paralelo) | ausente | 93 | ausente |
| `eventos_auditoria`, `auth.users`, `registros_ficticios`, `impactos_processos` | 90 / 15 / 117 / 41 | igual | igual |

Conclusão: o par tem efeito líquido zero e não deixa rastro na auditoria. Mas cada migração é confirmada separadamente. Se a promoção parar entre as duas, os dados fictícios **ficam em produção**. Em produção sem o campus `bahia` ou sem os ministérios Vocal/Instrumental, a `110523` falha e trava a fila. Depois do ensaio, conferi que nada restou: marcador paralelo ausente, termo e operador fictícios ausentes, 117 marcas intactas.

**Decisão técnica (bloqueio):** as três migrações ficam fora de todo pacote de promoção. Pular o par `110523`/`110847` não muda o esquema final: tudo o que a primeira cria, a segunda apaga. A forma de registrar isso no histórico de migrações de produção (pular ou marcar como aplicada sem executar) exige autorização própria, conforme a DEC-014.

## 4. Controles entregues

| Controle | Arquivo | Teste |
| --- | --- | --- |
| Verificador estático do pacote, com regras R0–R6: roteiro de homologação; migração da lista exclusiva; gravação no marcador; credenciais de teste; e-mail de teste; chamada de função de cenário no nível superior; saneamento destrutivo pelo marcador | `supabase/promocao/verificar-isolamento.mjs` | `tests/isolamento-promocao.mjs` 🟢 (simulado, sem banco) |
| Conferência somente leitura após promoção autorizada (contagens agregadas) | `supabase/promocao/conferir-isolamento-pos-promocao.sql` | Rodada no Homologa 🟢; produção ⚪ (só após autorização) |

Resultado do verificador: 57 migrações liberadas e 3 bloqueadas; os 6 roteiros de `supabase/homologacao/` bloqueados também pelo conteúdo, inclusive em cópia renomeada; os pacotes `releases/` 0.5.0, 0.5.1 e 0.5.3 liberados.

## 5. Procedimento de promoção (acréscimo)

1. Montar a lista de migrações da versão autorizada (DEC-014).
2. `node supabase/promocao/verificar-isolamento.mjs <arquivos do pacote>`. Saída diferente de 0 bloqueia a promoção afetada.
3. Aplicar só os arquivos liberados, sem reaplicar migração já executada.
4. Rodar `conferir-isolamento-pos-promocao.sql` em produção (somente leitura). Esperado: `marcas_registros_ficticios` = 0; `tabela_credenciais_teste` = ausente; `marcador_duplicado_dados_ficticios` = ausente; demais = 0.
5. Registrar o resultado no `CLAUDE.txt` junto com o SHA.

## 6. Reversão

- Controles: só arquivos novos no repositório. Reverter o commit remove o verificador e a consulta, sem efeito em banco.
- Ensaio: executado em transação desfeita; nada a reverter.
- Na promoção: se a conferência pós-promoção acusar valor diferente do esperado, interromper, não sanear por conta própria e pedir autorização específica (saneamento destrutivo).

## 7. Pendências e encaminhamentos

| Item | Responsável |
| --- | --- |
| Classificar as 6 contas de domínio de teste anteriores ao marcador | Arquitetura |
| Confirmar a exclusão das 3 migrações e a forma de registro no histórico de produção | Arquitetura e Diretor (DEC-014) |
| Inventário de produção (somente leitura) para confirmar ausência de fictícios | Diretor autoriza a leitura; Claude executa a consulta do §4 |
| Revisão independente do verificador, das regras e das evidências | Codex |
| Vistoria do isolamento com candidata nominal, sem operação destrutiva | Work |
| Fiscalização como condição de promoção nominal | Sol |
