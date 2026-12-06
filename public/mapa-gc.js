'use strict';
// GC06–GC09 · Seleção do ponto do GC no mapa (pacote Menu/GC/Autocadastro, Deliberação 05).
// - Mapa raster do OpenStreetMap, com tratamento claro/prateado e atribuição visível.
// - Abre sempre em região pública (país do campus ou América do Sul); nunca centraliza sozinho numa coordenada salva.
// - Só carrega os blocos visíveis (sem pré-carga). O ponto só vai para o formulário com "Usar este ponto";
//   gravar continua dependendo do botão Salvar.
// - Busca de endereço (Nominatim) desligada: não há como garantir o limite global de 1 req/s nem a privacidade.
//   O endereço segue manual e independente das coordenadas.
// - Provedor configurável: window.genesisConfig.mapaBlocos (false desliga o mapa; o cadastro manual continua).
(function () {
  const TILE = 256, MIN_Z = 3, MAX_Z = 19;
  const PUBLIC_VIEWS = { BR: [-14.2, -51.9, 4], AR: [-38.4, -63.6, 4], PY: [-23.4, -58.4, 5] };
  const DEFAULT_VIEW = [-15, -58, 3];
  const configured = window.genesisConfig && Object.hasOwn(window.genesisConfig, 'mapaBlocos') ? window.genesisConfig.mapaBlocos : undefined;
  const SOURCE = configured === undefined ? 'https://tile.openstreetmap.org/{z}/{x}/{y}.png' : configured;

  const world = z => TILE * 2 ** z;
  const project = (lat, lon, z) => {
    const s = Math.sin(lat * Math.PI / 180), w = world(z);
    return [(lon + 180) / 360 * w, (0.5 - Math.log((1 + s) / (1 - s)) / (4 * Math.PI)) * w];
  };
  const unproject = (x, y, z) => {
    const w = world(z);
    return [Math.atan(Math.sinh(Math.PI * (1 - 2 * y / w))) * 180 / Math.PI, x / w * 360 - 180];
  };

  window.genesisMapaGC = function ({ el, pais, onPick }) {
    const box = el('div', { class: 'gn-mapa-gc' });
    if (!SOURCE) {
      box.append(el('p', { class: 'muted', text: 'Mapa desativado neste ambiente. Informe as coordenadas manualmente.' }));
      return box;
    }
    const start = PUBLIC_VIEWS[String(pais || '').toUpperCase()] || DEFAULT_VIEW;
    let z = start[2];
    let [cx, cy] = project(start[0], start[1], z);
    const viewport = el('div', { class: 'gn-mapa-viewport', tabindex: '0', role: 'application',
      'aria-label': 'Mapa. Use as setas para mover e + ou − para aproximar. A mira no centro marca o ponto.' });
    const layer = el('div', { class: 'gn-mapa-blocos', 'aria-hidden': 'true' });
    const cross = el('div', { class: 'gn-mapa-mira', 'aria-hidden': 'true' });
    const status = el('p', { class: 'muted gn-mapa-status', role: 'status', 'aria-live': 'polite' });
    const coords = el('span', { class: 'gn-mapa-coord' });
    const attribution = el('p', { class: 'gn-mapa-atribuicao' }, [
      '© ', el('a', { href: 'https://www.openstreetmap.org/copyright', target: '_blank', rel: 'noopener noreferrer', text: 'colaboradores do OpenStreetMap' })]);
    viewport.append(layer, cross);
    const tiles = new Map();
    let loaded = 0, failed = 0;

    function clampCenter() {
      const w = world(z);
      cy = Math.min(Math.max(cy, 0), w);
      cx = ((cx % w) + w) % w;
    }
    function draw() {
      clampCenter();
      const width = viewport.clientWidth || 320, height = viewport.clientHeight || 300, n = 2 ** z;
      const left = cx - width / 2, top = cy - height / 2;
      const needed = new Set();
      for (let ty = Math.floor(top / TILE); ty <= Math.floor((top + height) / TILE); ty++) {
        if (ty < 0 || ty >= n) continue;
        for (let tx = Math.floor(left / TILE); tx <= Math.floor((left + width) / TILE); tx++) {
          const wx = ((tx % n) + n) % n, key = z + '/' + tx + '/' + ty;
          needed.add(key);
          let img = tiles.get(key);
          if (!img) {
            img = el('img', { alt: '', draggable: 'false', decoding: 'async', referrerpolicy: 'strict-origin' });
            img.onload = () => { loaded++; status.textContent = ''; };
            img.onerror = () => { failed++; if (!loaded) status.textContent = 'Mapa indisponível agora. Informe as coordenadas manualmente.'; };
            img.src = SOURCE.replace('{z}', z).replace('{x}', wx).replace('{y}', ty);
            tiles.set(key, img);
            layer.append(img);
          }
          img.style.transform = 'translate(' + Math.round(tx * TILE - left) + 'px,' + Math.round(ty * TILE - top) + 'px)';
        }
      }
      for (const [key, img] of tiles) if (!needed.has(key)) { img.remove(); tiles.delete(key); }
      const [lat, lon] = unproject(cx, cy, z);
      coords.textContent = 'Centro: ' + lat.toFixed(6) + ', ' + lon.toFixed(6) + ' · zoom ' + z;
    }
    function zoom(delta) {
      const next = Math.min(MAX_Z, Math.max(MIN_Z, z + delta));
      if (next === z) return;
      const f = 2 ** (next - z);
      cx *= f; cy *= f; z = next;
      for (const img of tiles.values()) img.remove();
      tiles.clear();
      draw();
    }
    let drag = null;
    viewport.addEventListener('pointerdown', e => { drag = [e.clientX, e.clientY]; viewport.setPointerCapture(e.pointerId); });
    viewport.addEventListener('pointermove', e => {
      if (!drag) return;
      cx -= e.clientX - drag[0]; cy -= e.clientY - drag[1]; drag = [e.clientX, e.clientY]; draw();
    });
    const end = () => { drag = null; };
    viewport.addEventListener('pointerup', end);
    viewport.addEventListener('pointercancel', end);
    viewport.addEventListener('keydown', e => {
      const step = 64, moves = { ArrowLeft: [-step, 0], ArrowRight: [step, 0], ArrowUp: [0, -step], ArrowDown: [0, step] };
      if (moves[e.key]) { cx += moves[e.key][0]; cy += moves[e.key][1]; draw(); e.preventDefault(); }
      else if (e.key === '+' || e.key === '=') { zoom(1); e.preventDefault(); }
      else if (e.key === '-' || e.key === '_') { zoom(-1); e.preventDefault(); }
    });
    const control = (text, label, action) => el('button', { type: 'button', class: 'small gn-mapa-botao', text, 'aria-label': label, onclick: action });
    const use = el('button', { type: 'button', class: 'small', text: 'Usar este ponto', onclick: () => {
      if (z < 15) { status.textContent = 'Aproxime o mapa (zoom 15 ou mais) antes de marcar o ponto.'; return; }
      const [lat, lon] = unproject(cx, cy, z);
      onPick(Number(lat.toFixed(6)), Number(lon.toFixed(6)));
      status.textContent = 'Coordenadas copiadas para o formulário. Confira e salve para gravar.';
    } });
    box.append(
      el('p', { class: 'muted', text: 'Mova o mapa até a mira ficar sobre o local do GC. O mapa abre numa região ampla e não envia o endereço a ninguém.' }),
      viewport,
      el('div', { class: 'gn-actions gn-mapa-acoes' }, [control('+', 'Aproximar', () => zoom(1)), control('−', 'Afastar', () => zoom(-1)), use]),
      coords, status, attribution);
    requestAnimationFrame(draw);
    return box;
  };
})();
