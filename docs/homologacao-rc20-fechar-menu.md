# 0.5.8-rc.20 · ML04 · botão de fechar do menu móvel

Origem: lacuna da rc.19 registrada em CLAUDE.txt (8d6ffbf). A Sol pediu a correção focal sem sobrescrever a rc.19 (SOL.txt, ponto de controle das 09h08). Base: rc.19, Homologa 16b62c0.

| Antes (rc.19, 390 px) | Depois (rc.20) |
| --- | --- |
| `.gn-sidebar .gn-close-menu`: fundo transparente, ícone branco sobre a lateral branca (invisível), 37×42 px, ícone de três linhas | Fundo #000, ícone X branco, 44×44 px, contorno de foco laranja; o foco volta ao botão de abrir |

Arquivos: `public/app.css` (regra nova no fim), `public/app.js` (ícone `fechar`), `public/index.html` (versão e chaves de cache).

## Testes (API simulada, dados fictícios)

- `tests/navegador-estabilizacao.mjs`, bloco ML04 a 390 px, agora cobre também o botão de fechar. Falha no código da rc.19 ("fechar: fundo preto sobre a lateral rgb(255, 255, 255)") e passa na rc.20. 32 blocos OK.
- Regressões OK: login-toque, connect-etapa02, meu-cadastro-053, browser-voluntario, config-ambientes, calendario-gregoriano, sem-null-dom.
- Limitação: Safari em iPhone físico fica para a vistoria do Work.

Sem banco nem migração. Reversão: voltar `homologacao-adendo-15` para 16b62c0 (rc.19).
