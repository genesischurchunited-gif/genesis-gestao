<!doctype html>
<html lang="pt-BR">
<head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="robots" content="noindex,nofollow"><meta name="referrer" content="no-referrer">
<meta http-equiv="Content-Security-Policy" content="default-src 'self'; script-src 'self' 'unsafe-inline' https://cdn.jsdelivr.net; style-src 'self' 'unsafe-inline'; connect-src https://parpcubvauslnoxszdis.supabase.co https://viacep.com.br; img-src 'self' data:; object-src 'none'; base-uri 'none'; form-action 'none'">
<title>gênesis church</title>
<style>
:root{color-scheme:light;--bg:#f4f4f4;--fg:#181818;--panel:#fff;--muted:#656565;--line:#d9d9d9;--accent:#E98236}*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--fg);font:16px/1.5 system-ui,sans-serif}main{min-height:100dvh;display:grid;place-items:center;padding:24px}.wrap{width:min(100%,440px)}.brand{font-weight:800;font-size:36px;letter-spacing:-2px;margin:0 0 24px;line-height:1}.brand span{display:block;font-size:16px;letter-spacing:0;font-weight:600}.mark{height:5px;width:40px;background:var(--accent);margin:0 0 16px}.panel{background:var(--panel);border:1px solid var(--line);border-radius:14px;padding:28px}h1{font-size:24px;margin:0 0 8px;letter-spacing:-.6px}p{margin:0 0 16px;color:var(--muted)}label{display:block;font-weight:600;margin:16px 0 6px}input{width:100%;padding:13px;border:1px solid var(--line);border-radius:7px;background:var(--panel);color:var(--fg);font:inherit}button{font:inherit;font-weight:650;border:0;border-radius:7px;background:#161616;color:#fff;padding:13px 17px;cursor:pointer;width:100%;margin-top:14px}button:disabled{opacity:.5;cursor:wait}button.secondary{background:transparent;color:var(--fg);border:1px solid var(--line)}button:focus-visible,input:focus-visible{outline:3px solid var(--accent);outline-offset:2px}.notice{margin:15px 0 0;padding:12px;border-left:4px solid var(--accent);background:var(--bg);overflow-wrap:anywhere}.hidden,[hidden]{display:none!important}footer{font-size:12px;color:var(--muted);margin-top:18px;text-align:center}#secret{font-family:monospace;overflow-wrap:anywhere;user-select:all}#campuses{padding-left:20px}#campuses li{margin:8px 0}#theme{width:auto;padding:7px 12px;margin:0 0 12px;float:right}body.dark{color-scheme:dark;--bg:#141414;--fg:#f5f5f5;--panel:#202020;--muted:#bababa;--line:#484848}body.dark button:not(.secondary){background:#fff;color:#151515}
</style>
<link rel="stylesheet" href="app.css?v=0.5.0-rc.7"><link rel="stylesheet" href="pessoas.css?v=0.5.0-rc.14"><link rel="stylesheet" href="comunicacao.css?v=0.5.0-rc.16"><link rel="stylesheet" href="legacy-kids.css?v=0.5.0-rc.18"></head>
<body><main><div class="wrap">
<button id="theme" class="secondary" type="button">Tema</button><div class="mark"></div><div class="brand">gênesis<span>church</span></div>
<section class="panel">
<div id="login"><h1>Gênesis Gestão · Homologação</h1><p>Use apenas contas e dados de teste.</p><p>Amamos, Acolhemos, Servimos e Influenciamos.</p><form id="loginForm"><label for="email">E-mail</label><input id="email" type="email" autocomplete="username" required><label for="password">Senha</label><input id="password" type="password" autocomplete="current-password" required><button id="togglePassword" class="secondary" type="button" aria-controls="password" aria-pressed="false">Mostrar senha</button><button id="enter" type="submit" disabled>Entrar</button></form><p><a href="/agenda-publica/">Agenda pública</a></p><p style="margin-top:16px"><a href="/recuperar-senha/">Esqueci minha senha</a></p><p style="margin-top:16px;font-size:13px">Acesso de contas habilitadas. <a href="/autocadastro/">Cadastro Único</a></p></div>

<div id="home" hidden><h1 id="welcome">Minha conta</h1><p id="identity"></p><div id="access"></div><ul id="campuses"></ul><div id="dashboardRoot"></div><p style="font-size:13px">Ambiente inicial de homologação. Os demais módulos ainda estão em desenvolvimento.</p></div>
<div id="message" class="notice" role="status" aria-live="polite" hidden></div><button id="logout" class="secondary" hidden>Sair</button>
</section><footer>gênesis church · versão 0.5.0-rc.18 · homologação</footer>
</div></main>
<script src="https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.119.2"></script>
<script src="pessoas.js?v=0.5.0-rc.14"></script><script src="totp.js?v=0.5.0-rc.4"></script><script src="mapa.js?v=0.5.0-rc.9"></script><script src="agenda.js?v=0.5.0-rc.12"></script><script src="gc-painel.js?v=0.5.0-rc.13"></script><script src="comunicacao.js?v=0.5.0-rc.16"></script><script src="app.js?v=0.5.0-rc.18"></script><script>
'use strict';
const $=id=>document.getElementById(id);
const show=(id)=>{for(const name of ['login','home']) $(name).hidden=name!==id; $('logout').hidden=id==='login'};
const msg=(value)=>{$('message').textContent=value||'';$('message').hidden=!value};
const setBusy=(on)=>document.querySelectorAll('form button').forEach(b=>b.disabled=on);
$('theme').onclick=()=>document.body.classList.toggle('dark');
$('togglePassword').onclick=()=>{
  const visible=$('password').type==='password';
  $('password').type=visible?'text':'password';
  $('togglePassword').textContent=visible?'Ocultar senha':'Mostrar senha';
  $('togglePassword').setAttribute('aria-pressed',String(visible));
};
let client=null;
let unmountDashboard;
function clearPrivate(){unmountDashboard?.();unmountDashboard=undefined;document.body.classList.remove('dashboard');$('dashboardRoot').replaceChildren();$('password').value='';$('identity').textContent='';$('campuses').replaceChildren();$('access').textContent=''}
async function proceed(){
const {data:u,error:ue}=await client.auth.getUser();if(ue||!u.user)throw Error('Sessão não validada. Entre novamente.');
clearPrivate();show('home');$('identity').textContent=u.user.email||'Conta autenticada';
const {data:contexto,error}=await client.rpc('contexto_sessao_aplicacao');
if(error||!contexto?.modo||!contexto?.pessoas){$('access').textContent='Não foi possível validar as permissões desta sessão. Saia e entre novamente.';return;}
const {pessoas:c,ficha,campus_mapa:campusMapa,modo:modoSessao}=contexto;
if((c?.campus||[]).some(campus=>campus.ler===true)||ficha?.pessoa===true||campusMapa?.length||modoSessao.alternavel===true){
  c.ficha=ficha;c.campusMapa=campusMapa||[];c.modoSessao=modoSessao;c.alternarModo=alternarModo;$('welcome').textContent=c?.gestao?'Gênesis United':'Minha igreja';
  document.body.classList.add('dashboard');unmountDashboard=window.mountGenesis(client,c,$('dashboardRoot'));return;
}
else if(Array.isArray(c?.campus)&&c.campus.length){$('welcome').textContent='Minha igreja';$('access').textContent='Campus autorizados:'}
else{$('welcome').textContent='Minha conta';$('access').textContent='Conta autenticada. Aguardando vinculação e autorização administrativa.'}
for(const campus of c?.campus||[]){const li=document.createElement('li');li.textContent=campus.nome;$('campuses').append(li)}
}
async function alternarModo(genesiano){
  clearPrivate();
  let falha;
  try{
    const {error}=await client.rpc('alternar_modo_sessao',{op:crypto.randomUUID(),genesiano});
    if(error)falha=new Error(error.message);
    else history.replaceState(null,'',genesiano?'#meu':'#inicio');
  }catch(error){falha=error;}
  await proceed();
  if(falha)throw falha;
}
async function run(action){setBusy(true);msg('');try{await action()}catch(e){msg(e.message||'Não foi possível concluir a operação.')}finally{setBusy(false)}}
$('loginForm').onsubmit=e=>{e.preventDefault();if(!client)return;run(async()=>{const email=$('email').value.trim(),password=$('password').value;$('password').value='';const {error}=await client.auth.signInWithPassword({email,password});if(error)throw Error('Não foi possível entrar. Confira seu e-mail, senha e ativação da conta.');await proceed()})};
$('logout').onclick=()=>run(async()=>{const {error}=await client.auth.signOut({scope:'local'});clearPrivate();show('login');if(error)msg('Sessão local encerrada. Feche esta página.')});
try{client=window.supabase.createClient('https://parpcubvauslnoxszdis.supabase.co',"sb_publishable_mEsVySJOpQZL4g7L7lIZow_s-XefoI7",{auth:{persistSession:false,autoRefreshToken:true,detectSessionInUrl:false}});$('enter').disabled=false}catch(e){msg('Não foi possível carregar o serviço de autenticação. Recarregue a página.')}
</script></body></html>