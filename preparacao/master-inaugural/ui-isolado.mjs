// Ensaio de interface do ato 954415a no ambiente ISOLADO: aplicativo real (public/ + login.js do pacote) no Chromium,
// Supabase Auth real, TOTP real digitado no diálogo do aplicativo. Contas fictícias. Uso: ISO=<dir> node ui-isolado.mjs
import {createRequire} from 'node:module';
const {chromium} = createRequire(import.meta.url)('playwright');
import {createHmac, randomBytes} from 'node:crypto';
import {readFileSync, writeFileSync} from 'node:fs';
import {execFileSync} from 'node:child_process';
import {join, dirname} from 'node:path';
import {fileURLToPath} from 'node:url';

const ISO = process.env.ISO, AQUI = dirname(fileURLToPath(import.meta.url)), GW = 'http://127.0.0.1:54321';
const ANON = readFileSync(join(ISO, 'anon.key'), 'utf8').trim(), SERVICE = readFileSync(join(ISO, 'service.key'), 'utf8').trim();
const PG = ['-X', '-q', '-A', '-t', '-h', '127.0.0.1', '-p', '54329', '-U', 'postgres', '-v', 'ON_ERROR_STOP=1'];
const sql = q => execFileSync('psql', [...PG, '-c', q], {encoding: 'utf8'}).trim();
const sleep = ms => new Promise(r => setTimeout(r, ms));
const res = []; const check = (n, ok, i = '') => { res.push(ok); console.log(`${ok ? 'OK  ' : 'FALHA'} ${n}${i ? ' · ' + i : ''}`); if (!ok) process.exitCode = 1; };
function base32(s) { const a = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567'; let b = '', o = []; for (const c of s.replace(/=+$/, '').toUpperCase()) b += a.indexOf(c).toString(2).padStart(5, '0'); for (let i = 0; i + 8 <= b.length; i += 8) o.push(parseInt(b.slice(i, i + 8), 2)); return Buffer.from(o); }
function totp(s) { const c = Buffer.alloc(8); c.writeBigUInt64BE(BigInt(Math.floor(Date.now() / 30000))); const h = createHmac('sha1', base32(s)).update(c).digest(); const o = h[19] & 15; return String(((h.readUInt32BE(o) & 0x7fffffff) % 1e6)).padStart(6, '0'); }
async function http(method, path, {token, body, key = ANON} = {}) { const r = await fetch(GW + path, {method, headers: {apikey: key, 'Content-Type': 'application/json', ...(token ? {Authorization: 'Bearer ' + token} : {})}, body: body ? JSON.stringify(body) : undefined}); const t = await r.text(); try { return {status: r.status, data: JSON.parse(t)}; } catch { return {status: r.status, data: t}; } }

async function conta(rotulo, comTotp) {
  const email = `${rotulo}.${randomBytes(3).toString('hex')}@exemplo.invalid`, senha = randomBytes(12).toString('base64url');
  const u = await http('POST', '/auth/v1/admin/users', {key: SERVICE, token: SERVICE, body: {email, password: senha, email_confirm: true}});
  sql(`with p as (insert into public.pessoas(nome) values('Pessoa fictícia ${rotulo}') returning pessoa_id) insert into genesis_private.usuarios(auth_user_id,pessoa_id,ativo) select '${u.data.id}',pessoa_id,true from p`);
  const c = {email, senha, id: u.data.id};
  if (comTotp) { // fator TOTP cadastrado previamente pela própria pessoa (equivale ao cadastro de 2FA do aplicativo)
    const tok = (await http('POST', '/auth/v1/token?grant_type=password', {body: {email, password: senha}})).data.access_token;
    const f = await http('POST', '/auth/v1/factors', {token: tok, body: {factor_type: 'totp', friendly_name: 'app'}});
    const ch = await http('POST', `/auth/v1/factors/${f.data.id}/challenge`, {token: tok});
    await http('POST', `/auth/v1/factors/${f.data.id}/verify`, {token: tok, body: {challenge_id: ch.data.id, code: totp(f.data.totp.secret)}});
    c.segredo = f.data.totp.secret;
    await http('POST', '/auth/v1/logout?scope=global', {token: tok});
    await sleep(30000 - Date.now() % 30000 + 300); // próximo código
  }
  return c;
}
async function entrar(page, c, url = GW + '/') {
  await page.goto(url); await page.fill('#email', c.email); await page.fill('#password', c.senha); await page.click('#enter');
}

const browser = await chromium.launch();
try {
  const operadora = await conta('operadora', true), titular = await conta('titular', true);
  check('contas fictícias com TOTP cadastrado', !!(operadora.segredo && titular.segredo));
  const A = await (await browser.newContext({viewport: {width: 390, height: 844}})).newPage();
  await entrar(A, operadora, GW + '/?ato=954415a');
  const botao = A.getByRole('button', {name: 'Confirmar ato inaugural 954415a'});
  await botao.waitFor({timeout: 20000});
  check('operadora vê o botão "Confirmar ato inaugural 954415a" (link com ?ato=954415a)', await botao.isVisible());
  const sess = sql(`select count(*)||'|'||min(aal::text) from auth.sessions where user_id='${operadora.id}'`);
  check('uma única sessão da operadora, aal1 após o login por senha', sess === '1|aal1', sess);

  let t = readFileSync(join(AQUI, 'custodia.sql'), 'utf8').replace('«e-mail da operadora»', operadora.email).replace('«e-mail da conta pessoal do Diretor»', titular.email);
  const f = join(ISO, 'tmp-ui.sql'); writeFileSync(f, t, {mode: 0o600});
  let saida; try { saida = execFileSync('psql', [...PG, '-f', f], {encoding: 'utf8'}); } finally { execFileSync('rm', ['-f', f]); }
  check('Diretor executa custodia.sql (sessão da operadora identificada)', /^954415a\|/m.test(saida));

  await botao.click();
  const campo = A.locator('dialog[open] input[autocomplete="one-time-code"]');
  await campo.waitFor({timeout: 10000});
  await campo.fill(totp(operadora.segredo));
  await campo.press('Enter');
  const status = A.locator('#ato954415a [role="status"]');
  await A.waitForFunction(() => /Recibo|não foi concluída/.test(document.querySelector('#ato954415a [role="status"]')?.textContent || ''), null, {timeout: 20000});
  const txt = await status.textContent();
  check('operadora digita o TOTP no diálogo e o ato é registrado', /^Ato registrado\. Recibo: [0-9a-f-]{36}$/.test(txt), txt);
  await A.screenshot({path: join(ISO, 'ui-operadora.png')});
  check('botão desativado após a conclusão', await botao.isDisabled());

  const B = await (await browser.newContext({viewport: {width: 390, height: 844}})).newPage();
  await entrar(B, titular);
  await B.waitForFunction(() => document.body.classList.contains('dashboard') || /Minha conta|Minha igreja|Gênesis United/.test(document.getElementById('welcome')?.textContent || ''), null, {timeout: 20000});
  B.on('response', r => { if (r.status() >= 400) console.log('   http', r.status(), r.url().replace(GW, '')); });
  await sleep(2500);
  if (process.env.DEBUG) console.log('   tela:', (await B.evaluate(() => document.body.innerText)).replace(/\s+/g, ' ').slice(0, 400));
  const entrarGestao = B.getByRole('button', {name: 'Entrar no Modo Gestão'});
  const temBotao = await entrarGestao.isVisible().catch(() => false);
  check('titular (sem papel legado) vê "Entrar no Modo Gestão"', temBotao);
  if (temBotao) {
    await entrarGestao.click();
    await B.waitForFunction(() => /Modo Gestão/.test(document.querySelector('.gn-current-mode')?.textContent || '') || /Master United/.test(document.body.innerText), null, {timeout: 20000}).catch(() => {});
    await sleep(1500);
    const ident = await B.locator('#identity').textContent();
    check('identidade registra "Master United" após entrar no Modo Gestão', /Master United/.test(ident || ''), ident);
    const cab = B.locator('.gn-current-mode');
    check('rótulo "Master United" VISÍVEL no cabeçalho do titular', await cab.isVisible() && /Modo Gestão · Master United/.test(await cab.textContent()), await cab.textContent());
    await B.screenshot({path: join(ISO, 'ui-titular.png')});
  }
} finally { await browser.close(); }
console.log(`\nINTERFACE: ${res.filter(Boolean).length}/${res.length} verificações OK`);
