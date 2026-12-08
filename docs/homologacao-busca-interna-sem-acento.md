# Homologação · Busca interna sem acento (rc.63)

Ordem: SOL-ENG01-BUSCA-E-VISTORIA-MASTER-20261208 · Ambiente: Homologa (`parpcubvauslnoxszdis`) · Dados fictícios.

## 1. Achado e correção

| Item | Antes | Depois |
| --- | --- | --- |
| Termo “Joao” × nome “João” | Não encontrava | Encontra |
| Comparação no navegador | `toLowerCase` | `toLocaleLowerCase('pt-BR')` + NFD sem diacríticos (padrão de `mapa.js` e `agenda.js`) |
| Comparação no servidor | `lower`/`ilike` | `genesis_private.busca_normalizar` (privada, `immutable`) |
| Escopo por campus, permissões, mínimo de caracteres, limites | — | Inalterados |
| Nomes armazenados | — | Inalterados |
| Busca pública de familiares (`pessoas.js`, Engenheiro 02) | — | Fora do escopo; não alterada |

## 2. Pontos alterados

| Camada | Local |
| --- | --- |
| Navegador | `app.js`: Genesianos do campus, consolidado United, fila de Autocadastros · `connect.js`: contatos · `gc-painel.js`: lista de GC |
| Servidor | `curso_candidatos`, `curso_reposicao_candidatos`, `zeladoria_emp_pessoas`, `zeladoria_limpeza_pessoas`, `zeladoria_obreiro_pessoas` |

## 3. Testes

| Teste | Resultado |
| --- | --- |
| `supabase/tests/busca_interna_sem_acento.sql` (Master global; Joao, JOAO fic, joão fictício, ficticio zba; mesmo nome no Rio fora da Bahia; Joaquim sem falso positivo; mínimo de 2 caracteres; Genesiano comum 42501; função privada) | 🟢 TESTE_OK |
| `zeladoria_a16_15_limpeza.sql` completo | 🟢 TESTE_OK |
| Z5/Obreiro, trecho da busca (com e sem acento, só no campus) | 🟢 |
| Cursos, trecho da busca (com e sem acento, campus e público, mínimo de 3 caracteres) | 🟢 |
| Navegador `navegador-estabilizacao.mjs`, etapa “Busca interna de Genesianos sem acento” | 🟢 simulado (cópia sem o bloco do autocadastro público, que falha na base pela frente do Engenheiro 02) |
| Navegador: connect-etapa02, gc-organograma, mapa-gc, sem-null-dom, nomeacoes-gestao, equipes-ministeriais, meu-cadastro-053, zeladoria-z1, atualizacao-versao, config-ambientes | 🟢 |
| `estabilizacao-052.mjs` | 🔴 na base e nesta versão (mesma etapa do autocadastro público; não é regressão) |
| Ensaio da reversão em transação | 🟢 ENSAIO_REVERSAO_OK, estado preservado |

## 4. Reversão

`supabase/homologacao/reverter-busca-interna-sem-acento.sql` restaura `lower`/`ilike`, remove a função e a versão `20261208193947`. No navegador, reverter o commit da rc.63.

## 5. Acesso de Master para a vistoria do Work

| Verificação | Resultado |
| --- | --- |
| Contas de teste registradas (`contas_teste_credenciais`) | 5 contas do Worship, sem atribuição administrativa |
| Atribuições `united_gestao`/`admin_campus` vigentes | 4, todas de perfis reais |
| Master fictício autorizado | **Não existe** |

Restrição: a vistoria do Work como Master depende de decisão do Diretor. Nenhum acesso foi criado.

Proposta de mínimo privilégio (não executada):

1. O Diretor autoriza nominalmente uma conta fictícia `@example.invalid` com `united_gestao` somente no Homologa.
2. O Claude cria a conta por script versionado com marcador em `registros_ficticios`, validade definida e script de revogação.
3. A senha fica só em `contas_teste_credenciais`; o Diretor a repassa ao Work por canal seguro.
4. A conta é revogada ao fim da vistoria.

Alternativa sem conta nova: o Work valida com evidências do teste integrado e do navegador simulado.
