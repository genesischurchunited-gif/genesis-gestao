# Auditoria independente

## Escopo e método

Fixe dois SHAs, um para a base de produção e outro para a candidata. Leia a [matriz](REQUISITOS.md) e compare especificação, código, migrações, políticas, testes e artefatos publicados. Identifique o ambiente, a data, o método e a cobertura. Separe inferência por inspeção de evidência de teste.

| Trilha | Evidência esperada |
| --- | --- |
| Aderência e funcionalidades | ID, fonte aprovada, fluxo, critérios de aceite e comportamento observado. |
| Segurança e autenticação | RLS, grants, RPCs, 2FA, revogação, sessão, campus e acesso a dados confidenciais. Use dados fictícios no ambiente autorizado. |
| Banco e integridade | Restrições, chaves, transações, concorrência, migrações, reversão e preservação de históricos. |
| Qualidade e cobertura | Testes existentes, lacunas, resultados reproduzíveis e limites de API simulada. |
| Ambientes e continuidade | SHAs de ativos, versões, diferenças de esquema, origem da implantação e ensaio de reversão. |
| Documentação e infraestrutura | Decisões desatualizadas, versões, cotas, custo, risco e evidência disponível. |

Cada achado registra ID, requisito, severidade, evidência (SHA, caminho, linhas ou teste), impacto, correção proposta, estado e, quando houver, commit de correção e reteste. Use as severidades crítica, alta, média, baixa ou informativa, justificadas pelo impacto observado. Registre lacunas como desconhecidas até obter evidência.

## Registros iniciais

