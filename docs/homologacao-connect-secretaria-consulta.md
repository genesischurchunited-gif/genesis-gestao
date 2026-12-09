# Homologação · Consulta da Secretaria no Connect (DIR-CONNECT-SECRETARIA-CONSULTA-20261209)

Versão 0.5.8-rc.72 · Homologa (`homologacao-adendo-15`) · Supabase de homologação · dados fictícios · R$ 0. Requisitos A15-06 e A15-07. Complementa DIR-CONNECT-FECHAMENTO-20261209 (rc.67).

## 1. Regra e implementação

| Regra da ordem | Implementação |
| --- | --- |
| Secretaria autorizada consulta o histórico do acompanhamento, inclusive observações | Autorização pela função vigente `genesis_private.secretaria_do_campus(pessoa,campus)` (vínculo ativo ou liderança principal/compartilhada do componente Secretaria, Genesiano do campus). Nenhum acesso novo é criado. `connect_detalhes` aceita a Secretaria do campus. |
| Somente no próprio campus | As três RPCs verificam a Secretaria por campus. `connect_contexto` lista só os campus em que a pessoa é Secretaria (ou já tinha papel/administração). |
| Somente leitura | `connect_painel` marca cada contato com `leitura`. As RPCs de escrita (`connect_acompanhar`, `connect_atribuir`, `connect_acolher`, `connect_gc_enviar`, `pastoral_cuidado_solicitar`, biblioteca, equipe, formulário público) **não mudaram**: continuam exigindo papel no Connect e, para integrante, a responsabilidade pelo contato. |
| Competências distintas sem ampliar a do integrante | Integrante que também é Secretaria vê os contatos do campus; os que não são seus chegam com `leitura=true` e sem telefone. O painel e as pendências dele contam só os contatos próprios. A escrita em contato alheio continua negada pelo servidor. |
| Sem acesso geral à Gestão e sem exposição em outros painéis ou exportações | Nenhuma outra RPC mudou. Indicadores, consolidado United, lista nominal, biblioteca e encaminhamentos continuam negados à Secretaria sem papel. Em leitura, o telefone não é enviado. |
| Integrar à tela existente, sem fluxo paralelo | Mesmo módulo Connect: Secretaria sem papel vê as abas Painel, Contatos e Acompanhamento. Em leitura não aparecem WhatsApp, registro de tentativa, edição, prorrogação, encerramento, ciência, reabertura, distribuição, encaminhamento a GC e cuidado pastoral. O nome do responsável vem do servidor (`responsavel_nome`). |

## 2. Testes

| Teste | Resultado |
| --- | --- |
| `supabase/tests/connect_secretaria_consulta.sql` (novo): Secretaria lê contatos e histórico com observação; sem telefone e sem equipe; nega tentativa, edição, encerramento, distribuição, cadastro, exportação, indicadores, biblioteca, encaminhamento a GC e cuidado pastoral; nega outro campus (BA→RJ e RJ→BA) e perfil sem autorização; líder e integrante mantêm o recorte; integrante + Secretaria lê o campus e só escreve no próprio contato; encerramento e reabertura aparecem para a Secretaria | 🟢 TESTE_OK |
| `connect_fechamento.sql` (regressão: distribuição manual, observação opcional e restrita, três tentativas, reabertura por retorno; sem o trecho do formulário público, que não mudou) | 🟢 TESTE_OK |
| `adendo15_connect_fluxos.sql` (regressão: equipe, acolhimento idempotente, distribuição, redistribuição, tentativas, encerramento, reabertura, outro campus, GC) | 🟢 TESTE_OK |
| Navegador `navegador-estabilizacao` (API simulada; sem o bloco de autocadastro do Engenheiro 02): abas da consulta, sem formulários e ações, sem leitura de GC e biblioteca, observação visível, sem rolagem a 320/390 px | 🟢 45 OK |
| Reversão ensaiada com rollback | 🟢 REVERSAO_OK, estado intacto |

## 3. Limites

- Perfis reais de Secretaria não foram usados. A validação com perfis fictícios do Diretor continua pendente.
- O registro de quem consultou não é gravado (as demais consultas do Connect também não gravam). Se o Diretor quiser trilha de consulta, é decisão nova.

## 4. Reversão

- Banco: `supabase/homologacao/reverter-connect-secretaria-consulta.sql` restaura as três funções anteriores e remove a versão `20261209225646`. Não há dados a desfazer.
- Interface: voltar `public/connect.js` e as referências de versão ao commit anterior ao rc.72.
