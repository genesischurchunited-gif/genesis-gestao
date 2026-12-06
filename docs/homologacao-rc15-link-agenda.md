# 0.5.8-rc.15 · "Ver agenda pública" no estilo institucional

Ordem: DIR-GENESIANO-SEM-NULL-AGENDA-VISUAL-20261206, item 1 do PAINEL-PENDENCIAS-RC14-20261206 (SOL.txt, Central 7508c25). Base: rc.14 (`cb94c77`).

## Causa e correção

| Item | Antes (rc.14) | Depois (rc.15) |
| --- | --- | --- |
| Elemento | `<a href="/agenda-publica/">` sem classe, no painel Próximas atividades do Início Genesiano | Mesmo link com a classe `gn-link-button` |
| Aparência | Azul e sublinhado (padrão do navegador) | Botão institucional: fundo `#161616`, texto branco, raio 7px, peso 650 (igual ao botão "Ver agenda") |
| Destino | `/agenda-publica/` | `/agenda-publica/` (inalterado) |
| Quem vê | Conta sem Agenda interna (sem campus no mapa) | Inalterado |
| Acessibilidade | Link nativo | Link nativo, área de toque ≥ 44px, contorno laranja no foco por teclado |

Arquivos: `public/app.js` (classe no link), `public/app.css` (regra `.gn-link-button`), `public/index.html` (chaves de cache de `app.js` e `app.css` e rodapé rc.15). Sem regra de negócio, sem banco, sem migração.

## Testes

| Teste | Resultado |
| --- | --- |
| `navegador-estabilizacao` (novo bloco: destino, classe, cor branca, fundo, sem sublinhado, altura ≥ 44px) | 27 blocos OK; o mesmo teste falha na rc.14 |
| `connect-etapa02`, `login-toque`, `meu-cadastro-053`, `browser-voluntario`, `config-ambientes`, `calendario-gregoriano`, `sem-null-dom` | OK |

Limite: o teste é simulado. Na conta simulada há campus no mapa, então o bloco insere o link com a classe no painel real para medir o estilo e confere no código que o link é gerado com essa classe. Validação no iPhone com conta Genesiano comum fica com a vistoria do Work.

Evidência: `docs/evidencias/rc15-link-agenda/antes-390.png` e `depois-390.png`.

## Integração ao Homologa oficial

- Merge `38e43ec` em `homologacao-adendo-15` (sobre `cb94c77`), pela diretriz do diretor de integrar candidatas testadas sem parecer prévio. Código igual ao do commit `f4ea485` da branch de trabalho.
- Cloudflare "success": link fixo https://e0de7183.genesis-gestao.pages.dev; endereço oficial https://homologacao-adendo-15.genesis-gestao.pages.dev serve rodapé 0.5.8-rc.15, e `index.html`, `app.js`, `app.css`, `config.js` e `agenda.js` são iguais ao Git.

## Reversão

Voltar `homologacao-adendo-15` para `cb94c77` (rc.14). Sem migração a desfazer.
