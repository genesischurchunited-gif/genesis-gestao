// Gateway local do ensaio isolado (papel do Kong + PostgREST do Supabase), só loopback.
// /auth/v1/*  -> Supabase Auth (GoTrue) real, sem alteração.
// /rest/v1/rpc/<fn> -> valida a assinatura HS256 do token emitido pelo Auth com o mesmo segredo,
//   recusa token vencido, e executa a função como o papel do token com request.jwt.claims = payload verificado
//   (mesmo contrato do PostgREST). Nenhum claim é criado ou alterado aqui.
// /*          -> arquivos de public/ (aplicativo), com config.js apontando para este gateway.
import http from 'node:http';
import {createHmac, timingSafeEqual} from 'node:crypto';
import {readFileSync, existsSync, statSync} from 'node:fs';
import {spawn} from 'node:child_process';
import {join, extname} from 'node:path';

const D = process.env.ISO;
const PUBLIC = process.env.GENESIS_PUBLIC || '/home/user/genesis-gestao/public';
const SECRET = readFileSync(join(D, 'jwt.secret'), 'utf8').trim();
const ANON = readFileSync(join(D, 'anon.key'), 'utf8').trim();
const PG = ['-X', '-q', '-A', '-t', '-h', '127.0.0.1', '-p', '54329', '-U', 'postgres', '-v', 'ON_ERROR_STOP=1', '-v', 'VERBOSITY=verbose'];
const b64u = b => Buffer.from(b).toString('base64url');

function verify(token) {
  const [h, p, s] = String(token || '').split('.');
  if (!h || !p || !s) return null;
  const header = JSON.parse(Buffer.from(h, 'base64url'));
  if (header.alg !== 'HS256') return null;
  const expected = Buffer.from(b64u(createHmac('sha256', SECRET).update(h + '.' + p).digest()));
  if (expected.length !== Buffer.from(s).length || !timingSafeEqual(expected, Buffer.from(s))) return null;
  const claims = JSON.parse(Buffer.from(p, 'base64url'));
  if (claims.exp && claims.exp * 1000 < Date.now()) return null;
  if (!['anon', 'authenticated', 'service_role'].includes(claims.role)) return null;
  return claims;
}

const psql = sql => new Promise(done => {
  const c = spawn('psql', PG, {stdio: ['pipe', 'pipe', 'pipe']});
  let out = '', err = '';
  c.stdout.on('data', d => out += d); c.stderr.on('data', d => err += d);
  c.on('close', code => done({code, out: out.trim(), err: err.trim()}));
  c.stdin.end(sql);
});
const tag = () => '$g' + Math.random().toString(36).slice(2, 10) + '$';
const lit = v => { const t = tag(); return t + v + t; };
const ident = n => { if (!/^[a-z_][a-z0-9_]*$/.test(n)) throw Error('nome inválido'); return n; };

const sigCache = new Map();
async function signature(fn) {
  if (sigCache.has(fn)) return sigCache.get(fn);
  const r = await psql(`select json_build_object('args',coalesce(json_agg(json_build_object('n',a.n,'t',format_type(a.t,null)) order by a.o),'[]'),'set',bool_or(p.proretset))
    from pg_proc p left join lateral unnest(p.proargnames[1:p.pronargs],p.proargtypes::oid[]) with ordinality a(n,t,o) on true
    where p.pronamespace='public'::regnamespace and p.proname=${lit(fn)} group by p.oid limit 1`);
  const s = r.out ? JSON.parse(r.out) : null;
  sigCache.set(fn, s);
  return s;
}

function sqlArg(value, type) {
  if (value === null || value === undefined) return 'null::' + type;
  if (type === 'jsonb' || type === 'json') return lit(JSON.stringify(value)) + '::' + type;
  if (type.endsWith('[]')) return `(select array_agg(x) from jsonb_array_elements_text(${lit(JSON.stringify(value))}::jsonb) x)::${type}`;
  return lit(String(value)) + '::' + type;
}

