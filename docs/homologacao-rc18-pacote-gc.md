# 0.5.8-rc.18 · Pacote Menu/GC/Autocadastro · Parte A (painel do GC, inclusão sem concordância e GC10)

Fonte: `docs/adendos/complemento-menu-gc-autocadastro-v1.md` e matriz `complemento-menu-gc-autocadastro-matriz-v1.md` (DIR-DELIBERACOES-07). Ambiente: homologação (`parpcubvauslnoxszdis`). Produção não alterada.

## Entrega

| ID | Mudança | Situação |
| --- | --- | --- |
| GC01 | Indicadores antes dos filtros; linha de período compacta; filtros recolhidos com botão "Filtros" (`aria-expanded`, `aria-controls`). | 🟢 |
| GC02 | "Aplicar filtros" valida o período e consulta; "Limpar" restaura o padrão; resumo do recorte; estado vazio "Nenhum GC corresponde aos filtros." Mesma RPC e mesmo escopo. | 🟢 |
| GC03 | Painel "Relação de GCs" com nota da regra existente (12+ sobre a referência, visitantes fora, sem bloqueio). Regra de cálculo não alterada. | 🟡 nota exibida; regra herdada, sem teste novo 16/17 nesta entrega |
| GC04 | Inclusão sem campo textual: a tela envia `concordancia:null`; o banco grava NULL (nenhum aceite fabricado). Migração `20261206105907_gc_inclusao_sem_concordancia`. | 🟢 |
| GC10 | Mesma ficha como Pastor responsável e Supervisor (DIR-GC-ACUMULO-SUPERVISAO-PASTOR-20261206, matriz v1.1 em 9ebde0f). Ver diagnóstico abaixo. | 🟢 |
| GC05 | Único vínculo formal, visita ≠ vínculo, campus, auditoria e guardas preservados; multiplicação, frequência e cobrança sem alteração. | 🟢 |

## GC10 · diagnóstico

| Ponto examinado | Resultado |
| --- | --- |
| Formulário "Nova supervisão" (`public/gc-painel.js`) | Sem regra que impeça a mesma pessoa nos dois campos. |
| `gc_estrutura_salvar` e tabela `gc_supervisoes` (constraints, índices, triggers) | Sem bloqueio ao acúmulo. Teste integrado: o mesmo ID foi aceito nos dois papéis. |
| Restrição efetiva | Requisito próprio do Supervisor: 18 anos comprovados pela data de nascimento no Cadastro Único. O Pastor não tem esse requisito. Na Homologa, 2 das 6 fichas com vínculo ativo não têm data de nascimento (contagem agregada). Ao escolher uma delas como Supervisor, a mensagem genérica "precisa ter 18 anos e vínculo ativo" parecia recusar o acúmulo. Hipótese mais provável; o registro do diretor não identifica a ficha. |
| Correção | Migração `20261206110754_gc10_acumulo_pastor_supervisor`: mesma regra, mensagens por causa ("Supervisor: registre a data de nascimento no Cadastro Único para comprovar 18 anos", "precisa ter 18 anos", "precisa ser genesiana com vínculo ativo neste campus"). Na interface: nota no formulário e tabela "Supervisões" com Pastor responsável e Supervisor em colunas distintas. |
| Fora do escopo | Organograma navegável de GC (DIR-GC-ORGANOGRAMA-ESTILO-EIXOS-20261206), que aguarda protótipo da Arquitetura. |

MD5 do arquivo da migração GC10 = `statements[1]` aplicado: `c23321e7981971f8fe58c11da2ee8dc4`.

## Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/gc_inclusao_sem_concordancia.sql` | Integrado (homologação, transação com ROLLBACK, dados fictícios) | OK |
| `supabase/tests/gc10_acumulo_pastor_supervisor.sql`: mesmo ID salvo, repetido sem duplicação, reaberto com os dois papéis, pessoas distintas, sem data, menor, outro campus, perfil sem gestão, auditoria única | Integrado (homologação, ROLLBACK, dados fictícios) | OK |
| `tests/navegador-estabilizacao.mjs` blocos GC01–GC05 e GC10 (navegador em 1440 px; a verificação em iPhone fica com a vistoria do Work) | Navegador com API simulada | OK |
| 8 suítes de navegador padrão | Navegador com API simulada | OK |
| `tests/estabilizacao-052.mjs` | Navegador | Falha em `.gn-map-axis`, igual na base sem as mudanças (pré-existente) |

MD5 do arquivo da migração = `statements[1]` aplicado: `545ee86f8f0ad51d25d3bc2879e2f6e3`.

## Reversão

1. Interface: reverter o commit desta entrega (volta o campo obrigatório).
2. Banco (GC10): recriar `gc_estrutura_salvar` da migração `20261203185258_promocao_0_5_0` (só mensagens mudam).
3. Banco (GC04): `update genesis_private.gc_participacoes set concordancia='Registro anterior à exigência' where concordancia is null;` (decisão do diretor sobre o texto), recriar `gc_vincular` da migração anterior e restaurar `not null` e o check original.

Homologa oficial: 0.5.8-rc.18 = `76459b0` (implantação d803e1e5). Rodapé e SHA-256 de index.html, app.js, gc-painel.js e app.css conferidos na URL oficial.
