# Homologação 0.5.8-rc.11 · Etapa 07 · Jornada (A15-21)

**Data:** 05/12/2026 · **Responsável:** Claude (Engenharia) · **Branch:** `claude/genesis-gestao-execucao-r5z48m` · **Ambiente:** Supabase de homologação `parpcubvauslnoxszdis`. Produção não alterada nem publicada.

Origem: ordem de execução de 04/12/2026, Etapa 07, retomada por determinação do diretor ("Prossiga com a Etapa 07"). Requisito: A15-21, com A15-22 transversal. Fonte: [Adendo 15 §8](adendos/15-connect-cursos-jornada.md).

## 1. Entregas

| Item do A15-21 | Entrega | Situação |
| --- | --- | --- |
| Fluxograma vertical ramificado | Tronco (Acolhimento e entrada pelo QR geral) seguido de ramos em paralelo: Acompanhamento, Café, Trilha, Escola do Batismo e GC | 🟡 Integrado no banco; interface com API simulada |
| Café facultativo | Caminho do tipo `facultativo`, com borda tracejada e rótulo "não é obrigatório"; na Minha jornada, "Facultativa" é distinto de "Pendente" | 🟡 |
| Detalhes clicáveis | Cada etapa abre: tipo do caminho, responsáveis (lideranças dos componentes do caminho e pastor do eixo), próximas etapas, orientações, processos relacionados e alerta de revisão | 🟡 |
| PDF local | "Imprimir ou salvar em PDF": vertical, com logo institucional, sem dados individuais e sem barra de ferramentas | 🟡 |
| Histórico individual | Página "Minha jornada" (`jornada_minha`), no menu, na navegação e no início do Modo Genesiano | 🟡 Somente da própria pessoa |
| Editor da Gestão United | Tipo do caminho e até 6 componentes responsáveis, validados no servidor | 🟡 |
| Organograma horizontal | Sem alteração; já entregue em rc.2 e rc.10 | 🟡 |
| Alerta de revisão (A03) | Impacto `A15-21` em `impactos_processos`, situação `necessita_revisao` | 🟡 Aguarda a Gestão United |

## 2. Migração aplicada em homologação

| Versão | Conteúdo | MD5 (arquivo = banco) |
| --- | --- | --- |
| `20261205204736_adendo15_jornada` | `salvar_processo_institucional` aceita `tipo` e `componentes` por caminho; nova versão de referência da `jornada-acolhimento` com 10 caminhos e 9 orientações; impacto de revisão; `jornada_minha()` | `ea2d7eaabe9b473c3f6ed24c3476dd31` |

**Idempotência.** A versão nova só é criada se não houver impacto `A15-21:` para a jornada. O número da versão é o maior existente mais 1.

**Conteúdo preservado.** Os 3 caminhos e as 6 orientações da versão anterior (A01) permanecem, com o tipo `complementar`, até a revisão da Gestão United.

## 3. Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/adendo15_jornada.sql` | Integrado (homologação, dados fictícios, ROLLBACK) | ✅ Aprovado |
| `supabase/tests/co0006_liderancas.sql` (regressão do `mapa_institucional`) | Integrado | ✅ Aprovado |
| `tests/navegador-estabilizacao.mjs` | Navegador com API simulada (320, 390 e 1440 px) | ✅ Aprovado (23 blocos) |
| `tests/login-toque.mjs`, `meu-cadastro-053.mjs`, `connect-etapa02.mjs`, `browser-voluntario.mjs`, `config-ambientes.mjs` | Navegador com API simulada | ✅ Aprovados |
| Advisors de segurança | Supabase | Só os avisos esperados de RPC `authenticated`; `jornada_minha` e o editor fora de `anon` |
| `tests/estabilizacao-052.mjs` | Navegador com API simulada | ❌ Falha antiga (`.gn-map-axis`), idêntica à linha de base. Não introduzida aqui. |

O teste `adendo15_jornada.sql` cobre:

- **Versão de referência:** versão ≥ 2 com revisão pendente; ordem dos tipos; texto do Café e da Trilha; 9 orientações; nenhum nome de pessoa no mapa.
- **Editor:** recusa tipo inválido, componente inexistente e chave desconhecida (`22023`); aceita conteúdo válido e conteúdo sem tipo; genesiano recebe `42501`.
- **Minha jornada:** pessoa com Connect, Café presente, Cadastro, GC e batismo anterior vê 5 ramos com as situações corretas; pessoa sem registros vê "não se aplica", "facultativa", "pendente" e "não iniciada"; ninguém vê dados de outra pessoa; não há Sala Pastoral nem dispensa de Gabinete; sem sessão, retorno vazio; `anon` sem execução.

O teste de navegador cobre, em cada largura: tronco e ramos, 3 complementares, rótulo do facultativo, alerta de revisão, ausência de rolagem horizontal, ramos lado a lado no desktop e empilhados a 320 px, detalhe da etapa da Trilha (responsável "Líder principal", próximas etapas, orientações) e do Café (sem componente), e Minha jornada. A 1440 px: PDF com logo, vertical, sem barra e sem dados individuais. A 390 px: editor com tipo e componentes, e o conteúdo enviado ao servidor. No Modo Genesiano: atalho "Minha jornada".

**Defeito anterior corrigido.** O PDF de qualquer processo imprimia a barra "Exportar PDF / Processos" (A14). Agora ela fica oculta na impressão.

**Não executado nesta rodada:**

- Teste ponta a ponta da interface contra o banco de homologação.
- Safari iOS real.

## 4. Pendências

| Tipo | Item | Comportamento atual |
| --- | --- | --- |
| Decisão do diretor | Visão do histórico individual pela liderança (Connect, Equipe Pastoral) | Não implementada. Só a própria pessoa vê. |
| Decisão do diretor | Vinculação das etapas a documentos institucionais | O detalhe mostra os processos relacionados |
| Gestão United | Revisar os 3 caminhos do A01, mantidos como complementares | Alerta de revisão ativo |
| Promoção | Verificar em produção se há minuta pendente da `jornada-acolhimento`; a versão de referência nova a substituiria na exibição | Registrado para a DEC-014 |

## 5. Reversão

Use em homologação, numa transação.

1. **Restaurar o editor.** Reaplicar `public.salvar_processo_institucional` como em `20261202200613_promocao_rc5.sql`, com os mesmos `revoke` e `grant`.
2. **Remover o conteúdo novo.** Executar:
   - `delete from genesis_private.impactos_processos where regra_codigo='jornada-acolhimento' and alteracao like 'A15-21:%'`;
   - `delete from genesis_private.versoes_processo v using genesis_private.processos_institucionais p where v.processo_id=p.processo_id and p.codigo='jornada-acolhimento' and v.estado='referencia' and v.conteudo->'caminhos'->0 ? 'tipo'`.
   Antes, confirme que nenhuma minuta foi criada a partir dessa versão.
3. **Remover a função.** `drop function public.jornada_minha()`.
4. **Reverter a interface.** `git revert` do commit de interface da rc.11. A interface da rc.10 lê os caminhos sem tipo e não chama `jornada_minha`.

## 6. Publicação

Nenhuma. A promoção a produção exige os sete requisitos da DEC-014, com autorização expressa do diretor para esta versão e este SHA.
