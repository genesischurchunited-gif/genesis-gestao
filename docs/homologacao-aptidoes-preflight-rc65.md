# Aptidões V01 — preflight em leitura no Homologa

Ordem DIR-CATALOGO-APTIDOES-V01-20261208, encaminhamento a6d34ef. Homologa RC65, ativos 28d769b, STATUS 7365bc2. Interface e migração de produto da candidata revisada `b1e81b575cd3d8eb8d25cba0472820072d34254a` permanecem iguais neste recorte.

## Comparação das funções

Obtidas em leitura as definições integrais por `pg_get_functiondef`, proprietários, atributos de segurança, `search_path`, grants diretos e execução efetiva por anon/authenticated/service_role. As funções relevantes são de `postgres` e usam caminho de busca vazio. O catálogo e as RPCs novas de Aptidões ainda não existem no destino.

| Contrato | Resultado |
| --- | --- |
| `config_autocadastro`, `enviar_autocadastro`, `validar_dados_pessoa` | Corpos equivalentes ao material de teste; os 3 pontos de substituição da migração estão presentes na base. |
| `revisar_autocadastro`, `criar_pessoa_ficha`, `salvar_ficha_pessoa`, `listar_autocadastros`, `pessoa_candidata` | Corpos equivalentes às definições locais com normalização de formatação. A aprovação grava os dados complementares, incluindo IDs; a função de aprovação segue acessível ao papel authenticated, com a autorização por campus decidida dentro da função. |
| `pessoas_admin`, autorização e modo de sessão | Divergência relevante. O teste anterior substituía a regra por uma tabela fictícia de perfis. No Homologa, a regra usa atribuição vigente, sessão validada, modo Gestão, campus alvo e `permite`. |
| `iniciar` / `auditar` | Divergência relevante no modelo de teste. O Homologa usa recibo SHA‑256 e registra o contexto de campus; o ensaio anterior comparava JSON bruto sem esses campos. |
| `meus_autocadastros`, `resumo_autocadastros`, `responsavel_valido` | Fixtures anteriores abreviavam retorno e checagens. Alinhadas nesta candidata local. |
| Grants | O destino concede configuração a anon/authenticated, envio, fila, resumo e aprovação a authenticated, e mantém as rotinas internas pertinentes restritas, salvo `permite`, concedida a authenticated. Nenhuma ampliação ou ajuste de acesso no ambiente. A candidata local passa a reproduzir/testar a matriz lida. |

## Solicitação de revisão focal

A candidata de preflight incorpora as definições lidas do Homologa nas fixtures de aprovação e usa atribuições fictícias por campus, modo Gestão e auditoria por hash. Inclui a negativa para sessão do campus sem modo Gestão. Tabelas de outros tipos de liderança ficam vazias, com helpers periféricos sem uso no cenário. Auth permanece sintético. A regra lida aceita AAL1 ou AAL2 nos pontos examinados; o corpo de `revisar_autocadastro` não chama o verificador de TOTP recente. Não se deve usar esta candidata como prova de 2FA real ou de sua obrigatoriedade nessa operação. Pedimos ao Codex e à Sol confirmar o critério de 2FA a observar na vistoria, a matriz de competências e a paridade dos contratos antes de integração. Nenhuma alteração em permissão ou exigência de 2FA foi incluída no produto.

Reversão preservadora sem DROP já ensaiada e versionada no SHA cd30be5. Nesta etapa: leitura do catálogo do banco e verificação sintática de JS; o ensaio de navegador não foi repetido. Nenhuma tentativa de migração, confirmação nativa ou publicação. Sem produção ou custo adicional.
