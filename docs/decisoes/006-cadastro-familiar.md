# Decisão 06 — Cadastro e vínculos familiares
Data: 29/11/2026
Estado: aprovada pelo usuário; implementação e homologação pendentes.

- Familiares externos podem ser cadastrados opcionalmente, com dados mínimos necessários e fundamento adequado para tratamento de dados. Não compõem indicadores eclesiásticos enquanto não possuírem vínculo eclesiástico. Não criar quinta situação eclesiástica.
- O cadastro de uma pessoa não pode exigir que seus familiares já estejam cadastrados, nem exigir o preenchimento de todos os vínculos familiares. A ausência de vínculo não impede finalizar o cadastro ou acessar as funcionalidades autorizadas.
- Um familiar da Gênesis pode ser cadastrado posteriormente; o vínculo deve poder ser acrescentado ou corrigido a qualquer momento, preservando os UUIDs e evitando duplicidades.
- Preservar reciprocidade das relações familiares quando confirmadas e as regras especiais de proteção de menores e identificação de responsável legal.
- Proposta técnica: permitir deixar vínculo em aberto, localizar posteriormente pessoa já cadastrada mediante busca restrita e solicitar associação com confirmação apropriada; não expor listagem geral ou dados de terceiros a usuários comuns. Não criar automaticamente registro duplicado ou vínculo com base somente em nome.
- Validação de vínculo, escopo de visualização e autorização de alteração devem ser tratados no backend; detalhes de aprovação do vínculo ainda podem ser definidos.
- Nenhuma alteração de produção no Supabase foi realizada por este registro.
