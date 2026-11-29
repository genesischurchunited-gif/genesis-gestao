# Gênesis Gestão | Testes do módulo Pessoas e Autocadastro

**29/11/2026 · versão 0.3.0 · Supabase institucional · migração 20261129210922**

| Verificação | Resultado |
| --- | --- |
| Quatro campus ativos e identificação pública por código | Aprovado no banco |
| RLS e privilégios | A fila privada não concede leitura direta ao perfil autenticado. Envio anônimo e acesso de visitante à fila foram bloqueados. |
| Isolamento multicampus | Administrador fictício da Bahia teve acesso à ficha e à fila da Bahia. Consultas ao campus Rio foram bloqueadas. |
| Cadastro administrativo | Adulto gravado como Frequentador. Menor gravado como Gênesiano quando associado a um responsável adulto do campus. Menor sem responsável foi bloqueado. |
| Correção e duplicidade | Correção de nascimento atualizou a ficha existente. Reenvio da mesma operação manteve o identificador. Um novo cadastro para a mesma pessoa foi bloqueado. |
| Profissões múltiplas | Dois valores preservados na ficha. |
| Autocadastro e consentimentos | Fluxo SQL testado com contas e termos fictícios. Sem termos, o envio foi bloqueado. Com os dois textos fictícios, foram verificados envio, idempotência, fila, aprovação e dois registros de aceite digital. |
| Privilégios após a aprovação | A conta foi vinculada à pessoa sem atribuições administrativas. |
| JavaScript | Sintaxe validada para os três scripts alterados e para o código de login da página principal. |
| CEP brasileiro | O ViaCEP retornou os campos esperados na consulta ao CEP de teste 01001-000. Os demais países usam preenchimento manual. |

Os testes SQL usam dados fictícios dentro de uma transação revertida. O roteiro está em `supabase/tests/pessoas_autocadastro.sql`. As alterações do banco são aditivas. O cadastro, os vínculos, os identificadores e os perfis existentes não precisam ser recriados.

## Pendências de homologação e escopo

- Autocadastro público ainda indisponível. O Supabase institucional está com a criação pública de contas desativada. A configuração vigente não fornece os dois termos aprovados e publicados para o fluxo. O Termo de Compromisso localizado no Drive pressupõe a participação na Trilha e assinatura com rubrica. A versão específica para o primeiro cadastro e o texto do sistema/LGPD não foram identificados. Ainda falta validar confirmação de e-mail com destinatário externo e o fluxo completo em navegador com conta real.
- O cadastro administrativo registra autorização declarada pelo operador na interface. O aceite eletrônico da pessoa ou responsável usa o fluxo de autocadastro, com as versões e a data preservadas.
- A detecção de duplicidade foi implementada. A vinculação assistida de uma solicitação a uma pessoa preexistente segue pendente.
- O responsável legal de menor tem vínculo persistido. Os outros vínculos familiares são coletados como declarações e ainda não têm relacionamento recíproco. O autocadastro de menor exige responsável com cadastro aprovado no mesmo campus.
- As aptidões, o batismo e a Trilha são coletados como declarações. O reconhecimento de batismo, a aprovação pastoral, a gestão da Trilha, as aptidões categorizadas, a revogação de consentimento e a edição completa da ficha existente seguem pendentes.
- Instagram institucional por campus, QR Codes e interface em espanhol e inglês seguem pendentes.
- Infraestrutura existente. Nenhum novo serviço pago, plano ou faturamento foi contratado.
