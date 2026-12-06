# 0.5.8-rc.32 · Worship B2: escala por ministério e Minha escala

Fontes: A05 §§11, 13–18, 20, 26, 28, 33, 45–46 e 50–57; A10 Complemento Worship integrado v1.0 (deliberações 4, 5 e 7); matriz W04–W10 e W21. Ambiente: Homologa oficial e Supabase de homologação `parpcubvauslnoxszdis`. Produção não alterada. Somente dados fictícios, com ROLLBACK.

## Entrega

| Requisito | Implementação | Situação (DEC-012) |
| --- | --- | --- |
| W04 · Vocal e instrumento para a mesma pessoa no mesmo culto | A mesma ocorrência não gera conflito entre ministérios. As duas designações ficam preservadas. | 🟢 integrado |
| W05 · Instrumental inclui instrumento para quem já está no Vocal | Cada liderança edita só o próprio ministério (`escala_editor`). Nenhuma designação cria vínculo. | 🟢 integrado |
| W06 · Publicação independente | `escala_publicar` publica só os rascunhos de um ministério. Estado por ministério: sem designações, rascunho, publicada ou publicada com alterações. Não há estado geral do culto. Cada publicação gera uma versão. | 🟢 integrado |
| W07 · Integrante consulta o culto | A pessoa escalada vê as partes publicadas do grupo Worship naquele culto. Não vê rascunhos nem outros ministérios. "Minha escala" funciona no Modo Genesiano. | 🟢 integrado · 🟢 simulado (tela) |
| W08 · Acúmulo e conflito | Outra ocorrência no mesmo horário bloqueia a designação, em qualquer ministério ou campus. A recusa libera o horário. Há trava de concorrência por pessoa (A05 §50). A compatibilidade de funções no mesmo culto fica com a liderança (A05 §46). | 🟢 integrado |
| W09 · Requisitos do A05 §20 e excepcionalidades | O servidor exige cadastro e situação no campus, batismo, vínculo, função atribuída, nascimento, idade mínima, Termo, Trilha e Gabinete. Trilha e Gabinete aceitam só a excepcionalidade vigente já aprovada. Uma excepcionalidade revogada bloqueia a publicação do rascunho (A05 §26). A tela mostra só rótulos funcionais (A05 §28). | 🟢 integrado |
| W10 · Menor e idade mínima | A idade mínima vem do catálogo. O menor de 18 anos fica pendente com "Autorização do responsável legal para o serviço", porque o sistema não tem registro dessa autorização. | 🟡 bloqueio conservador · falta o modelo de autorização |
| Confirmação individual (A05 §§53–56) | Só a própria pessoa responde, só a designação publicada e antes do início. O prazo é o menor entre 48 horas e o início. A recusa não pede justificativa. | 🟢 integrado |
| Retirada (A05 §13) | Um rascunho sai direto. Uma designação publicada exige motivo de 3 a 500 caracteres. Nada é apagado. | 🟢 integrado |
| Indisponibilidade (A05 §33) | Uma indisponibilidade declarada que cobre o horário bloqueia a designação. A tela indica quem não informou disponibilidade. | 🟢 integrado |
| Vagas | As vagas vêm de `escala_necessidades` (Agenda › Necessidades de serviço) com a contagem de preenchidas. Uma recusa não ocupa vaga. | 🟢 integrado |
| W21 · Sem leitura cruzada | Ministérios fora do grupo Worship não leem uns aos outros. Tabelas e funções auxiliares ficam privadas. `anon` não chama as RPCs. No Modo Genesiano não há elaboração. | 🟢 integrado |
| Telas | Ministérios › "Escala do culto": seletor de ocorrência da Agenda (30 dias), um painel por ministério com estado, vagas, designações, "Designar" (só integrantes aptos, por função atribuída), pendências por pessoa, "Publicar" e "Retirar". "Minha escala" fica no menu pessoal, no atalho do Modo Genesiano e na navegação do Modo Genesiano: confirmar, recusar e ver a escala do culto. Alvos de 44 px, sem rolagem horizontal. | 🟢 simulado · ⚪ não verificado com login real na URL oficial |

