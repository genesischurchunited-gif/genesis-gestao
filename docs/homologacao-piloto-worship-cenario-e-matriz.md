# Piloto Worship · cenário fictício, ensaio de reversão e relatório pelos 24 critérios

Fontes: DIR-PILOTO-WORSHIP-VOCAL-INSTRUMENTAL (SOL.txt ff4d3e0), DIR-PILOTO-WORSHIP-DADOS-TESTE-E-MIGRACAO-20261206, complemento DIR-PASSAGEM-MADRUGADA 07/12 (ARQUITETURA cfc39ea), matriz `docs/adendos/10-worship-matriz-aceite.md`. Ambiente: Supabase de homologação `parpcubvauslnoxszdis` e Homologa oficial (cliente rc.36, `3de03d7`). Produção não alterada.

## 1. Cenário fictício marcado (Homologa · Gênesis Bahia)

Migração `20261207110523_piloto_worship_cenario_ficticio` (MD5 `92505672c68759c9100ed9e5fc2525ef`, igual no arquivo e em `schema_migrations`). Ensaio prévio completo executado antes da aplicação, em transação abortada.

| Item da diretiva | Implementação | Situação |
| --- | --- | --- |
| Marcador estruturado, não só sufixo | Tabela `genesis_private.dados_ficticios` (cenário, tabela, chave estável, id), privada e com RLS. `genesis_private.pessoa_ficticia(id)` para filtros e exclusões. | 🟢 integrado |
| Marcador visível | Nomes com "Teste" e operador "(TESTE/FICTÍCIO)". Selo próprio na interface ainda não existe. | 🟡 parcial |
| Cinco Vocal | Mariana, Pedro, Ana, Bia e Lucas Teste, função Vocal. | 🟢 integrado |
| Cinco Instrumental | Ed e Pedro (Bateria), Clara (Teclado), Davi e Joana (Violão). | 🟢 integrado |
| Nove registros, Pedro único | 9 pessoas; Pedro com dois vínculos (Vocal e Instrumental). | 🟢 integrado |
| Mariana líder fictícia de Comunicação | `comunicacao_equipe` papel `lider`, só campus Bahia. Sem Gestão, Master, atribuição de acesso ou login. | 🟢 integrado |
| Sem dados reais, sem envio externo, sem credenciais | Nascimento, batismo e igreja fictícios; sem e-mail ou telefone; nenhum `auth.users`. | 🟢 integrado |
| Contas de teste só se necessárias | Nenhuma conta criada. Um operador técnico sem login (`auth_user_id` nulo, inativo) assina a autoria das linhas. | 🟢 integrado |
| Registros humanos existentes não marcados | Verificado: só os 10 registros semeados estão no marcador. | 🟢 integrado |
| Repetível sem duplicação | `cenario_worship_bahia_aplicar()` idempotente pelas chaves. Reaplicação: 93 → 93. | 🟢 integrado |
| Derivados identificados | `genesis_private.dados_ficticios_derivados`: designações, vínculos, funções, lideranças, Comunicação, permutas e frequência de ensaio de pessoas fictícias (22 hoje). | 🟢 integrado |
| Requisitos A05 §20 | Situação genesiano, batismo, Termo fictício **não publicado** (não é oferecido a ninguém), Trilha e Gabinete pela excepcionalidade aprovada com justificativa. Idade 31 anos. | 🟢 integrado |
| Funções | Catálogo vazio no Homologa: criadas só as do protótipo 26 (Vocal, Bateria, Teclado, Violão) e "Condutor do Culto". Ana recebe Condutor do Culto para permitir o fluxo do Condutor. | 🟢 integrado |
| Lideranças Worship | Nenhuma criada: a diretiva não designou. As lideranças existentes no Homologa operam. | ⚪ depende de designação |
| Migração real/fictício | Não iniciada. Exige plano separado e DEC-014. | 🔴 fora do escopo autorizado |

## 2. Ensaio de reversão

| Ensaio | Tipo | Resultado |
| --- | --- | --- |
| Ensaio prévio: DDL, aplicar duas vezes, remover, reaplicar, em transação abortada | Integrado | OK: 93 registros, 22 derivados, 102 linhas removidas, reaplicação limpa |
| `supabase/tests/piloto_worship_cenario_ficticio.sql` sobre o cenário aplicado: requisitos das nove pessoas, termo não publicado, idempotência, remoção completa | Integrado, transação abortada | OK: `REVERSAO_OK`, só os 9 registros reais permanecem, sem órfãos; cenário preservado depois |

