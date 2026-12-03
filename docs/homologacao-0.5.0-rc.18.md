# Gênesis | Gestão · 0.5.0-rc.18

A tela de núcleos do Legacy Kids adota cartões responsivos do protótipo corrigido. Cada cartão apresenta nome, faixa etária, situação e limite de crianças por ministro. Núcleos ativos com limite configurado podem receber ajustes de uma unidade pelos controles + e −. Cadastro, edição e ajustes continuam usando a RPC auditada da rc.17, com isolamento de campus e controle de versão.

O protótipo permanece como referência em `docs/prototipos/08-legacy-kids.html`. Nomes demonstrativos, dados de crianças, ocorrências, escalas e limites de exemplo não foram incorporados ao aplicativo. Nenhuma migração foi necessária.

## Evidências e reversão

- O teste `tests/browser-rc18.mjs` passou em Chromium nas larguras 390, 768 e 1440 px, com API simulada. Cobertura de cartões, cadastro, edição, aumento e redução, seleção de campus e Modo Genesiano.
- O teste transacional de núcleos da rc.17 passou novamente no Supabase de homologação.
- Para reverter a interface, restaure os ativos da rc.17 no Cloudflare Pages. O banco de dados é compartilhado entre as duas versões.
- Escalas, cadastro de crianças, check-in, check-out, etiquetas e acompanhamento permanecem pendentes.
