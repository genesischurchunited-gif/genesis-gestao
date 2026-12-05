# Homologação 0.5.8-rc.10 · CO-0006 · Designações institucionais

**Data:** 05/12/2026 · **Responsável:** Claude (Engenharia) · **Branch:** `claude/genesis-gestao-execucao-r5z48m` · **Ambiente:** Supabase de homologação `parpcubvauslnoxszdis`. Produção não alterada nem publicada.

Origem: CO-0006, liberada pelo diretor no `central-operacional/ARQUITETURA.txt`, a partir dos achados da CO-0005 (Codex). Referências: [dicionário institucional](dicionario-institucional.md) e [matriz de competências](matriz-competencias.md).

## 1. Entregas

| Item da CO-0006 | Entrega | Situação |
| --- | --- | --- |
| Inventário de regras e superfícies dos 24 componentes | Dicionário, seções 3 a 5 | 🟡 |
| Dicionário versionado e matriz de competências com fontes normativas | `docs/dicionario-institucional.md` 1.0 e `docs/matriz-competencias.md` 1.0 | 🟡 Aguarda validação da Arquitetura |
| Resolvedor comum no servidor, com principal e compartilhada explícitas | `designacoes_vigentes`, `lideranca_componente_vigente`, coluna `classe` e índice de um principal vigente | 🟡 Integrado e testado em homologação |
| Não inferir autoridade por título; operacional ≠ liderança | Auxiliar e integrante classificados como operacional e integrante, fora da liderança | 🟡 |
| Equivalência legada não demonstrável | Designações sem classe mantêm o acesso e aparecem como "não classificada" | 🟡 |
| Aliases Batismo/Escola do Batismo e Mídia/Comunicação | Mesmos IDs, registrados no dicionário | 🟡 |
| Organograma e PDF com designações ministeriais (ALTA) | `mapa_institucional` usa o resolvedor; `mapa.js` mostra a classe no detalhe e no PDF | 🟡 |
| Agenda "Somente lideranças" reconhece as atribuições elegíveis (ALTA) | `agenda_lideranca_campus` e `sessao_elegivel_para_modo` | 🟡 |
| iPhone: "null" em Próximas Atividades e "nullnull" na barra inferior | `null` deixou de ser passado ao DOM (`app.js`, `agenda.js`, `gc-painel.js`, `cadastro-base.js`) | 🟡 Navegador simulado (Chromium) |
| iPhone: título do login "Cadastro de Pessoas" | `index.html`. Cadastre-se, Agenda Pública e mostrar/ocultar senha preservados e testados. | 🟡 |
| Revalidar o retorno Gestão/Genesiano | Corrigida uma corrida real: o toque durante uma troca em andamento era descartado (`login.js`) | 🟡 |

## 2. Migrações aplicadas em homologação

| Versão | Conteúdo | MD5 (arquivo = banco) |
| --- | --- | --- |
| `20261205202136_co0006_liderancas` | `classe` e índice parcial; resolvedor; `ministerio_lideranca_definir` com 6º parâmetro opcional `classe` (aceita as chamadas antigas de 5 argumentos); `agenda_lideranca_campus`; `mapa_institucional`; `cursos_contexto` com classe | `55edba7fbe8534c8b167bb14b649c416` |
| `20261205202556_co0006_modo_lideranca_ministerial` | Liderança ministerial vigente com vínculo ativo passa a ser elegível ao Modo Gestão, como GC, Comunicação e Connect | `4765e10a02051e0c7256c5729a614aa4` |

**Ponto encontrado na execução.** Sem a segunda migração, a liderança ministerial nunca saía do Modo Genesiano e, por isso, nunca veria "Somente lideranças". A elegibilidade só permite alternar o modo. As permissões de escrita continuam nas funções de cada módulo.

## 3. Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/co0006_liderancas.sql` | Integrado (homologação, dados fictícios, ROLLBACK) | ✅ Aprovado |
| `supabase/tests/adendo15_cursos.sql` (regressão; usa `ministerio_lideranca_definir` com 5 argumentos) | Integrado | ✅ Aprovado |
| `supabase/tests/adendo14_agenda_e_comunicacao.sql` (regressão da Agenda e da Comunicação) | Integrado | ✅ Aprovado |
| `tests/navegador-estabilizacao.mjs` | Navegador com API simulada (320, 390 e 1440 px) | ✅ Aprovado 3 de 3 após a correção |
| `tests/login-toque.mjs`, `meu-cadastro-053.mjs`, `connect-etapa02.mjs`, `browser-voluntario.mjs` | Navegador com API simulada | ✅ Aprovados |
| `tests/estabilizacao-052.mjs` | Navegador com API simulada | ❌ Falha antiga (`.gn-map-axis`), idêntica à da linha de base. Não foi introduzida aqui. |
| Advisors de segurança | Supabase | Só os avisos esperados de RPC `authenticated`; nenhuma exposição a `anon`; resolvedores privados |

