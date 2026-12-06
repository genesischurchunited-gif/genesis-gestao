# 0.5.8-rc.28 · Autocadastro: aceite e erros · Fila da Secretaria: retorno da aprovação e conta sem ficha

Fontes: DIR-AUTOCADASTRO-ACEITE-E-CAMPOS-20261206 (só o ajuste de usabilidade liberado à Engenharia), DIR-AUTOCADASTRO-RETORNO-APROVACAO-20261206 e DIR-AUTOCADASTRO-CONTA-GESTAO-SEM-FICHA-20261206. Produção não alterada. Conteúdo e regra dos termos inalterados. Itens de Arquitetura (texto para menores, "Ministérios de interesse" por catálogo) não implementados.

## Interface

| Ordem | Entrega | Situação |
| --- | --- | --- |
| Aceite visível | Na etapa final, bloco com borda "Aceite necessário para enviar", link "Ler o termo…", caixa "Li e aceito…" desmarcada, área de toque ≥ 44 px, logo acima de "Enviar cadastro". | 🟢 simulado |
| Erro indicado | Em Continuar/Enviar: texto "Atenção: …" em vermelho junto ao campo, borda vermelha, `aria-invalid`, foco e rolagem até ele; aviso "Corrija o campo destacado: <nome do campo>". Aceite ausente: "Para enviar o cadastro, leia e marque o aceite do termo de privacidade." | 🟢 simulado |
| Etapa certa | No envio, a primeira etapa com pendência é aberta e o primeiro campo inválido recebe o foco; nada do que foi preenchido é apagado. | 🟢 simulado |
| Falha de envio | Mostra a mensagem do servidor + "Seus dados continuam preenchidos; confira a conexão e tente enviar de novo." Não diz que enviou nem inventa campo inválido. | 🟢 simulado |
| Fila: aprovação confirmada | Só após resposta do servidor: fecha a ficha, recarrega a mesma fila (mesmo campus e busca), o pedido sai da lista e o aviso "Cadastro aprovado: <nome>." fica visível na fila. | 🟢 simulado |
| Fila: falha | Ficha continua aberta, aviso em vermelho com a causa e "A ficha continua aberta, sem alterações". Resposta incerta (rede): "Atualize a fila antes de tentar de novo; uma nova tentativa não duplica a operação". | 🟢 simulado |
| Fila: clique duplo | Botões desativados e rótulo "Aprovando…" durante o envio; nova tentativa reaproveita a mesma operação (o servidor não repete a gravação). | 🟢 simulado |

## Banco (homologação `parpcubvauslnoxszdis`)

| Migração | MD5 | Mudança |
| --- | --- | --- |
| `20261206134806_autocadastro_conta_sem_ficha` | 2f4fc95e8865d4f38d9f064104975365 (arquivo = banco) | `revisar_autocadastro`: conta já existente **sem ficha** passa a ser reaproveitada (recebe a ficha criada; atribuições e estado ativo preservados). Conta **com ficha** continua recusada como duplicidade, sem gravar nada. Ficha, vínculo, conta e estado aprovado na mesma transação. Competência de aprovação inalterada. |

Teste `supabase/tests/autocadastro_conta_sem_ficha.sql` (integrado, dados fictícios, ROLLBACK, antes e depois da aplicação): sem competência recusado; conta de Gestão sem ficha aprovada com a mesma conta, acesso preservado, vínculo ao campus do pedido, aceite registrado uma vez; repetição com a mesma operação sem duplicar; conta com ficha recusada com o pedido intacto e a ficha antiga preservada; conta nova criada normalmente. **OK.**

O pedido real pendente no Homologa não foi tocado: fica para a decisão da Secretaria pelo fluxo autorizado.

Definição anterior, para reversão: igual à atual, exceto que o bloco de conta era
`if a.responsavel_id is null and exists(select 1 from genesis_private.usuarios where auth_user_id=a.autor_auth_id) then raise exception 'A conta já possui cadastro. Conferência administrativa necessária.' using errcode='23505'; end if;`
seguido sempre de `insert into genesis_private.usuarios(auth_user_id,pessoa_id,ativo) values(a.autor_auth_id,pid,true)` quando `responsavel_id` é nulo (origem: migração `20261203185258_promocao_0_5_0`).

## Testes de navegador

| Teste | Resultado |
| --- | --- |
| `navegador-estabilizacao`: aceite ausente (texto, cor, foco, 44 px), campo vazio em outra etapa (abre a etapa, foca, preserva dados), erro some ao corrigir; fila com falha, aprovação confirmada, busca preservada, clique duplo | OK |
| 11 demais suítes | OK |

Não feito: iPhone físico; aprovação real no link oficial (o contêiner não alcança *.supabase.co).

## Reversão

1. Interface: reverter o commit desta entrega.
2. Banco: recriar `revisar_autocadastro` com o bloco anterior acima.

Homologa oficial: 0.5.8-rc.28 = `c1688da`. Rodapé e SHA-256 de index.html, autocadastro/index.html, app.js, app.css, pessoas.js e pessoas.css conferidos. O formulário servido pela URL oficial foi exercido (iPhone 13 emulado e desktop) com dados fictícios e envio simulado: aceite ausente mostra o texto aprovado em vermelho com foco na caixa; marcado, envia; sem overflow. Aprovação real na fila oficial: para a vistoria do Work com pedido fictício.
