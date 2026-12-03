# Gênesis | Gestão · 0.5.0-rc.17

A primeira etapa do complemento Legacy Kids permite à Gestão United cadastrar, editar e inativar núcleos, com faixa etária e limite opcional de crianças por ministro para cada campus. A rota está em Gestão e na entrada do Legacy Kids em Eixos. O seletor e a auditoria institucionais foram reutilizados. A configuração recusa faixas ativas sobrepostas, alteração fora do campus e edição com versão desatualizada. A migração não semeia nomes, faixas ou valores de capacidade nem armazena dados de crianças.

O catálogo de homologação confirma 14 anos como idade mínima de serviço no Legacy Kids. As faixas dos três núcleos citadas no complemento ainda exigem conferência institucional para classificação automática. A operação de configuração fica restrita à Gestão United nesta etapa. A delegação por atribuição ministerial e por núcleo integra a próxima etapa de permissões.

## Evidências

- Aplicada no Supabase de homologação a migração `20261203175159_adendo11_legacy_kids_nucleos_rc17.sql`. A tabela está no esquema privado, com RLS e acesso direto revogado. As duas RPCs verificam o Modo Gestão e a competência no campus.
- `supabase/tests/adendo11_legacy_kids_nucleos.sql` passou em homologação, com dados fictícios revertidos. Cobriu gravação, edição, sobreposição, idempotência, auditoria, escopo de campus e negação nos modos e perfis indevidos.
- `tests/browser-rc17.mjs` passou a 390, 768 e 1440 px com API simulada. Cobriu cadastro, edição, troca de campus e ocultação no Modo Genesiano.
- Alerta de revisão de processo `kids-configurar-nucleos` registrado. Nenhum serviço adicional contratado.

## Reversão

Restaurar os ativos da rc.16 no Cloudflare Pages e, se necessário, revogar a execução das duas RPCs do Legacy Kids. Preservar o cadastro e a auditoria no banco. Produção permanece fora da promoção desta edição.

## Escopo pendente

Atribuições por núcleo, escalas, cadastro de crianças e visitantes, classificação e transferências, check-in, check-out, exceções de capacidade, etiquetas, impressora física, ocorrências e indicadores. A configuração da proporção ainda não produz alertas de presença.
