'use strict';
// GC11–GC17 · Organograma de GC (DIR-GC-ORGANOGRAMA-ESTILO-EIXOS-20261206; complemento v1.2; protótipo 25; padrão CO-0007 V01).
// - Mesma fonte do Painel (gc_estrutura), mesmo campus e mesmo escopo devolvido pelo servidor; nenhuma consulta nova.
// - Pastor responsável → Supervisões → Coordenações → GCs. Raízes pelo ID da atribuição pastoral, nunca pelo nome.
// - GC10: quando a mesma ficha é Pastor e Supervisor, dois cartões de papel distintos; o elo é da estrutura, não da pessoa.
// - Sem participantes, endereço ou parecer. Entidades sem pai ficam fora da árvore, em "Sem atribuição na estrutura".
(function () {
  window.genesisOrganogramaGC = function ({ el, data, abrirGrupo }) {
    const { supervisoes = [], coordenacoes = [], grupos = [], admin } = data || {};
    const supIds = new Set(supervisoes.map(s => s.id));
    const coordIds = new Set(coordenacoes.map(c => c.id));
    let seq = 0;
    const box = el('div', { class: 'gn-ogc' });
    const detail = el('section', { class: 'gn-ogc-detalhe', 'aria-live': 'polite' }, [
      el('h3', { text: 'Detalhes do ramo' }), el('p', { class: 'muted', text: 'Selecione um cartão.' })]);

    const lideranca = g => g.lideres?.length ? 'Liderança: ' + g.lideres.map(l => l.nome).join(', ') : 'Sem liderança cadastrada';
    const gcNode = g => ({ tipo: 'GC', nome: g.nome, pessoa: lideranca(g), tag: g.ativo === false ? 'Inativo' : '', grupo: g });
    const coordNode = c => ({ tipo: 'Coordenação', nome: c.nome, pessoa: 'Coordenador: ' + (c.coordenador || '—'),
      filhos: grupos.filter(g => g.coordenacao === c.id).map(gcNode) });
    const supNode = s => ({ tipo: 'Supervisão', nome: s.nome, pessoa: 'Supervisor: ' + (s.supervisor || '—'),
      tag: s.supervisor_id && s.supervisor_id === s.pastor_id ? 'Mesma ficha do Pastor responsável' : '', gc10: s.supervisor_id === s.pastor_id,
      filhos: coordenacoes.filter(c => c.supervisao === s.id).map(coordNode) });
    const raizes = [];
    const porPastor = new Map();
    for (const s of supervisoes) {
      const chave = s.pastor_id || ('supervisao:' + s.id);
      if (!porPastor.has(chave)) { const r = { tipo: 'Pastor responsável', nome: s.pastor || '—', raiz: true, filhos: [] }; porPastor.set(chave, r); raizes.push(r); }
      porPastor.get(chave).filhos.push(supNode(s));
    }
    const orfaosCoord = coordenacoes.filter(c => !supIds.has(c.supervisao));
    const orfaosGC = grupos.filter(g => !g.coordenacao || !coordIds.has(g.coordenacao));

    function mostrar(n, caminho) {
      const itens = [el('h3', { text: n.tipo + ' · ' + n.nome }), el('p', { text: caminho.concat(n.nome).join(' → ') })];
      if (n.pessoa) itens.push(el('p', { class: 'muted', text: n.pessoa }));
      if (n.gc10) itens.push(el('p', { class: 'gn-ogc-tag', text: 'Mesma ficha nos papéis de Pastor responsável e Supervisor. São papéis distintos sobre um único cadastro.' }));
      if (n.filhos) itens.push(el('p', { class: 'muted', text: n.filhos.length + (n.filhos.length === 1 ? ' item' : ' itens') + ' no nível seguinte.' }));
      if (n.grupo) itens.push(el('button', { type: 'button', class: 'small', text: 'Abrir no Painel de GCs', onclick: () => abrirGrupo(n.grupo.id) }));
      detail.replaceChildren(...itens);
    }
    function abrir(botao, lista, aberto) {
      lista.hidden = !aberto;
      botao.setAttribute('aria-expanded', String(aberto));
      botao.querySelector('.gn-ogc-chev').textContent = aberto ? 'Recolher' : 'Expandir';
    }
    function no(n, caminho) {
      const li = el('li', { class: 'gn-ogc-no' + (n.raiz ? ' gn-ogc-raiz' : '') });
      const card = el('button', { type: 'button', class: 'gn-ogc-card' }, [
        el('span', { class: 'gn-ogc-papel', text: n.tipo }), el('strong', { text: n.nome }),
        n.pessoa && !n.raiz ? el('small', { text: n.pessoa }) : null,
        n.tag ? el('span', { class: 'gn-ogc-tag', text: n.tag }) : null]);
      li.append(card);
      if (n.filhos?.length) {
        const ul = el('ul', { class: 'gn-ogc-filhos', id: 'gn-ogc-' + (++seq) });
        n.filhos.forEach(f => ul.append(no(f, caminho.concat(n.nome))));
        card.append(el('span', { class: 'gn-ogc-chev' }));
        card.setAttribute('aria-controls', ul.id);
        li.append(ul);
        abrir(card, ul, n.raiz || n.tipo === 'Supervisão');
        card.onclick = () => { mostrar(n, caminho); abrir(card, ul, ul.hidden); };
      } else card.onclick = () => mostrar(n, caminho);
      return li;
    }

    if (!raizes.length && !orfaosCoord.length && !orfaosGC.length) {
      box.append(el('p', { class: 'gn-ogc-vazio', text: admin
        ? 'Nenhuma estrutura de GC cadastrada neste campus. Cadastre supervisões e coordenações em Organização de GCs, no Painel.'
        : 'Nenhuma estrutura de GC autorizada para você neste campus.' }));
      return box;
    }
    const arvore = el('ul', { class: 'gn-ogc-arvore' + (raizes.length > 1 ? ' gn-ogc-multi' : '') });
    raizes.forEach(r => arvore.append(no(r, [])));
    const viewport = el('div', { class: 'gn-ogc-viewport', tabindex: '0', role: 'region', 'aria-label': 'Organograma de GCs, rolável' }, [arvore]);
    const todos = v => box.querySelectorAll('.gn-ogc-card[aria-controls]').forEach(b => abrir(b, document.getElementById(b.getAttribute('aria-controls')), v));
    const vista = el('button', { type: 'button', class: 'small', 'aria-pressed': 'false', text: 'Vista em lista' });
    const lista = v => {
      viewport.classList.toggle('gn-ogc-lista', v);
      vista.setAttribute('aria-pressed', String(v));
      vista.textContent = v ? 'Vista em diagrama' : 'Vista em lista';
      viewport.scrollLeft = 0;
    };
    vista.onclick = () => lista(vista.getAttribute('aria-pressed') !== 'true');
    box.append(
      el('p', { class: 'muted', text: 'Pastor responsável → Supervisões → Coordenações → GCs. Selecione um cartão para ver detalhes e recolher ou expandir o ramo.' }),
      el('div', { class: 'gn-actions gn-ogc-acoes' }, [
        el('button', { type: 'button', class: 'small', text: 'Expandir tudo', onclick: () => todos(true) }),
        el('button', { type: 'button', class: 'small', text: 'Recolher ramos', onclick: () => todos(false) }), vista]),
      raizes.length ? viewport : el('p', { class: 'muted', text: 'Nenhuma supervisão cadastrada neste campus.' }));
    if (orfaosCoord.length || orfaosGC.length) {
      const sem = el('ul', { class: 'gn-ogc-sem' });
      orfaosCoord.forEach(c => { const n = coordNode(c); sem.append(no({ ...n, filhos: n.filhos.length ? n.filhos : undefined, tag: 'Sem supervisão vigente' }, [])); });
      orfaosGC.forEach(g => sem.append(no({ ...gcNode(g), tag: 'Sem coordenação atribuída' }, [])));
      box.append(el('h3', { text: 'Sem atribuição na estrutura' }),
        el('p', { class: 'muted', text: 'Itens cadastrados sem vínculo com o nível superior. Não há pai presumido.' }), sem);
    }
    box.append(detail);
    if (window.matchMedia && window.matchMedia('(max-width: 700px)').matches) lista(true);
    return box;
  };
})();
