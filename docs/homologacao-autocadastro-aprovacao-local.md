# Aceite local do autocadastro e aprovação — 09/12/2026

Ordem SOL-ENG02-FICHA-APROVACAO-PONTA-A-PONTA-20261209. RC65 `7365bc2` e candidata Aptidões baseada em `cd30be5`.

| Caso | Navegador | Fila | Botão Aprovar | Ficha definitiva |
| --- | --- | --- | --- | --- |
| RC65 sem declarar aptidões | Chromium 1200 px | Uma entrada | Sucesso; pendência retirada | Identificação, contato, endereço, escolaridade, documento e batismo preservados |
| Candidata, seleção vazia | Chromium 390 px | Uma entrada | Sucesso; pendência retirada | Mesmos campos e seleção vazia |
| Candidata, Canto e Fotografia | Chromium 390 px | Uma entrada e rótulos legíveis | Sucesso; pendência retirada | Mesmos campos, declaração familiar e IDs `canto` e `fotografia` |

Reenvio com a mesma operação retornou a mesma ficha; segundo envio independente da mesma ficha pendente foi recusado. Perfil fictício de outro campus não pôde aprovar nem recebeu a ficha em sua fila. Repetição da aprovação retornou o mesmo resultado, com um único cadastro de pessoa, aceite e evento de auditoria. Na candidata, exercitou-se também o reaproveitamento de conta preexistente sem ficha.

O navegador executou a ficha e a tela de Secretaria da aplicação, incluindo o clique real de aprovação. As RPCs de envio, listagem, aprovação e gravação rodaram em PostgreSQL via PGlite descartável, com código de migração versionado e definições de aprovação recompostas a partir da migração-base e das revisões registradas. Auth, competência de Secretaria e módulos periféricos foram representados por fixtures locais. A conta fictícia já estava confirmada; e-mail real, 2FA real e sessão em Supabase hospedado não foram exercitados. Toda requisição do navegador esteve restrita ao servidor de loopback. A cópia anterior do teste isolado de Aptidões permanece válida.

O teste foi concluído sem reproduzir falha funcional nessas três condições. Na candidata foi ligado o seletor de aptidões à configuração da ficha e exibidos os rótulos correspondentes aos IDs na fila. A revisão técnica e eventual publicação ficam em etapa própria; sem execução remota ou publicação nesta passagem.

## Reprodução

No checkout, com histórico da RC65 disponível, instalar localmente as dependências de teste `@electric-sql/pglite@0.6.3`, `@sparticuz/chromium@158.0.1` e `playwright-core@1.65.2`. Executar `node supabase/tests/local/approval-check.mjs`. Para uma cópia de trabalho sem Git, `GENESIS_RC65_ASSETS` deve apontar para os três arquivos JS do diretório public fixados na RC65. O teste cria e fecha um banco em memória para cada caso.
