'use strict';
// DIR-ENG-ENTREGA-EFETIVA-HOMOLOGA-20261206 · atalho da Tela de Início (iPhone) preso em versão antiga.
// O app instalado retoma a página suspensa sem recarregar. Ao voltar ao app, compara a versão carregada com a publicada
// (HTML sem cache) e atualiza: na tela de login, recarrega sozinho; com sessão aberta, oferece "Atualizar agora" para não
// perder o que estiver em edição. A sessão continua guardada pelo Supabase Auth; nada de conta ou dado é apagado.
(function () {
  const versao = txt => (String(txt || '').match(/vers[aã]o\s+(\d[\w.\-]*)/) || [])[1];
  const atual = versao(document.querySelector('footer')?.textContent);
  if (!atual || !window.fetch) return;
  let ultimo = 0, aviso = null;
  function noLogin() {
    const login = document.getElementById('login'), senha = document.getElementById('password');
    return login && !login.hidden && !(senha && senha.value);
  }
  function mostrar(nova) {
    if (noLogin()) { location.reload(); return; }
    if (aviso) return;
    const botao = document.createElement('button');
    botao.type = 'button'; botao.className = 'small'; botao.textContent = 'Atualizar agora';
    botao.onclick = () => location.reload();
    const texto = document.createElement('span');
    texto.textContent = 'Nova versão disponível (' + nova + '). Salve o que estiver editando e atualize.';
    aviso = document.createElement('div');
    aviso.className = 'gn-atualizacao'; aviso.setAttribute('role', 'status');
    aviso.append(texto, botao);
    document.body.append(aviso);
  }
  async function checar(forcar) {
    if (!forcar && Date.now() - ultimo < 60000) return;
    ultimo = Date.now();
    try {
      const r = await fetch('/', { cache: 'no-store', credentials: 'same-origin' });
      if (!r.ok) return;
      const nova = versao(await r.text());
      if (nova && nova !== atual) mostrar(nova);
    } catch { /* sem rede: tenta na próxima volta ao app */ }
  }
  document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'visible') void checar(false); });
  window.addEventListener('pageshow', e => { if (e.persisted) void checar(true); });
  window.addEventListener('focus', () => void checar(false));
  setInterval(() => { if (document.visibilityState === 'visible') void checar(false); }, 10 * 60000);
  window.genesisChecarVersao = () => checar(true);
})();
