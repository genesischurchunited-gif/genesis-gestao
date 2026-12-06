# 0.5.8-rc.14 · "null" na Agenda · Recorte 0.5.8-rc.7.1 para o Homologa oficial

**Data:** 06/12/2026 · **Responsável:** Claude (Engenharia) · **Origem:** REQ-AGENDA-CELEBRACAO-SEM-NULL-20261206 e DIR-ENGENHARIA-SEM-PARALISAR-20261206 (SOL.txt). Produção não alterada nem publicada. Sem migração.

## 1. "null" abaixo do cartão da Agenda

**Causa.** No painel do dia (Mês e Semana, no celular), `agenda.js` chamava `replaceChildren(...cartões, events.length ? null : aviso)`. Quando o dia tinha atividade, o DOM escrevia o texto "null" abaixo do último cartão. Corresponde ao print do diretor ("Domingo | Celebração", 3 de janeiro, 18h).

**Cobertura anterior.** A CO-0006 (rc.10) corrigiu outros pontos do mesmo padrão: barra inferior, início, Cadastro Base, GC e legenda do calendário. Este trecho não estava coberto e seguia na rc.13. A lista de contatos do Connect tinha o mesmo defeito.

**Correção (rc.14, commit `3686bbd`).**
- Painel do dia e lista do Connect sem `null` no DOM.
- Linha de detalhes do cartão vazia mostra "Sem informações adicionais para este culto". Informações preenchidas, data, horário e título não mudaram.

**Testes.**
- `tests/sem-null-dom.mjs`: varre `public/` e reprova qualquer chamada DOM com `null` condicional. Reprova a rc.13 (2 ocorrências) e aprova a rc.14.
- `tests/navegador-estabilizacao.mjs`: dia com atividade no calendário a 390 px, sem "null" e sem nó de texto solto. Reprova a rc.13 e aprova a rc.14 (26 blocos).
- `connect-etapa02`, `login-toque`, `meu-cadastro-053`, `browser-voluntario`, `config-ambientes`, `calendario-gregoriano`: aprovados. `estabilizacao-052`: falha antiga (`.gn-map-axis`).

**Reversão.** `git revert 3686bbd`.

## 2. Recorte 0.5.8-rc.7.1 para o Homologa oficial

O Homologa oficial (`homologacao-adendo-15`) está em `ad6354f` (rc.7). O recorte parte dessa base e inclui só:

| Item | Origem | Arquivos |
| --- | --- | --- |
| CO-0007 V05 · Espaços em linha | `7a6abb4` (rc.13) | `app.js` (bloco Espaços), `app.css` (`.gn-space-*`), teste |
| "null" no painel do dia e no Connect | `3686bbd` (rc.14) | `agenda.js`, `connect.js` |
| "null"/"nullnull" da CO-0006 | `81077b0` (rc.10), só interface | `agenda.js`, `app.js`, `cadastro-base.js`, `gc-painel.js` |
| Varredura estática | rc.14 | `tests/sem-null-dom.mjs` |

Fora do recorte: Jornada, organograma, gráficos, ferramentas da Agenda, calendário gregoriano, rc.8 a rc.13 em geral e qualquer migração. O banco de homologação já contém todas as migrações; o recorte não aplica nenhuma.

**Estado (06/12/2026, INSTR-CLAUDE-ENVIO-RC71-20261206, autorizado pelo diretor).** Branch `claude/homologa-rc7-espacos-null` enviada ao GitHub. Commits sobre `ad6354f`: `2f2d851` (recorte) e `53307c5` (chaves de cache novas para `agenda.js`, `gc-painel.js`, `app.css` e `cadastro-base.js`, que seguiam com a chave antiga; sem mudança de conteúdo). **SHA para revisão e verificação: `53307c568e04073f37a654fef59f91cc92249739`.** Patch do primeiro commit: [homologa-0.5.8-rc.7.1.patch](integracao/homologa-0.5.8-rc.7.1.patch).

