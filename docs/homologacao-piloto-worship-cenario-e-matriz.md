# Piloto Worship · cenário fictício, ensaio de reversão e relatório pelos 24 critérios

Fontes: DIR-PILOTO-WORSHIP-VOCAL-INSTRUMENTAL (SOL.txt ff4d3e0), DIR-PILOTO-WORSHIP-DADOS-TESTE-E-MIGRACAO-20261206, complemento DIR-PASSAGEM-MADRUGADA 07/12 (ARQUITETURA cfc39ea), matriz `docs/adendos/10-worship-matriz-aceite.md`. Ambiente: Supabase de homologação `parpcubvauslnoxszdis` e Homologa oficial (cliente rc.37). Produção não alterada.

## 1. Cenário fictício marcado (Homologa · Gênesis Bahia)

Marcador oficial: `genesis_private.registros_ficticios` (migração `20261207051706`, rc.37), lido pelo selo "TESTE · FICTÍCIO" via `pessoas_ficticias(campus)`. Roteiro oficial `supabase/homologacao/cenario-worship-ficticio-bahia.sql`, executado em 07/12 no Supabase de homologação.

**Unificação.** Esta sessão aplicou antes, em paralelo, a migração `20261207110523` com um segundo marcador (`dados_ficticios`) e um cenário que incluía Termo fictício não publicado e excepcionalidades de Trilha e Gabinete. A rc.37 da rodada automática já existia, e a Sol registrou que a elegibilidade do cenário depende de decisão da Arquitetura. A migração corretiva `20261207110847_piloto_worship_unifica_marcador_ficticio` (MD5 `a4d4d2fa0221eef001ea6d29deeb91cd`) removeu esse cenário (102 linhas) e a estrutura duplicada. Depois disso: 9 pessoas reais, nenhum termo ou função fictícia restante, nenhum resíduo.

| Item da diretiva | Implementação | Situação |
| --- | --- | --- |
| Marcador estruturado, não só sufixo | `registros_ficticios` (tabela, id, cenário, chave), privado e com RLS | 🟢 integrado |
| Marcador visível | Selo "TESTE · FICTÍCIO" pelo ID em Equipes e Escala; `[TESTE]` no extrato (rc.37) | 🟢 simulado · ⚪ URL autenticada |
| Cinco Vocal | Mariana, Pedro, Ana, Bia e Lucas Teste, função "Vocal (TESTE)" | 🟢 integrado |
| Cinco Instrumental | Ed e Pedro (Bateria), Clara (Teclado), Davi (Violão), Joana (Baixo), funções "(TESTE)" | 🟢 integrado |
| Nove registros, Pedro único | 9 fichas; Pedro com vínculos no Vocal e no Instrumental | 🟢 integrado |
| Mariana líder fictícia de Comunicação | `comunicacao_equipe` papel `lider`, só Bahia; sem Gestão, Master ou login | 🟢 integrado |
| Sem dados reais, envio externo ou credenciais | Sem contatos; nenhuma conta `auth`; operador sintético inativo sem ficha | 🟢 integrado |
| Registros humanos não marcados | 72 marcas, todas do cenário; 9 pessoas reais fora do marcador | 🟢 integrado |
| Repetível sem duplicação | Chaves únicas; teste oficial roda o roteiro duas vezes | 🟢 integrado |
| Derivados identificados | Exclusão seletiva aborta se houver derivado não marcado | 🟢 integrado |
| Elegibilidade à escala (A05 §20) | DIR-WORSHIP-DESBLOQUEIO-PILOTO-20261207 item 1: `supabase/homologacao/cenario-worship-ficticio-bahia-requisitos.sql` simula Termo (versão fictícia nunca publicada, inaceitável por qualquer pessoa), Trilha e Gabinete (excepcionalidade fictícia) só para as nove fichas, tudo marcado. 100 marcas; nenhum aceite ou exceção fictícia em pessoa real | 🟢 integrado |
| Lideranças Worship | Nenhuma criada; a diretiva não designou | ⚪ depende de designação |
| Migração real/fictício | Não iniciada; exige plano separado e DEC-014 | 🔴 fora do escopo autorizado |

## 2. Ensaio de reversão

