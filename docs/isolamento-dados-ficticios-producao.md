# Isolamento de dados fictícios na promoção a produção

Ordem: DIR-ISOLAMENTO-DADOS-FICTICIOS-PRODUCAO-20261207 (ARQUITETURA.txt). Escopo liberado: preparação e verificação técnica.
Esta etapa não exclui dados, não altera produção e não publica nada. Regra do diretor: migram as funcionalidades, não os dados fictícios usados nos testes.

- Data: 07/12/2026, rodada automática da Engenharia (Claude), horário da Bahia.
- Base verificada: branch `claude/genesis-gestao-execucao-r5z48m` e `homologacao-adendo-15` em `ee76f4c` (cliente 0.5.8-rc.39).
- Ambientes, todos consultados apenas para leitura:
  - Supabase de homologação `parpcubvauslnoxszdis`.
  - Supabase de produção `qhofpjdqbirwbpdiffnk`, onde só foi lida a lista de migrações.

## 1. Como a promoção acontece hoje

| Item | Situação |
| --- | --- |
| Produção | Última migração aplicada: `20261203232117` (versão 0.5.6). Há 45 migrações versionadas posteriores e pendentes de promoção. |
| Mecanismo | São migrações versionadas em `supabase/migrations/` e pacotes por versão em `supabase/releases/<versão>/`. Não há CI, seed automático nem cópia de banco. |
| Roteiros de dados de teste | Ficam em `supabase/homologacao/`, fora de `migrations/`. Só rodam por execução manual no banco de homologação. |
| Cliente (Cloudflare) | O diretório `public/` não contém nomes, contas ou registros fictícios. O selo usa a RPC `pessoas_ficticias` e tolera a ausência dela. |
| Pacotes 0.5.0, 0.5.1 e 0.5.3 | Nenhuma ocorrência de Teste, fictício ou example.com. |

## 2. Achado principal: migrações que não podem ser promovidas

| Migração | O que executa | Classificação |
| --- | --- | --- |
| `20261207110523_piloto_worship_cenario_ficticio` | Chama `cenario_worship_bahia_aplicar()`, que **insere** 9 pessoas Teste, um operador sem login, um Termo fictício e as funções ministeriais, além de vínculos, batismos, aceites, exceções e liderança de Comunicação. | **Somente homologação. Bloqueada para produção.** |
| `20261207110847_piloto_worship_unifica_marcador_ficticio` | Remove o cenário da anterior e descarta a estrutura `dados_ficticios`. O efeito líquido de esquema das duas juntas é nulo. | **Somente homologação.** Só faz sentido onde a anterior rodou. |
| `20261207115052_contas_teste_credenciais` | Cria a tabela privada de senhas das contas temporárias de teste. Não grava dados. | **Somente homologação. Classificação a confirmar pela Arquitetura.** |

Aplicar a 110523 em produção, mesmo seguida da 110847, gravaria registros fictícios no banco real por alguns instantes. A remoção posterior não desfaz os efeitos colaterais, como auditoria e sequências. Se o catálogo divergir, a migração aborta. Por isso, as três ficam em [`supabase/isolamento/lista-somente-homologacao.txt`](../supabase/isolamento/lista-somente-homologacao.txt).

Na promoção, o procedimento proposto é **não executar** essas versões. Se o histórico de migrações precisar ficar contínuo, elas podem ser registradas como não aplicáveis, sem executar o SQL. A forma de registro depende de decisão da Arquitetura e do diretor e não foi aplicada.

Dependências conferidas: nenhuma migração promovível usa objetos criados só por essas três. A `20261207051706_registros_ficticios_marca` só cria esquema, sem dados. Ela é promovível porque o selo da interface depende dela, e em produção ficaria vazia.

## 3. Verificador estático (reprodutível)

O verificador [`supabase/isolamento/verificar-migracoes.py`](../supabase/isolamento/verificar-migracoes.py) classifica cada migração pelo que ela executa ao ser aplicada. Ele considera:

- DML de nível superior;
- chamadas de nível superior a funções do próprio arquivo cujo corpo grava em tabelas de pessoas, contas ou derivados;
- literais de teste.

O script falha quando uma migração fora da lista grava em tabela sensível.

