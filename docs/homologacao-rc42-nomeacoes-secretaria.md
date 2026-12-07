# Homologação 0.5.8-rc.42 · Nomeações: Secretaria com permissão específica (DIR-NOMEACOES-GESTAO-20261207)

Ordem: DIR-NOMEACOES-GESTAO-20261207 (quarto perfil), com a reconciliação SOL-RECONCILIACAO-SECRETARIA-APTIDOES-20261207 (decisões do Diretor de 07/12/2026, 10h09 e 10h11, verificadas pela Sol). Origem: rodada automática da rotina horária. Ambiente: Homologa (`parpcubvauslnoxszdis`, https://homologacao-adendo-15.genesis-gestao.pages.dev/). Nenhuma pessoa real recebeu permissão ou nomeação. Produção intocada.

## 1. Regra implementada

| Operação | Quem pode | Servidor |
| --- | --- | --- |
| Conceder ou revogar a permissão de nomear à Secretaria | Master (qualquer campus) e Gestor do campus, com código do autenticador recente (TOTP) | `secretaria_nomeacao_definir` |
| Receber a permissão | Integrante (vínculo ou liderança vigente) do ministério institucional **Secretaria** (`codigo='secretaria'`) do mesmo campus, Genesiano(a) do campus | `genesis_private.secretaria_do_campus` |
| Nomear/encerrar liderança de ministério e pastor(a) de eixo **do campus** | Secretaria com permissão vigente, no Modo Gestão, com sessão válida, como o Pastor local | `lideranca_nomeador` → `secretaria_nomeadora` |
| Nomear pastor(a) de eixo United | Somente Master (inalterado) | `eixo_lideranca_definir` |

Garantias:

- **Sem poderes de Master/Gestor.** A permissão fica em tabela própria (`genesis_private.nomeacao_permissoes`). Nada é gravado em `atribuicoes_acesso`. A Secretaria não lê dados administrativos nem concede acessos.
- **Anti-autoelevação.** Ninguém concede a si mesmo. A Secretaria e o Pastor local não concedem nem revogam. A autonomeação continua bloqueada.
- **Efeito condicionado.** A permissão vale enquanto a pessoa seguir na Secretaria e no campus. Ao sair, perde o efeito na hora, sem nova operação. A tela mostra "Fora da Secretaria: permissão sem efeito".
- **Auditoria e histórico.** Concessão e revogação passam por `eventos_auditoria`. A revogação grava data e autor e preserva o registro. A repetição com o mesmo `op` é idempotente.
- **Modo Gestão.** A Secretaria com permissão vigente fica elegível ao Modo Gestão (`sessao_elegivel_para_modo`). A elegibilidade não concede leitura: cada operação mantém sua guarda. O Modo Genesiano bloqueia a nomeação.

**Ponto para a Arquitetura.** A Secretaria é identificada pelo vínculo ministerial no componente institucional `secretaria`. É o critério mais estrito compatível com "Secretaria do próprio campo" e não cria nenhuma competência nova. A Arquitetura pode confirmar ou ajustar esse critério ao espelhar a determinação e resolver a divergência CO-0006/LIDERADOS.

## 2. Instrução humana (CI08)

> **Conceder à Secretaria permissão para nomear liderança**
> *Quem:* Master ou Gestor do campus. *Caminho:* Modo Gestão → seletor de campus → **Estrutura institucional** → **Abrir visão do eixo** → painel **Nomear liderança** → bloco **Secretaria autorizada a nomear**.
> 1. Em **Integrante da Secretaria**, escolha a ficha. Só aparecem pessoas da Secretaria deste campus. Para incluir alguém, vincule-o antes em **Equipes ministeriais → Secretaria**.
> 2. Toque em **Conceder permissão** e confirme.
> 3. Informe o código do autenticador quando ele for pedido.
> *Resultado:* "Permissão concedida." A pessoa aparece na lista e passa a nomear liderança neste campus pelo Modo Gestão.
> **Revogar:** na mesma lista, toque em **Revogar** e confirme com o autenticador. *Resultado:* "Permissão revogada. O histórico foi preservado."
>
> **Nomear liderança pela Secretaria autorizada**
> *Quem:* integrante da Secretaria com permissão vigente. *Caminho:* Modo Gestão → **Estrutura institucional** → **Abrir visão do eixo** → **Nomear liderança**. Os passos são os mesmos do Pastor local: escolha a ficha existente, o ministério e a classe, depois toque em **Nomear liderança** ou **Nomear pastor(a) de eixo**. O escopo é somente o próprio campus. A Secretaria não nomeia a si mesma nem pastor(a) United.

O texto está pronto para a futura Central de Instruções (DIR-CENTRAL-INSTRUCOES-HUMANAS-20261207), que ainda aguarda o pacote da Arquitetura.

## 3. Evidências

| Requisito | Teste | Tipo | Situação |
| --- | --- | --- | --- |
| Migração `20261207161939_nomeacoes_secretaria_permissao` (MD5 `2e05a2ac28b99fe6ab44768aa4418226`) | MD5 do arquivo = MD5 registrado no Homologa | Integrado | 🟢 |
| Secretaria sem permissão não nomeia; autoconcessão bloqueada | `supabase/tests/nomeacoes_secretaria.sql` (ROLLBACK) | Integrado | 🟢 |
| Gestor concede só com TOTP recente, só no próprio campus e só a integrante da Secretaria; idempotência; sem duplicidade | idem | Integrado | 🟢 |
| Pastor local e Secretaria não concedem nem revogam; Secretaria não concede acesso administrativo | idem | Integrado | 🟢 |
| Secretaria permitida nomeia liderança e pastor(a) de eixo no campus; recusada no United, fora do campus e para si mesma; Modo Genesiano bloqueia | idem | Integrado | 🟢 |
| Saída da Secretaria tira o efeito; Master revoga; revogada não nomeia; histórico, auditoria, nenhuma atribuição administrativa criada, nenhuma pessoa real | idem | Integrado | 🟢 |
| Regressão rc.38 (Gestor, Pastor local, Master, pastor de eixo, sem permissão) | `nomeacoes_gestao.sql` (ROLLBACK) | Integrado | 🟢. Ajuste: Clara entra como "compartilhada" porque o cenário fictício do Worship já tem líder principal no Vocal (deriva de dados anterior a esta mudança) |
| Bloco "Secretaria autorizada a nomear": validação, confirmação, concessão, revogação, ausência para a Secretaria e no United; 320/390/1440/iPhone 13 | `tests/nomeacoes-gestao.mjs` | Simulado (Chromium) | 🟢 |
| Suítes de navegador | 21 de 22 OK | Simulado | 🟢 |
| `tests/estabilizacao-052.mjs` | Falha conhecida desde a rc.37 | Simulado | 🔴 pré-existente |
| Ensaio do script de reversão | Bloco com exceção forçada (desfeito) no Homologa, sessão manual de 07/12 ~14h: a cláusula da Secretaria sai da elegibilidade ao Modo Gestão, a do Pastor local permanece, as 4 funções `secretaria_*` e a tabela são removidas; estado conferido intacto depois | Integrado | 🟢 |
| Rodapé rc.42 e sha256 na URL oficial | O proxy da sessão automática recusa `*.pages.dev` (HTTP 403) | — | ⚪ |
| Clique real com contas fictícias (Gestor concede com autenticador; Secretaria nomeia) | — | — | ⚪ Work |

## 4. Reversão

- Banco: `supabase/homologacao/reverter-nomeacoes-secretaria.sql` restaura `lideranca_nomeador` e `nomeacoes_contexto` da rc.38, retira a Secretaria da elegibilidade ao Modo Gestão e remove a tabela e as funções novas. As nomeações de teste feitas pela Secretaria continuam no histórico.
- Cliente: `git revert` do commit da rc.42 e nova publicação no Homologa. A interface sem o bloco é compatível com o banco novo, e a interface nova não mostra o bloco se o servidor não devolver `secretaria`.
