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
  root.replaceChildren(selector);
  selector.addEventListener('submit', event => {
    event.preventDefault();
    if (!Object.hasOwn(campuses, campus.value)) return;
    root.replaceChildren();
    openCampus(campus.value).catch(() => {
      status.textContent = 'Não foi possível carregar o autocadastro. Volte e tente novamente.';
      root.replaceChildren(selector);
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
      root.replaceChildren(selector);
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

    async function authenticate(create) {
      if (!form.reportValidity()) return;
      if (create && password.value.length < 8) {
        status.textContent = 'Use uma senha com pelo menos oito caracteres.';
        return;
      }
      login.disabled = signup.disabled = true;
      try {
        const credentials = { email: email.value.trim(), password: password.value };
        const { data, error } = create ? await client.auth.signUp({ ...credentials,
          options: { emailRedirectTo: location.origin + location.pathname } }) :
          await client.auth.signInWithPassword(credentials);
        if (error) throw Error();
        if (data.session && data.user?.email_confirmed_at) await openForm(data.user);
        else status.textContent = 'Confira seu e-mail para confirmar a conta e retornar a este formulário.';
      } catch {
        status.textContent = create ? 'Não foi possível criar a conta. Verifique com a secretaria.' :
          'Não foi possível entrar. Confira o e-mail, a senha e a confirmação da conta.';
      } finally { login.disabled = signup.disabled = false; password.value = ''; }
    }
  }
})();
