# Aptidões V01 — passagem ao Codex e à Sol

Ordem `DIR-CATALOGO-APTIDOES-V01-20261208`. Base oficial RC65, STATUS `7365bc223ab922031b92a21f57811bd2fa01b3f4`. Esta candidata contém somente SQL, reversão e evidência local. Nenhuma aplicação no Supabase ou publicação.

## Alterações

- Catálogo privado de 44 opções em seis categorias. IDs estáveis, RLS ligada e sem acesso direto para anon/authenticated. A carga ignora IDs que já existam. Nenhuma conversão de texto histórico para IDs por inferência.
- A configuração pública só acrescenta o catálogo de opções. A ficha existente continua no fluxo atual e aceita zero, uma ou várias opções por ID com rejeição de valores inválidos. O encaminhamento é idempotente. O validador também passa a admitir os dois campos legados de Família enviados pela RC65, sem mudar regras de vínculo ou acesso.
- Consulta e edição próprias usam a sessão e a pessoa autenticada, sem parâmetro de pessoa ou campus. Mudanças gravam somente a chave aptidoes_ids nos dados complementares e seguem a auditoria existente. Uma versão anterior da seleção evita sobrescrever edição concorrente.
- CREATE OR REPLACE atualiza pontos específicos dos contratos existentes mantendo OIDs, grants e proprietários. As verificações de assinatura/marcador abortam a transação quando a base não é reconhecida.

## Evidência local

PostgreSQL embarcado em memória via PGlite 0.6.3. Fixture sintética, sem endpoint de rede ou dump do Homologa. O cenário usa a função versionada de envio, a regressão versionada de autocadastro Bahia e réplicas locais dos contratos necessários de autenticação, configuração, cadastro e auditoria. Cobertura não equivale a suíte integral de Supabase/Auth nem ao aceite do navegador.

```text
OK aplicação repetida, fichas/solicitações/histórico intactos, identidades e grants originais preservados
OK catálogo 44/6 e regressão versionada de autocadastro Bahia
OK 0/1/múltiplas, IDs inválidos, reenvio, sessão, edição própria, isolamento e histórico
OK reversão e reaplicação sem perda: catálogo, fichas, seleções, permissões existentes e histórico preservados
```

Para repetir a partir de um checkout, disponha de Node e de `@electric-sql/pglite@0.6.3` numa pasta de trabalho descartável e execute `node supabase/tests/local/aptidoes-check.mjs`. O executor do teste cria o banco em memória e o encerra ao final.

## Reversão e próximos critérios

Antes de eventual reversão futura, retirar os consumidores da versão de interface de Aptidões. Depois, aplicar a reversão versionada mediante decisão e confirmação aplicáveis. Ela deixa de anunciar o catálogo na configuração pública e revoga a execução somente das três novas RPCs. Mantém validação compatível para fichas pendentes, catálogo, IDs, histórico e dados existentes. Reaplicar a migração torna a oferecer a funcionalidade, sem sobrescrever as opções existentes.

Para Codex: revisar os contratos e privilégios da candidata contra a base de release, incluindo a passagem das seleções na aprovação. Essa vinculação e a interface ainda não foram homologadas nesta etapa. Para Sol: usar o SHA da candidata para uma única revisão; aguardar decisão explícita antes de qualquer operação remota. Sem produção ou custo adicional.
