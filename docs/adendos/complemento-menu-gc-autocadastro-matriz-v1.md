# Matriz de aceite — complemento v1.2
Cada item é requisito de teste, não resultado executado. Base rc.16. Perfis autorizados e não autorizados, campus próprio/alheio, sessão expirada e revogação são controles transversais.

| ID | Fonte | Teste | Resultado esperado |
|---|---|---|---|
| ML01 | Deliberação 01 anterior, A14 | Abrir Gestão desktop e 320/390px | Estrutura Institucional agrupa Campus, Mapa, Processos, Funções; espaços/cultos preservados |
| ML02 | Deliberação 01 atual | Área Pastoral com pastor designado, Secretaria, integrante, perfil alheio | Só atalhos autorizados, nenhum acesso novo a parecer ou ficha |
| ML03 | Deliberação 02 | Ministérios por eixo e Eixos | Mesmos IDs, rotas e dados, GC direto, catálogo real, sem duplicação |
| ML04 | A14, relato iPhone | Abrir/rolar/fechar menu, navegar, trocar campus | Ícone visível, foco, alvo 44px, sem overflow, guardas equivalentes |
| ML05 | Deliberação 03 | Novo dispositivo, consentir e entrar, desmarcar | E-mail só lembrado após opção explícita; remoção ao desmarcar; nenhuma senha local |
| ML06 | A15-C01-R007 | Safari/iOS e desktop, autofill, olho duas vezes, toque, recuperação | Valor/foco preservados, formulário nativo, gerenciador compatível, sem mudança sessão |
| GC01 | Deliberação 04 | Painel 320/390/1440px | Nove indicadores atuais antes dos filtros, período compacto, filtros recolhidos |
| GC02 | A06/A08 | Aplicar cada filtro e combinação, limpar, data inválida, estado vazio | Mesmos resultados/escopo da consulta, resumo correto, nenhuma métrica inventada |
| GC03 | A08 §14 | 16/17 vinculados 12+, crianças, visitantes | Referência sem bloqueio, contagem e rótulo corretos |
| GC04 | DIR-GC-SEM-CAMPO-CONCORDANCIA | Incluir pessoa elegível, sem texto | Vínculo inicial permitido sem fabricar aceite; histórico, único vínculo formal e guardas preservados |
| GC05 | A06/A08 | Transferência, multiplicação, frequência, cobrança | Regras existentes inalteradas, visitantes não viram vínculo |
| GC06 | Deliberação 05 | Busca explícita região pública e ponto no mapa | Coordenadas atualizam e só salvam mediante confirmação; endereço independente |
| GC07 | Deliberação 05 | Falha externa, offline, limites, coordenada inválida | Manual continua; par válido, latitude -90..90 e longitude -180..180 |
| GC08 | Deliberação 06/A06 §9 | Anfitrião autoriza/revoga, campus alheio, página pública, rede | Nenhuma exposição não autorizada de endereço/coordenada, sem envio de dado privado ao provedor |
| GC09 | Política OSM/Nominatim | Inspecionar atribuição, cache, limite global, ausência de autocomplete e prefetch | R$0, provedor configurável, desabilitar se política/privacidade não satisfeita |
| GC10 | DIR-GC-ACUMULO-SUPERVISAO-PASTOR-20261206 / A06 | Em supervisão autorizada selecionar o mesmo ID como Pastor responsável e Supervisor, salvar, reabrir e repetir; testar pessoas distintas e perfil/campus não autorizado; conferir organograma/relatório | Dois papéis distintos persistem com a mesma ficha, sem duplicação de atribuição idêntica ou autorreferência; pessoas distintas válidas; guardas, histórico e escopo preservados |
| GC11 | DIR-GC-ORGANOGRAMA-ESTILO-EIXOS-20261206, A06 | Abrir Organograma no módulo GC | Mesma fonte e campus, não substitui áreas existentes |
| GC12 | A06 §3, CO-0007 V01 | Múltiplos pastores, supervisões, coordenações, GCs | Relações reais, irmãos no mesmo nível, conectores pai/filho, sem falsa hierarquia |
| GC13 | GC10 | Mesmo ID pastoral/supervisor, ramos distintos | Dois papéis, uma ficha, sem ciclo nem duplicação |
| GC14 | A06 §§4,19 | Líder compartilhado, perfil restrito, revogação, campus alheio/API direta | Só escopo autorizado, sem participantes/endereço/parecer |
| GC15 | CO-0007 V01 | 320/390/1440, Safari iPhone, expandir/recolher, teclado | Sem overflow de página, rolagem só no painel, lista alternativa, controles 44px, foco e aria-expanded |
| GC16 | A06 | Sem estrutura, órfão, erro/carregamento, troca de campus | Estados claros, sem inventar vínculo, sem dados do campus anterior |
| GC17 | A06, GC01–10 | Detalhar nó e regressão Painel/Participantes/Localização | Destinos existentes e guardas preservados; não alterar Quero participar v1.0 |
| AC01 | Deliberação 07 | Criar conta com confirmação pendente | Orientação caixa de entrada/spam/lixo, link e Entrar, sem recriar conta |
| AC02 | Deliberação 07 | Repetição limitada e falha genuína | Mensagem útil neutra, não declarar criação falsa, respeitar cooldown |
| AC03 | Deliberação 07 | Reenviar para endereço existente/inexistente, abuso, disable_signup | Resposta neutra, limite servidor, sem enumeração, sem bypass |
| AC04 | A15-C01/A01 | Confirmar e-mail, retornar Entrar, completar cadastro, aprovação | Etapas distintas, campus/privacidade preservados, sem aprovação automática |
| AC05 | A13 §9/A15-02 | Inspecionar envio, redirect, logs | Apenas autenticação/segurança, destino autorizado, sem senha/log de dado sensível |
| QA01 | DIR-ENG-ENTREGA-EFETIVA-HOMOLOGA | Engenharia candidata testada integrada ao Homologa | URL oficial, versão/SHA, fluxo verificado, rollback e migração apenas hom; Codex/Work em paralelo |
