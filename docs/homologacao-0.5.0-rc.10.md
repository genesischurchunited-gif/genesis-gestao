# Gênesis | Gestão · 0.5.0-rc.10

02/12/2026 · [Homologação](https://homologacao-0-5.genesis-gestao.pages.dev/)

- Modo Genesiano. Contexto da conta, da ficha, do Mapa e do modo obtidos em uma chamada com o mesmo recorte transacional. Uma falha de acesso impede a montagem do painel. O servidor preserva as permissões por sessão e as exigências de 2FA das operações protegidas.
- Grupos de Crescimento. O menu do usuário indica lançamentos pendentes da liderança dentro do sistema. O aviso deixa a lista após registro do encontro. Supervisão ou coordenação, dentro da sua abrangência, pode registrar e consultar cobranças. Não foram configurados canais externos nem alterado o prazo institucional.
- Revisão de processos. Registrado impacto no fluxo de encontros e pendências.
- Custo adicional de infraestrutura de R$ 0.

## Evidências

- Migração `20261202231127_modo_e_acompanhamento_gc_rc10.sql`.
- Teste SQL transacional `supabase/tests/gc_adendo06.sql`. Isolamento de campus, cobrança autorizada, recusa a líder sem competência de cobrança, atualização após lançamento e contexto restrito da sessão.
- Chromium com API simulada em 1440, 768 e 390 px. Navegação, modo, aviso interno no menu e registro de cobranças, além de regressões de login, 2FA, Agenda, Mapa e autocadastro.

## Reversão

Reverter em homologação os arquivos públicos para o commit da rc.9 por um novo commit. Manter a migração aditiva e o histórico das cobranças. Nenhum dado precisa ser removido para restaurar a interface da rc.9.

## Critérios de promoção

A produção permanece na rc.5. O Modo Genesiano ainda usa `united_gestao` na homologação, enquanto o papel institucional Master continua por formalizar no modelo. A cobrança de GCs depende de estruturas introduzidas nas rc.8 e rc.9, ausentes na rc.5. A publicação do conjunto exige ensaio de promoção com a base de esquema da produção, verificação de permissões dos perfis aprovados e reversão. As pendências de Agenda, Escalas e dos fluxos de menores não integram esta entrega.