**Prévia de testes.** Link fixo: https://7853d36a.genesis-gestao.pages.dev (link da branch: https://claude-homologa-rc7-espacos.genesis-gestao.pages.dev). Verificação com rede restrita a esse endereço:
- 35 arquivos de `public/` idênticos ao Git por SHA-256; `_headers` aplicado como cabeçalhos.
- Rodapé: versão 0.5.8-rc.7.1.
- `config.js` servido escolhe homologação (`parpcubvauslnoxszdis`). Sessão fictícia simulada no navegador, com chamadas interceptadas: 20 requisições, todas para homologação; nenhuma para produção. Simulado; não substitui a verificação do Work.

**Testes no recorte (Chromium, API simulada).** `navegador-estabilizacao` (21 blocos, inclui V05 a 320, 390 e 1440 px e o painel do dia sem "null"), `connect-etapa02`, `login-toque`, `meu-cadastro-053`, `browser-voluntario`, `config-ambientes` e `sem-null-dom` aprovados. `estabilizacao-052`: mesma falha da rc.7 original. Capturas: [390 px](evidencias/recorte-rc7.1/espacos-390.png) · [1440 px](evidencias/recorte-rc7.1/espacos-1440.png).

**Caminho seguro de integração.**
1. ✅ Branch enviada e prévia verificada (acima).
2. Revisão do Codex sobre o diff de `ad6354f` (11 arquivos).
3. Work verifica na prévia: Espaços em linha a 320, 390 e 1440 px; painel do dia com e sem atividade, no celular (iPhone/Safari quando possível); Connect; regressão da rc.7.
4. Com o aceite, avançar `homologacao-adendo-15` para `2f2d851` (avanço direto, sem reescrever histórico). Reversão: voltar a branch para `ad6354f`.

## 3. Integração ao Homologa oficial (06/12/2026)

Diretriz do diretor nesta sessão: "Integra sempre ao homologa sem requisito do work ou Codex". A integração ao Homologa oficial deixou de aguardar os pareceres do Codex e do Work; as verificações continuam, depois da integração. Produção segue a DEC-014.

- `homologacao-adendo-15` avançada de `ad6354f` para `53307c5` (avanço direto, sem reescrever histórico).
- Cloudflare Pages: "success". Endereço oficial https://homologacao-adendo-15.genesis-gestao.pages.dev; endereço fixo https://20923fe8.genesis-gestao.pages.dev.
- Mesmo SHA da prévia verificada (35 arquivos idênticos ao Git, banco de testes). O endereço oficial não foi aberto a partir do contêiner (rede restrita à prévia).
- Reversão: voltar `homologacao-adendo-15` para `ad6354f` (push do SHA anterior; não há migração).

### rc.14 no Homologa oficial (06/12/2026)

Autorização do diretor nesta sessão ("Sim · Autorizo todas as ações"), após a pergunta sobre integrar a rc.14.

- Merge de `claude/genesis-gestao-execucao-r5z48m` (`7b19b0d`) em `homologacao-adendo-15`: commit `cb94c77`. Conflitos resolvidos pela rc.14, que contém o recorte; árvore idêntica à rc.14 testada.
- Testes no código integrado: `navegador-estabilizacao` (26 blocos), `connect-etapa02`, `login-toque`, `meu-cadastro-053`, `browser-voluntario`, `config-ambientes`, `calendario-gregoriano` e `sem-null-dom` aprovados.
- Chaves de cache novas para todos os arquivos alterados desde a rc.7.1.
- Sem migração nova; todas já aplicadas no banco de testes (última `20261206042756`).
- Cloudflare "success". Endereço oficial https://homologacao-adendo-15.genesis-gestao.pages.dev e fixo https://03f81f4a.genesis-gestao.pages.dev: 38 arquivos idênticos ao Git, rodapé 0.5.8-rc.14. Sessão simulada no endereço oficial: 22 requisições, todas para o banco de testes; nenhuma para produção.
- Reversão: voltar `homologacao-adendo-15` para `53307c5` (rc.7.1) ou `ad6354f` (rc.7).

## 4. Publicação

Nenhuma. Produção intacta. A promoção segue a DEC-014.
