# 0.5.8-rc.21 · Painel GC alcançável pelo menu Gestão

Ordem: DIR-GC-ENTREGA-FUNCIONAL-20261206, item 1 (SOL.txt, 09h12). Relato do diretor: rc.19 no iPhone, "painel GC continua como antes". Base: rc.20.

## Diagnóstico

- A interface do painel (`public/gc-painel.js`, rota `#gcpainel`) já tinha o layout da rc.18. O teste novo a 320 e 390 px passa tanto na rc.20 quanto na rc.21: nove indicadores antes do período, filtros recolhidos, rótulos sem corte, sem rolagem horizontal.
- O Modo Gestão não tinha entrada para `#gcpainel`. O painel só abria pelos Eixos (componente GC) ou pelas Pendências de GC. A tela de GC alcançável era a antiga, `#gcs` ("Grupos de Crescimento", cadastro), que segue sem o layout novo. Esta é a causa provável do relato. Não foi comprovada com a conta do diretor, que não foi usada.

## Mudança

`public/app.js`: novo grupo "Grupos de Crescimento" no menu Gestão, com Painel de GCs (`#gcpainel`), Cadastro e relação de GCs (`#gcs`) e Buscar GCs (`#gcdiretorio`). Cada item aparece só quando `allowedPage` já o autoriza. Nenhuma permissão nova. Faz parte do item "Grupos de Crescimento (painel, cadastro/relação, diretório)" da estrutura do menu (complemento v1.1). O restante da Parte C não foi tocado.

## Testes (API simulada, dados fictícios)

- `tests/navegador-estabilizacao.mjs`: bloco novo com o painel a 320 e 390 px e o grupo no menu Gestão. O bloco falha na rc.20 (o grupo não existe) e passa na rc.21. 33 blocos OK.
- Regressões OK: login-toque, connect-etapa02, meu-cadastro-053, browser-voluntario, config-ambientes, calendario-gregoriano, sem-null-dom.
- Não comprovado: sessão autenticada real no Homologa e iPhone físico. Ficam para a vistoria do Work, com conta de teste isolada.

Sem banco nem migração. Reversão: voltar `homologacao-adendo-15` para o merge da rc.20 (ca3f29c).
