# Matriz de testes — Quero participar v0.1
Modelagem; todos os testes de produto estão pendentes. P = proposta dependente de validação, A = norma vigente/ordem de modelagem. Sem dados reais.
| ID | Base | Cenário | Resultado esperado |
|---|---|---|---|
| QP01 | A06 §17 A | Genesiano com ficha/campus, sem vínculos | Meu GC e Meus ministérios visíveis; estados vazios úteis e descoberta |
| QP02 | A06 §17 A | Sem ficha/campus, sessão inválida | Orientação regularização; sem catálogo alheio, sem nova ficha |
| QP03 | A06 §9 A | Buscar nome/bairro/dia/horário | Resultados do campus autorizado, dados reais e estados vazios |
| QP04 | A06 §9 A | Endereço autorizado/revogado; outro campus/público | Sem exposição indevida de endereço/coordenada ou membros |
| QP05 | A03 A | Conhecer ministérios por eixo e situação | Catálogo único, descrição e requisitos, sem integrantes privados ou vagas fictícias |
| QP06 | D1/D2 P | Confirmar interesse GC/ministerial | Mensagem mínima após persistência; nenhum vínculo/escala/candidatura |
| QP07 | D1/D2 P | Duplo clique, concorrência, falha de rede | Um interesse aberto por pessoa/destino/campus; erro sem falso sucesso |
| QP08 | D2 P | Liderança principal/compartilhada vigente, auxiliar/alheio/revogado | Destino e leitura só conforme competência; nenhum acesso novo |
| QP09 | D2 P | Sem liderança, destino inativo, mudança de liderança | Indisponível conforme proposta; não escolher destinatário indevido |
| QP10 | D2 P | Ciência, encerramento, retirada, consulta autor | Estados distintos, histórico mínimo, sem notas pastorais ou imposição de contato |
| QP11 | A06 §6, A08 §§4–6 A | GC atual + visita a outro GC | Vínculo original preservado; registro humano da visita; sem autorregistro |
| QP12 | A06 §6, GC04 A | Inclusão legítima pelo líder, concordância | Um vínculo ativo, histórico, sem campo textual obrigatório nem aceite fictício |
| QP13 | A06 §13 A | Transferência/multiplicação | Fluxo anterior preservado, sem automatizar por interesse |
| QP14 | A01 §§15–20 A | Interesse ministerial e posterior vínculo | Alinhamento pastoral, concordância e autoridade competente; revalidar todos os requisitos |
| QP15 | A01 §§16–17 A | Não batizado, sem termo, Trilha/Gabinete pendente, menor, idade insuficiente | Nenhum bypass; excepcionalidade só aprovada, serviço pontual não vira escala/vínculo |
| QP16 | A01 §15/A08 §3 A | Garimpo e comunicação | Sem candidatura/fila/convites automáticos/cobranças/prazos; exceção D1 precisa aprovação expressa |
| QP17 | D2 P | Aviso à liderança e histórico | Aviso interno único, sem e-mail/push, sem prioridade inventada, dedup |
| QP18 | A06 §§4,17,22 A | Master em Genesiano, API direta, duas abas, troca de campus | Mesmo UUID, nenhuma permissão administrativa ou acesso alheio |
| QP19 | A06 §7/A01 §20/D3 | Menor com/sem autorização | Preservar controles; manifestação autônoma não presumida |
| QP20 | A06 §17 A | 320/390/1440, Safari iPhone, teclado, foco | Atalhos e pesquisa legíveis, mensagens e navegação utilizáveis |
| QP21 | A06 §19 A | Alteração do processo institucional | Atualização/alerta de revisão conforme regra anterior, sem duplicação |
| QP22 | Protocolo A | Candidata futura nominalmente autorizada | Engenharia comprova fluxo no Homologa oficial, SHA, rollback, Codex/Work paralelos, R$0 |
