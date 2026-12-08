import assert from 'node:assert/strict';
import { createServer } from 'node:http';
import { readFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
const { chromium } = createRequire(import.meta.url)('playwright');

const fixture = `
window.GenesisPessoas = {
  campuses: { bahia: 'Gênesis Bahia' },
  element(tag, label = '', attrs = {}) {
    const node = document.createElement(tag);
    node.textContent = label;
    for (const [key, value] of Object.entries(attrs)) node.setAttribute(key, value);
    return node;
  },
  button(label, action) {
    const node = thisElement('button', label, { type: 'button' });
    node.addEventListener('click', action);
    return node;
  },
  wizard(root, { submit }) {
    const button = thisElement('button', 'Enviar ficha fictícia', { type: 'button' });
    button.onclick = () => submit({ ficticio: true }, null, crypto.randomUUID());
    root.append(button);
  }
};
const thisElement = window.GenesisPessoas.element;
const user = { email: 'ficticio@example.com', email_confirmed_at: '2026-12-08' };
const scenario = sessionStorage.getItem('scenario');
window.events = [];
window.genesisConfig = { endpoint: location.origin, key: 'ficticia' };
window.supabase = { createClient() {
  return {
    auth: {
      getUser: async () => ({ data: { user: location.hash === '#access_token=ficticio' ? user : null } }),
      signUp: async options => {
        window.events.push(['signup', options.options.emailRedirectTo]);
        await new Promise(resolve => setTimeout(resolve, 180));
        if (scenario === 'invalid') return { error: { status: 400, code: 'email_address_invalid' } };
        if (scenario === 'network') throw new Error('rede');
        if (scenario === 'duplicate') return { error: { status: 422, code: 'user_already_exists' } };
        return { data: { user: { id: 'ficticio' }, session: null }, error: null };
      },
      resend: async () => { window.events.push(['resend']); return { error: null }; },
      signInWithPassword: async () => ({ data: { session: {}, user } })
    },
    rpc: async (name, args) => {
      window.events.push([name, args.codigo_campus]);
      if (name === 'config_autocadastro') return { data: { pais: 'BR', termos: { sistema: { termo_id: 'ficticio' } } } };
      if (name === 'enviar_autocadastro') return { data: true };
      return { data: [] };
    }
  };
}};
`;
const server = createServer(async (request, response) => {
  const path = new URL(request.url, 'http://localhost').pathname;
  if (path === '/auth/v1/settings') {
    response.setHeader('Content-Type', 'application/json');
    response.end('{"disable_signup":false}');
    return;
  }
  if (['/pessoas.js', '/vendor/supabase-js-2.119.2.js', '/config.js'].includes(path)) {
    response.setHeader('Content-Type', 'application/javascript');
    response.end(path === '/config.js' ? fixture : '');
    return;
  }
  const files = { '/autocadastro/': 'autocadastro/index.html', '/autocadastro.js': 'autocadastro.js',
    '/autocadastro.css': 'autocadastro.css', '/pessoas.css': 'pessoas.css' };
  if (!files[path]) { response.writeHead(404).end(); return; }
  response.setHeader('Content-Type', path.endsWith('.js') ? 'application/javascript' : path.endsWith('.css') ? 'text/css' : 'text/html');
  const content = await readFile('public/' + files[path], 'utf8');
  response.end(content.replace("connect-src https:", "connect-src 'self' https:"));
});
await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
const origin = 'http://127.0.0.1:' + server.address().port;
const browser = await chromium.launch({ executablePath: process.env.GENESIS_TEST_CHROMIUM || undefined });
try {
  for (const width of [320, 390, 1440]) {
    const context = await browser.newContext({ viewport: { width, height: 900 }, hasTouch: width < 500 });
    const page = await context.newPage();
    const events = () => page.evaluate(() => window.events);
    const openCreate = async () => {
      await page.goto(origin + '/autocadastro/');
      await page.getByLabel('Igreja', { exact: true }).selectOption('bahia');
      await page.getByRole('button', { name: 'Continuar', exact: true }).click();
      await page.getByRole('heading', { name: 'Criar conta', exact: true }).waitFor();
      assert.equal(await page.getByText('Esqueci minha senha', { exact: true }).count(), 0);
      assert.equal(await page.getByRole('button', { name: 'Entrar', exact: true }).count(), 0);
      assert.ok(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth));
      await page.getByLabel('Cadastre seu e-mail').fill('ficticio@example.com');
      await page.getByLabel('Cadastre sua senha').fill('Senha-ficticia-1!');
    };
    await openCreate();
    await page.getByLabel('Confirme sua senha').fill('Senha-ficticia-2!');
    await page.getByText('As senhas precisam ser iguais.').waitFor();
    assert.equal((await events()).some(([name]) => name === 'signup'), false);
    await page.getByLabel('Confirme sua senha').fill('Senha-ficticia-1!');
    await page.getByRole('button', { name: 'Criar conta', exact: true }).click();
    await page.getByRole('button', { name: 'Criando conta…', exact: true }).waitFor();
    assert.equal(await page.getByRole('button', { name: 'Criando conta…', exact: true }).isDisabled(), true);
    await page.getByRole('heading', { name: 'Confirme seu e-mail', exact: true }).waitFor();
    const requests = await events();
    assert.equal(requests.filter(([name]) => name === 'signup').length, 1);
    assert.equal(requests.some(([name]) => name === 'enviar_autocadastro'), false);
    await page.getByRole('button', { name: 'Reenviar e-mail de confirmação', exact: true }).click();
    await page.getByText('Se houver confirmação pendente, você poderá receber um novo link.').waitFor();

    const redirect = requests.find(([name]) => name === 'signup')[1];
    assert.equal(new URL(redirect).searchParams.get('igreja'), 'bahia');
    await page.goto(redirect + '#access_token=ficticio');
    await page.getByRole('heading', { name: 'Envie sua ficha', exact: true }).waitFor();
    assert.equal((await events()).some(([name]) => name === 'enviar_autocadastro'), false);
    await page.getByRole('button', { name: 'Enviar ficha fictícia', exact: true }).click();
    await page.getByText(/Ficha enviada à Secretaria/).waitFor();
    assert.deepEqual((await events()).filter(([name]) => name === 'enviar_autocadastro'), [['enviar_autocadastro','bahia']]);

    for (const [scenario, feedback] of [['invalid',/Os dados da conta não foram aceitos/],
      ['network',/Não foi possível confirmar a criação/], ['duplicate',/Confira sua caixa de entrada para confirmar/]]) {
      await page.evaluate(value => sessionStorage.setItem('scenario', value), scenario);
      await openCreate();
      await page.getByLabel('Confirme sua senha').fill('Senha-ficticia-1!');
      await page.getByRole('button', { name: 'Criar conta', exact: true }).click();
      await page.getByText(feedback).waitFor();
      assert.equal((await events()).some(([name]) => name === 'enviar_autocadastro'), false);
    }
    await context.close();
    console.log('Autocadastro público · ' + width + ' px: OK');
  }
} finally {
  await browser.close();
  server.close();
}
