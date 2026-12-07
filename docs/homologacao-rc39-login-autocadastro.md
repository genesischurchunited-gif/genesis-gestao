# Homologação 0.5.8-rc.39 · Login, autocadastro e recuperação de senha

Ordens da Central Operacional atendidas: DIR-LOGIN-CADASTRE-SE, DIR-AUTOCADASTRO-ENTRADA-LOGIN (com o complemento da recuperação de senha e o vocabulário "campos" da Agenda Pública) e DIR-ARQ-MENU-GESTAO-E-LOGIN (lembrar e-mail no iPhone). Ambiente: Homologa (https://homologacao-adendo-15.genesis-gestao.pages.dev/). Sem migração. Sem dados reais. Produção intocada.

## 1. Mudanças

| Ordem | Tela | Antes | Agora |
| --- | --- | --- | --- |
| DIR-LOGIN-CADASTRE-SE | Login `/` | Link textual de autocadastro | Botão secundário **Cadastre-se** → `/autocadastro/` (44 px de toque) |
| DIR-AUTOCADASTRO-ENTRADA-LOGIN | `/autocadastro/` | "Trocar igreja" visível antes da escolha | Faixa **Já sou cadastrado · Entrar** abaixo de **Continuar**; **Trocar igreja** só aparece depois da escolha e volta à seleção |
| Complemento | `/recuperar-senha/` | Link "Voltar para entrar" | Faixa **Voltar ao login**, no mesmo padrão |
| Complemento (vocabulário) | `/agenda-publica/` | "Todos os campus" | "Todos os campos" |
| DIR-ARQ-MENU-GESTAO-E-LOGIN | Login, "Lembrar meu e-mail" | Caixa ficava marcada mesmo quando o navegador recusava guardar | Teste de gravação ao marcar; se o navegador recusar, a caixa desmarca e aparece aviso discreto. O login continua |

**Lembrar e-mail no iPhone.** O código guardava o e-mail corretamente após login com sucesso. No iOS, o Safari e o atalho da Tela de Início guardam dados em áreas separadas: o e-mail lembrado no Safari não aparece no atalho, e vice-versa. Navegação privada também recusa a gravação; agora a pessoa vê o aviso. Senha nunca é guardada.

## 2. Onde testar

1. Abrir https://homologacao-adendo-15.genesis-gestao.pages.dev/ → botão **Cadastre-se** abaixo do formulário.
2. Em `/autocadastro/`: faixa **Já sou cadastrado · Entrar**; escolher a igreja → **Continuar** → **Trocar igreja** aparece no rodapé.
3. Em `/recuperar-senha/`: faixa **Voltar ao login**.
4. Em `/agenda-publica/`: filtro **Todos os campos**.
5. No iPhone: marcar **Lembrar meu e-mail**, entrar, sair e reabrir **no mesmo app** (Safari ou atalho).

## 3. Evidências (DEC-012)

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `tests/login-autocadastro-rc39.mjs` (320, 390, 1440 px e iPhone 13 emulado; armazenamento bloqueado) | Simulado (navegador, API simulada) | 🟢 |
| `tests/login-toque.mjs` (lembrar e-mail, armazenamento bloqueado desmarca e avisa) | Simulado | 🟢 |
| `tests/navegador-estabilizacao.mjs` (link Cadastre-se atualizado) | Simulado | 🟢 |
| Regressão das 20 suítes de navegador | Simulado | 🟢 19 · 🔴 1 pré-existente (`estabilizacao-052`, falha também na rc.37) |
| Rodapé, SHA e sha256 dos arquivos servidos no Homologa | Integrado (URL oficial) | 🟢 |
| iPhone físico (Safari e atalho da Tela de Início) | Não executado | ⚪ — Work |

## 4. Publicação

SHA publicado: `a4b7cd9` (branch `homologacao-adendo-15`, Cloudflare Pages: sucesso). Rodapé servido: `versão 0.5.8-rc.39`.

| Arquivo servido | sha256 = git |
| --- | --- |
| `/` | 🟢 |
| `login.js` | 🟢 |
| `autocadastro.js` | 🟢 |
| `pessoas.css` | 🟢 |
| `autocadastro/` | 🟢 |
| `recuperar-senha/` | 🟢 |
| `agenda-publica/` e `agenda-publica.js` | 🟢 |

A primeira leitura de `/` e `pessoas.css` trouxe a cópia anterior do cache da CDN; a releitura confirmou igualdade.

## 5. Dependências que não bloqueiam a rc.39

- **Catálogo de habilidades (ARQUITETURA, aptidões).** Não existe catálogo no banco. O Prompt Mestre §11 define as regras (múltipla escolha, catálogo único, United e campus autorizado incluem, só United exclui), mas não os itens. A Engenharia não inventa a lista; o autocadastro mantém o campo livre "Aptidões" até a Arquitetura ou o diretor fornecer os itens.

## 6. Reversão

Reverter o commit da rc.39 na branch de homologação e republicar. Sem migração a desfazer.

## 7. Encaminhamentos

- **Work:** homologação visual nas quatro telas e teste no iPhone físico (Safari e atalho).
- **Codex:** revisão de `public/login.js`, `public/autocadastro.js` e testes.
