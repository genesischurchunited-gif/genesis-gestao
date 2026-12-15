# Ato inaugural 954415a · Master United no Homologa · procedimento r1

Revisão do pacote `40a02e2` (Engenheiro 02), conduzida pelo Engenheiro 01 conforme o parecer `a7cd449` da Arquitetura.
Projeto Supabase: homologação `parpcubvauslnoxszdis`. Produção fora do escopo. Custo adicional: R$ 0.

## 1. O que mudou em relação a 40a02e2

| Item | 40a02e2 | r1 |
| --- | --- | --- |
| Dependência circular | Titular sem papel legado não entra no Modo Gestão. `meu_titular_united()` fica falso **mesmo após a concessão** (comprovado no ensaio, fase `circular`). | `sessao_elegivel_para_modo` aceita o titular Master United vigente, com guarda do contrato RC78. |
| Reversão antes da concessão | Inexistente. | `reverter-delta.sql`: restaura definição e ACL originais das 3 funções nativas, remove as 4 funções do delta, preserva evidências e recusa se houve uso. |
| Custódia | Canal não definido (passos 3–4). | `custodia.sql`, executado pelo Diretor no SQL Editor do projeto. |
| Rótulo no aplicativo | Gravado em campo oculto no painel. | Exibido no cabeçalho: **Modo Gestão · Master United**. |
| Encerramento | `encerrar.sql` | Mantido sem alteração (blob `08ce105`). |

## 2. Papéis

| Quem | Faz | Não faz |
| --- | --- | --- |
| **Diretor** (custódia competente) | Executa os SQL no SQL Editor do Homologa com a própria conta do painel Supabase. | Não clica no botão do ato. |
| **Operadora** | Pessoa distinta do Diretor, com conta própria ativa no Gênesis e 2FA (TOTP) já cadastrado. Entra no aplicativo e clica no botão. | Não recebe senhas, códigos ou acesso ao painel. |
| **Diretor** (beneficiário) | Confere na própria conta o rótulo Master United. | — |
| **Engenheiro 01** | Publica o cliente r1 no Cloudflare de homologação, **somente com o seu OK**. | Não executa nada no Supabase do Homologa. |

**Por que a custódia é competente:** só membros do projeto Supabase, autenticados no painel, executam SQL como proprietário. A origem fica provada pelo acesso ao painel. O digest prova a integridade. O aplicativo não alcança a função de custódia.

## 3. Arquivos (pasta `preparacao/master-inaugural/`)

| Arquivo | Uso |
| --- | --- |
| `diagnostico-base.sql` | Conferência somente leitura da base antes do delta. |
| `delta-r1.sql` | Instalação do delta sobre a base 2745131. A integridade de `aplicar_ato_inaugural` admite só diferença de finais de linha e espaços no fim das linhas. |
| `custodia.sql` | Designação da operadora e da sessão (validade de 30 min). |
| `verificar.sql` | Conferência somente leitura. |
| `encerrar.sql` | Retira o botão depois da concessão. |
| `reverter-delta.sql` | Desfaz o delta **antes** da concessão. |
| `cliente-r1.patch` | `login.js` e `index.html` do botão e do rótulo (publicação no Cloudflare de homologação). |

## 4. Passo a passo

| # | Quem | Onde | Ação | Resultado esperado |
| --- | --- | --- | --- | --- |
| 0 | Diretor → Engenheiro 01 | Chat | Autoriza publicar o cliente r1 no Cloudflare de homologação. | Engenheiro 01 informa o SHA publicado e o hash de `login.js`. |
| 1a | Diretor | SQL Editor do Homologa | Executa `diagnostico-base.sql` (somente leitura). | `normalizado_confere = true`. Se `false`, pare e me envie a linha. |
| 1 | Diretor | SQL Editor do Homologa | Cola **todo** o `delta-r1.sql` e executa. | `Success. No rows returned`. Qualquer erro reverte tudo; pare e me envie a mensagem. |
| 2 | Operadora | Celular ou computador, **um único aparelho** | Abre `https://homologacao-adendo-15.genesis-gestao.pages.dev/?ato=954415a`, entra com e-mail e senha e mantém a tela aberta. | Vê o botão **Confirmar ato inaugural 954415a**. Não clica ainda. |
| 3 | Diretor | SQL Editor | Abre `custodia.sql`. Troca só os dois textos entre « »: o e-mail da operadora e o e-mail da sua conta pessoal. Executa. Não salva o arquivo preenchido. | Uma linha com `954415a`, `valida_ate` (+30 min), `operadora_distinta = true` e `designacao_ativa = true`. Guarde o print. |
| 4 | Operadora | Mesma tela do passo 2 (até `valida_ate`) | Clica em **Confirmar ato inaugural 954415a** e digita o código do autenticador. | Mensagem **Ato registrado. Recibo: …**. O botão fica desativado. |
| 5 | Diretor | SQL Editor | Executa `verificar.sql` com o seu e-mail entre « ». | Todas as colunas booleanas = `true`. |
| 6 | Diretor | Aplicativo de homologação, com a **conta pessoal** | Entra. Se a tela indicar Modo Genesiano, toca **Entrar no Modo Gestão**. | Cabeçalho: **Modo Gestão · Master United**. |
| 7 | Diretor | SQL Editor | Executa `encerrar.sql`. | `Success`. O botão do ato deixa de funcionar. O Master United permanece. |

### Mensagens de recusa do passo 3

| Mensagem | O que fazer |
| --- | --- |
| Preencha os dois e-mails entre « » | Substituir os dois textos. |
| Operadora sem 2FA (TOTP) verificado | Operadora cadastra o autenticador no aplicativo; repetir. |
| Operadora com mais de uma sessão | Operadora toca **Sair**, entra de novo em um só aparelho; repetir. |
| Operadora sem sessão recente | Operadora entra de novo (passo 2); repetir em até 20 min. |
| Operadora e titular devem ser pessoas distintas | Conferir os e-mails. |
| O ato 954415a já foi usado | Nada a fazer: rodar `verificar.sql`. |

Se a validade de 30 min vencer antes do passo 4, repita os passos 2 e 3. A nova custódia substitui a anterior não usada.

## 5. Reversão

| Momento | Ação |
| --- | --- |
| Depois do passo 1 e antes do passo 4 | Executar `reverter-delta.sql`. Esperado: `REVERSAO_DELTA_OK`. A base 2745131 fica idêntica à instalação de 14/12. Se houve custódia, a designação e o digest ficam guardados como evidência. |
| Depois do passo 4 | A reversão do delta recusa a execução. A retirada da concessão é decisão institucional, fora deste pacote. |
| Cliente r1 | Republicar a versão anterior do `login.js` (rc.78) no Cloudflare de homologação. |
