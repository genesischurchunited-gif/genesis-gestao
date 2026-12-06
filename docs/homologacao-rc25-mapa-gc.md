# 0.5.8-rc.25 · Pacote Menu/GC/Autocadastro · Parte E (mapa do GC)

Fonte: `docs/adendos/complemento-menu-gc-autocadastro-v1.md` (GC, Deliberação 05) e matriz v1.1 (GC06–GC09). Sem banco, sem migração. Produção não alterada.

| ID | Mudança | Situação |
| --- | --- | --- |
| GC06 | Botão "Escolher no mapa" no formulário administrativo do GC (após Longitude). Mapa prateado (raster OSM em tons de cinza), mira central, arrastar, setas e +/− no teclado, botões de 44 px. "Usar este ponto" exige zoom ≥ 15 e copia latitude/longitude (6 casas) para o formulário; gravar continua dependendo de Salvar. Script carregado só ao abrir (`/mapa-gc.js`). | 🟢 simulado |
| GC07 | Coordenadas manuais continuam disponíveis e independentes do mapa. O servidor já valida par completo e faixas (`gcs_check`, `gcs_latitude_check`, `gcs_longitude_check`); nenhuma regra nova. Com o mapa desligado ou indisponível, o formulário segue manual com aviso. | 🟢 simulado |
| GC08 | O mapa existe só no formulário de gestão do GC; não há nova exposição de coordenadas a outros perfis. Abre sempre numa região pública (país do campus ou América do Sul) e nunca centraliza sozinho numa coordenada salva. | 🟢 simulado |
| GC09 | Blocos do OpenStreetMap com atribuição visível e link de direitos; referer limitado à origem (`strict-origin`); só blocos visíveis, sem pré-carga; CSP `img-src` restrita a `tile.openstreetmap.org`. Busca de endereço (Nominatim) desligada: não há como garantir o limite global de 1 req/s nem a privacidade. Provedor configurável em `genesisConfig.mapaBlocos` (`false` desliga). | 🟡 simulado; carga real dos blocos não conferida: a rede deste contêiner recusa tile.openstreetmap.org (proxy 403). Uso em volume exige provedor próprio ou contratado, fora do teto de R$ 0, ou manter o volume baixo da política de uso do OSM |

## Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `tests/mapa-gc.mjs` (iPhone 13 e desktop): zoom inicial, no máximo 12 blocos, referer só da origem, atribuição, exigência de zoom 15, teclado, alvos de 44 px, nenhuma chamada externa além dos blocos, falha com mensagem, mapa desligado | Navegador com blocos simulados | OK |
| `tests/navegador-estabilizacao.mjs`, bloco "Mapa do GC · formulário": carga sob demanda, zoom 3, não centraliza na coordenada salva, valor do formulário preservado | Navegador simulado | OK |
| 8 suítes padrão + `autocadastro-confirmacao` | Navegador simulado | OK |

Não feito: iPhone/Safari físico.

## Reversão

Reverter o commit desta entrega (remove o botão, o script e a origem de imagens da CSP; coordenadas manuais continuam).

Homologa oficial: 0.5.8-rc.25 = `34f570a`. Rodapé e SHA-256 de index.html, app.js, app.css e mapa-gc.js conferidos na URL oficial. Carga dos blocos no navegador real fica para a vistoria do Work (abrir um GC no Modo Gestão > Escolher no mapa).
