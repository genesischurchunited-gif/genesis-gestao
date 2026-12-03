'use strict';

const get = id => document.getElementById(id);
const statusMessage = get('status');
const redirectTo = location.origin + location.pathname;
let client;
let recoverySession = false;

try {
  client = window.supabase.createClient(window.genesisConfig.endpoint,window.genesisConfig.key,
    { auth: { persistSession: false, autoRefreshToken: false, detectSessionInUrl: true } });
  client.auth.onAuthStateChange((event, session) => {
    if (event !== 'PASSWORD_RECOVERY' || !session) return;
    recoverySession = true;
    get('title').textContent = 'Definir nova senha';
    get('request').hidden = true;
    get('reset').hidden = false;
    statusMessage.textContent = '';
  });
  get('send').disabled = false;
} catch {
  statusMessage.textContent = 'Não foi possível carregar a recuperação de senha.';
}

get('show').addEventListener('change', event => {
  get('password').type = event.currentTarget.checked ? 'text' : 'password';
});

get('request').addEventListener('submit', async event => {
  event.preventDefault();
  if (!client || get('send').disabled) return;
  get('send').disabled = true;
  try {
    const result = await client.auth.resetPasswordForEmail(get('email').value.trim(), { redirectTo });
    statusMessage.textContent = (result.error?.status >= 500 || !result.error?.status && result.error)
      ? 'Não foi possível enviar a solicitação de recuperação. Tente novamente mais tarde.'
      : 'Se a conta estiver habilitada, confira sua caixa de entrada e o spam para recuperar a senha.';
  } catch {
    statusMessage.textContent = 'Não foi possível fazer a solicitação. Tente novamente.';
  } finally {
    get('send').disabled = false;
  }
});

get('reset').addEventListener('submit', async event => {
  event.preventDefault();
  if (!recoverySession || get('save').disabled) return;
  get('save').disabled = true;
  try {
    const { error } = await client.auth.updateUser({ password: get('password').value });
    if (error) {
      statusMessage.textContent = 'Não foi possível salvar. Confira a senha ou solicite outro link.';
      return;
    }
    recoverySession = false;
    get('reset').reset();
    get('reset').hidden = true;
    statusMessage.textContent = 'Senha atualizada. Volte para entrar no Gênesis Gestão.';
    await client.auth.signOut({ scope: 'local' });
  } catch {
    statusMessage.textContent = 'Não foi possível concluir a operação. Tente novamente.';
  } finally {
    get('save').disabled = false;
  }
});
