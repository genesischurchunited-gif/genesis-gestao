# Gênesis | Gestão

Sistema integrado de gestão da Gênesis United.

## Estado da implantação — 29/11/2026
- Página pública provisória v0.0.1: https://genesis-gestao.pages.dev
- Organização técnica v0.0.2: inventário do banco, primeira migração registrada e testes de integridade.
- Supabase institucional: projeto qhofpjdqbirwbpdiffnk, PostgreSQL 17, 14 tabelas com RLS.
- Quatro campus, seis eixos, 24 componentes, dez perfis catalogados.
- Autenticação funcional, permissões específicas, cadastro completo e demais módulos ainda não homologados.

## Estrutura
- `public/`: único diretório publicado no Cloudflare Pages; não incluir documentos internos, credenciais ou dados pessoais.
- `supabase/migrations/`: migrações versionadas. A migração 20261129172623 já foi aplicada no banco institucional; não reaplicá-la manualmente.
- `supabase/tests/`: verificações SQL somente leitura.
- `docs/`: inventários e documentação técnica privada.

## Fluxo de desenvolvimento
- `main`: origem da publicação pública; mudanças devem ser revisadas antes de integrar.
- `develop`: ramo de trabalho para evolução e revisão.
- Alterações de produção no Supabase somente após aprovação específica, em migrações versionadas.
- Nunca armazenar senhas, chaves secretas, tokens, dados pessoais ou backups com registros no GitHub.
- Preservar o plano gratuito e manter contas de teste bloqueadas até autorização de homologação.

## Limitação importante
O inventário de 29/11/2026 registra a estrutura observada após o incremento 01, mas não é um dump restaurável. O DDL completo da fundação anterior, sua reprodução em ambiente isolado, os testes com sessões autenticadas e a recuperação de backup permanecem pendentes. Não executar reset ou recriação do banco de produção.

## Publicação
Cloudflare Pages: branch main, sem framework nem build, diretório de saída public. O site inicial é estático, sem integração com o banco e sem dados reais. Nenhum segredo deve ser colocado na pasta publicada.
