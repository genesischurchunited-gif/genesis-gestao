# Gênesis | Gestão — Índice Mestre de Evolução
Atualização: 06/12/2026 (fechamento documental A16). Inventário documental de arquitetura, não autorização de implementação ou promoção. Fonte: A03 §13 (catálogo), Prompt Mestre, REQUISITOS.md, índice dos Adendos 01–16, índice dos protótipos, CO-0006/0007 e decisões do diretor nesta conversa. Atualizar a cada fechamento de módulo; manter IDs institucionais e não duplicar componentes.

Legenda: M = modelagem específica aprovada (pode haver decisões residuais); B = base transversal aprovada, detalhamento específico não localizado nas fontes examinadas; P = modelagem parcial; D = encerrado por declaração do diretor, consolidação documental específica a verificar. Nenhum destes estados significa implementação integral, homologação ou publicação. Para estado técnico, consultar REQUISITOS.md e relatórios nominais da Central Operacional.

## 1. Catálogo dos seis eixos e 24 componentes
| ID | Eixo | Componente | Modelagem | Fonte / próximo passo |
|---|---|---|---|---|
| 01 | Adoração & Presença | Genesis Worship | M | A10; escalas, repertório, ensaios, medley |
| 02 | Adoração & Presença | Intercessão | B | A01/A03; conferir requisitos próprios |
| 03 | Adoração & Presença | Arte Profética | B | A01/A03; conferir requisitos próprios |
| 04 | Experiência & Produção | Voluntários | M | A12, protótipo 09 |
| 05 | Experiência & Produção | Mídia (Comunicação) | M | A11/A14, protótipo 07; unidade de prazo residual |
| 06 | Experiência & Produção | Gourmet | M | A13, protótipo 10 |
| 07 | Experiência & Produção | Store | M | A13, protótipo 11 |
| 08 | Conexão & Discipulado | Connect | M | A15, protótipo 13 |
| 09 | Conexão & Discipulado | Trilha | M | A15, inclui Gabinete Pastoral |
| 10 | Conexão & Discipulado | Batismo (Escola do Batismo) | M | A15, protótipo 13 |
| 11 | Conexão & Discipulado | GC | M | A06/A08; pontos residuais A06 |
| 12 | Famílias & Gerações | ONE \| Família | B | A01/A03; conferir requisitos próprios |
| 13 | Famílias & Gerações | Ministério de Homens | B | A01/A03; conferir requisitos próprios |
| 14 | Famílias & Gerações | Ministério de Mulheres | B | A01/A03; conferir requisitos próprios |
| 15 | Famílias & Gerações | Legacy Kids | M | A11 complemento/A12, protótipo 08 |
| 16 | Famílias & Gerações | Teens | B | A01/A03; conferir requisitos próprios |
| 17 | Famílias & Gerações | Burning | B | A01/A03; conferir requisitos próprios |
| 18 | Missões & Ação Social | Ministério Lucas | B | A01/A03; conferir requisitos próprios |
| 19 | Missões & Ação Social | Amor em Ação | B | A01/A03; conferir requisitos próprios |
| 20 | Missões & Ação Social | Fé em Ação | B | A01/A03; conferir requisitos próprios |
| 21 | Missões & Ação Social | Escola de Missões | P | A01/A03 critérios de implantação; motor Cursos A15; programa específico a conferir |
| 22 | Administração & Governança | Zeladoria | M | [A16](adendos/16-zeladoria.md), [matriz](adendos/16-matriz-aceite.xlsx), [protótipo 18](prototipos/18-zeladoria.html); pacote canônico conferido; engenharia condicionada à autorização |
| 23 | Administração & Governança | Secretaria | D | Diretor confirmou já concluída; A01/A04/A10/A15 contêm competências; localizar consolidação própria |
| 24 | Administração & Governança | Tesouraria | P | A01/A13/A15-C01/A16; modelagem integral e Setor de Compras por último |

Contagem documental: 11 M, 10 B, 2 P, 1 D. B não significa que não houve discussão anterior: localizar documentos e decisões antes de reabrir. Não inferir que todos precisam de módulo autônomo; avaliar necessidade de operações específicas versus componentes comuns.

## 2. Funcionalidades transversais (não acrescentam eixos ou componentes)
| Área | Modelagem | Fonte e pendência |
|---|---|---|
| Igrejas, United, campus, catálogo, lideranças | Aprovada | A01/A03/A14; CO-0006/0007 |
| Cadastro Único, autocadastro, família, menores, aprovação, garimpo, vínculos | Aprovada | A01/A15; privacidade e complementos residuais |
| Segurança, perfis, permissões, 2FA, auditoria | Aprovada | A01/A07/A08/A09/A15; revisão técnica contínua |
| Mapa Institucional, organograma, processos, documentos | Aprovada | A03/A14/A15/CO-0007 |
| Agenda, celebrações, recorrências, espaços e reservas | Aprovada | A04/A10/A14/CO-0007 |
| Escalas, autoescala, disponibilidade, WhatsApp | Aprovada | A05/A09/A10; parâmetros residuais A05 |
| Modo Genesiano, início, login, Agenda Pública, Cadastro Base, contribuições | Aprovada | A06/A12/A14/A15-C01; Cadastro Base visual proposto |
| Acolhimento, Sala Pastoral, Café, Equipe Pastoral, Jornada | Aprovada | A15; equipe paralela, não ministério |
| Cursos e inscrições, turmas, presença por aula | Aprovada | A15, motor compartilhado |
| Formação, habilidades, medalhas e reconhecimento | Parcial | A11/A15; valores, níveis, critérios e evidências ainda a deliberar |
| Eventos institucionais | Parcial | A04/A11; detalhar automação e coordenação de demandas |
| Compras institucional | Parcial | A13/A16; subdivisão da Tesouraria, código único de bem; modelar com Tesouraria |
| Gestão comercial e financeira de Gourmet/Store | Aprovada | A13; não equivale a Tesouraria integral |
| Design System 2.1, painéis e navegação | Aprovada | A12/A14/CO-0007, protótipos |
| Governança técnica, versionamento, homologação e produção | Aprovada | A07/A08, AGENTS.md, AUDITORIA.md, Central Operacional |

## 3. Fila de arquitetura
1. Formação: próxima frente proposta, retomar regras A11 e motor A15, não reconstruir Cursos.
2. Conferir documentação específica dos componentes B/P e da Secretaria, sem reabrir decisões já aprovadas.
3. Eventos: detalhamento institucional remanescente.
4. Resolver pontos residuais documentados (A05, A06, A11, A15) conforme dependência.
5. Tesouraria e Compras: última frente, determinação expressa do diretor.
A ordem intermediária é proposta de arquitetura, não decisão final do diretor. Novas necessidades podem ser incluídas, preservando histórico e IDs; mudanças no catálogo dependem de autorização.

## 4. Acompanhamento de engenharia e homologação
Manter colunas independentes de modelagem, implementação, revisão Codex, homologação Work e publicação, com fonte, versão, SHA e data. O índice não atribui aceite técnico sem evidência. Consultar REQUISITOS.md, docs/adendos/README.md, docs/prototipos/LEIA-ME.md e central-operacional/ em sua branch própria. Comunicação tem implementação parcial documentada e navegação A14 publicada; A13 tem implementação pendente na matriz consultada; CO-0007 possui referência visual aprovada e execução/homologação não comprovadas nesta consulta. Adendo 02 integral ainda não localizado. Nenhuma alteração de produto, banco, produção ou automações por este índice.
