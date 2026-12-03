# Gênesis | Gestão · 0.5.4

## Acesso ao Modo Gestão

A08-02, A09-03 e A14-01. Na área autenticada do Modo Genesiano, o atalho aparece imediatamente quando o contexto de sessão informa `alternavel: true`. Ele utiliza a alternância já existente, que revalida a atribuição no servidor. Gestão e Eixos aparecem apenas no Modo Gestão.

## Verificação

- Consulta somente leitura no Supabase de produção confirmou vínculo pessoal ativo, e-mail confirmado e as duas atribuições globais existentes para a conta afetada.
- [Suíte Chromium](../tests/navegador-estabilizacao.mjs) executada com serviços simulados e dados fictícios. Confirmou atalho e alternância em 320, 390 e 1440 px, ação indisponível para conta comum e regressões de menu, cadastro, recuperação, agenda, mapa, GCs e 2FA. O login real da conta afetada e o Safari/iOS não foram reproduzidos nessa suíte.
- Atualização do acesso restrita à interface. O campus inicial por vínculo e os demais critérios do A14 seguem registrados para implementação e homologação próprias.

## Reversão

Reverter o commit dos ativos ou restaurar a implantação da versão 0.5.3 no Cloudflare Pages. A entrega dispensa migração e serviços adicionais.
