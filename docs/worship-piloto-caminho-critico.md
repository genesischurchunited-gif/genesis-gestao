# Piloto Worship Vocal e Instrumental · inventário e caminho crítico até 08/12/2026

Fontes: DIR-PILOTO-WORSHIP-VOCAL-INSTRUMENTAL-20261206 (SOL fd15955, 13b1758), DIR-WORSHIP-ESCALA-INTEGRADA-APTIDOES-20261206 (ARQUITETURA 2bfef5b), A05 §§9–31, A09 §14, A10 §§4–15. Base: Homologa rc.29 (`b0d0865`), Supabase de homologação `parpcubvauslnoxszdis`. Levantamento feito em 06/12/2026, só com leitura de esquema e de código. Nenhum registro pessoal foi consultado.

## 1. O que já roda

| Peça | Estado no Homologa | Serve ao piloto? |
| --- | --- | --- |
| Agenda: ocorrências, tipos, reservas de espaço, avisos, acompanhamento | Implementada e em uso | Sim. É a base do culto e do ensaio, sem duplicar evento. |
| Catálogo institucional: eixo "Adoração & Presença", componente **"Genesis Worship" (`worship`)**, único | Existe | Em parte. Ainda não há Vocal e Instrumental separados. |
| `funcoes_ministeriais` (função por componente) + tela Funções ministeriais (2FA) | Existe | Sim, depois da separação dos componentes. |
| `ministerio_liderancas` (principal/compartilhada, histórico) | Existe | Sim, para os líderes de Vocal e de Instrumental. |
| `disponibilidade_ministerial` (Minha disponibilidade) | Existe | Sim. |
| `escala_necessidades` + `escala_planejamento` / `escala_salvar_necessidade` / `escala_ciclo_mensal` | Existe: vagas por função e por ocorrência | Sim, mas é só a necessidade. Ainda não designa pessoas. |
| Serviço Voluntário (`voluntario_designacoes`) | Existe, mas é outro módulo (A12) | Não. Usar para Worship misturaria os modelos. |

## 2. O que falta (verificado: não há tabela, função nem tela)

| Peça | Fonte aprovada | Dependência de decisão |
| --- | --- | --- |
| **Vínculo ministerial** (equipe do ministério; pessoa com funções atribuídas, com histórico) | A05 §§21–22 | Nenhuma para o modelo genérico |
| **Designação na escala** (pessoa × função × ocorrência), rascunho, publicação, "minha escala" | A05 §§10–18, A09, A10 §4 | Nenhuma para o modelo genérico |
| **Elegibilidade** na designação | A05 §20 | **Risco:** lista longa (batismo, termo de compromisso, Trilha, Gabinete, idade, menor…). Sem esses dados registrados para as pessoas reais, ninguém fica elegível. |
| **Permuta** entre duas pessoas, com concordância, conferência e efetivação conjunta | A09 §14 | Nenhuma |
| **Separação Vocal × Instrumental** no catálogo | DIR-WORSHIP-ESCALA-INTEGRADA | **Arquitetura:** estratégia de catálogo sem renomear nem destruir o histórico de `worship` |
| **Catálogo musical do campus** (música, tom original) | A10 §8 | Nenhuma para o básico |
| **Repertório do culto** (ordem, tom de execução, versão, medley) e homologação | A10 §§10–13 | **Arquitetura:** quem homologa o repertório compartilhado |
| **Ensaio** ligado ao culto, na Agenda e no espaço | A10 §14–15 | Nenhuma: reaproveita a Agenda |
| Extrato do WhatsApp (texto para copiar) | A10 §7 | Nenhuma |
| Integração com Projeção/Mídia | A10 §12 | Fora do caminho crítico |

## 3. Caminho crítico proposto (incremental, cada bloco no Homologa oficial)

| Bloco | Conteúdo | Situação |
| --- | --- | --- |
| B1 | Vínculo ministerial + funções atribuídas (genérico por componente), com tela no ministério para o líder | Liberado. Começa agora. |
| B2 | Designação por ocorrência e função, rascunho e publicação, "Minha escala" no celular, visão integrada do culto com cada ministério editando só o seu | Liberado |
| B3 | Permuta A09 §14 | Liberado |
| B4 | Componentes Worship Vocal e Worship Instrumental + funções | **Aguarda a estratégia de catálogo da Arquitetura.** B1–B3 funcionam com qualquer componente. |
| B5 | Catálogo musical, repertório do culto com tom original e tom de execução, ordem, ensaio na Agenda | Básico liberado. Homologação do repertório aguarda a Arquitetura. |
| B6 | Extrato do WhatsApp da escala e do repertório | Liberado |

## 4. Risco ao prazo (aviso antecipado, como a ordem pede)

- **Meta integral até 08/12 em risco alto.** Escala com pessoas, permuta, catálogo musical e repertório não existem hoje. São de 4 a 6 entregas com banco, RLS e testes.
- **Pode ficar utilizável:** B1 a B3 com qualquer componente, e B5 básico (catálogo, repertório, tom e ensaio), se a Arquitetura definir B4 cedo.
- **Não deve ser liberado:** uso com pessoas reais antes de decidir a elegibilidade do A05 §20 para o piloto. Ou se registram os requisitos de cada integrante, ou o diretor define uma regra de piloto. Uso real também depende da DEC-014 ou da migração seletiva já prevista.
- **Decisões que destravam:** (1) estratégia de catálogo Vocal/Instrumental; (2) quem homologa o repertório; (3) tratamento da elegibilidade no piloto.

Nenhuma regra nova foi criada por este levantamento.
