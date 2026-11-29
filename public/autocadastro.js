'use strict';

(async () => {
  const { campuses, element, button, wizard } = window.GenesisPessoas;
  const params = new URLSearchParams(location.search);
  const code = params.get('campus');
  const title = document.getElementById('gp-title');
  const status = document.getElementById('gp-status');
  const root = document.getElementById('gp-content');

  if (!Object.hasOwn(campuses, code)) {
    status.textContent = 'Escolha o campus em que você congrega.';
    const nav = element('nav', '', { 'aria-label': 'Campus' });
    const list = element('ul');
    for (const [key, name] of Object.entries(campuses)) {
      const row = element('li');
      row.append(element('a', name, { href: '?campus=' + key }));
      list.append(row);
    }
    nav.append(list);
    root.append(nav);
    return;
  }

  title.textContent = 'Autocadastro · ' + campuses[code];
  const endpoint = 'https://qhofpjdqbirwbpdiffnk.supabase.co';
  const key = 'sb_publishable_8ejNEwWkX4Z2Sn8wrB9_bQ_Geco0GbV';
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
    status.textContent = 'Não foi possível consultar o cadastro deste campus. Tente novamente mais tarde.';
    return;
  }

  if (!config.termos.sistema || !config.termos.genesiano) {
    status.textContent = 'O envio de autocadastros deste campus está indisponível. Procure a secretaria para orientação.';
    return;
  }

  async function openForm() {
    status.textContent = 'Complete as etapas. A secretaria vai revisar sua solicitação.';
    const body = element('div');
    const history = element('ul', '', { 'aria-label': 'Minhas solicitações' });
    const { data: entries } = await client.rpc('meus_autocadastros', { codigo_campus: code });
    const states = { pendente: 'Em análise', aprovado: 'Aprovado', recusado: 'Não aprovado' };
    for (const entry of entries || []) {
      history.append(element('li', new Date(entry.enviado_em).toLocaleDateString('pt-BR') + ' · ' + states[entry.estado]));
    }
    root.replaceChildren(history, body, button('Sair', async () => {
      await client.auth.signOut({scope:'local'});
      location.reload();
    }));
    wizard(body, { terms: config.termos, country: config.pais, submit: async (data, _guardian, op) => {
      const { error } = await client.rpc('enviar_autocadastro', { op, codigo_campus: code, dados: data,
        sistema: config.termos.sistema.termo_id, genesiano: config.termos.genesiano.termo_id, idioma_escolhido: language });
      if (error) throw Error(error.message);
      status.textContent = 'Bem-vindo à ' + campuses[code] + '! Sua solicitação foi enviada para análise.';
      body.replaceChildren(button('Preencher outro cadastro', openForm));
    }});
  }

  const { data: auth } = await client.auth.getUser();
  if (auth.user?.email_confirmed_at) { await openForm(); return; }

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
  form.append(label('E-mail', email), label('Senha', password), login);
  if (signupAllowed) form.append(signup);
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
        options: { emailRedirectTo: location.origin + location.pathname + '?campus=' + code } }) :
        await client.auth.signInWithPassword(credentials);
      if (error) throw Error();
      if (data.session && data.user?.email_confirmed_at) await openForm();
      else status.textContent = 'Confira seu e-mail para confirmar a conta e retornar a este formulário.';
    } catch {
      status.textContent = create ? 'Não foi possível criar a conta. Verifique com a secretaria.' :
        'Não foi possível entrar. Confira o e-mail, a senha e a confirmação da conta.';
    } finally { login.disabled = signup.disabled = false; password.value = ''; }
  }
})();