Reversão do cenário: `select genesis_private.cenario_ficticio_remover('worship_bahia');`. Reversão da estrutura: em seguida `drop function genesis_private.cenario_ficticio_remover(text), genesis_private.cenario_worship_bahia_aplicar(); drop view genesis_private.dados_ficticios_derivados; drop function genesis_private.pessoa_ficticia(uuid); drop table genesis_private.dados_ficticios;`. Reversão do cliente rc.30–rc.36: reverter os commits; cada relatório rc traz a reversão do banco da sua etapa.

## 3. Relatório pelos 24 critérios (W01–W24)

| Critério | Funciona | Não testado | Bloqueia o piloto? |
| --- | --- | --- | --- |
| W01 Catálogo | 🟢 Vocal e Instrumental ativos, legado preservado fora de novas operações, 25 componentes (rc.30) | — | Não |
| W02 Líderes | 🟢 designação pela autoridade competente, sem autodesignação (rc.30) | 2FA na tela com conta real | Sim: faltam líderes designados no Homologa Bahia |
| W03 Equipe e instrumentos | 🟢 vínculos e funções formais, histórico (rc.31); cenário fictício aplicado | — | Não |
| W04 Vocal e instrumento no mesmo culto | 🟢 integrado (rc.32) | Fluxo autenticado na URL | Não |
| W05 Instrumental acrescenta a quem está no Vocal | 🟢 integrado (rc.32) | Fluxo autenticado na URL | Não |
| W06 Publicação independente | 🟢 integrado (rc.32) | — | Não |
| W07 Integrante consulta o culto | 🟢 integrado (rc.32) | Fluxo autenticado na URL | Não |
| W08 Condutor acumula, conflito bloqueia | 🟢 conflito real bloqueia (rc.32) | Compatibilidade fina entre funções | Não |
| W09 Requisitos e excepcionalidade | 🟢 integrado (rc.32) | — | Não |
| W10 Menor e idade mínima | 🟡 menor fica pendente: não há registro de autorização legal para servir | — | Não para adultos |
| W11 Permutas | 🟢 integrado (rc.33) | Aviso ativo (Central de Alertas) | Não |
| W12 Catálogo musical | 🟢 integrado (rc.34) | — | Não |
| W13 Tom de execução | 🟢 integrado (rc.34) | — | Não |
| W14 Homologação Vocal | 🟢 integrado (rc.34); liderança compartilhada não homologa 🟡 | — | Não |
| W15 Medley e ordem | 🟢 integrado; ordem por botões, sem arrastar 🟡 (rc.34) | — | Não |
| W16 Ensaios | 🟢 integrado (rc.35); edição de ensaio 🟡 (cancelar e recriar) | — | Não |
| W17 Convocação e ausência | 🟢 integrado (rc.35) | Aviso ativo de convocação 🔴 | Não |
| W18 Projeção e urgência 24 h | 🟢 versão homologada para escalados e Mídia, selo 24 h (rc.34) | Aviso ativo 🔴 (Central de Alertas) | Não |
| W19 WhatsApp | 🟢 simulado (rc.36); Escala Geral do pastor 🔴; extrato por período 🟡 | Teste em aparelho real | Não, se o pastor compartilhar pelas partes |
| W20 320/390/1440 e iPhone | 🟢 simulado em Chromium (iPhone 13, 320, 390, 1440) | Safari real em iPhone | Não |
| W21 Guardas no servidor | 🟢 integrado em todas as etapas | Chamada direta com conta real revogada | Não |
| W22 Transição e reversão | 🟢 catálogo (rc.30) e cenário fictício ensaiados | — | Não |
| W23 Piloto real e migração | 🔴 não iniciado: exige autorização nominal e plano separado | — | Sim, para uso real |
| W24 Candidata oficial | 🟡 Homologa rc.36 `3de03d7` com SHA, testes e reversão | Vistoria do Work e revisão do Codex; DEC-014 | Sim, para produção |

## 4. O que bloqueia o piloto em 08/12

1. Líderes de Worship Vocal e Instrumental designados no Homologa Bahia (W02). Sem eles ninguém monta escala com o cenário.
2. Contas de teste com login para o Work: exigem decisão sobre entrega de credenciais fora do GitHub e do chat.
3. Vistoria do Work e revisão do Codex (W24).
4. Uso real: autorização nominal, plano de migração e DEC-014 (W23).

Avisos ativos (W11, W17, W18) e a Escala Geral do pastor (W19) não impedem o piloto manual, mas ficam registrados como 🔴.
