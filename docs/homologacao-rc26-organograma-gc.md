# 0.5.8-rc.26 · Organograma de GC (GC11–GC17)

Fonte: DIR-GC-ORGANOGRAMA-ESTILO-EIXOS-20261206; complemento v1.2 e matriz v1.2 (`0d5cac4`); protótipo `docs/prototipos/25-organograma-gc.html`; padrão CO-0007 V01; GC10 preservado. Produção não alterada.

## Banco (homologação `parpcubvauslnoxszdis`)

| Migração | MD5 | Mudança |
| --- | --- | --- |
| `20261206130608_gc_organograma_ids_papel` | a62da6074bcb5823c74a7869d6b0d631 (arquivo = banco) | `gc_estrutura` passa a devolver `pastor_id` e `supervisor_id` em cada supervisão, para agrupar as raízes pela atribuição pastoral e não pelo nome. Escopo, competência e demais campos inalterados. |

Reversão do banco: recriar `public.gc_estrutura(uuid)` pela definição da migração `20261203185258_promocao_0_5_0` (a interface tolera a ausência dos IDs e agrupa por supervisão).

## Requisitos

| ID | Entrega | Situação |
| --- | --- | --- |
| GC11 | Entrada "Organograma de GCs" no grupo Grupos de Crescimento do menu Gestão e botão no Painel, sem substituir Painel, Relação, Participantes ou Localização. Mesma fonte (`gc_estrutura`) e mesmo campus do Painel. Módulo `gc-organograma.js` carregado só ao abrir. | 🟢 simulado na interface; fonte 🟢 integrada |
| GC12 | Pastor responsável → Supervisões → Coordenações → GCs. Raízes pelo ID pastoral (mesmo nome com IDs distintos = duas raízes). Irmãos no mesmo nível; conectores só pai/filho. | 🟢 simulado |
| GC13 | Mesma ficha em Pastor e Supervisor: cartões de papel distintos, marcação "Mesma ficha do Pastor responsável", sem ciclo nem cartão duplicado. | 🟢 simulado + teste integrado do retorno dos IDs |
| GC14 | Servidor recorta o escopo: gestão vê o campus; líder vê só o próprio ramo; campus alheio, revogação e conta sem atribuição recebem estrutura vazia (chamada direta à API). Sem participantes, endereço ou parecer. | 🟢 integrado (SQL com ROLLBACK) + simulado |
| GC15 | 320/390/1440 px e iPhone 13 emulado: sem rolagem horizontal da página, rolagem só no painel, lista no celular e diagrama no desktop (alternáveis), controles ≥ 44 px, `aria-expanded`, teclado. | 🟡 emulado; Safari em iPhone físico não testado |
| GC16 | Estados: sem estrutura (mensagens distintas para gestão e perfil restrito), entidades sem pai em "Sem atribuição na estrutura" sem pai presumido, GC inativo marcado. Carregamento e erro seguem o padrão das páginas; troca de campus refaz a consulta. | 🟢 simulado |
| GC17 | Detalhe do cartão mostra o caminho hierárquico; em GC, "Abrir no Painel de GCs" abre o detalhe já existente, com as mesmas guardas. Quero participar v1.0 inalterado. Regressão do Painel coberta. | 🟢 simulado |

## Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/gc_organograma.sql`: IDs de papel, GC10, mesmo pastor em duas supervisões, órfão sem pai, sem endereço, líder só no próprio ramo, campus alheio, revogação, sem atribuição | Integrado na homologação, dados fictícios, ROLLBACK (antes e depois da aplicação) | OK |
| `tests/gc-organograma.mjs` (iPhone 13, 320, 390, 1440 px) | Navegador, módulo isolado, dados fictícios | OK |
| `tests/navegador-estabilizacao.mjs`, bloco "Organograma de GC no app" e menu atualizado | Navegador simulado | OK |
| 8 suítes padrão + `autocadastro-confirmacao` + `mapa-gc` | Navegador simulado | OK |

## Reversão

1. Reverter o commit de interface desta entrega (remove rota, menu, botão e módulo).
2. Opcional: reverter a função conforme acima (a interface anterior ignora os campos novos).

Homologa oficial: 0.5.8-rc.26 = `8e368a7`. Rodapé e SHA-256 de index.html, app.js, app.css, gc-painel.js e gc-organograma.js conferidos na URL oficial. O módulo servido pela URL oficial foi executado em navegador (iPhone 13 emulado e desktop) com dados fictícios: raiz, GC10, cartões de 44 px, lista no celular, sem overflow. O fluxo autenticado completo no link oficial não foi exercido daqui (o contêiner não alcança *.supabase.co); fica para a vistoria do Work com conta fictícia de gestão e de liderança.