## Fora deste bloco

| Ponto | Motivo |
| --- | --- |
| Pastor responsável como editor | O A05 §15 o cita. O resolvedor atual não liga pastor a ministério. Hoje elaboram a liderança do ministério, o admin do campus, a gestão United e a liderança local do eixo. |
| Avisos e lembretes da publicação | Dependem da Central de Alertas. Não há e-mail (A13 §9). |
| Permuta | Fica no B3 (A09 §14). |
| `designacoes_vigentes` | Não passa a contar integrantes. O Modo Gestão e o organograma não mudam. |

## Migrações

| Arquivo | MD5 (arquivo = `schema_migrations`) |
| --- | --- |
| `20261206155612_worship_b2_escala_ministerial.sql` | `d32477b94ae1e0de4f8e081d1684136d` |
| `20261206160129_worship_b2_escala_modo_genesiano.sql` | `332f9cada6f7d749a82d6f66b1e26434` |

A segunda migração corrige um defeito encontrado pelo teste integrado. `connect_pessoa()` é nula no Modo Genesiano, então o integrante não conseguia consultar nem responder. As três funções do integrante passaram a usar `curso_pessoa()`. As duas migrações foram aplicadas por `apply_migration` (atômica), sem ensaio prévio separado. Os advisors de segurança não trazem achado novo: as RPCs seguem o padrão do projeto, com autorização interna para `authenticated`.

## Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/worship_b2_escala.sql`, com cerca de 45 verificações: elegível e não elegível, menor, sem vínculo, indisponibilidade, função de outro ministério, edição cruzada, legado, outro campus, mesmo culto em dois ministérios, conflito de horário, rascunho invisível ao outro ministério, publicação independente, leitura integrada, integrante, confirmação e recusa, terceiro sem papel, retirada com motivo, revalidação com excepcionalidade revogada, versões, histórico, Modo Genesiano, auditoria (14) e permissões | Integrado, Supabase de homologação, ROLLBACK | OK |
| `tests/escala-ministerial.mjs` (iPhone 13, 320, 390 e 1440 px) | Simulado | OK |
| As 12 suítes de regressão e `equipes-ministeriais` (o `navegador-estabilizacao` agora inclui "Escala do culto" no grupo Ministérios) | Simulado | OK |

## Publicação

Homologa oficial `homologacao-adendo-15` em `635bb44`. O deploy do Cloudflare terminou com sucesso e o rodapé mostra 0.5.8-rc.32. Os hashes de `/`, `app.js`, `escala.js` e `app.css` na URL oficial são iguais aos do commit. O fluxo autenticado não foi verificado a partir do contêiner, que não tem acesso ao Supabase.

## Reversão

Cliente: reverter os commits desta entrega. Banco (homologação), em transação:
`drop function public.minha_escala(), public.escala_culto(uuid,uuid,date), public.escala_responder(uuid,uuid,text), public.escala_publicar(uuid,uuid,uuid,date,uuid), public.escala_remover(uuid,uuid,uuid,text), public.escala_designar(uuid,uuid,uuid,date,uuid,uuid,uuid), genesis_private.servico_pendencias(uuid,uuid,uuid,uuid), genesis_private.escala_grupo(uuid), genesis_private.escala_editor(uuid,uuid); drop table genesis_private.escala_publicacoes, genesis_private.escala_designacoes;`
As tabelas são novas. Se houver registros, exporte-os antes, porque a remoção apaga esses registros. O roteiro não foi ensaiado.

## Próximo

B3: permutas (A09 §14). Depois B5: catálogo musical, repertório, tom e ensaio. Depois B6: extrato para WhatsApp.