O teste `co0006_liderancas.sql` cobre:

- **Designação:** principal, compartilhada, segundo principal recusado (`23505`), mesma classe recusada, classe inválida, autodesignação, pessoa de outro campus, genesiano sem competência, chamada legada de 5 argumentos, idempotência por operação, reclassificação com histórico, auditoria (8 eventos), legado sem classe preservado e barreira do índice único.
- **Organograma:** classe e ordem; Connect líder; legado; 24 componentes com IDs únicos e 6 eixos; não exibe designação encerrada, vínculo encerrado, auxiliar, integrante nem outro campus.
- **Agenda:**
  - `agenda_lideranca_campus` é positiva para P, C, P2, Connect líder e legado.
  - É negativa para auxiliar, integrante, outro campus, designação encerrada, sem designação e vínculo encerrado.
  - O líder do Rio é positivo no Rio.
  - `agenda_consultar` mostra o item "Somente lideranças" ao líder e o esconde do integrante e do genesiano.
  - Modo Genesiano é negativo; a revogação remove o acesso.
- **Elegibilidade ao modo:** positiva para o líder ministerial; negativa para designação encerrada, sem designação e vínculo encerrado.
- **Permissões:** `anon` não designa; o resolvedor não é executável por `authenticated` nem por `anon`.

**Corrida do retorno Gestão/Genesiano.** O teste de navegador retém o `requestAnimationFrame` e toca em "Retornar ao Modo Gestão" durante a troca. Sem a correção, falha no ponto exato do defeito. Com a correção, passa. Antes dele, a falha era intermitente (1 em 6 execuções).

**Não executado nesta rodada:**

- `adendo15_trilha_gabinete.sql` e `adendo15_batismo*.sql`. Não chamam nenhuma função alterada; a única mudança relevante para eles (elegibilidade ao modo) só acrescenta casos. Recomenda-se rodá-los na homologação do Work.
- Teste ponta a ponta da interface contra o banco.
- Safari iOS real (sem WebKit nem aparelho no contêiner).
- Concorrência real entre duas sessões (coberta pela barreira do índice).

## 4. Pendências

Ver o [dicionário, seção 6](dicionario-institucional.md#6-pendências-decisão-do-diretor). A principal: confirmar que A01 §24 impõe **um** líder principal por componente e campus. Se o diretor decidir o contrário, basta remover o índice (reversão parcial abaixo).

## 5. Reversão

Use em homologação, nesta ordem e numa transação. Antes do passo 3, exporte `ministerio_liderancas` com a coluna `classe`, porque as classificações registradas se perdem.

1. **Reverter a elegibilidade ao modo.** Reaplicar `genesis_private.sessao_elegivel_para_modo` como em `20261203195113_adendo12_servico_voluntario_contagem.sql`.
2. **Restaurar as funções.** Reaplicar:
   - `agenda_lideranca_campus`, de `20261203232112_adendo14_mapa_e_visibilidade_agenda.sql`;
   - `mapa_institucional`, de `20261202200613_promocao_rc5.sql`;
   - `cursos_contexto`, de `20261205012900_adendo15_cursos.sql`;
   - `ministerio_lideranca_definir`: executar `drop function public.ministerio_lideranca_definir(uuid,uuid,uuid,uuid,boolean,text)`, recriar a versão de 5 argumentos de `20261205012900_adendo15_cursos.sql` e repetir o `grant execute ... to authenticated, service_role`.
3. **Remover a estrutura nova.** Executar:
   - `drop function genesis_private.lideranca_componente_vigente(uuid,uuid,uuid)`;
   - `drop function genesis_private.designacoes_vigentes(uuid)`;
   - `drop index genesis_private.ministerio_liderancas_principal_vigente`;
   - `alter table genesis_private.ministerio_liderancas drop constraint ministerio_liderancas_classe_check, drop column classe`.
4. **Reverter a interface.** Fazer `git revert` dos commits de interface do rc.10. A interface do rc.9 não envia `classe`, e o banco revertido não a espera.

**Reversão parcial (só o índice de um principal):** `drop index genesis_private.ministerio_liderancas_principal_vigente`. A função continua informando a classe e passa a aceitar vários principais.

## 6. Publicação

Nenhuma. A promoção a produção exige os sete requisitos da DEC-014, com autorização expressa do diretor para esta versão e este SHA.