- Resultado em `ee76f4c`: **OK**. São 57 migrações promovíveis e 3 somente de homologação. Os demais DML são cargas de catálogo institucional (campus, perfis, tipos de culto, agenda, processos e impactos, redes do campus, componentes Worship), sem pessoas.
- Contraprova: com a lista vazia, o verificador acusa **BLOQUEAR** em 110523 (13 tabelas sensíveis e literal de teste) e em 115052 (estrutura de contas de teste).

## 4. Inventário em homologação por categoria (agregados, sem dados pessoais)

O marcador oficial é `genesis_private.registros_ficticios` (tabela e ID), sem depender de nome. Há 117 marcas:

| Categoria | Tabela | Marcas |
| --- | --- | --- |
| Pessoas | `public.pessoas` | 9 |
| Ficha e campus | `cadastro_pessoal`, `vinculos_pessoa_campus`, `historico_situacao_eclesiastica`, `batismos` | 9 cada |
| Requisitos | `termos_lgpd` (fictício, não publicado) / `aceites_lgpd` / `trilha_excecoes` | 1 / 9 / 18 |
| Contas | `auth.users` / `usuarios` (5 contas e o operador) / `contas_teste_credenciais` | 5 / 6 / 5 |
| Ministério | `funcoes_ministeriais` / `ministerio_vinculos` / `ministerio_vinculo_funcoes` / `ministerio_liderancas` | 5 / 10 / 10 / 2 |
| Comunicação | `comunicacao_equipe` | 1 |

### Rastreabilidade dos derivados

O levantamento percorreu todas as colunas `uuid`, `uuid[]` e `jsonb` de `public` e `genesis_private` e todas as chaves estrangeiras para pessoas, usuários e `auth.users`.

- Todo registro que referencia uma ficha ou conta fictícia está marcado, com duas exceções:
  - **`auth.identities`** (5): saem em cascata com `auth.users` (`on delete cascade`).
  - **`eventos_auditoria`** (3): auditoria de definição de liderança e de atribuição de função sobre registros fictícios. O ator é real e a referência é feita por `registro_id`.
- Os eventos de auditoria ficam **preservados**, como a ordem determina, e são identificáveis pela junção com o marcador.
- Nenhum `jsonb` contém ID fictício.

Nenhum dado de homologação vai para produção, porque a promoção leva só esquema. O inventário serve de base para filtros e para a exclusão seletiva no próprio Homologa.

## 5. Ensaio isolado

| Ensaio | Resultado |
| --- | --- |
| Estático, sem banco | 🟢 OK (seção 3). |
| Postgres 16 local descartável com stub Supabase (`ensaio-promocao.sh` e `supabase-stub.sql`) | ⚪ **Parcial.** O esquema-base anterior a `20261129172623` (campus, eixos, componentes, pessoas) **não está versionado** no repositório, e o ensaio falha na primeira migração. O banco local foi descartado. |
| Exclusão seletiva no Homologa | Já ensaiada com ROLLBACK em `supabase/tests/registros_ficticios_cenario.sql` e `contas_teste_worship.sql` (registros anteriores). |

Próximo passo do ensaio dinâmico: obter um esquema-base **sem dados** (`pg_dump --schema-only` do banco de produção, feito por quem tem a credencial e fora do chat), colocá-lo antes do stub e rodar `completo` e `promocao`. O critério é zero linha em pessoas, contas e derivados no modo `promocao`.

## 6. Controles para a promoção nominal (DEC-014)

1. Antes de promover, rodar `python3 supabase/isolamento/verificar-migracoes.py` no SHA autorizado. Resultado diferente de OK bloqueia a promoção.
2. Montar o pacote com as migrações posteriores a `20261203232117`, **exceto** as da lista somente de homologação.
3. Não executar nenhum arquivo de `supabase/homologacao/` em produção. Não copiar banco e não usar dump de homologação.
4. Depois da promoção, em produção e só com leitura: confirmar `count(*) = 0` em `genesis_private.registros_ficticios`, ausência de `contas_teste_credenciais` e ausência de contas `@example.com`.

## 7. Reversão

- Esta etapa só acrescenta documentação e scripts de verificação em `supabase/isolamento/`, sem migração e sem alterar banco ou cliente. Para reverter, basta reverter o commit no Git.
- Na promoção futura, cada migração promovida tem reversão própria. As três da lista não entram, portanto não precisam de reversão em produção.

## 8. Pendências encaminhadas

