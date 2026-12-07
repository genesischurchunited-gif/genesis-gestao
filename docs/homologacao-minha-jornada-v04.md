# Homologação · Minha Jornada V04: caminhada e Minha Formação (0.5.8-rc.44)

Ordem: DIR-MINHA-JORNADA-PACOTE-V04-20261207 (pacote `central-operacional/pacotes/minha-jornada-v04.md`, blob 9ff15bd; HTML V04 blob f3c1cdf; referência 50faec6). Ambiente: Homologa. Base: `homologacao-adendo-15` e0dd236 (rc.43). Sem migração e sem dados reais. Produção intocada (DEC-014).

## O que mudou

- `public/jornada.js` (rota `minhajornada`, mesmo módulo e mesmo contrato `jornada_minha`): duas abas, **Minha caminhada** e **Minha Formação**.
- Caminhada: percurso V04 em zigue-zague (viewBox 340 × 120 por etapa, nós alternados em 72,0588 % e 27,9412 %, 48 px; 39 px até 400 px; rótulos do lado oposto; máximo 560 px). A altura acompanha o número real de etapas: Cadastro Único, Batismo, Trilha Genesiana, Termo Genesiano, Gabinete Pastoral e Conclusão integral, nesta ordem (Termo antes do Gabinete, conforme o fluxo existente).
- "Seu momento atual": a etapa em andamento; se não houver, a primeira pendente.
- Cada nó é um botão com o estado no nome acessível. Toque ou Enter abre o detalhe da etapa e leva o foco até ele.
- Trilha: o detalhe reaproveita `genesisMinhaTrilha` (trilha.js). Mostra as aulas registradas, a situação do Termo e do Gabinete e a ação existente "Li e aceito o Termo do Genesiano", quando o servidor permite (`pode_assinar`). Termo não publicado: orientação existente.
- Batismo: as subetapas vêm do servidor sem alteração. O nó só fica concluído com "Batismo confirmado" ou "Batismo anterior reconhecido". A declaração, sozinha, não conta.
- Autorização excepcional da Trilha (`dispensada`): "Autorização excepcional · não conta como concluída", sem ✓.
- Acolhimento (Connect), Café facultativo e GC ficam num painel à parte, sem pré-requisito, com atalho para Meu GC.
- Erro na consulta: mensagem própria e botão "Tentar novamente", sem etapas fabricadas. Sem ficha: orientação para a Secretaria e para usar a mesma conta, sem cadastro duplicado.
- Minha Formação: lê `cursos_meus` e mostra cursos em andamento e concluídos, atuações e turmas abertas. Inscrições e cancelamentos continuam em **Meus cursos** (botão "Abrir Meus cursos"). Certificados, pontos, medalhas e habilidades aparecem como ainda sem registro.
- `public/jornada.css` novo (estilos da caminhada), carregado só na rota. `public/app.js` só troca a versão do import e acrescenta o CSS.

## Matriz focal

| ID | Cobertura | Situação |
| --- | --- | --- |
| MJ01 | Geometria a 320/390/768/1440 px: nós alternados (±1 %), tamanho 39/48 px, rótulo sem sobreposição nem corte, sem rolagem horizontal | 🟢 simulado · iPhone físico ⚪ (Work) |
| MJ02 | Enter no nó do Termo abre o detalhe e põe o foco no resumo; estado no aria-label | 🟢 simulado |
| MJ03 | Erro da RPC × sem ficha × ficha vinculada | 🟢 simulado |
| MJ04 | Batismo só concluído com reconhecimento devolvido pelo servidor | 🟢 por código; cenário fictício no banco ⚪ |
| MJ05 | Aulas em qualquer ordem pelo registro (`n de 3`, aulas listadas por trilha.js) | 🟢 simulado (1, 2, 3) · ordem 2→1→3 no banco ⚪ |
| MJ06 | Termo: ação existente só com `pode_assinar`; orientação se não publicado | 🟢 simulado (publicado) |
| MJ07 | Termo antes do Gabinete; Gabinete só com a situação pessoal | 🟢 simulado |
| MJ08 | Batismo e Trilha simultâneos; Connect/Café/GC sem pré-requisito | 🟢 simulado |
| MJ09 | Exceção não vira conclusão | 🟢 por código |
| MJ10 | Formação: em andamento, concluídos e vazio, ofertas separadas | 🟢 simulado |
| MJ11 | Inscrição/cancelamento pelo fluxo existente; leitura sem mutação | 🟢 simulado |
| MJ12 | Pontos, medalhas e habilidades: sem fonte, então estado vazio explícito, sem ranking | 🟢 (lacuna de dados) |
| MJ13 | Outra identidade/campus: contratos inalterados, o servidor usa só a própria pessoa | sem mudança de servidor · Work ⚪ |
| MJ14 | Regressão: suíte 21 🟢, 1 🔴 já conhecido (estabilizacao-052) | 🟢 |
| MJ15 | Falha e nova tentativa sem duplicar mutação | 🟢 simulado |
| MJ16 | Instrução humana abaixo | 🟢 |

Lacunas de dados (encaminhadas à Arquitetura, sem bloquear): certificados, pontos, medalhas e habilidades ainda não têm contrato em `cursos_meus`. A situação de "conferência pendente" do batismo declarado depende de `batismo_situacao` no servidor, sem mudança neste recorte.

## Testes

- `tests/navegador-estabilizacao.mjs` (bloco A15-21/V04) 🟢 simulado com dados fictícios. Suíte local: 21 🟢, 1 🔴 já conhecido (estabilizacao-052, sem relação).
- Sem migração. Supabase não alterado.

## Instrução humana (CI08)

> *Minha Jornada*
> 1. Entre no Gênesis | Gestão em Modo Genesiano e toque em **Minha jornada**, no menu ou no Início.
> 2. Em **Minha caminhada**, o destaque laranja mostra o seu momento atual. Toque em uma etapa para ver o detalhe.
> 3. Ao terminar as três aulas, abra **Trilha Genesiana** e toque em **Li e aceito o Termo do Genesiano**, se o botão aparecer. Confirme.
> 4. Em **Minha Formação**, veja seus cursos. Para se inscrever ou cancelar, toque em **Abrir Meus cursos**.
> 5. Se aparecer "Jornada indisponível", procure a Secretaria do seu campus e use esta mesma conta.

## Reversão

`git revert` do commit deste recorte em `homologacao-adendo-15`. Volta a jornada.js da rc.11, que é o import da rc.43. Sem dados nem migrações a desfazer.
