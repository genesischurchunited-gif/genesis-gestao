# Gênesis | Gestão · 0.5.0-rc.14

[Adendo 10](https://github.com/genesischurchunited-gif/genesis-gestao/blob/514e8802974f8535dd7f89afc31a653718b1b3f5/docs/adendos/10-adequacoes-worship-agenda-zeladoria.md)

- A10-02. O formulário compartilhado entre autocadastro e novo cadastro administrativo oferece seleção suspensa pesquisável pelo catálogo existente. Permite adicionar e remover profissões individualmente e bloqueia duplicidade.
- A10-03. O formulário não recolhe autodeclaração de Trilha. O servidor descarta o campo legado no envio e na materialização de pedidos pendentes. O histórico já materializado permanece preservado. Pendente integração acadêmica com turmas, frequência, conclusão e homologação de equivalências.
- Dois alertas de revisão no banco, para Cadastro de Genesianos e Trilha do Genesiano.

## Evidências e limites

Migração `supabase/migrations/20261203132052_adendo10_cadastro_profissoes_trilha_rc14.sql`. Teste transacional do cadastro confirma rejeição da autodeclaração no contrato, inclusive em registro legado pendente, preservação de idempotência, aceites e abrangência. Chromium com API simulada verificou busca sem acentos, adição, remoção, duplicidades, ausência do campo Trilha e o conteúdo enviado a 390 px, com regressões de outros módulos.

A produção permanece na rc.5. Para reversão da candidata, restaurar os ativos da rc.13 e ensaiar e aplicar `supabase/homologacao/reverter-adendo10-cadastro.sql` quando necessário. Os alertas de revisão permanecem como trilha histórica. Sem custo adicional. Escalas, Worship e Zeladoria ainda constam na matriz de requisitos.
