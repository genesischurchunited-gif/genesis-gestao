# 0.5.8-rc.19 · Pacote Menu/GC/Autocadastro · Parte B (login e botão do menu móvel)

Fonte: `docs/adendos/complemento-menu-gc-autocadastro-v1.md` (Menu e login) e matriz v1.1 (ML04–ML06). Sem banco, sem migração. Produção não alterada.

| ID | Mudança | Situação |
| --- | --- | --- |
| ML04 | Botão do menu: fundo preto, ícone branco, alvo mínimo de 44 px, foco visível, `appearance:none` para o Safari. Mantidos `aria-expanded`, rolagem e fechamento ao navegar. | 🟡 testado em navegador simulado (390 px); iPhone físico pendente (vistoria do Work) |
| ML05 | Opção "Lembrar meu e-mail neste dispositivo", desmarcada por padrão. Guarda só o e-mail (`genesis.lembrarEmail`), só após login bem-sucedido com a opção marcada. Desmarcar remove na hora. Nunca guarda senha ou token. Política de sessão inalterada. Se o navegador bloquear o armazenamento, o login segue. | 🟢 navegador simulado |
| ML06 | Formulário nativo com `autocomplete` `username` e `current-password`; olho dentro do campo e foco preservados; Entrar, Cadastro, recuperação e Agenda Pública mantidos. Nenhuma promessa de salvamento pelo navegador. | 🟡 simulado; Safari/iOS e gerenciador de senhas reais pendentes (vistoria do Work) |

## Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `tests/login-toque.mjs` (iPhone 13 emulado): padrão desmarcado, falha não guarda, sucesso guarda só o e-mail, nova visita preenche, desmarcar remove, sem senha, armazenamento bloqueado | Navegador com API simulada e credenciais fictícias | OK |
| `tests/navegador-estabilizacao.mjs` bloco ML04 (390 px): fundo preto, ícone branco, 44 px, `aria-expanded`, fecha ao navegar | Navegador com API simulada | OK |
| 8 suítes de navegador padrão | Navegador com API simulada | OK |

## Reversão

Reverter o commit desta entrega. Valores já guardados ficam inertes; para limpar: `localStorage.removeItem('genesis.lembrarEmail')` no dispositivo.

Homologa oficial: 0.5.8-rc.19 = `16b62c0`. Rodapé e SHA-256 de index.html, login.js e app.css conferidos na URL oficial.
