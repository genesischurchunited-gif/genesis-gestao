// Ensaio ponta a ponta do ato inaugural 954415a em ambiente ISOLADO (Postgres local + Supabase Auth real + gateway local).
// Contas fictícias criadas pela API administrativa do Auth; login por senha e TOTP real (RFC 6238) calculado do segredo
// devolvido no cadastro do fator. Nenhum claim é fabricado: todo token vem do Auth e é validado pelo gateway.
// Uso: node e2e-isolado.mjs <fase>   fase = circular (delta 40a02e2 original) | r1 (delta r1) | validade (r1, janela e revogação)
// Requer ISO=<diretório do ambiente isolado> com anon.key, service.key e o gateway em 127.0.0.1:54321.
import {createHmac, randomBytes} from 'node:crypto';
import {readFileSync, writeFileSync} from 'node:fs';
import {execFileSync} from 'node:child_process';
import {join, dirname} from 'node:path';
import {fileURLToPath} from 'node:url';

const ISO = process.env.ISO, AQUI = dirname(fileURLToPath(import.meta.url));
const GW = 'http://127.0.0.1:54321';
const ANON = readFileSync(join(ISO, 'anon.key'), 'utf8').trim(), SERVICE = readFileSync(join(ISO, 'service.key'), 'utf8').trim();
const fase = process.argv[2];
const sleep = ms => new Promise(r => setTimeout(r, ms));
const resultados = [];
function check(nome, ok, info = '') { resultados.push({nome, ok}); console.log(`${ok ? 'OK  ' : 'FALHA'} ${nome}${info ? ' · ' + info : ''}`); if (!ok) process.exitCode = 1; }

const PG = ['-X', '-q', '-A', '-t', '-h', '127.0.0.1', '-p', '54329', '-U', 'postgres', '-v', 'ON_ERROR_STOP=1'];
const sql = q => execFileSync('psql', [...PG, '-c', q], {encoding: 'utf8'}).trim();
function sqlArquivo(texto) {
  const f = join(ISO, 'tmp-' + randomBytes(4).toString('hex') + '.sql'); writeFileSync(f, texto, {mode: 0o600});
  try { return {ok: true, out: execFileSync('psql', [...PG, '-f', f], {encoding: 'utf8', stdio: ['ignore', 'pipe', 'pipe']}).trim()}; }
  catch (e) { return {ok: false, out: String(e.stderr || e.message)}; }
  finally { execFileSync('rm', ['-f', f]); }
}