| Ensaio | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/registros_ficticios_cenario.sql` (rc.37): roteiro duas vezes, contagens, Pedro nos dois, Mariana só na Bahia, operador inerte, sem contatos, selo por campus com sessão autenticada, tabela privada, `anon` sem RPC, exclusão seletiva e volta aos totais reais | Integrado, ROLLBACK | OK (roteiro repetido em laço no mesmo bloco; mesmas asserções) |
| Ensaio da estrutura duplicada `20261207110523` antes da unificação: aplicar, remover e reaplicar | Integrado, transação abortada | OK; depois removida pela corretiva |

| `supabase/tests/piloto_worship_desbloqueio.sql`: requisitos duas vezes sem duplicar, Pedro elegível por `servir_requisitos`, Pedro designado no Vocal e na Bateria do mesmo culto, pessoa real recusada, Termo fictício inaceitável por `trilha_termo_assinar`, designações marcadas, exclusão seletiva com aceites, exceções, termo e designações, totais reais preservados | Integrado, ROLLBACK | OK |

Reversão do cenário: `supabase/homologacao/excluir-registros-ficticios.sql` (agora inclui designações, lideranças, atribuições, exceções, aceites, termo, usuários e contas `auth`). Reversão do marcador: `drop function public.pessoas_ficticias(uuid), genesis_private.registro_ficticio(text,uuid); drop table genesis_private.registros_ficticios;` depois da exclusão. Cliente rc.37: `git revert -m 1 f9537f4`.

## 3. Relatório pelos 24 critérios (W01–W24)

| Critério | Funciona | Não testado | Bloqueia o piloto? |
| --- | --- | --- | --- |
| W01 Catálogo | 🟢 Vocal e Instrumental ativos, legado preservado fora de novas operações, 25 componentes (rc.30) | — | Não |
| W02 Líderes | 🟢 designação pela autoridade competente, sem autodesignação (rc.30) | 2FA na tela com conta real | Sim: faltam líderes designados no Homologa Bahia |
| W03 Equipe e instrumentos | 🟢 vínculos e funções formais, histórico (rc.31); cenário fictício populado | — | Não |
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
| W22 Transição e reversão | 🟢 catálogo (rc.30) e exclusão seletiva do cenário ensaiada | — | Não |
| W23 Piloto real e migração | 🔴 não iniciado: exige autorização nominal e plano separado | — | Sim, para uso real |
| W24 Candidata oficial | 🟡 Homologa rc.37 com SHA, testes e reversão | Vistoria do Work e revisão do Codex; DEC-014 | Sim, para produção |

## 4. O que bloqueia o piloto em 08/12

1. ~~Elegibilidade do cenário~~ resolvida em 07/12 (item 1 do desbloqueio).
2. Liderança principal real de Worship Vocal e Instrumental (W02): aguarda os nomes do diretor. Enquanto isso, Lucas Teste (Vocal) e Ed Teste (Instrumental) são lideranças **compartilhadas** fictícias, que montam escala e ensaio, mas não homologam repertório. O posto principal fica livre.
3. ~~Contas de teste com login para o Work~~ criadas em 07/12 (seção 5).
4. Vistoria do Work e revisão do Codex (W24).
5. Uso real: autorização nominal, plano de migração e DEC-014 (W23).

Avisos ativos (W11, W17, W18) e a Escala Geral do pastor (W19) não impedem o piloto manual, mas ficam registrados como 🔴.

## 5. Contas temporárias de teste (item 3 da DIR-WORSHIP-DESBLOQUEIO-PILOTO-20261207)

Migração `20261207115052_contas_teste_credenciais` (MD5 `e5d04cd0b4e66a85ad5910dad174606a`): tabela `genesis_private.contas_teste_credenciais`, com RLS e sem permissão para `anon` e `authenticated`. Script `supabase/homologacao/contas-teste-worship-bahia.sql`, aplicado no Homologa em 07/12.

| Conta (`@example.com`) | Ficha fictícia | Permissão |
| --- | --- | --- |
| `teste.lider-vocal` | Lucas Teste | Liderança compartilhada do Vocal: escala e ensaio do Vocal |
| `teste.lider-instrumental` | Ed Teste | Liderança compartilhada do Instrumental: escala e ensaio do Instrumental |
| `teste.pedro` | Pedro Teste | Integrante Vocal e Bateria (dupla função) |
| `teste.ana` | Ana Teste | Integrante Vocal |
| `teste.mariana` | Mariana Teste | Integrante Vocal e líder fictícia de Comunicação |

- Nenhuma atribuição de acesso (sem Gestão nem Master). Senhas geradas no banco, nunca no Git, no chat ou na Central. O diretor lê no SQL Editor do Supabase de homologação: `select email, papel_teste, senha from genesis_private.contas_teste_credenciais;` e repassa ao Work por canal seguro.
- Contagens após aplicar: 5 logins, 5 credenciais, 2 lideranças fictícias, 0 atribuições, 117 marcas no cenário, 9 pessoas reais fora do marcador.
- **Revogação seletiva** (`supabase/homologacao/revogar-contas-teste.sql`): remove login, identidades, sessões e credenciais; desativa o usuário interno e preserva o histórico que ele gerou (auditoria, escalas, ensaios). A exclusão total do cenário continua abortando se houver derivado não marcado, como trava.
- Teste `supabase/tests/contas_teste_worship.sql` (ROLLBACK, 🟢 integrado no Homologa): duas rodadas sem duplicar; senha confere com o hash sem ser lida; Lucas edita escala do Vocal e não a do Instrumental nem homologa repertório; Pedro sem edição; revogação remove logins e credenciais, mantém auditoria e não toca pessoas reais.
- ⚪ Login pela URL de homologação ainda não verificado por pessoa (2FA, quando exigido, segue a regra normal).

## 6. Verificação na rc.55 (08/12/2026 · SOL-FECHAMENTO-WORSHIP-EXECUCAO-20261208)

Base: Homologa `be9ff08` (rc.55, código `ffaf1fc`). Supabase de homologação consultado diretamente; nenhum nome real registrado aqui.

| Item | Estado no Homologa | Evidência |
| --- | --- | --- |
| Migrações do Worship (B1–B5b, cenário, contas) | Presentes; nenhuma alteração desde a rc.37 | `schema_migrations` |
| Liderança principal do Vocal Bahia | **Real**, vigente desde 07/12 12:58 UTC, designada por usuário Master (`united_gestao` global), sem autodesignação | `ministerio_liderancas`, sem marcador fictício |
| Lideranças compartilhadas fictícias (Lucas Teste, Ed Teste) | **Encerradas** em 07/12 12:58–12:59 UTC pelo mesmo perfil Master | `fim_em`/`encerrado_por` |
| Liderança do Instrumental Bahia | Nenhuma vigente (real ou fictícia) | — |
| Contas temporárias | 5 contas, 5 credenciais (só no banco), 0 atribuições de acesso, nenhum login feito | `contas_teste_credenciais`, `auth.users.last_sign_in_at` nulo |
| Cenário fictício | 117 marcas, inalterado | `registros_ficticios` |

| Teste integrado (fictícios, desfeito) | Resultado |
| --- | --- |
| `worship_b4_catalogo.sql` · W01/W02: designação pela autoridade competente, designações independentes, autodesignação e sem competência recusadas, legado fora | 🟢 TESTE_OK |
| `worship_b5a_repertorio.sql` · W12–W15/W18: só a liderança principal do Vocal homologa; Instrumental, compartilhada e Condutor não homologam; histórico e urgência | 🟢 TESTE_OK |

**Ajuste de testes.** Com a liderança principal real vigente, os sete testes do Worship que criam um principal fictício na Bahia falhavam pelo índice único. Cada um agora encerra a liderança vigente do Vocal/Instrumental **somente dentro da própria transação** (o ROLLBACK desfaz). `worship_b4_catalogo.sql`, `co0006_liderancas.sql` e `001_integridade.sql` passam a contar 27 componentes ativos (Dança e Teatro, rc.54).

**Lacuna para a vistoria do Work (decisão do Diretor).**
1. W14 pela interface: só a liderança principal do Vocal homologa, e o posto da Bahia está com pessoa real. Um perfil fictício competente exige uma destas opções: (a) a liderança real executa W14 com repertório fictício; (b) encerrar temporariamente a designação real e designar um principal fictício (não feito: altera cadastro real); (c) cenário fictício em outro campus. Sem decisão, W14 fica 🟢 integrado e ⚪ na interface.
2. Contas `teste.lider-vocal` e `teste.lider-instrumental`: sem liderança desde 07/12, por ação do Master. Montar escala e ensaio pela interface com elas exige reabrir a liderança compartilhada fictícia (ação reversível pelo roteiro de revogação). Não reaberta sem confirmação, por ter sido encerrada por pessoa.

**Decisão aplicada (08/12/2026, "Go" do Diretor sobre as recomendações 1 e 2a).**
1. Lideranças compartilhadas fictícias de Lucas Teste (Vocal) e Ed Teste (Instrumental) reabertas no Homologa Bahia por `supabase/homologacao/reabrir-liderancas-ficticias-worship.sql` (linhas novas, marcadas; histórico encerrado preservado; removidas por `excluir-registros-ficticios.sql`). Principal real do Vocal intocada.
   Conferência com as próprias contas (sessão simulada, desfeita): `teste.lider-vocal` edita só a escala do Vocal; `teste.lider-instrumental` só a do Instrumental; nenhum dos dois homologa; Pedro, Ana e Mariana sem edição de escala e sem homologação; nenhuma conta com atribuição de acesso.
2. W14 pela interface: executado pela liderança principal real do Vocal com repertório fictício (opção a). Fica ⚪ até essa execução; W14 integrado 🟢.
