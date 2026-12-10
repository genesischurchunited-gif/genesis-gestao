# Homologação · Teatro V01

Pacote ARQ-TEATRO-INTERCESSAO-PACOTES-V01-20261209, aceite visual DIR-ACEITE-VISUAL-TEATRO-INTERCESSAO-V01-20261209 e fila SOL-ENG01-FILA-CONTINUA-20261209. Versão 0.5.8-rc.78 · Homologa (`homologacao-adendo-15`) · Supabase de homologação · dados fictícios · R$ 0. Sem produção.

## 1. O que entra

| Item | Regra implementada |
| --- | --- |
| Apresentação pontual | `apresentacao_salvar`: sem escala recorrente. Vinculada a culto ou evento existente (ocorrência + dia), usa a atividade que já está na Agenda e não cria outra. Sem vínculo, cria atividade **única e interna** (`visibilidade='liderancas'`, tipo de Agenda `apresentacao` do campus). Uma apresentação prevista por atividade. Edição exige `versao` (concorrência, 40001). O vínculo não muda depois de criado. |
| Cancelamento | `apresentacao_cancelar` com motivo. Apresentação própria cancela também a atividade da Agenda. Histórico preservado. |
| Elenco | `apresentacao_elenco_definir`: só integrantes com vínculo ativo no Teatro do campus e sem pendência de serviço (`servico_pendencias`). Saída do elenco grava `removido_em` (histórico). `versao` obrigatória. |
| Ensaios | Motor de ensaios do Worship reaproveitado (`ensaio_salvar`). Dança e Teatro: só a liderança vigente, sem culto, com apresentação opcional (do mesmo ministério e campus, ensaio antes dela), convocados explícitos ou o elenco por padrão, todos com vínculo ativo. Local: espaço interno (reserva com a regra de conflito vigente) **ou** local externo (3–200 caracteres, sem reserva). O ensaio conjunto continua só Vocal + Instrumental. Worship recusa local externo, apresentação e convocação explícita. |
| Leitura | `teatro_painel` (liderança vigente), `minhas_apresentacoes` (quem está no elenco, em Minha escala), `ensaios_painel` e `meus_ensaios` com apresentação e local externo. |
| Tela | Teatro (Modo Gestão, Equipes): Painel, Apresentações, Elenco, Ensaios, Agenda, Histórico. Minha escala mostra "Minhas apresentações". Ensaios ministeriais ganham o formulário da Dança. |
| Segurança | Tabelas novas com RLS e sem privilégio direto. RPCs só para `authenticated`; `anon` revogado. Autorização no servidor por campus e liderança vigente. Auditoria e idempotência em todas as escritas. |

Migração `20261210000731_teatro_apresentacoes_ensaios`. Reversão `supabase/homologacao/reverter-teatro-apresentacoes-ensaios.sql` (para se houver dados do Teatro; restaura as funções do Worship B5b).

## 2. Matriz T01–T15

| ID | Critério | Situação | Evidência |
| --- | --- | --- | --- |
| T01 | Catálogo e liderança próprios | 🟢 | `teatro_v01.sql` |
| T02 | Apresentação pontual sem escala recorrente | 🟢 | `teatro_v01.sql` (sem `escala_designacoes`; atividade única interna) |
| T03 | Vínculo existente sem duplicar evento | 🟢 | `teatro_v01.sql` (contagem de atividades igual; uma por atividade) |
| T04 | Elenco elegível e ficha única | 🟢 | `teatro_v01.sql`; Chromium (pendente desabilitado) |
| T05 | Menor autorizado / negado sem autorização | 🟡 | Negado sem autorização 🟢. **Autorizado: bloqueado** — não há registro de autorização do responsável para serviço; `servico_pendencias` sempre devolve a pendência para menor. Depende de decisão da Arquitetura sobre o mecanismo. |
| T06 | Ensaio com data, hora, participantes e apresentação opcional | 🟢 | `teatro_v01.sql`; Chromium |
| T07 | Espaço interno livre: reserva única | 🟢 | `teatro_v01.sql` |
| T08 | Conflito impede reserva e convocação | 🟢 | `teatro_v01.sql` (23P01, nada gravado); Chromium (mensagem do servidor) |
| T09 | Local externo sem reserva interna | 🟢 | `teatro_v01.sql`; Chromium |
| T10 | Agenda dos convocados, deduplicação, atualização e cancelamento | 🟢 | `teatro_v01.sql` (meus_ensaios, minhas_apresentacoes, cancelamento libera) |
| T11 | Habilitação seletiva e regressão do Worship conjunto | 🟢 | `teatro_v01.sql`; regressão `worship_b5b_ensaios.sql` 🟢; `tests/ensaios-worship.mjs` 🟢 |
| T12 | Campus e autorização negativos no servidor | 🟢 | `teatro_v01.sql` (42501 para integrante, terceiro, outro campus) |
| T13 | Histórico e concorrência | 🟢 | `teatro_v01.sql` (40001 com versão antiga; histórico do elenco) |
| T14 | Responsividade 320/390/1440 e Safari físico | 🟡 | Chromium 🟢 em iPhone 13 (emulado), 320, 390, 1440 (`tests/teatro-v01.mjs`, alvos ≥ 44 px, sem rolagem horizontal). Safari físico ⚪ (Work). |
| T15 | CI08 e reversão | 🟡 | Reversão escrita; ensaio em transação pendente de confirmação da ferramenta do Supabase (ver §3). CI08 humano: Work. |

## 3. Testes

| Teste | Resultado |
| --- | --- |
| `supabase/tests/teatro_v01.sql` (9 usuários fictícios, rollback por exceção) | 🟢 TESTE_OK |
| `supabase/tests/worship_b5b_ensaios.sql` (regressão; isolamento dos vínculos piloto) | 🟢 TESTE_OK |
| `tests/teatro-v01.mjs` (Chromium, RPCs simulados) | 🟢 4 telas |
| `tests/ensaios-worship.mjs` (regressão) | 🟢 4 telas |
| `tests/navegador-estabilizacao.mjs` (cópia sem o bloco do autocadastro do 02) | 🟢 exit 0 |
| Reversão em transação | ⚪ aguardando confirmação da ferramenta |

## 4. Limites

- Sem audição e sem regra adicional (pacote §Limites).
- T05 autorizado depende de um registro de autorização do responsável para serviço, que não existe na plataforma.
- Safari físico e CI08 humano ficam com o Work.
