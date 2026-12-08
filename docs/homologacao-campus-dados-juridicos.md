# Dados institucionais da igreja · homologação rc.61

Ordem: DIR-CAMPUS-DADOS-JURIDICOS-20261208 (ARQUITETURA.txt, 971e5ea). Ambiente: Supabase de homologação e Homologa oficial. Produção não alterada (DEC-014).

## O que mudou

| Item | Implementação |
| --- | --- |
| Local | Gestão → Cadastro Base → Dados institucionais (cadastro único do campus, A15-C01). Nenhum módulo paralelo. |
| Nome da igreja e país | Lidos de `public.campus` (não editáveis aqui). |
| Razão social | `campus_dados.razao_social`, 2 a 200 caracteres, opcional. |
| Identificador jurídico | Brasil: tipo `cnpj`, 14 dígitos com verificadores válidos, gravado só com dígitos. Exterior: tipo `outro`, com o nome do identificador do país (ex.: CUIT, RUC); CNPJ recusado fora do Brasil. |
| Endereço institucional | Campos existentes (endereço, bairro, cidade, CEP). |
| E-mail institucional | Opcional; formato validado na tela e no servidor. |
| Atendimento à privacidade | Fixo na Secretaria da igreja (`privacidade_canal='secretaria'`, decisão expressa). |
| Quem edita | `pessoas_admin(campus)`: Master e Gestor competente no escopo, com a regra de 2FA vigente. Demais perfis do Cadastro Base só leem. |
| Histórico | `campus_dados_historico` (antes/depois, autoria, data, versão); exibido aos editores. Auditoria por hash em `eventos_auditoria`. |
| Compatibilidade | Chaves ausentes no envio preservam o valor gravado (tela antiga em cache não apaga dados jurídicos). |
| Fonte única | `genesis_private.campus_dados_institucionais(campus)`, sem exposição a clientes, para o futuro Termo de Uso e Privacidade. |
| Sem efeitos colaterais | Nenhum dado preenchido automaticamente; termo, aceite, Auth e autocadastro intocados. |

## Testes

| Teste | Tipo | Resultado |
| --- | --- | --- |
| `supabase/tests/campus_dados_juridicos.sql`: leitura com país; CNPJ válido com máscara; CNPJ com dígito errado, repetido e curto recusados; e-mail inválido recusado e ausência aceita; chaves ausentes preservadas; concorrência; histórico antes/depois com autor; admin Bahia recusado no Rio; Buenos Aires com CUIT, sem rótulo recusado, CNPJ recusado, remoção do identificador; Genesiano comum sem leitura e sem gravação; fonte única; 5 auditorias; permissões | Integrado no Homologa, fictícios, desfeito | 🟢 TESTE_OK |
| `tests/navegador-estabilizacao.mjs` · Cadastro Base → Dados institucionais: nome, país, Secretaria e histórico visíveis; Brasil sem campo de rótulo; CNPJ inválido barrado na tela; CNPJ válido enviado com versão; sem rolagem lateral em 320, 390 e 1440 px | Simulado (Chromium) | 🟢 |
| Regressão de navegador | Simulado | 19 🟢; 3 🔴 já falhavam na base rc.60 sem esta entrega (`estabilizacao-052`, `autocadastro-confirmacao` e a etapa de autocadastro do `navegador-estabilizacao`, frente do Engenheiro 02) |
| Sessão real com Master e 2FA | — | ⚪ |

## Reversão

`supabase/homologacao/reverter-campus-dados-juridicos.sql` restaura as duas funções da A15-C01 e remove histórico, funções e colunas novas (dados jurídicos digitados se perdem). Interface: voltar `public/cadastro-base.js`, `public/app.js` e `public/index.html` à rc.60 (`fa27ee9`).

## Instrução humana (CI08)

1. Entre no Homologa com conta fictícia de Master ou Gestor do campus Bahia e passe para o Modo Gestão.
2. Abra **Cadastro Base → Dados institucionais**. Confira nome da igreja, país (BR) e "Atendimento à privacidade: Secretaria da igreja".
3. Digite uma razão social fictícia e o CNPJ de teste `11.222.333/0001-82`. Salve: a tela recusa ("CNPJ inválido").
4. Corrija para `11.222.333/0001-81`, deixe o e-mail vazio e salve. Recarregue: os dados permanecem e aparecem no histórico com seu nome e horário.
5. Com Gestor de Buenos Aires (fictício): o campo pede o nome do identificador (ex.: CUIT) e o número; sem o nome, a gravação é recusada.
6. Com perfil sem gestão do campus: os campos aparecem bloqueados ou a área não abre.
7. Ao terminar, apague os dados fictícios pelos mesmos campos (deixe em branco e salve).

Não use dados jurídicos reais nesta vistoria.
