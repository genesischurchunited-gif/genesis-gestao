# 0.5.8-rc.22 · Quero participar (GC) e Meu GC sem vínculo

Ordem: DIR-GC-ENTREGA-FUNCIONAL-20261206, item 2 (SOL.txt, 09h12). Especificação: Quero participar v1.0 (`docs/adendos/quero-participar-modelagem-v0.1.md` no commit 281c36c). Base: rc.21.

## Servidor (migração `20261206122523_gc_quero_participar`, Supabase de homologação parpcubvauslnoxszdis)

MD5 do arquivo e das instruções gravadas: `bc2479f9e2101962ca1c94c8dcb8e011`.

| Objeto | Regra |
| --- | --- |
| `genesis_private.gc_interesses` | Guarda ID da pessoa, GC, campus, autor, data e estado (aberto, ciente, encerrado), sem texto livre. Um interesse não encerrado por pessoa e GC (índice único). RLS ativa, sem acesso direto. |
| `genesis_private.gc_lider_habilitado` | Líder vigente do GC e Genesiano ativo no campus do GC. |
| `public.gc_diretorio` | Mesmo escopo e privacidade de antes. Acrescenta `id`, `perfil` e `lider_habilitado`, sem nomes de líderes. |
| `public.gc_interesse_enviar(op, grupo)` | Exige Genesiano ativo no campus do GC, sem vínculo formal ativo, GC com líder habilitado (diferente do próprio interessado), 18 anos ou mais com data de nascimento registrada. É idempotente por operação, deduplicado com bloqueio e auditado. Retorna só a confirmação de recebimento. |
| `public.gc_interesses_recebidos()` | Lista os interesses apenas do líder habilitado, no Modo Gestão. Coordenação e supervisão não recebem. O acesso é revogado assim que a liderança termina. |
| `public.gc_interesse_tratar(op, interesse, acao)` | Ciência ou encerramento pelo mesmo líder, auditado. |

Menores: o Cadastro Único não tem modelo geral de representação legal (só `batismo_menores`, de outro contexto). Por isso o servidor recusa o envio por conta de menor e sem data de nascimento e orienta a procurar a Secretaria. Nenhuma autorização é presumida. Quando houver modelo de representação, a Arquitetura decide o envio pelo responsável.

Ministérios: nenhuma API, botão ou fila de interesse. A descoberta e consulta de ministérios ("Meus ministérios") fica para a próxima entrega.

## Interface

- Diretório de GCs (`public/gc-painel.js`). Sem vínculo: coluna "Participar" com "Quero participar" só onde há líder habilitado, ou "Sem liderança para receber interesse". Confirmação explícita, depois aviso de recebimento. Sem área de interesses, histórico ou retirada. Com vínculo: orienta a fazer visita ou transferência.
- Pendências de GC (liderança, Modo Gestão): painel "Interesses de participação recebidos" com Registrar ciência e Encerrar. O menu do usuário conta os interesses novos.
- Modo Genesiano: "Meu GC" no menu lateral. Estados para quem está sem vínculo (busca e pedido de contato) e para quem não tem campus de Genesiano (orienta a procurar a Secretaria).

## Testes

- `supabase/tests/gc_quero_participar.sql`: executado no Supabase de homologação com dados fictícios e rollback, antes e depois de aplicar a migração. Cobre diretório, envio, idempotência, deduplicação, ausência de vínculo automático, GC sem líder, outro campus, menor, sem data de nascimento, pessoa já vinculada, líder nos dois modos, terceiro sem acesso, ciência, encerramento, revogação e tabela inacessível. Resultado OK.
- `tests/navegador-estabilizacao.mjs`, 34 blocos OK. Bloco novo do Quero participar a 390 px e "Meu GC" no menu do Modo Genesiano. Mais 7 suítes de regressão OK.
- Não comprovado: fluxo autenticado real no Homologa oficial e iPhone físico. Ficam para a vistoria do Work, com contas de teste isoladas.

## Reversão

1. `homologacao-adendo-15` de volta ao merge da rc.21 (1af00a0).
2. Banco: `drop function public.gc_interesse_enviar(uuid,uuid); drop function public.gc_interesses_recebidos(); drop function public.gc_interesse_tratar(uuid,uuid,text); drop function genesis_private.gc_lider_habilitado(uuid,uuid); drop table genesis_private.gc_interesses;` e recriar `public.gc_diretorio` com a definição anterior (sem `id`, `perfil` e `lider_habilitado`).
