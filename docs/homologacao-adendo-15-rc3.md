# Homologação · Adendo 15 · 0.5.8-rc.3 (Etapa 02 · Connect)

Ambiente: Supabase de homologação `parpcubvauslnoxszdis`; prévias `*.genesis-gestao.pages.dev` (configuração por hostname em `public/config.js`). Produção não alterada.

## Entregas

| Requisito | Implementação | Arquivos |
| --- | --- | --- |
| A15-03 | Formulário público sem login, por campus, origem e celebração no link; QR Code gerado localmente por origem; ativação pela liderança só com aviso publicado | `public/conhecer/*`, `public/qr.js`, `public/connect.js`, migração `20261204231851` |
| A15-04 | Quatro categorias, intenção, telefone, aviso de privacidade versionado com ciência, menor com ciência do responsável; sem batismo e sem GC | idem |
| A15-05 | Deduplicação com resposta neutra, histórico de autoatendimento, origem = primeira chegada | migrações `20261204231851`, `20261204234855` |
| A15-07 | Alertas calculados no servidor (`connect_situacao`): 24 h, contato semanal, avaliar, tentativas sem resposta, encerramento automático | `20261204231851` |
| A15-08 | Ciência da liderança em contatos encerrados; motivo "outro" com detalhe de 3 a 300 caracteres | `20261204231851` |
| A15-09 | Biblioteca United (leitura) e local (edição com versão); indicadores agregados; CSV agregado; CSV nominal minimizado com 2FA e auditoria; WhatsApp manual por modelo | `20261204231851`, `public/connect.js` |
| A15-22 | Anônimo só `connect_publico_config` e `connect_publico_enviar`; limite 6/h por rede e 300/h por campus, sem armazenar IP; honeypot; isolamento entre campi; conflito de versão 40001 | idem |

## Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/adendo15_connect_publico.sql` | SQL em homologação, transação + ROLLBACK, dados fictícios | Aprovado (3ª execução; as duas primeiras revelaram os defeitos corrigidos em `20261204234348` e `20261204234855`) |
| `supabase/tests/adendo15_connect_fluxos.sql` | Regressão SQL | Aprovado |
| `tests/connect-etapa02.mjs` | Playwright, 390 px, API simulada | Aprovado: link sem campus, campus inativo, validações, menor, origem/celebração, aviso, sem rolagem horizontal, espanhol |
| `tests/navegador-estabilizacao.mjs` | Chromium, 320/390/1440 px | Aprovado, incluindo alertas, ciência, 4 QR Codes, biblioteca, exportação nominal e WhatsApp sem registrar contato |
| Leitura de QR Code | OpenCV sobre SVG renderizado (v1, v6, v8, v8, v10 com acentos) | 5/5 decodificados |

## Limitações

- Safari/iPhone real: não executado (sem dispositivo). Usada emulação móvel no Chromium.
- Publicação Cloudflare: o contêiner não alcança `*.pages.dev`; a prévia da branch deve ser conferida pelo responsável.
- Pendências institucionais: texto oficial do aviso de privacidade; validação da regra do menor; URLs oficiais do Instagram por campus (migrarão para o Cadastro Base, ARQ-01/02).
- Fora desta entrega: papéis de escala e registro pelo pastor (A15-06), fila de cuidado pastoral (Etapa 03), PDF e visão United consolidada (A15-09).

## Reversão

1. Desativar o formulário: `connect_publico.ativo = false` pela tela "Formulário e QR Code" (sem perda de dados).
2. Interface: reverter `e6ea724` (os arquivos estáticos voltam à rc.2).
3. Banco: migração corretiva que revoga `connect_publico_config` e `connect_publico_enviar` de `anon` e restaura as versões anteriores de `connect_acompanhar` e `connect_painel`. Não apagar tabelas nem dados.
