# 0.5.8-rc.23 · Pacote Menu/GC/Autocadastro · Parte C (estrutura do menu Gestão)

Fonte: `docs/adendos/complemento-menu-gc-autocadastro-v1.md` (Menu e login), protótipo `docs/prototipos/21-menu-login.html` e matriz v1.1 (ML01–ML03). Sem banco, sem migração. Produção não alterada.

## Novo menu Gestão (mesmas rotas e a mesma guarda `allowedPage`; nenhum acesso novo)

| Ordem | Entrada | Rotas |
| --- | --- | --- |
| 1 | Visão geral | `#inicio` |
| 2 | Agenda | `#agenda` |
| 3 | Genesianos | subrotas existentes (painel, relação, novo cadastro, aprovações, vida eclesiástica) |
| 4 | Área Pastoral | `#pastoral` (Equipe Pastoral), `#trilha` (Trilha e Gabinete) |
| 5 | Estrutura Institucional | `#estrutura` (Campus), `#espacos`, `#cultos`, `#mapa`, `#processos`, `#funcoes` |
| 6 | Grupos de Crescimento | `#gcpainel`, `#gcs`, `#gcdiretorio` |
| 7 | Ministérios | catálogo real por eixo: Visão geral do eixo (`#eixo/<id>`) e componentes com rota autorizada. O GC não se repete (tem grupo próprio). |
| 8–10 | Cursos, Cadastro Base, Configurações | `#cursos`, `#cadastrobase`, `#configuracoes` |

- Grupos sem item autorizado não aparecem. Área Pastoral não é perfil nem ministério novo e não concede leitura de parecer.
- Trilha e Batismo passam a abrir suas rotas existentes dentro do eixo (Ministérios e modo Eixos). Antes, apareciam no eixo sem link. A Escola do Batismo sai do topo do menu Gestão e fica em Ministérios › Acolhimento e Integração, como no protótipo.
- Modo Eixos, Modo Genesiano, campus inicial, menu móvel e Agenda preservados. Incorpora a rc.21 (outra sessão do Claude): o grupo "Grupos de Crescimento" fica com o mesmo conteúdo, agora dentro da estrutura completa; o botão de fechar da rc.20 é mantido.

| ID | Situação |
| --- | --- |
| ML01 | 🟢 navegador simulado |
| ML02 | 🟡 guardas reutilizadas e testadas com o perfil de gestão simulado; perfis pastor designado, Secretaria e integrante dependem da vistoria com contas fictícias |
| ML03 | 🟢 navegador simulado (catálogo simulado com eixo de Acolhimento) |

## Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `tests/navegador-estabilizacao.mjs` bloco ML01–ML03: ordem do menu, conteúdo de Estrutura Institucional, Área Pastoral e GC, Ministérios por eixo sem GC duplicado, componente sem rota oculto, navegação para `#batismo`, modo Eixos com Trilha/Batismo | Navegador com API simulada | OK |
| 8 suítes de navegador padrão | Navegador com API simulada | OK |

## Reversão

Reverter o commit desta entrega (menu volta ao formato da rc.22 (sessão paralela)).

Homologa oficial: 0.5.8-rc.23 = `8de53bb`. Rodapé e SHA-256 de index.html, app.js, app.css, gc-painel.js e login.js conferidos na URL oficial; o código das rc.20–rc.22 da sessão paralela está contido e também foi conferido nesses arquivos.
