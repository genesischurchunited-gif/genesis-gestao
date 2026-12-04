# Candidata 0.5.7 · Auditoria de 04/12/2026

Branch `claude/auditoria-2026-12-04`, a partir de `main` em `762815e`. Responsável pela implementação: Claude (DEC-011). Sem alterações de banco. As migrações foram apenas lidas de produção e versionadas.

## Escopo

| Achado | Alteração |
| --- | --- |
| AUD-006 | `supabase-js` 2.119.2 copiado de `dist/umd/supabase.js` do pacote oficial do npm para `public/vendor/supabase-js-2.119.2.js`, com a licença MIT em `public/vendor/supabase-js-LICENSE.txt`. SHA-384 do arquivo: `A97u3Qnt9GZHURO9YJZRe7VQgGUeFzcv6I1oIGnUTxQrCxnpQMwR0/G8F2zt9abZ`. Script embutido da tela de login movido sem alterações para `public/login.js`. CSP de `index.html`, `autocadastro/`, `recuperar-senha/` e `agenda-publica/` sem `https://cdn.jsdelivr.net`. `index.html` sem `'unsafe-inline'` em `script-src`. `style-src 'unsafe-inline'` permanece. |
| AUD-007 | `supabase/migrations/` passa a conter as 15 migrações registradas em produção, copiadas de `supabase_migrations.schema_migrations` com conteúdo idêntico (MD5 conferido). As quatro do A14 foram renomeadas para os identificadores de produção. `20261129172623` perdeu um `;` excedente que não existe no banco. Nenhuma migração foi aplicada. |
| AUD-008 | `STATUS.md`, AUD-003 e índice de adendos atualizados. |

O atributo `integrity` não foi usado no arquivo do próprio domínio: quem altera o site altera também o HTML, e o atributo impediria a injeção do stub nos testes de navegador.

## Testes

Chromium headless, servidor local com `public/`, API Supabase simulada pelos testes do repositório. A interceptação dos testes passou de `https://cdn.jsdelivr.net/*` para `*/vendor/supabase-js-*`.

| Teste | Resultado |
| --- | --- |
| `tests/browser-voluntario.mjs` | OK |
| `tests/meu-cadastro-053.mjs` | OK |
| `tests/navegador-estabilizacao.mjs` | OK, inclusive Modo Genesiano, acesso ao Modo Gestão e conta comum |
| `tests/estabilizacao-052.mjs` | Falha também em `main` sem alterações (AUD-009). Não decorre desta candidata. |

Pendentes antes da publicação: carregamento real no Cloudflare de homologação com a biblioteca local, login autenticado com conta de teste, verificação de ausência de violações de CSP no console e teste em Safari/iOS.

## Reversão

Restaurar `public/index.html`, `public/autocadastro/index.html`, `public/recuperar-senha/index.html` e `public/agenda-publica/index.html` da 0.5.6 (`6c24d7b`) e republicar. `public/login.js` e `public/vendor/` podem permanecer sem efeito. Não há dependência de banco.
