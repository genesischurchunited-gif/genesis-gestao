# Gênesis | Gestão — Homologação 0.5.0-rc.1

**Data:** 01/12/2026 · **Ambiente:** homologação institucional · **Infraestrutura:** R$ 0/mês

- [Prévia no Cloudflare Pages](https://homologacao-0-5.genesis-gestao.pages.dev/)
- [Cadastro Único para os quatro campus](https://homologacao-0-5.genesis-gestao.pages.dev/autocadastro/)
- [Versão do código publicado](https://github.com/genesischurchunited-gif/genesis-gestao/commit/cec11b7d19e5dea04bfc7d7cc8d67418120c22c6)

A candidata foi publicada a partir do ramo `homologacao-0-5`. O Supabase de homologação fica na organização institucional e contém o esquema restaurado da versão 0.4.1, catálogos institucionais e dados fictícios. O aviso de privacidade publicado é um texto exclusivo de testes. O projeto de produção e o ramo `main` não receberam alterações.

## Mudanças entregues

| Área | Comportamento na candidata |
| --- | --- |
| Cadastro Único | Link único com Bahia, Rio de Janeiro, Argentina e Paraguai. Envio exige conta confirmada, escolaridade, país, CEP ou código postal, origem e declaração de batismo. WhatsApp e Instagram são opcionais. O formulário pede o aceite de privacidade. |
| Fila de autocadastros | Quatro indicadores por campus, consolidação United, pesquisa da fila pendente e revisão autorizada. A aprovação gera a ficha e registra o aceite. A versão atual da interface apresenta os totais de aprovados e recusados e lista os pedidos em aprovação. |
| Situação inicial | Novas fichas começam como Gênesiano. O status Frequentador continua legível no histórico legado. A declaração de batismo não concede membresia automaticamente. |
| Gestão e Eixos | A alternância usa o contexto e as rotas existentes. Indicadores têm tratamento visual por estado. O painel de eixo lê lideranças vigentes quando o perfil tem permissão; não há cadastro de lideranças pela interface. |
| Acessibilidade | Atalho de teclado para ir ao conteúdo e fechamento por Escape no menu pessoal e no menu lateral em tela pequena. |

## Testes executados

| Superfície | Casos | Resultado |
| --- | --- | --- |
| Cloudflare Pages, prévia publicada | Login, Mostrar/Ocultar senha, recuperação e navegação do link único. Os quatro campus alcançaram a etapa de acesso. | Aprovado |
| API do Supabase de homologação, sessões Auth reais | Três contas fictícias autenticadas. Autocadastro encaminhado à fila da Bahia, reenviado com a mesma operação e aprovado pela secretaria local. Solicitante consultou ficha e status aprovado. United teve visão dos quatro campus. Solicitante e perfil local fora do campus receberam 403 ao consultar indicadores indevidos. | Aprovado |
| PostgreSQL, transação revertida | Novo adulto e menor, exigência de responsável, escolaridade, origem, batismo, CEP válido, e-mail da conta, privacidade, deduplicação, correção de nascimento, revisão, idempotência e isolamento de filas e lideranças. | Aprovado |
| PostgreSQL, papel `authenticated` e RLS | Acesso local apenas à Bahia, leitura dos seis eixos e 24 componentes, recusa da leitura direta da fila. As 21 tabelas de aplicação estão com RLS habilitada. | Aprovado |
| Chromium local, API simulada | Formulário, consentimento obrigatório, recuperação, indicadores, alternância Gestão/Eixos, rota e campus preservados, consulta de liderança e ausência de rolagem horizontal em 1440, 768 e 390 px. | Aprovado |
| PostgreSQL, ensaio de reversão | Restauração dos contratos anteriores dentro de transação, preservando a solicitação aprovada e a tabela de lideranças. | Aprovado |
| E-mail externo e navegador publicado autenticado | Confirmação e recuperação por e-mail externo, sessão autenticada no navegador da prévia e validação visual em dispositivos físicos. | Pendente |

A jornada do cadastro foi comprovada de ponta a ponta pela API com uma conta previamente confirmada. O teste de navegador usa o front-end real e substitui a API por respostas controladas para verificar navegação, aparência responsiva e interações.

## Trabalho em aberto

- Inserir o arquivo oficial da marca e validar a fidelidade visual com a liderança.
- Obter o aviso oficial de privacidade. Configurar e testar confirmação e recuperação por e-mail externo com os endereços de retorno do ambiente.
- Concluir matrizes de autorização e fluxos de Família, Trilha, Gabinete, Termo de Compromisso eletrônico/PDF, garimpo, integrantes, implantação ministerial, exceções, pausas, afastamentos, atuação temporária entre campus e indicadores. A candidata inclui somente a base de consulta de lideranças por eixo.
- Homologar edição de cadastro, transferência, fluxo de responsáveis em dispositivos reais e os módulos futuros previstos no Prompt Mestre.

## Reprodução e retorno

- Rode `node tests/navegador-homologacao.mjs` com Node 24 e Chromium disponível. Defina `GENESIS_TEST_CHROMIUM` se o executável estiver em outro caminho.
- Rode `supabase/tests/autocadastro_homologacao_0_5.sql` apenas no banco isolado com catálogos, aviso fictício e novas migrações aplicados.
- Para retorno, restaure a versão 0.4.1 do front-end no ambiente alvo e aplique o script `supabase/homologacao/reverter-0.5.0-rc.1.sql` somente após revisão. O script restaura os contratos substituídos, remove as novas rotas SQL e preserva registros e histórico.