// TOTP RFC 6238 (SHA-1, 30 s, 6 dígitos) a partir do segredo base32 devolvido pelo Auth.
function base32(s) { const a = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567'; let bits = '', out = []; for (const c of s.replace(/=+$/, '').toUpperCase()) bits += a.indexOf(c).toString(2).padStart(5, '0'); for (let i = 0; i + 8 <= bits.length; i += 8) out.push(parseInt(bits.slice(i, i + 8), 2)); return Buffer.from(out); }
function totp(secret, t = Date.now()) { const c = Buffer.alloc(8); c.writeBigUInt64BE(BigInt(Math.floor(t / 30000))); const h = createHmac('sha1', base32(secret)).update(c).digest(); const o = h[19] & 15; return String(((h.readUInt32BE(o) & 0x7fffffff) % 1e6)).padStart(6, '0'); }
async function proximaJanela() { const resto = 30000 - (Date.now() % 30000); await sleep(resto + 300); }

async function http(method, path, {token, body, key = ANON} = {}) {
  const r = await fetch(GW + path, {method, headers: {apikey: key, 'Content-Type': 'application/json', ...(token ? {Authorization: 'Bearer ' + token} : {})}, body: body ? JSON.stringify(body) : undefined});
  const t = await r.text(); let j = null; try { j = JSON.parse(t); } catch { j = t; }
  return {status: r.status, data: j};
}
const rpc = (token, fn, args = {}) => http('POST', '/rest/v1/rpc/' + fn, {token: token || ANON, body: args});
const claims = tok => JSON.parse(Buffer.from(tok.split('.')[1], 'base64url'));

async function criarConta(rotulo) {
  const email = `${rotulo}.${randomBytes(3).toString('hex')}@exemplo.invalid`, senha = randomBytes(12).toString('base64url');
  const r = await http('POST', '/auth/v1/admin/users', {key: SERVICE, token: SERVICE, body: {email, password: senha, email_confirm: true}});
  if (r.status !== 200) throw Error('admin/users ' + r.status + ' ' + JSON.stringify(r.data));
  const id = r.data.id;
  sql(`with p as (insert into public.pessoas(nome) values('Pessoa fictícia ${rotulo}') returning pessoa_id)
       insert into genesis_private.usuarios(auth_user_id,pessoa_id,ativo) select '${id}',pessoa_id,true from p`);
  return {rotulo, email, senha, id};
}
async function entrar(c) {
  const r = await http('POST', '/auth/v1/token?grant_type=password', {body: {email: c.email, password: c.senha}});
  if (r.status !== 200) throw Error('login ' + r.status); return r.data.access_token;
}
async function cadastrarTotp(c, token) {
  const f = await http('POST', '/auth/v1/factors', {token, body: {factor_type: 'totp', friendly_name: 'ensaio-' + c.rotulo}});
  if (f.status !== 200) throw Error('factors ' + f.status + JSON.stringify(f.data));
  c.fator = f.data.id; c.segredo = f.data.totp.secret;
  return verificarTotp(c, token);
}
async function verificarTotp(c, token) {
  const ch = await http('POST', `/auth/v1/factors/${c.fator}/challenge`, {token});
  const v = await http('POST', `/auth/v1/factors/${c.fator}/verify`, {token, body: {challenge_id: ch.data.id, code: totp(c.segredo)}});
  if (v.status !== 200) throw Error('verify ' + v.status + JSON.stringify(v.data));
  return v.data.access_token;
}
function custodiar(op, tit, ajuste = s => s) {
  let t = readFileSync(join(AQUI, 'custodia.sql'), 'utf8');
  t = t.replace('«e-mail da operadora»', op.email).replace('«e-mail da conta pessoal do Diretor»', tit.email);
  return sqlArquivo(ajuste(t));
}
function verificar(tit) {
  return sqlArquivo(readFileSync(join(AQUI, 'verificar.sql'), 'utf8').replace('«e-mail da conta pessoal do Diretor»', tit.email));
}
const eixoCampus = () => sql(`select (select eixo_id from public.eixos order by 1 limit 1)||','||(select campus_id from public.campus where ativo order by 1 limit 1)`).split(',');
const op = () => crypto.randomUUID();

async function main() {
  const operadora = await criarConta('operadora'), titular = await criarConta('titular'), terceira = await criarConta('terceira');
  check('contas fictícias criadas no Auth real e no cadastro', !!(operadora.id && titular.id && terceira.id));

  if (fase === 'circular') {
    let tOp = await entrar(operadora); tOp = await cadastrarTotp(operadora, tOp);
    const c = custodiar(operadora, titular, s => s.replace(/IF to_regclass\('pa_v02.delta_inaugural_origem'\) IS NULL OR /, 'IF '));
    check('custódia aceita no delta 40a02e2 original', c.ok, c.ok ? '' : c.out.slice(0, 200));
    const g = await rpc(tOp, 'confirmar_ato_954415a');
    check('concessão no delta original', g.status === 200, JSON.stringify(g.data));
    let tTit = await entrar(titular); tTit = await cadastrarTotp(titular, tTit);
    const ctx = await rpc(tTit, 'contexto_modo_sessao');
    check('titular sem papel legado: Modo Gestão indisponível (dependência circular)', ctx.data?.alternavel === false, JSON.stringify(ctx.data));
    const alt = await rpc(tTit, 'alternar_modo_sessao', {op: op(), genesiano: false});
    check('titular não consegue alternar para Gestão', alt.status === 403, String(alt.status));
    const m = await rpc(tTit, 'meu_titular_united');
    check('meu_titular_united = false apesar da concessão (falha do 40a02e2)', m.data === false, JSON.stringify(m.data));
    return;
  }

  if (fase === 'validade') {
    let tOp = await entrar(operadora); tOp = await cadastrarTotp(operadora, tOp);
    let c = custodiar(operadora, titular, s => s.replace("ini + interval '30 minutes'", "ini + interval '3 seconds'"));
    check('custódia com janela curta aceita', c.ok, c.ok ? '' : c.out.slice(0, 200));
    await sleep(4500);
    let g = await rpc(tOp, 'confirmar_ato_954415a');
    check('designação vencida: concessão negada', g.status === 403, String(g.status));
    c = custodiar(operadora, titular);
    check('nova custódia substitui designação vencida não usada', c.ok, c.ok ? '' : c.out.slice(0, 200));
    sql(`update pa_v02.designacao_inaugural set revogado=true`);
    g = await rpc(tOp, 'confirmar_ato_954415a');
    check('designação revogada: concessão negada', g.status === 403, String(g.status));
    check('nenhuma concessão nem recibo', sql(`select (select count(*) from pa_v02.assignment)+(select count(*) from pa_v02.recibo_inaugural_homologa)`) === '0');
    return;
  }

  // Fase r1: fluxo completo com negativos, concessão, auditoria, uso pelo titular, reversão recusada e encerramento.
  const [eixo, campus] = eixoCampus();
  check('anônimo: confirmar negado', (await rpc(null, 'confirmar_ato_954415a')).status === 401);
  check('anônimo: meu_titular_united negado', (await rpc(null, 'meu_titular_united')).status === 401);
  const tOp1 = await entrar(operadora);
  check('token da operadora emitido pelo Auth em aal1', claims(tOp1).aal === 'aal1');
  const c0 = custodiar(operadora, titular);
  check('custódia recusada sem 2FA verificado da operadora', !c0.ok && /2FA|TOTP/.test(c0.out), c0.out.split('\n').find(l => l.includes('ERROR')) || '');
  let tOp = await cadastrarTotp(operadora, tOp1);
  check('TOTP real verificado: token aal2 da mesma sessão', claims(tOp).aal === 'aal2' && claims(tOp).session_id === claims(tOp1).session_id);
  check('operadora aal1: confirmar negado', (await rpc(tOp1, 'confirmar_ato_954415a')).status === 403);
  check('operadora aal2 sem designação: confirmar negado', (await rpc(tOp, 'confirmar_ato_954415a')).status === 403);
  const cIgual = custodiar(operadora, operadora);
  check('custódia recusada com operadora = titular', !cIgual.ok && /distintas/.test(cIgual.out));
  const c = custodiar(operadora, titular);
  check('custódia registrada pelo SQL definitivo', c.ok && /954415a\|/.test(c.out), c.ok ? c.out.split('\n').pop().slice(0, 40) + '…' : c.out.slice(0, 300));
  check('custódia não concede nada', sql(`select count(*) from pa_v02.assignment`) === '0' && sql(`select enabled::text from pa_v02.state`) === 'false');

  let tTer = await entrar(terceira); tTer = await cadastrarTotp(terceira, tTer);
  check('terceira pessoa aal2: confirmar negado', (await rpc(tTer, 'confirmar_ato_954415a')).status === 403);
  let tTit = await entrar(titular); tTit = await cadastrarTotp(titular, tTit);
  check('beneficiário aal2: confirmar negado (não é a operadora)', (await rpc(tTit, 'confirmar_ato_954415a')).status === 403);
  await proximaJanela();
  let tOpOutra = await entrar(operadora); tOpOutra = await verificarTotp(operadora, tOpOutra);
  check('operadora em outra sessão aal2: confirmar negado', (await rpc(tOpOutra, 'confirmar_ato_954415a')).status === 403);
  const m0 = await rpc(tTit, 'meu_titular_united');
  check('antes da concessão: meu_titular_united = false', m0.data === false);

  await proximaJanela();
  tOp = await verificarTotp(operadora, tOp); // o botão do aplicativo reconfirma o TOTP antes de chamar a RPC
  const g = await rpc(tOp, 'confirmar_ato_954415a');
  check('CONCESSÃO: operadora designada confirma o ato', g.status === 200 && /^[0-9a-f-]{36}$/.test(g.data), 'recibo ' + g.data);
  const g2 = await rpc(tOp, 'confirmar_ato_954415a');
  check('repetição devolve o mesmo recibo (idempotente)', g2.status === 200 && g2.data === g.data);
  const ev = sql(`select e.acao||'|'||(e.ator_usuario_id=u.usuario_id)||'|'||(e.registro_id='${g.data}')||'|'||(e.operacao_id='${g.data}')||'|'||e.entidade||'|'||coalesce(e.resultado,'')
                  from genesis_private.eventos_auditoria e join genesis_private.usuarios u on u.auth_user_id='${operadora.id}' where e.acao='master_inaugural'`);
  check('AUDITORIA: evento master_inaugural pela operadora, ligado ao recibo', /^master_inaugural\|true\|true\|true\|assignment/.test(ev) && ev.split('\n').length === 1, ev);
  const j = sql(`select count(*)||'|'||min(revision) from pa_v02.journal where op='${g.data}'`);
  check('journal com revisão 1', j === '1|1', j);
  const v = verificar(titular);
  check('verificar.sql: todas as conferências verdadeiras', v.ok && /^t\|t\|t\|t\|t\|t\|t\|/.test(v.out), v.out.split('|').slice(0, 7).join('|'));
  const vOutro = verificar(terceira);
  check('verificar.sql com outra conta: recibo_e_da_minha_conta = false', vOutro.ok && /^t\|f\|t\|t\|f\|/.test(vOutro.out));

  // Titular (sem nenhum papel legado) passa a ter contexto de Gestão e o perfil Master United.
  const ctx = await rpc(tTit, 'contexto_modo_sessao');
  check('titular: Modo Gestão disponível após a concessão', ctx.data?.alternavel === true, JSON.stringify(ctx.data));
  const alt = await rpc(tTit, 'alternar_modo_sessao', {op: op(), genesiano: false});
  check('titular alterna para Gestão', alt.status === 200 && alt.data?.genesiano === false, JSON.stringify(alt.data));
  const m1 = await rpc(tTit, 'meu_titular_united');
  check('titular em Gestão: meu_titular_united = true (rótulo Master United)', m1.data === true);
  const n = await rpc(tTit, 'nomeacoes_contexto', {eixo, campus});
  check('titular: autorização ministerial real (nomeacoes_contexto.pode_nomear)', n.data?.pode_nomear === true, JSON.stringify(n.data).slice(0, 80));
  const alt2 = await rpc(tTit, 'alternar_modo_sessao', {op: op(), genesiano: true});
  const m2 = await rpc(tTit, 'meu_titular_united');
  check('titular em Modo Genesiano: Master United inativo', alt2.status === 200 && m2.data === false);
  check('operadora: meu_titular_united = false', (await rpc(tOp, 'meu_titular_united')).data === false);
  check('terceira: meu_titular_united = false e sem Modo Gestão', (await rpc(tTer, 'meu_titular_united')).data === false && (await rpc(tTer, 'contexto_modo_sessao')).data?.alternavel === false);
  const g3 = await rpc(tTer, 'confirmar_ato_954415a');
  check('segunda concessão por outra conta negada', g3.status === 403);

  const rv = sqlArquivo(readFileSync(join(AQUI, 'reverter-delta.sql'), 'utf8'));
  check('reversão do delta recusada após uso', !rv.ok && /já usado/.test(rv.out));
  const enc = sqlArquivo(execFileSync('git', ['-C', AQUI, 'show', '40a02e2:preparacao/master-inaugural/encerrar.sql'], {encoding: 'utf8'}));
  check('encerramento (encerrar.sql de 40a02e2) aceito após conciliação', enc.ok, enc.ok ? '' : enc.out.slice(0, 200));
  const sem = await rpc(tOp, 'confirmar_ato_954415a');
  check('após encerramento: confirmar removido', sem.status === 404 || sem.data?.code === '42883', String(sem.status));
  await rpc(tTit, 'alternar_modo_sessao', {op: op(), genesiano: false});
  check('após encerramento: titular mantém Master United', (await rpc(tTit, 'meu_titular_united')).data === true);
}

main().then(() => {
  const f = resultados.filter(r => !r.ok).length;
  console.log(`\nFASE ${fase}: ${resultados.length - f}/${resultados.length} verificações OK`);
}).catch(e => { console.error('ERRO', e.message); process.exitCode = 2; });
