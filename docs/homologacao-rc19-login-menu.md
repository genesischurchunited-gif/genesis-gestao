# 0.5.8-rc.19 · Parte B do pacote Menu/GC/Autocadastro (ML04–ML06)

Ordem: DIR-DELIBERACOES-07 (commit 3d67560), DIR-ARQ-MENU-GESTAO-E-LOGIN-20261206. Matriz: `docs/adendos/complemento-menu-gc-autocadastro-matriz-v1.md` (ML04, ML05, ML06). Base: rc.18 (Homologa 76459b0).

## Mudanças

| ID | Mudança | Arquivos |
| --- | --- | --- |
| ML05 | Caixa "Lembrar meu e-mail neste dispositivo", desmarcada por padrão. Após consentimento e login bem-sucedido, guarda somente o e-mail em `localStorage` (`genesis.login.email`). Falha de login não guarda. Desmarcar remove na hora. Sem senha, token ou mudança de sessão (`persistSession:false` mantido). | `public/index.html`, `public/login.js` |
| ML04 | Botões de abrir/fechar o menu móvel: fundo #151515, ícone branco, mínimo 44×44 px, contorno de foco laranja; o de fechar usa X. Antes, o botão de fechar tinha ícone branco sobre a lateral branca. Fechar ao navegar e Esc preservados. | `public/app.css`, `public/app.js` |
| ML06 | Sem alteração de comportamento: formulário nativo, autocomplete, olho dentro do campo, foco e recuperação cobertos por regressão. | — |

Banco: sem migração. Produção: não alterada.

## Testes (API simulada, dados fictícios)

- `tests/login-lembrar-email.mjs` (novo): iPhone 13 emulado e desktop 1440 — padrão desmarcado, sem consentimento nada guardado, falha não guarda, sucesso guarda só o e-mail, reabertura preenchida, desmarcar remove, olho duas vezes preserva valor/foco, links de recuperação/cadastro/Agenda Pública.
- `tests/navegador-estabilizacao.mjs`: novo bloco do menu móvel (fundo, cor, 44 px, foco, X, fechar ao navegar) e verificação de que o login sem consentimento não guarda o e-mail.
- Regressões: login-toque, connect-etapa02, meu-cadastro-053, browser-voluntario, config-ambientes, calendario-gregoriano, sem-null-dom.
- Limitação: Safari em iPhone físico e gerenciador de senhas real dependem da vistoria do Work.

## Reversão

Voltar `homologacao-adendo-15` para 76459b0 (rc.18). Sem migração a desfazer. Quem marcou a opção mantém a chave `genesis.login.email` no navegador; a rc.18 a ignora.
