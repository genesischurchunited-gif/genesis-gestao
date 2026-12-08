'use strict';

(async () => {
  const { campuses, element, button, wizard } = window.GenesisPessoas;
  const title = document.getElementById('gp-title');
  const status = document.getElementById('gp-status');
  const root = document.getElementById('gp-content');

  const params = new URLSearchParams(location.search);
  const returnCampus = params.get('igreja');
  const hashParams = new URLSearchParams(location.hash.slice(1));
  const callbackError = params.has('error') || hashParams.has('error');
  const callback = params.get('confirmar') === '1' && Object.hasOwn(campuses, returnCampus);
  status.textContent = 'Escolha a igreja em que você congrega.';
  const selector = element('form', '', { class: 'gp-form' });
  const label = element('label', 'Igreja', { for: 'gp-campus' });
  const campus = element('select', '', { id: 'gp-campus', required: '' });
  campus.append(element('option', 'Selecione', { value: '' }));
  for (const [code, name] of Object.entries(campuses)) {
    campus.append(element('option', name, { value: code }));
  }
  selector.append(label, campus, element('button', 'Continuar', { type: 'submit', class: 'ac-primary' }));
  // DIR-AUTOCADASTRO-ENTRADA-LOGIN-20261206: na escolha da igreja, a entrada no sistema fica numa faixa secundária abaixo
  // de "Continuar"; "Trocar igreja" só aparece depois da escolha, quando leva de fato de volta à seleção.
  const entrar = element('a', 'Já sou cadastrado · Entrar', { class: 'ac-secondary', href: '/' });
  const trocar = document.getElementById('gp-trocar');
  const retomar = button('Retomar ficha', () => {
    if (selector.reportValidity() && Object.hasOwn(campuses, campus.value)) start(campus.value, true);
  });
  retomar.classList.add('ac-secondary');
  root.replaceChildren(selector, entrar, retomar);
  selector.addEventListener('submit', event => {
    event.preventDefault();
    if (!Object.hasOwn(campuses, campus.value)) return;
    start(campus.value);
  });
  if (callback) {
    campus.value = returnCampus;
    start(returnCampus);
  }

  function start(code, resume = false) {
    root.replaceChildren();
    trocar.hidden = false;
    openCampus(code, resume).catch(() => {
      status.textContent = 'Não foi possível carregar o autocadastro. Volte e tente novamente.';
      trocar.hidden = true;
      root.replaceChildren(selector, entrar, retomar);
    });
  }

  async function openCampus(code, resume) {
    title.textContent = 'Autocadastro · ' + campuses[code];
    status.textContent = 'Consultando a igreja…';
    const { endpoint, key } = window.genesisConfig;
    let client;
    let config;
    const language = 'pt';

    try {
      client = window.supabase.createClient(endpoint, key, {
        auth: { persistSession: true, storage: window.sessionStorage, storageKey: 'genesis-autocadastro-auth' },
        global: { fetch: (input, options) => boundedFetch(input, options) }
      });
      const result = await client.rpc('config_autocadastro', { codigo_campus: code, idioma_escolhido: language });
      if (result.error || !result.data) throw Error();
      config = result.data;
    } catch {
      status.textContent = 'Não foi possível consultar o cadastro deste campus. Selecione a igreja para tentar novamente.';
      trocar.hidden = true;
      root.replaceChildren(selector, entrar, retomar);
      return;
    }

    if (!config.termos.sistema) {
      status.textContent = 'O envio de autocadastros ainda não foi liberado. Aguarde a abertura oficial pela Gênesis.';
      return;
    }

    async function openForm(user) {
      title.textContent = 'Envie sua ficha';
      status.textContent = 'E-mail confirmado. Preencha e envie a ficha para entrar na fila da Secretaria de ' + campuses[code] + '.';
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
        status.textContent = 'Ficha enviada à Secretaria de ' + campuses[code] + '. Sua solicitação está em análise.';
        history.prepend(element('li', new Date().toLocaleDateString('pt-BR-u-ca-gregory-nu-latn') + ' · Em análise'));
        body.replaceChildren(button('Preencher outro cadastro', () => openForm(user)));
      }});
    }

    const { data: auth } = await client.auth.getUser();
    if (callback) history.replaceState(null, '', location.pathname);
    if (auth?.user?.email_confirmed_at && !callbackError) { await openForm(auth.user); return; }

    const redirect = new URL(location.pathname, location.origin);
    redirect.searchParams.set('igreja', code);
    redirect.searchParams.set('confirmar', '1');
    const rateLimited = error => error?.status === 429 || /rate_limit/.test(error?.code || '');
    const accountExists = error => ['email_exists','user_already_exists','user_already_registered'].includes(error?.code);
    let signupAllowed = false;

    function field(label, attrs) {
      const input = element('input', '', attrs);
      const group = element('label', label);
      group.append(input);
      return [group, input];
    }

    function passwordVisibility(...fields) {
      const control = element('input', '', { type: 'checkbox' });
      const label = element('label', '', { class: 'gp-check ac-show-password' });
      label.append(control, document.createTextNode('Mostrar senha'));
      control.addEventListener('change', () => {
        for (const field of fields) field.type = control.checked ? 'text' : 'password';
      });
      return label;
    }

    function setStage(heading, message, content) {
      title.textContent = heading;
      status.textContent = message;
      root.replaceChildren(...content);
      title.focus();
    }

    function confirmation(address, intro) {
      const note = element('p', 'Procure a confirmação na caixa de entrada, no spam ou no lixo eletrônico. Abra o link para voltar à ficha desta igreja.');
      const feedback = element('p', '', { role: 'status', 'aria-live': 'polite' });
      const resend = button('Reenviar e-mail de confirmação', async () => {
        if (resend.disabled) return;
        resend.disabled = true;
        feedback.textContent = 'Solicitando reenvio…';
        try {
          const { error } = await client.auth.resend({ type: 'signup', email: address, options: { emailRedirectTo: redirect.href } });
          if (rateLimited(error)) feedback.textContent = 'Aguarde antes de pedir um novo envio.';
          else if (error && !accountExists(error)) feedback.textContent = 'Não foi possível pedir o reenvio agora. Tente novamente mais tarde.';
          else feedback.textContent = 'Se houver confirmação pendente, você poderá receber um novo link.';
        } catch {
          feedback.textContent = 'Não foi possível pedir o reenvio. Verifique sua conexão.';
        } finally { resend.disabled = false; }
      });
      resend.classList.add('ac-secondary');
      setStage('Confirme seu e-mail', intro, [note, resend, feedback,
        secondaryButton('Acessar minha ficha', () => signIn(address)),
        secondaryButton('Voltar', () => signupAllowed ? createForm(address) : start(code))]);
    }

    function secondaryButton(label, action) {
      const control = button(label, action);
      control.classList.add('ac-secondary');
      return control;
    }

    function signIn(address = '', message = 'Entre com seu e-mail confirmado para preencher ou acompanhar sua ficha.') {
      const form = element('form', '', { class: 'gp-form' });
      const [emailLabel, email] = field('E-mail', { type: 'email', required: '', autocomplete: 'username', maxlength: 254 });
      const [passwordLabel, password] = field('Senha', { type: 'password', required: '', autocomplete: 'current-password' });
      const submit = element('button', 'Acessar ficha', { type: 'submit', class: 'ac-primary' });
      email.value = address;
      form.append(emailLabel, passwordLabel, passwordVisibility(password), submit);
      form.addEventListener('submit', async event => {
        event.preventDefault();
        if (submit.disabled || !form.reportValidity()) return;
        submit.disabled = true;
        status.textContent = 'Acessando a ficha…';
        try {
          const emailAddress = email.value.trim();
          const { data, error } = await client.auth.signInWithPassword({ email: emailAddress, password: password.value });
          if (error?.code === 'email_not_confirmed') { confirmation(emailAddress, 'Confirme o e-mail antes de acessar a ficha.'); return; }
          if (error || !data.session || !data.user?.email_confirmed_at) throw Error();
          await openForm(data.user);
        } catch {
          status.textContent = 'Não foi possível acessar a ficha. Confira as credenciais e a confirmação do e-mail.';
        } finally { submit.disabled = false; password.value = ''; }
      });
      setStage('Acesse sua ficha', message, [form,
        element('a', 'Esqueci minha senha', { class: 'ac-secondary', href: '/recuperar-senha/' }),
        ...(signupAllowed ? [secondaryButton('Voltar para criar conta', () => createForm(email.value))] : [])]);
    }

    function createForm(address = '') {
      const form = element('form', '', { class: 'gp-form' });
      const [emailLabel, email] = field('Cadastre seu e-mail', {
        type: 'email', required: '', autocomplete: 'username', maxlength: 254, inputmode: 'email', autocapitalize: 'none', spellcheck: 'false'
      });
      const [passwordLabel, password] = field('Cadastre sua senha', {
        type: 'password', required: '', minlength: 8, autocomplete: 'new-password'
      });
      const [repeatLabel, repeat] = field('Confirme sua senha', {
        type: 'password', required: '', minlength: 8, autocomplete: 'new-password', 'aria-describedby': 'ac-password-error'
      });
      const mismatch = element('p', '', { id: 'ac-password-error', class: 'ac-error', 'aria-live': 'polite' });
      const submit = element('button', 'Criar conta', { type: 'submit', class: 'ac-primary' });
      const feedback = element('p', '', { class: 'ac-error', role: 'status', 'aria-live': 'polite' });
      email.value = address;
      form.append(emailLabel, passwordLabel, repeatLabel, mismatch, passwordVisibility(password, repeat), submit, feedback);
      const checkMatch = () => {
        const error = repeat.value && repeat.value !== password.value ? 'As senhas precisam ser iguais.' : '';
        repeat.setCustomValidity(error);
        repeat.setAttribute('aria-invalid', String(Boolean(error)));
        mismatch.textContent = error;
        return !error;
      };
      password.addEventListener('input', checkMatch);
      repeat.addEventListener('input', checkMatch);
      form.addEventListener('submit', async event => {
        event.preventDefault();
        if (submit.disabled || !checkMatch() || !form.reportValidity()) return;
        submit.disabled = true;
        submit.textContent = 'Criando conta…';
        feedback.textContent = '';
        const emailAddress = email.value.trim();
        try {
          const { data, error } = await client.auth.signUp({
            email: emailAddress, password: password.value, options: { emailRedirectTo: redirect.href }
          });
          if (rateLimited(error)) { confirmation(emailAddress, 'Aguarde antes de solicitar outro envio. Confira sua caixa de entrada.'); return; }
          if (accountExists(error)) { confirmation(emailAddress, 'Confira sua caixa de entrada para confirmar o e-mail.'); return; }
          if (['email_address_invalid','validation_failed'].includes(error?.code)) {
            feedback.textContent = 'Os dados da conta não foram aceitos. Confira o e-mail e a senha e tente novamente.';
            return;
          }
          if (error || !data?.user) throw Error();
          if (data.session && data.user.email_confirmed_at) { await openForm(data.user); return; }
          confirmation(emailAddress, 'Confira sua caixa de entrada para confirmar o e-mail.');
        } catch {
          feedback.textContent = 'Não foi possível confirmar a criação da conta. Confira sua caixa de entrada antes de tentar novamente.';
        } finally {
          submit.disabled = false;
          submit.textContent = 'Criar conta';
        }
      });
      setStage('Criar conta', campuses[code] + ' · Use pelo menos oito caracteres na senha.', [form]);
    }

    try {
      const response = await boundedFetch(endpoint + '/auth/v1/settings', { headers: { apikey: key } });
      if (!response.ok) throw Error();
      const settings = await response.json();
      if (typeof settings.disable_signup !== 'boolean') throw Error();
      signupAllowed = settings.disable_signup === false;
    } catch {
      setStage('Criar conta', 'Não foi possível consultar a disponibilidade do cadastro. Verifique sua conexão.', [
        secondaryButton('Tentar novamente', () => start(code))
      ]);
      return;
    }
    if (callback || resume) {
      signIn('', callbackError ? 'O link de confirmação está inválido ou expirou. Acesse a ficha para solicitar novo envio.'
        : 'Entre para verificar a confirmação do e-mail e continuar sua ficha.');
    } else if (signupAllowed) createForm();
    else setStage('Criar conta', 'A criação de contas está indisponível nesta igreja no momento.', [
      secondaryButton('Acessar ficha com conta existente', () => signIn())
    ]);
  }

  async function boundedFetch(input, options = {}) {
    const controller = new AbortController();
    const signal = options.signal;
    const abort = () => controller.abort();
    const timer = setTimeout(abort, 18000);
    if (signal?.aborted) abort();
    else signal?.addEventListener('abort', abort, { once: true });
    try {
      return await fetch(input, { ...options, signal: controller.signal });
    } finally {
      clearTimeout(timer);
      signal?.removeEventListener('abort', abort);
    }
  }
})();
