# Publicação 0.5.0-rc.5 em produção

Publicação autorizada por Clayton em 02/12/2026. O portal utiliza a configuração de produção existente do Supabase. O código de produção parte da versão homologada na branch `homologacao-0-5` e do estado da `main` no commit `07684f1b4fd6c2b33ac28aaaf6c339537ff1c6dd`.

A migração transacional `20261202200613_promocao_rc5.sql` consolida as migrações da homologação testadas para esta promoção. Os ensaios incluíram o mapa, o escopo por campus, a revisão, o versionamento editorial e o autocadastro com dados fictícios revertidos ao final. A confirmação após a aplicação encontrou a referência da Jornada, acesso ao mapa restrito a contas autenticadas e cadastro público bloqueado pela ausência do aviso oficial de privacidade.

A Jornada está disponível como referência institucional e segue o fluxo editorial de publicação formal da United. O escopo e as pendências funcionais da rc.5 seguem no [registro de homologação](https://github.com/genesischurchunited-gif/genesis-gestao/blob/homologacao-0-5/docs/homologacao-0.5.0-rc.5.md).

Para restaurar a interface anterior, criar um novo commit com a árvore do commit anterior. Se a reversão exigir retirar a proteção TOTP nas operações existentes, restaurar as definições anteriores em uma transação aprovada, preservando os novos registros e fatores já cadastrados.