- **Arquitetura:** confirmar a classificação da `20261207115052` como somente de homologação e a forma de registrar no histórico de produção as versões não aplicáveis. Até a decisão, a promoção dessas versões fica **bloqueada**.
- **Diretor ou detentor da credencial:** esquema-base sem dados para o ensaio dinâmico, entregue fora do Git e do chat se houver risco, ou versionado como migração-base se a Arquitetura decidir assim.
- **Codex:** revisão independente do verificador, da lista e do inventário.
- **Work:** vistoria das evidências, sem operação destrutiva.

## 9. Complemento da sessão manual (07/12/2026): ensaio dinâmico, contas antigas e conferência

Duas sessões da Engenharia atenderam esta ordem em paralelo e chegaram à mesma classificação. Este bloco junta o que a sessão manual acrescentou, sem duplicar o que está acima. A lista `lista-somente-homologacao.txt` é a fonte única dos dois verificadores.

### 9.1 Ensaio dinâmico no Homologa, em transação desfeita (fecha a lacuna da seção 5)

Reapliquei o texto integral de `20261207110523` e depois o de `20261207110847` dentro de um único bloco que termina sempre em `raise exception`. Todo o efeito foi desfeito. Contei 21 tabelas em três momentos:

| Tabela | Antes | Após 110523 | Após 110847 |
| --- | --- | --- | --- |
| `public.pessoas` | 19 | 29 | 19 |
| `trilha_excecoes` | 18 | 36 | 18 |
| `ministerio_vinculos` / `ministerio_vinculo_funcoes` | 10 / 10 | 20 / 21 | 10 / 10 |
| `aceites_lgpd`, `batismos`, `cadastro_pessoal`, `vinculos_pessoa_campus`, `historico_situacao_eclesiastica` | — | +9 cada | igual ao início |
| `funcoes_ministeriais` / `termos_lgpd` / `usuarios` / `comunicacao_equipe` | 10 / 2 / 17 / 2 | 15 / 3 / 18 / 3 | 10 / 2 / 17 / 2 |
| `dados_ficticios` (marcador paralelo) | ausente | 93 | ausente |
| `eventos_auditoria` / `auth.users` / `registros_ficticios` / `impactos_processos` | 90 / 15 / 117 / 41 | igual | igual |

O par tem efeito líquido zero nas linhas e nenhum evento de auditoria. Isso confirma o risco: cada migração é confirmada separadamente, e 10 pessoas e 93 linhas fictícias ficam gravadas de fato entre uma e outra. Depois do ensaio, conferi: marcador paralelo ausente, operador e Termo fictícios ausentes, 117 marcas intactas. O ensaio no Postgres local (seção 5) continua dependendo do esquema-base.

### 9.2 Contas de domínio de teste fora do marcador

| Grupo | Contas | Criadas | Com usuário / ficha | Ativas |
| --- | --- | --- | --- | --- |
| Marcadas (`registros_ficticios`) | 5 | 07/12 | 5 / 5 | 5 |
| **Não marcadas** (`@example.com`/`.invalid`) | 6 | 01–04/12 | 6 / 6 | 4 |

As 6 são fixtures de homologação anteriores ao marcador. Não marquei por domínio ou nome, porque a ordem proíbe depender de heurística. Elas não migram, porque a promoção não copia dados. **Encaminhado à Arquitetura:** decidir se entram no marcador.

### 9.3 Controles acrescentados

| Controle | Arquivo | Teste |
| --- | --- | --- |
| Verificador de pacote: qualquer arquivo, inclusive `forward.sql` de `releases/` e cópias renomeadas de roteiros do Homologa. Regras R0–R6, entre elas o saneamento destrutivo pelo marcador | `supabase/isolamento/verificar-pacote.mjs` | `tests/isolamento-promocao.mjs` 🟢 (simulado, sem banco) |
| Conferência somente leitura pós-promoção, só com contagens: marcas, credenciais, marcador paralelo, funções de cenário, Termo fictício, contas de teste, migrações excluídas | `supabase/isolamento/conferir-pos-promocao.sql` | Rodada no Homologa 🟢 (117 marcas, 5 credenciais); produção ⚪ só após autorização |

O passo 4 da seção 6 passa a usar `conferir-pos-promocao.sql`. Esperado em produção: `marcas_registros_ficticios` = 0; `tabela_credenciais_teste` e `marcador_duplicado_dados_ficticios` = ausente; demais = 0. Também antes de promover: `node supabase/isolamento/verificar-pacote.mjs <arquivos do pacote>`, com saída 0.
