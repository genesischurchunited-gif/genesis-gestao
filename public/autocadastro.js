'use strict';

(async () => {
  const { campuses, element, button, wizard } = window.GenesisPessoas;
  const title = document.getElementById('gp-title');
  const status = document.getElementById('gp-status');
  const root = document.getElementById('gp-content');

  if (location.search) history.replaceState(null, '', location.pathname + location.hash);
  status.textContent = 'Escolha a igreja em que você congrega.';
  const selector = element('form', '', { class: 'gp-form' });
  const label = element('label', 'Igreja', { for: 'gp-campus' });
  const campus = element('select', '', { id: 'gp-campus', required: '' });
  campus.append(element('option', 'Selecione', { value: '' }));
  for (const [code, name] of Object.entries(campuses)) {
    campus.append(element('option', name, { value: code }));
  }
  selector.append(label, campus, element('button', 'Continuar', { type: 'submit' }));
  // DIR-AUTOCADASTRO-ENTRADA-LOGIN-20261206: na escolha da igreja, a entrada no sistema fica numa faixa secundária abaixo
  // de "Continuar"; "Trocar igreja" só aparece depois da escolha, quando leva de fato de volta à seleção.
  const entrar = element('a', 'Já sou cadastrado · Entrar', { class: 'gp-faixa', href: '/' });
  const trocar = document.getElementById('gp-trocar');
  root.replaceChildren(selector, entrar);
  selector.addEventListener('submit', event => {
    event.preventDefault();
    if (!Object.hasOwn(campuses, campus.value)) return;
    root.replaceChildren();
    trocar.hidden = false;
    openCampus(campus.value).catch(() => {
      status.textContent = 'Não foi possível carregar o autocadastro. Volte e tente novamente.';
      trocar.hidden = true;
      root.replaceChildren(selector, entrar);
    });
  });

  async function openCampus(code) {
    title.textContent = 'Autocadastro · ' + campuses[code];
    status.textContent = 'Consultando a igreja…';
    const { endpoint, key } = window.genesisConfig;
    let client;
    let config;
    const language = 'pt';

    try {
      client = window.supabase.createClient(endpoint, key, {
        auth: { persistSession: true, storage: window.sessionStorage, storageKey: 'genesis-autocadastro-auth' }
      });
      const result = await client.rpc('config_autocadastro', { codigo_campus: code, idioma_escolhido: language });
      if (result.error || !result.data) throw Error();
      config = result.data;
    } catch {
      status.textContent = 'Não foi possível consultar o cadastro deste campus. Selecione a igreja para tentar novamente.';
      trocar.hidden = true;
      root.replaceChildren(selector, entrar);
      return;
    }

    if (!config.termos.sistema) {
      status.textContent = 'O envio de autocadastros ainda não foi liberado. Aguarde a abertura oficial pela Gênesis.';
      return;
    }

    async function openForm(user) {
      status.textContent = 'Complete as etapas. A secretaria vai revisar sua solicitação.';
      const body = element('div');
      const history = element('ul', '', { 'aria-label': 'Minhas solicitações' });
      const { data: entries, error: historyError } = await client.rpc('meus_autocadastros', { codigo_campus: code });
      if (historyError) history.append(element('li', 'Não foi possível consultar suas solicitações anteriores.'));
      const states = { pendente: 'Em análise', aprovado: 'Aprovado', recusado: 'Não aprovado' };
      for (const entry of entries || []) {
        history.append(element('li', new Date(entry.enviado_em).toLocaleDateString('pt-BR-u-ca-gregory-nu-latn') + ' · ' + states[entry.estado]));
      }
      root.replaceChildren(history, body, button('Sair', async () => {
        await client.auth.signOut({scope:'local'});
        location.reload();
      }));
      wizard(body, { terms: config.termos, country: config.pais, accountEmail: user.email, submit: async (data, _guardian, op) => {
        const { error } = await client.rpc('enviar_autocadastro', { op, codigo_campus: code, dados: data,
          sistema: config.termos.sistema.termo_id, genesiano: null, idioma_escolhido: language });
        if (error) throw Error(error.message);
        status.textContent = 'Bem-vindo à ' + campuses[code] + '! Sua solicitação foi enviada para análise.';
        history.prepend(element('li', new Date().toLocaleDateString('pt-BR-u-ca-gregory-nu-latn') + ' · Em análise'));
        body.replaceChildren(button('Preencher outro cadastro', () => openForm(user)));
      }});
    }

    const { data: auth } = await client.auth.getUser();
    if (auth.user?.email_confirmed_at) { await openForm(auth.user); return; }

    let signupAllowed = false;
    try {
      const response = await fetch(endpoint + '/auth/v1/settings', { headers: { apikey: key } });
      if (response.ok) signupAllowed = (await response.json()).disable_signup === false;
    } catch { /* A conta existente continua disponível. */ }
    status.textContent = signupAllowed ? 'Use seu e-mail para entrar ou criar uma conta.' : 'Entre com uma conta já habilitada pela secretaria.';
    const form = element('form', '', { class: 'gp-form' });
    const email = element('input', '', { type: 'email', required: '', autocomplete: 'username', maxlength: 254 });
    const password = element('input', '', { type: 'password', required: '', autocomplete: 'current-password' });
    function label(text, input) {
      const group = element('label', text);
      group.append(input);
      return group;
    }
    const login = element('button', 'Entrar', { type: 'submit' });
    const signup = button('Criar conta', () => authenticate(true));
    const visibility = element('input', '', { type: 'checkbox' });
    const showPassword = element('label', '', { class: 'gp-check' });
    showPassword.append(visibility, document.createTextNode('Mostrar senha'));
    visibility.addEventListener('change', () => { password.type = visibility.checked ? 'text' : 'password'; });
    form.append(label('E-mail', email), label('Senha', password), showPassword, login);
    if (signupAllowed) form.append(signup);
    form.append(element('a', 'Esqueci minha senha', { href: '/recuperar-senha/' }));
    root.replaceChildren(form);
    form.addEventListener('submit', event => { event.preventDefault(); authenticate(false); });

    // AC01–AC05 (REQ-AUTOCADASTRO-ORIENTAR-CONFIRMACAO-20261206): conta Auth, confirmação de e-mail, Cadastro Único e
    // aprovação continuam etapas distintas. Mensagens neutras: nada revela se um e-mail já tem conta. O reenvio só ocorre
    // por pedido explícito e o limite é o do servidor (sem prazo fixo no produto).
    const NEUTRAL = 'Se você já pediu o cadastro, procure o e-mail de confirmação na caixa de entrada, no spam ou no lixo eletrônico. ' +
      'Clique no link e volte para Entrar. Não precisa criar outra conta. Se não encontrar o e-mail, aguarde antes de pedir um novo envio.';
    const rateLimited = error => error?.status === 429 || /rate_limit/.test(error?.code || '');
    const redirect = location.origin + location.pathname;

    function confirmation(address, intro) {
      status.textContent = intro;
      const note = element('p', NEUTRAL, { class: 'gp-confirmacao' });
      const feedback = element('p', '', { role: 'status', 'aria-live': 'polite' });
      const resend = button('Reenviar e-mail de confirmação', async () => {
        if (resend.disabled) return;
        resend.disabled = true;
        feedback.textContent = 'Enviando…';
        try {
          const { error } = await client.auth.resend({ type: 'signup', email: address, options: { emailRedirectTo: redirect } });
          if (rateLimited(error)) feedback.textContent = 'Aguarde antes de pedir um novo envio.';
          else if (error) feedback.textContent = 'Não foi possível pedir o reenvio agora. Tente novamente mais tarde.';
          else feedback.textContent = 'Se houver uma confirmação pendente para este e-mail, um novo link foi enviado.';
        } catch {
          feedback.textContent = 'Não foi possível pedir o reenvio agora. Verifique sua conexão e tente novamente.';
        } finally { resend.disabled = false; }
      });
      const back = button('Voltar para Entrar', () => {
        root.replaceChildren(form);
        status.textContent = signupAllowed ? 'Use seu e-mail para entrar ou criar uma conta.' : 'Entre com uma conta já habilitada pela secretaria.';
        email.value = address;
        password.focus();
      });
      root.replaceChildren(element('div', '', { class: 'gp-confirmacao-bloco' }));
      root.firstChild.append(note, resend, feedback, back);
    }

    async function authenticate(create) {
      if (!form.reportValidity()) return;
      if (create && password.value.length < 8) {
        status.textContent = 'Use uma senha com pelo menos oito caracteres.';
        return;
      }
      login.disabled = signup.disabled = true;
      const address = email.value.trim();
      try {
        const credentials = { email: address, password: password.value };
        const { data, error } = create ? await client.auth.signUp({ ...credentials, options: { emailRedirectTo: redirect } }) :
          await client.auth.signInWithPassword(credentials);
        if (create) {
          if (rateLimited(error)) { confirmation(address, 'Pedido recebido há pouco.'); return; }
          if (error) { status.textContent = 'Não foi possível criar a conta agora. Tente novamente mais tarde ou procure a secretaria.'; return; }
          if (data.session && data.user?.email_confirmed_at) { await openForm(data.user); return; }
          confirmation(address, 'Falta confirmar o e-mail.');
          return;
        }
        if (error?.code === 'email_not_confirmed') { confirmation(address, 'Seu e-mail ainda não foi confirmado.'); return; }
        if (error) throw Error();
        if (data.session && data.user?.email_confirmed_at) await openForm(data.user);
        else confirmation(address, 'Seu e-mail ainda não foi confirmado.');
      } catch {
        status.textContent = 'Não foi possível entrar. Confira o e-mail, a senha e a confirmação da conta.';
      } finally { login.disabled = signup.disabled = false; password.value = ''; }
    }
  }
})();
