# Matriz de competências por operação

**Versão 1.0 · 05/12/2026 · CO-0006 · 0.5.8-rc.10 (homologação)**

Cada linha diz quem pode executar a operação, onde o servidor decide e qual norma sustenta a regra. A autorização é sempre verificada no servidor; a interface só esconde o que o servidor recusa. Termos conforme o [dicionário institucional](dicionario-institucional.md).

Colunas de perfil: **P** principal · **C** compartilhada · **L** liderança não classificada (legado) · **O** operacional (Connect auxiliar) · **I** integrante · **N** nenhuma designação · **A** admin do campus · **U** gestão United. ✅ permite · ❌ recusa · — não se aplica.

| Operação | Função no servidor | P | C | L | O | I | N | A | U | Outro campus | Norma | Teste integrado |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Designar / encerrar / reclassificar liderança ministerial | `ministerio_lideranca_definir` → `lideranca_nomeador` (rc.38) | ❌¹ | ❌¹ | ❌¹ | ❌ | ❌ | ❌ | ✅ | ✅ | ❌ | A01 (vinculação), A15-12 | `co0006_liderancas.sql`, `adendo15_cursos.sql` |
| Autodesignação | idem | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | Segregação | idem |
| Segundo líder principal vigente no mesmo componente e campus | índice `ministerio_liderancas_principal_vigente` | — | — | — | — | — | — | ❌ | ❌ | — | A01 §24 (NV) | `co0006_liderancas.sql` |
| Gerir cursos e turmas do componente | `curso_lider` | ✅ | ✅ | ✅ | ❌ | ❌ | ❌ | ❌² | ❌² | ❌ | A05, A15-12 | `adendo15_cursos.sql` |
| Ver "Somente lideranças" na Agenda (Modo Gestão) | `agenda_lideranca_campus` | ✅ | ✅ | ✅ | ❌ | ❌ | ❌ | ✅³ | ✅³ | ❌ | A14 §3 | `co0006_liderancas.sql`, `adendo14_agenda_e_comunicacao.sql` |
| Ver "Somente lideranças" em Modo Genesiano | idem | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | A14 (início em Modo Genesiano) | `co0006_liderancas.sql` |
| Alternar para Modo Gestão | `sessao_elegivel_para_modo` | ✅ | ✅ | ✅ | ✅⁴ | ✅⁴ | ❌ | ✅ | ✅ | ❌ | A14 | `co0006_liderancas.sql` |
| Consultar organograma com lideranças por componente | `mapa_institucional` → `pode_consultar_mapa` | ✅ | ✅ | ✅ | ✅ | ✅ | ✅⁵ | ✅ | ✅ | ❌ | A14, CO-0005 | `co0006_liderancas.sql` |
| Executar o resolvedor comum diretamente | `designacoes_vigentes`, `lideranca_componente_vigente` | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | Privado | `co0006_liderancas.sql` |
| Distribuir contatos do Connect | regra do Connect (inalterada) | — | — | ✅ (líder) | ✅ | ❌ | ❌ | ✅ | ✅ | ❌ | A15-06 | testes do Connect |

1. Liderança ministerial não designa outra liderança. Desde a rc.38 (DIR-NOMEACOES-GESTAO-20261207), quem designa é o Master (`united_gestao`), o Gestor (`admin_campus`) ou o Pastor local (`campus_responsaveis.pastor_responsavel`), cada um no seu escopo (`lideranca_nomeador`). A liderança local do eixo deixou de designar liderança ministerial e mantém o vínculo de liderados. Secretaria autorizada aguarda regra de identificação. Pastor(a) de eixo: `eixo_lideranca_definir` (campus: Master, Gestor, Pastor local; United: só Master). Ver `docs/homologacao-rc38-nomeacoes-gestao.md`.
2. O admin designa a liderança, mas só gere cursos se também liderar o componente (A15-12, já em vigor).
3. Pelas regras anteriores, que foram preservadas: a gestão do campus vê tudo por `pode_gerir_agenda`.
4. Connect auxiliar e integrante já eram elegíveis ao Modo Gestão antes desta frente. Elegibilidade não concede leitura de "Somente lideranças".
5. Genesiano com vínculo ativo no campus.

**Não alterado nesta frente:** escrita na Agenda, Escalas, Gourmet, Store, GC, Equipe Pastoral, Tesouraria e atribuições administrativas.

**Cobertura dos testes desta frente.** O teste `co0006_liderancas.sql` exercita P, C, L, O, I, N e A, além de outro campus, designação encerrada, vínculo encerrado, Modo Genesiano, idempotência e permissões. Três casos não têm teste dedicado nesta frente:

- A coluna U (gestão United), coberta por `pessoas_admin`.
- A leitura do organograma por perfis diferentes do admin, coberta por `pode_consultar_mapa`, que não mudou.
- A concorrência real entre duas sessões. O teste cobre a barreira do índice único dentro de uma transação.
