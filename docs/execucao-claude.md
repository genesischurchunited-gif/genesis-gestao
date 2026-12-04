# Execução técnica do Claude · ponto de continuidade

Documento vivo. Uma nova sessão retoma a partir daqui sem depender do histórico da conversa.

## Referência

| Item | Valor |
| --- | --- |
| Ordem | Ordem de execução de 04/12/2026 (implementação integral dos requisitos aprovados, Etapas 01–08) |
| Branch de trabalho | `claude/genesis-gestao-execucao-r5z48m`, a partir de `integracao/adendo-15` (`8a2946f`, PR nº 7) |
| Produção | 0.5.6 · Supabase `qhofpjdqbirwbpdiffnk` · 15 migrações (última `20261203232117`). **Não alterar sem aceite expresso.** |
| Homologação | Supabase `parpcubvauslnoxszdis` · 34 migrações na abertura (última `20261204213239`) · prévia Cloudflare `homologacao-adendo-15` em 0.5.8-rc.2 |

## Etapa 01 · Estabilização (verificação de 04/12/2026)

| Verificação | Resultado |
| --- | --- |
| Reconciliação do Work (PR nº 7) | `integracao/adendo-15` contém Claude `660f80a` + Codex `73d4511` + auditoria. Um único pacote A15 no índice. Os 4 SQLs do Connect no repositório coincidem com os nomes/versões aplicados na homologação. |
| Migrações do A14 com dois arquivos | Não são duplicidade: `20261203223208/224322/224425/224812` registram a aplicação na homologação e `20261203223353/232112/232115/232117` a aplicação (revisada) na produção. Mantidos por rastreabilidade. |
| Migrações de homologação anteriores a `20261203194657` | Versionadas na branch `homologacao-0-5` (histórico divergente), promovidas por migrações consolidadas (`promocao_rc5`, `promocao_0_5_0`). Sem pendência de versionamento. |
| Isolamento de ambientes | **Corrigido.** Antes, cada branch de homologação editava `config.js` e as CSPs (risco de promover configuração errada). Agora `config.js` escolhe o projeto pelo hostname: `*.genesis-gestao.pages.dev` → homologação; domínio oficial → produção. As CSPs autorizam somente os dois projetos. |
| Advisors de segurança (homologação) | Apenas os padrões intencionais (RLS sem políticas + RPCs `security definer`). Proteção de senha vazada exige plano pago: fora do teto R$ 0. |
| Suítes de navegador | `navegador-estabilizacao`, `browser-voluntario`, `meu-cadastro-053`: OK. `estabilizacao-052` é legada e falha no seletor `.gn-map-axis`, removido na revisão do Mapa (A14); cobertura migrada para `navegador-estabilizacao`. |

## Etapas

| Etapa | Situação | Detalhe |
| --- | --- | --- |
| 01 Estabilização | Concluída nesta branch | Tabela acima |
| 02 Connect | Em andamento | Ver seção própria |
| 03 Acolhimento e cuidado pastoral | Pendente | |
| 04 Motor de Cursos | Pendente | |
| 05 Trilha e Gabinete | Pendente | |
| 06 Escola do Batismo | Pendente | |
| 07 Jornada do Genesiano | Pendente | |
| 08 Demais adendos | Pendente | |

## Etapa 02 · Connect (andamento)

| Migração (homologação) | Conteúdo | Conferência |
| --- | --- | --- |
| `20261204231851_adendo15_connect_publico_biblioteca` | Formulário público, aviso versionado, limites, ciência, biblioteca, painel com alertas, indicadores, exportação com 2FA | MD5 dos statements = arquivo |
| `20261204234348_adendo15_connect_publico_janela` | Correção: variável `janela` ambígua (erro 42702 detectado pelo teste) | MD5 = arquivo |
| `20261204234855_adendo15_connect_origem` | Origem do acolhimento = canal da primeira chegada (retornos no histórico) | MD5 = arquivo |

Teste `supabase/tests/adendo15_connect_publico.sql` (transação + ROLLBACK, dados fictícios): 1ª execução revelou o defeito 42702; 2ª revelou a regra de origem; 3ª execução aguardando confirmação do servidor Supabase.

Conferência de MD5: `select md5(array_to_string(statements,E'\n')) from supabase_migrations.schema_migrations where name=...` comparado com `head -c -1 arquivo | md5sum`.

## Próximo passo exato

Reexecutar `supabase/tests/adendo15_connect_publico.sql` e `adendo15_connect_fluxos.sql` (regressão) em homologação. Depois, interface: formulário público "Queremos te conhecer" (A15-03/04/05) com RPC anônima limitada, QR Code por campus e fila para Equipe Pastoral e Connect.
