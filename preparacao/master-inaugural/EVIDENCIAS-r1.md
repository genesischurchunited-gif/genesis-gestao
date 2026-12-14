# Evidências do ensaio isolado · ato inaugural 954415a · r1

Data: 14/12/2026. Responsável: Engenheiro 01. Log integral: `evidencia-isolado-r1.log` (contas fictícias `@exemplo.invalid`).

## Ambiente isolado (R$ 0, somente loopback no contêiner da sessão)

| Componente | Versão / origem |
| --- | --- |
| Banco | PostgreSQL 16 local, papéis `anon`, `authenticated`, `service_role`, `supabase_auth_admin`. |
| Autenticação | **Supabase Auth (GoTrue) v2.182.0**, compilado da tag oficial, com as migrações próprias do esquema `auth`. |
| Esquema | Base 0.4.1 (`homologacao-0-5`) + catálogo institucional + 90 migrações do repositório ≥ 20261201 (RC78). |
| Pacote | Base `2745131` (`instalar-inativo.sql`, blob `a5e286c`) + delta. |
| Gateway | Papel do Kong/PostgREST: valida a assinatura HS256 do token emitido pelo Auth, recusa token vencido e executa a RPC com o papel e os claims **do próprio token**. Nenhum claim é criado. |
| Interface | Aplicativo real (`public/` RC78 + `cliente-r1.patch`) no Chromium, 390×844. |
| TOTP | Fator cadastrado no Auth; código RFC 6238 calculado do segredo do cadastro e verificado pelo Auth (`aal2`, `amr.totp`). |

## Resultado: 54/54 verificações + reversão

| Fase | Delta | Resultado | Conclusão |
| --- | --- | --- | --- |
| `circular` | 40a02e2 original | 6/6 | A concessão ocorre, mas o titular sem papel legado não entra no Modo Gestão e `meu_titular_united() = false`. Confirma o defeito apontado em `a7cd449`. |
| `r1` | delta-r1 | 33/33 | Fluxo completo com negativas, concessão, auditoria, uso pelo titular, reversão recusada e encerramento. |
| `validade` | delta-r1 | 6/6 | Designação vencida e designação revogada negam a concessão. |
| `interface` | delta-r1 + cliente r1 | 9/9 | Botão, diálogo TOTP, recibo e rótulo no cabeçalho do titular. |
| `reversão` | delta-r1 | OK | Catálogo e dados `pa_v02` idênticos à base 2745131 (818 itens comparados). |

### Concessão e auditoria (fase r1)

| Evidência | Valor verificado |
| --- | --- |
| Recibo | UUID devolvido por `confirmar_ato_954415a()`; a repetição devolve o mesmo recibo. |
| Auditoria | Um evento `master_inaugural` em `eventos_auditoria`: ator = usuário da operadora; `registro_id` = `operacao_id` = recibo; entidade `assignment`; resultado `sucesso`. |
| Journal | Uma linha com `op` = recibo e revisão 1. |
| `verificar.sql` | 7/7 conferências verdadeiras para o titular; `recibo_e_da_minha_conta = false` para outra conta. |
| Autorização ministerial real | `nomeacoes_contexto(eixo, campus).pode_nomear = true` para o titular em Modo Gestão, via `lideranca_nomeador`. |

### Negativas comprovadas

| Situação | Resultado |
| --- | --- |
| Anônimo chama `confirmar_ato_954415a` ou `meu_titular_united` | 401 |
| Operadora em `aal1` | 403 |
| Operadora `aal2` sem designação | 403 |
| Custódia sem 2FA verificado da operadora | Recusada |
| Custódia com operadora = titular | Recusada |
| Terceira pessoa `aal2` | 403 |
| Beneficiário `aal2` tenta confirmar | 403 |
| Operadora em outra sessão `aal2` | 403 |
| Designação vencida ou revogada | 403 |
| Segunda concessão | 403 |
| Titular em Modo Genesiano | Master United inativo |
| Reversão do delta após uso | Recusada |
| Segunda instalação do delta | Recusada |
| Segunda reversão | Recusada |

## Limitações

| Ponto | Situação |
| --- | --- |
| Gateway local no lugar de Kong/PostgREST | Mesmo contrato de claims. Não testa limites de taxa nem cabeçalhos do Supabase hospedado. |
| Interface pelo gateway | Só RPCs são atendidas. Consultas diretas a tabelas do painel ficam sem resposta; não afetam o fluxo do ato. |
| Homologa real | Não executado: o Diretor executa (passos 1, 3, 5 e 7). |
| Retirada da concessão depois do uso | Fora do pacote; decisão institucional. |
| Tela inicial do titular | Com o Master United, o cabeçalho indica Modo Gestão, mas o conteúdo ainda mostra a página inicial genesiana: o perfil Master não habilita itens de menu nesta fase. Isso não afeta a concessão. |
