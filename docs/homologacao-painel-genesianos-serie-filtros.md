# Homologação · Painel de Genesianos: série mensal e cards com Relação filtrada

Ordens DIR-PAINEL-GENESIANOS-SERIE-MENSAL-20261209 (opção C) e DIR-PAINEL-GENESIANOS-CARDS-FILTROS-20261209 (opção B). Versão 0.5.8-rc.73 · Homologa (`homologacao-adendo-15`) · Supabase de homologação · dados fictícios · R$ 0. Requisito A04 §15. Complementa a rc.64 ([V02](homologacao-painel-genesianos-v02.md)).

## 1. Fontes e fórmula da série (`painel_genesianos_serie`)

| Item | Regra implementada |
| --- | --- |
| Fontes | `historico_situacao_eclesiastica` (situação, `sequencia`, `registrada_em`) e `vinculos_pessoa_campus` (`inicio_em`, `fim_em`, `origem_vinculo_id`). Nenhuma tabela nova, nenhuma reconstrução de dados. |
| Janela | Últimos 12 meses, no fuso do campus. O mês atual é **parcial** até o momento da consulta. Mês encerrado usa o fechamento (00h do 1º dia do mês seguinte, fuso do campus). |
| Cobertura | Começa no primeiro registro de situação persistido no sistema. Mês que termina antes disso é **indisponível** (`null`, exibido "—"), nunca zero. O mês que contém o início é marcado `cobertura_parcial`. |
| (1) Ativos no fechamento | Pessoas distintas com vínculo ativo no campus no corte e cuja última situação registrada até o corte é Genesiano ou Genesiano membro. É o conceito de `painel_genesianos` (via `listar_pessoas_campus`) aplicado à data. No mês aberto, coincide com o card "Genesianos ativos" (teste de reconciliação). |
| (2) Novos no mês | Pessoas distintas cuja **primeira** situação Genesiano (qualquer campus) foi registrada no mês, inclusive quando é o primeiro registro da pessoa (cadastro direto), com vínculo no campus a partir daquele momento. Transferência (novo vínculo) e reativação (volta a Genesiano) não contam. Registros repetidos contam uma vez. |
| Cadastro direto como Genesiano | Conta como novo ingresso no mês do registro (decisão do Diretor, 09/12/2026, rc.74). Na rc.73 aparecia à parte, sem data comprovada; o campo `sem_data_comprovada` foi removido. |
| Permissão | Mesma do painel e da Relação: `permite('gestao', campus)`. United escolhe o campus no cabeçalho, como no painel. |

### Decisão funcional (rc.74)

Os cadastros feitos diretamente como Genesiano (`cadastrar_pessoa`, `cadastrar_pessoa_completo`, `criar_pessoa_ficha`) não distinguem ingresso novo de Genesiano antigo. Na rc.73 a série mostrava esses casos à parte. Em 09/12/2026 o Diretor decidiu que o cadastro direto como Genesiano conta como novo ingresso (resposta "sim" ao item 3 da fila). Migração `20261209233330_painel_genesianos_serie_cadastro_direto`; reversão `supabase/homologacao/reverter-painel-genesianos-serie-cadastro-direto.sql` (restaura a função da rc.73). Teste atualizado: novos M-3 = 2 (reativação de P6 conta só uma vez; P2 cadastro direto conta), M-2 = 2; campo `sem_data_comprovada` ausente. SQL 🟢; Chromium 🟢; reversão ensaiada.

## 2. Cards com Relação filtrada (`painel_genesianos_relacao`)

- Os seis cards abrem a Relação existente (`#pessoas/<indicador>`): ativos, batizados, menores, ficha, email, escolaridade.
- O servidor devolve só os identificadores das pessoas do indicador, com os mesmos critérios, universo, campus e deduplicação de `painel_genesianos`. Nenhum dado novo é exposto: a Relação continua mostrando nome e situação, como antes.
- Filtro visível ("Filtro: Membros batizados · N") e removível ("Remover filtro"); a busca por nome funciona dentro do filtro; voltar do navegador restaura o filtro anterior; o link abre em nova aba.
- Sem a Relação permitida (`allowedPage('pessoas')`), o card fica informativo, sem link. No servidor, quem não tem `gestao` no campus recebe 42501.

## 3. Testes

| Teste | Resultado |
| --- | --- |
| `supabase/tests/painel_genesianos_serie_filtros.sql` (novo): ingresso e saída em meses distintos, transferência BA→RJ, reativação, registros repetidos, cadastro direto, mês fora da cobertura (null) versus mês sem evento (0), cobertura parcial, mês parcial reconciliado com `painel_genesianos`, seis filtros = seis cards, indicador inválido, negativas (admin de campus e visualizador sem gestão; sem campus) | 🟢 TESTE_OK |
| Navegador `navegador-estabilizacao` (API simulada; sem o bloco de autocadastro do Engenheiro 02): seis cards com rota, séries com rótulos, "—" fora da cobertura, mês parcial, nota de cadastros sem data, Relação filtrada (servidor), busca, zero resultados, remover filtro, voltar duas vezes, aba sem filtro, sem rolagem a 320/390/768/1440 px | 🟢 45 OK |
| Capturas 390 e 1440 px (simulação) | 🟢 conferidas |
| Safari em iPhone real | ⚪ não testado: não há dispositivo neste ambiente |
| Reversão ensaiada com rollback | 🟢 REVERSAO_OK, estado intacto |

## 4. Limites

- Homologa tem histórico só desde 01/12/2026: com os dados atuais, os meses anteriores aparecem como indisponíveis.
- A visão consolidada United não foi criada (o painel é por campus, como na rc.64).

## 5. Reversão

- Banco: `supabase/homologacao/reverter-painel-genesianos-serie-filtros.sql` remove as duas funções novas e a versão `20261209230930`. Sem dados a desfazer.
- Interface: reverter `public/app.js`, `public/app.css` e as referências de versão ao commit anterior ao rc.73.