| Achado | Gravidade | Evidência e impacto | Recomendação e acompanhamento |
| --- | --- | --- | --- |
| AUD-001 · A02 íntegra ausente | Média | [Índice de adendos](docs/adendos/README.md). Rastreabilidade incompleta das regras da Jornada, Documentos e Segurança Administrativa. | Incorporar a versão aprovada quando localizada. Em aberto. |
| AUD-002 · Elegibilidade de Master | Alta | [MODO-001](REQUISITOS.md) e [relatório rc.10](https://github.com/genesischurchunited-gif/genesis-gestao/blob/7fa3bffc2f5f8007c07907a472a38d769bfe9a21/docs/homologacao-0.5.0-rc.10.md). A candidata usa gestão global existente. | Validar o papel canônico e seus escopos antes da promoção. Em aberto. |
| AUD-003 · Diferença entre ambientes | Alta | [STATUS.md](STATUS.md). Registro original: produção rc.5 e candidata rc.10 com dependências de esquema distintas. Em 04/12/2026, a produção está em 0.5.6 e a homologação em 0.5.0-rc.18. As migrações de produção não estão integralmente versionadas em `supabase/migrations/` (AUD-007). | Ensaiar promoção e reversão em base compatível. Em aberto. |
| AUD-004 · Proteção documental de menores | Alta | [GC-004](REQUISITOS.md). Falta conferir a versão vigente da autorização geral quanto a participação e frequência. | Localizar o instrumento e validar seu alcance. Em aberto. |
| AUD-005 · Evidências dispersas | Média | A estrutura inicial estava dividida entre branches. | Índice, requisitos e changelog implantados pelo A07. A revisão independente ainda não foi executada. |

A [auditoria histórica da 0.4.1](docs/historico/auditoria-0.4.1.md) conserva seu escopo original.

## Auditoria de 04/12/2026

Base: `main` em `3002311` (documental), ativos publicados `6c24d7b` (0.5.6) e Supabase de produção `qhofpjdqbirwbpdiffnk` consultado só em leitura. Método: leitura de documentos, código e SQL; páginas públicas no domínio oficial em 1440 px e 375 px; sessão autenticada da conta Master (papel global) no domínio oficial, com alternância entre modos e chamadas diretas às RPCs.

| Achado | Gravidade | Evidência e impacto | Recomendação e acompanhamento |
| --- | --- | --- | --- |
| AUD-006 · Biblioteca de autenticação via CDN sem verificação | Média | As quatro páginas carregavam `supabase-js` de `cdn.jsdelivr.net` sem SRI. A CSP liberava o CDN inteiro e, na tela de login, scripts embutidos. Um comprometimento do CDN exporia sessões. | Biblioteca no próprio domínio, script de login em `login.js` e CSP sem CDN e sem `unsafe-inline` em scripts. Corrigido na branch `claude/auditoria-2026-12-04` (candidata 0.5.7). |
| AUD-007 · Migrações de produção fora do repositório | Média | Produção registrava 15 migrações. Faltavam no repositório `20261203185258`, `20261203195113` e `20261203214049`, e as quatro do A14 estavam com os identificadores da homologação. Os pacotes de `supabase/releases/` diferem do aplicado só por `lock_timeout`, `statement_timeout` e `notify pgrst`. | As 15 migrações de produção estão em `supabase/migrations/` com identificadores e conteúdo exatos (MD5 conferido). A homologação mantém histórico próprio. Corrigido na mesma branch. |
| AUD-008 · Documentação de ambientes desatualizada | Baixa | `STATUS.md` (seção A11) e AUD-003 citavam a produção em rc.5. O índice de adendos não incluía o A14. | Corrigido na mesma branch. |
| AUD-009 · Teste `estabilizacao-052.mjs` falha em `main` | Baixa | Expira aguardando `.gn-map-axis`. A falha se reproduz em `main` sem alterações. O teste não acompanha o organograma da 0.5.6. | Atualizar o teste ao organograma do A14. Em aberto. |
| AUD-010 · Itens pessoais do Modo Genesiano | Média | Navegador, conta Master em Modo Genesiano: menu lateral com Meu cadastro, Agenda, Buscar GCs e Igrejas › Mapa Institucional; menu do usuário com Minha disponibilidade, Meu GC, Minha Agenda e Meu cadastro. Faltam Minha jornada, aceite de termos, Minhas escalas, Meus ministérios, Meus documentos, Notificações pessoais e solicitação de correções (A08 §2). Coincide com MODO-003 parcial. | Priorizar as telas pessoais restantes. Em aberto. |
| AUD-011 · Elegibilidade para alternância | Informativa | Desde a 0.5.1, designação em serviço voluntário publicado torna a sessão elegível ao Modo Gestão. O A08 §2 fala em atribuições administrativas, pastorais ou ministeriais. O Modo Gestão restaura só competências concedidas. | Confirmar com o responsável se a designação de voluntário conta como atribuição. Em validação. |
| AUD-012 · Atalhos de gestão no Modo Genesiano | Baixa | No Modo Genesiano, o menu do usuário ainda mostra "Pendências de GC" e "Minhas demandas da Comunicação". As RPCs de gestão continuam bloqueadas ou vazias. | Ocultar esses atalhos no Modo Genesiano, para não sugerir acesso indevido. Em aberto. |
| AUD-013 · Modo inicial e redução no servidor | Conforme | O registro `alternar_modo_sessao` em `eventos_auditoria` mostra a sessão iniciada em Modo Genesiano e a passagem ao Modo Gestão por ação do usuário. Em Modo Genesiano, `contexto_pessoas` não retorna campus; `listar_pessoas_campus`, `listar_gcs`, `listar_tipos_culto` e `listar_cultos` retornam vazio para Bahia; `painel_genesianos` e `listar_autocadastros` retornam 42501. Campus inicial Bahia (A14 §1). | Repetir com conta Genesiano sem atribuições. |
| AUD-014 · Avisos do verificador de segurança do Supabase | Informativa | 59 tabelas privadas com RLS sem políticas (negação por padrão, acesso apenas por RPC: desenho intencional). 116 funções `SECURITY DEFINER` executáveis por `authenticated`, com autorização interna. `agenda_publica` e `config_autocadastro` executáveis por `anon`, como esperado. `rls_auto_enable` (gatilho de evento padrão) também concedida a `anon`, sem efeito por chamada direta. Proteção contra senhas vazadas desativada. | Revogar `EXECUTE` de `public.rls_auto_enable()` para `anon` e `authenticated`. Verificar se a proteção contra senhas vazadas está disponível no plano Free. Em aberto. |
| AUD-015 · Backup do banco de produção | Alta | O painel do Supabase de produção indica "No backups". O plano Free não oferece backup gerenciado. | Rotina de dump lógico periódico (por exemplo, `supabase db dump` executado pelo responsável) guardada fora do Git. Em aberto. |
| AUD-016 · Nome do campus Argentina | Baixa | O banco registra "Gênesis Argentina — Buenos Aires". O autocadastro exibe "Gênesis Argentina". A migração `20261129172623` renomeou o campus para "Gênesis Argentina". | Confirmar o nome institucional e unificar. Em aberto. |

## Claude na implementação e na auditoria independente

A [DEC-011](DECISOES.md) autoriza Claude a implementar, testar e homologar. Para implementar, atualize `main`, registre a frente em [STATUS.md](STATUS.md), trabalhe em `claude/<assunto>` e abra Pull Request para integração. Em homologação, use dados fictícios e migrações versionadas. Em produção, obtenha o aceite expresso do responsável para cada publicação, conforme a DEC-009.

Para auditar, fixe os SHAs da produção e da candidata. O acesso de leitura é suficiente para inspecionar o repositório e emitir achados. Limite a integração ao repositório autorizado e verifique as permissões concedidas. Quando uma exportação for necessária, registre o SHA e exclua segredos, dados pessoais, dumps e credenciais.

Mantenha os achados, a implementação das correções e os retestes rastreáveis. Quando Claude implementar uma correção, registre seu reteste como evidência da implementação. A revisão independente dessa correção cabe a outro revisor. Preserve os critérios de evidência, severidade, impacto e cobertura desta auditoria.

## Work e Codex

Conecte o GitHub à conta autorizada no Codex, selecione somente o repositório do projeto e escolha a branch da tarefa. Em Codex local, abra o checkout autenticado e atualizado. Leia o `AGENTS.md` de `main` e a documentação correspondente. Faça a implementação em uma branch de trabalho e valide em `homologacao-0-5` conforme a autorização vigente. Operações de publicação têm os critérios definidos em AGENTS.md. Nenhuma credencial de infraestrutura é necessária para a revisão de código.

[Configuração do Codex Cloud](https://developers.openai.com/codex/cloud/)

## 03/12/2026 — Adendo 11 e rc.15

A homologação recebeu a Central de Demandas por campus. Testes transacionais confirmam regras de acesso, isolamento, histórico, auditoria, idempotência e rejeição de edições com versão desatualizada. Teste Chromium com API simulada confirmou os fluxos de interface. Os quatro arquivos servidos pelo Cloudflare coincidem com os arquivos locais. O ensaio autenticado no Cloudflare com uma conta de teste permanece pendente. Impacto de processo `comunicacao-demandas` pendente de revisão. [Evidências](https://github.com/genesischurchunited-gif/genesis-gestao/blob/ce9500586eee983e587dd25e71a989c8286c5676/docs/homologacao-0.5.0-rc.15.md).

## 0.5.2 · Estabilização

Corrigida a configuração Supabase de Autocadastro e Recuperação de Senha e acrescentada nova tentativa de carregar permissões. O Autocadastro consultou Bahia no site oficial e exibiu o estado de envio desativado. A página de Recuperação carregou no domínio oficial. A confirmação de entrega de e-mail, a navegação autenticada no site e a auditoria integral continuam pendentes. [Evidências e matriz de critérios prioritários](https://github.com/genesischurchunited-gif/genesis-gestao/blob/dfb2ebbbe8b02d9254a324e46d122a3d0c035691/docs/auditoria-estabilizacao-0.5.2.md).
