# 0.5.8-rc.27 · Atalho da Tela de Início preso em versão antiga

Fonte: DIR-ENG-ENTREGA-EFETIVA-HOMOLOGA-20261206 (SOL 065de9f e 5e15986). Sem banco. Produção não alterada.

## Diagnóstico

| Ponto | Constatado |
| --- | --- |
| HTML e scripts na URL oficial | `cache-control: public, max-age=0, must-revalidate` (padrão do Cloudflare Pages) e ETag. Uma navegação nova sempre revalida: por isso a aba nova abria a versão atual. |
| Manifest e service worker | Não existem. Nenhuma camada própria de cache. |
| Atalho da Tela de Início (iOS) | Roda como app separado do Safari. Ao reabrir o ícone, o iOS retoma a página que ficou suspensa na memória e não faz nova navegação; a versão carregada naquele momento (rc.19) continua rodando. **Hipótese** coerente com o relato e com os cabeçalhos; não reproduzida em iPhone físico. |

## Correção

| Mudança | Efeito |
| --- | --- |
| `public/atualizacao.js` | Ao voltar ao app (visibilidade, `pageshow` restaurado, foco, e a cada 10 min), busca `/` sem cache e compara a versão do rodapé. Na tela de login sem senha digitada, recarrega sozinho. Com sessão aberta ou senha digitada, mostra "Nova versão disponível… Atualizar agora", sem recarregar à força. |
| `public/_headers` | `Cache-Control: no-store` para `/` e `/autocadastro/*`: o documento não fica no cache de voltar/avançar nem no cache do navegador. |
| CSP | `connect-src` ganha `'self'` (necessário para consultar `/`). Nenhuma outra origem. |

A sessão continua guardada pelo Supabase Auth; atualizar não apaga conta, dados nem exige recriar o ícone.

## Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `tests/atualizacao-versao.mjs` (iPhone 13 emulado e desktop): mesma versão sem aviso; login recarrega; sessão aberta mostra aviso de 44 px e não recarrega; senha digitada preservada; sem violação de CSP | Navegador, servidor local, dados fictícios | OK |
| 9 suítes padrão + autocadastro, mapa-gc e gc-organograma | Navegador simulado | OK |

Não feito: iPhone físico. O ícone antigo do diretor pode ainda estar com a rc.19 na memória: na primeira vez, fechar o app pelo seletor de apps e abrir de novo (ou puxar para recarregar) carrega a rc.27; a partir dela, as próximas versões são detectadas sozinhas ao voltar ao app.

## Reversão

Reverter o commit desta entrega (remove o script, o aviso, a linha de `_headers` e o `'self'` da CSP).

Homologa oficial: 0.5.8-rc.27 = `cf2fd7a`. Rodapé e SHA-256 de index.html, app.css e atualizacao.js conferidos. `/` e `/autocadastro/` entregam `cache-control: no-store`. Na URL oficial (iPhone 13 emulado e desktop): mesma versão sem aviso; versão publicada simulada como diferente provoca recarga na tela de login; nenhuma violação de CSP.
