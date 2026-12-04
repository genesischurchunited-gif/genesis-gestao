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
