# 0.5.8-rc.24 · Pacote Menu/GC/Autocadastro · Parte D (autocadastro: orientação e reenvio)

Fonte: `docs/adendos/complemento-menu-gc-autocadastro-v1.md` (Autocadastro), protótipo `docs/prototipos/23-autocadastro-confirmacao.html` e matriz v1.1 (AC01–AC05). Sem banco, sem migração. Produção não alterada; o autocadastro público em produção continua fechado até a validação de privacidade.

| ID | Mudança | Situação |
| --- | --- | --- |
| AC01 | Após "Criar conta" com confirmação pendente: texto neutro aprovado (caixa de entrada, spam, lixo eletrônico; link; voltar para Entrar; não criar outra conta), "Voltar para Entrar" com o e-mail preenchido. Senha limpa, sem sessão aberta. | 🟢 simulado |
| AC02 | Cadastro repetido barrado pelo limite do servidor: mesma orientação neutra, sem declarar criação. Falha genuína: "Não foi possível criar a conta agora…", sem orientação de sucesso. | 🟢 simulado |
| AC03 | Botão "Reenviar e-mail de confirmação": só por clique; envia apenas tipo, e-mail e redirect autorizado (sem senha); resposta neutra igual para conta existente ou não; limite do servidor (429) vira "Aguarde antes de pedir um novo envio.", sem prazo fixo no produto; falha real identificada. `disable_signup` respeitado (sem "Criar conta" quando desligado). | 🟡 simulado; o valor do limite configurado no Supabase Auth de homologação não é legível pelas ferramentas desta sessão (usa o limite do serviço) |
| AC04 | Entrar com e-mail não confirmado mostra a orientação e o reenvio; senha errada mantém a mensagem genérica. Conta Auth, confirmação, formulário do Cadastro Único e aprovação da secretaria continuam etapas separadas. | 🟢 simulado |
| AC05 | Só e-mails de autenticação do Supabase Auth; nenhum envio operacional; nada guardado no armazenamento local; CSP inalterada. | 🟢 simulado |

## Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `tests/autocadastro-confirmacao.mjs` (iPhone 13 e desktop): os cenários acima, inclusive conta existente × inexistente com a mesma resposta | Navegador com Auth simulada, credenciais fictícias | OK |
| 8 suítes de navegador padrão | Navegador simulado | OK |

Não feito: reenvio real contra o Auth de homologação, para não disparar e-mail a endereço fictício (devolução prejudica o remetente). A vistoria do Work pode usar uma caixa de teste própria.

## Reversão

Reverter o commit desta entrega (volta a mensagem única "Confira seu e-mail…").

Homologa oficial: 0.5.8-rc.24 = `d256f1e`. Rodapé e SHA-256 de index.html, autocadastro/index.html, autocadastro.js e pessoas.css conferidos na URL oficial. Abertura real do autocadastro no link oficial: o contêiner desta sessão não alcança *.supabase.co, então a etapa de consulta da igreja não pôde ser exercida por aqui; a função config_autocadastro responde para o perfil anônimo na homologação (verificado por SQL, transação com ROLLBACK).