async function rpc(req, res, fn, body) {
  const auth = (req.headers.authorization || '').replace(/^Bearer /, '') || req.headers.apikey;
  const claims = verify(auth);
  if (!claims) return send(res, 401, {code: 'PGRST301', message: 'JWT inválido ou vencido'});
  const sig = await signature(ident(fn));
  if (!sig) return send(res, 404, {code: 'PGRST202', message: 'Função não encontrada: ' + fn});
  const args = body ? JSON.parse(body || '{}') : {};
  const call = `public.${fn}(${sig.args.filter(a => a.n && a.n in args).map(a => `${ident(a.n)} => ${sqlArg(args[a.n], a.t)}`).join(', ')})`;
  const select = sig.set ? `select coalesce(jsonb_agg(r),'[]'::jsonb)::text from ${call} r` : `select coalesce(to_jsonb(r)::text,'null') from ${call} r`;
  const sql = `begin;\nset local role ${claims.role};\nselect set_config('request.jwt.claims', ${lit(JSON.stringify(claims))}, true) \\g /dev/null\n${select};\ncommit;\n`;
  const r = await psql(sql);
  if (r.code === 0) { res.writeHead(200, {'Content-Type': 'application/json'}); return res.end(r.out.split('\n').pop() || 'null'); }
  const m = r.err.match(/ERROR:\s+([0-9A-Z]{5}):\s+(.*)/);
  const code = m ? m[1] : 'XX000', message = m ? m[2] : r.err;
  const detail = (r.err.match(/DETAIL:\s+(.*)/) || [])[1] || null;
  const status = code === '42501' ? (claims.role === 'anon' ? 401 : 403) : code === 'P0001' ? 400 : 400;
  send(res, status, {code, message, details: detail, hint: null});
}

function send(res, status, obj) { res.writeHead(status, {'Content-Type': 'application/json'}); res.end(JSON.stringify(obj)); }

function proxyAuth(req, res, body) {
  const path = req.url.replace(/^\/auth\/v1/, '') || '/';
  const headers = {...req.headers, host: '127.0.0.1:9999'};
  delete headers['content-length'];
  const r = http.request({host: '127.0.0.1', port: 9999, method: req.method, path, headers: {...headers, 'content-length': Buffer.byteLength(body)}}, up => {
    res.writeHead(up.statusCode, {...up.headers, 'access-control-allow-origin': '*'}); up.pipe(res);
  });
  r.on('error', e => send(res, 502, {message: e.message}));
  r.end(body);
}

const TYPES = {'.html': 'text/html', '.js': 'application/javascript', '.css': 'text/css', '.svg': 'image/svg+xml', '.png': 'image/png', '.json': 'application/json', '.ico': 'image/x-icon', '.woff2': 'font/woff2'};
function serveStatic(req, res) {
  let path = decodeURIComponent(new URL(req.url, 'http://x').pathname);
  if (path === '/config.js') {
    res.writeHead(200, {'Content-Type': 'application/javascript'});
    return res.end(`window.genesisConfig=Object.freeze({endpoint:'http://127.0.0.1:54321',key:${JSON.stringify(ANON)},ambiente:'isolado'});`);
  }
  let file = join(PUBLIC, path);
  if (existsSync(file) && statSync(file).isDirectory()) file = join(file, 'index.html');
  if (!file.startsWith(PUBLIC) || !existsSync(file)) { res.writeHead(404); return res.end(); }
  res.writeHead(200, {'Content-Type': TYPES[extname(file)] || 'application/octet-stream'});
  res.end(readFileSync(file));
}

http.createServer((req, res) => {
  const cors = {'access-control-allow-origin': '*', 'access-control-allow-headers': '*', 'access-control-allow-methods': 'GET,POST,PUT,PATCH,DELETE,OPTIONS'};
  if (req.method === 'OPTIONS') { res.writeHead(204, cors); return res.end(); }
  let body = '';
  req.on('data', d => body += d);
  req.on('end', async () => {
    try {
      for (const [k, v] of Object.entries(cors)) res.setHeader(k, v);
      if (req.url.startsWith('/auth/v1')) return proxyAuth(req, res, body);
      const m = req.url.match(/^\/rest\/v1\/rpc\/([a-z0-9_]+)/);
      if (m) return await rpc(req, res, m[1], body);
      if (req.url.startsWith('/rest/v1')) return send(res, 404, {code: 'PGRST000', message: 'Somente RPC neste ensaio'});
      serveStatic(req, res);
    } catch (e) { send(res, 500, {message: e.message}); }
  });
}).listen(54321, '127.0.0.1', () => console.log('GATEWAY 54321'));
