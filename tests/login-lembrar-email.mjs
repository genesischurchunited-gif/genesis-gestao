// ML05/ML06 · "Lembrar meu e-mail neste dispositivo" (iPhone 13 emulado e desktop). API simulada, credenciais fictícias, sem rede.
// Execução: node tests/login-lembrar-email.mjs
import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {readFile} from 'node:fs/promises';
import {extname} from 'node:path';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url);
const {chromium,devices}=require('playwright');
const server=createServer(async(req,res)=>{
  const path=new URL(req.url,'http://x').pathname;
  if(path==='/config.js'){res.setHeader('Content-Type','application/javascript');res.end("window.genesisConfig=Object.freeze({endpoint:'https://teste.invalid',key:'sb_publishable_teste',ambiente:'teste'});");return;}
  try{const data=await readFile('public'+(path.endsWith('/')?path+'index.html':path));
    res.setHeader('Content-Type',{'.js':'application/javascript','.css':'text/css','.html':'text/html'}[extname(path)]||'text/html');res.end(data);}
  catch{res.writeHead(404);res.end();}
});
await new Promise(r=>server.listen(0,'127.0.0.1',r));
const origin='http://127.0.0.1:'+server.address().port;
// Senha correta fictícia: "senha-ficticia". Contexto sem acesso (conta autenticada aguardando vínculo) basta para o fluxo de login.
const fake=`window.signins=0;window.supabase={createClient(){return {rpc:async()=>({data:{modo:{},pessoas:{campus:[]}}}),
  auth:{signInWithPassword:async({password})=>{signins++;return password==='senha-ficticia'?{data:{session:true}}:{error:{message:'x'}}},
  getUser:async()=>({data:{user:{email:'teste@example.invalid'}}}),onAuthStateChange(){},signOut:async()=>({})}};}};`;
const browser=await chromium.launch();
const failures=[];
const storageDump=page=>page.evaluate(()=>JSON.stringify({...localStorage})+JSON.stringify({...sessionStorage})+document.cookie);
async function scenario(label,options){
  const context=await browser.newContext(options);
  const page=await context.newPage();
  page.on('pageerror',e=>failures.push(label+': '+e.message));
  await page.route('**/vendor/supabase-js-*',r=>r.fulfill({contentType:'application/javascript',body:fake}));
  const tap=sel=>options.hasTouch?page.tap(sel):page.click(sel);
  await page.goto(origin+'/');
  await page.waitForSelector('#enter:not([disabled])');
  // Novo dispositivo: opção desmarcada e campo vazio.
  assert.equal(await page.isChecked('#rememberEmail'),false,'desmarcada por padrão');
  assert.equal(await page.inputValue('#email'),'');
  assert.equal(await page.getAttribute('#email','autocomplete'),'username');
  assert.equal(await page.getAttribute('#password','autocomplete'),'current-password');
  assert.equal(await page.$eval('#loginForm',f=>f.tagName),'FORM');
  const box=await page.$eval('.gl-remember',x=>{const r=x.getBoundingClientRect();return r.height;});
  assert.ok(box>=44,'linha da opção com alvo ≥44 px');
  // Login sem consentimento: nada é guardado.
  await page.fill('#email','pessoa@example.invalid');await page.fill('#password','senha-ficticia');
  await tap('#enter');
  await page.waitForSelector('#home:not([hidden])');
  assert.equal(await storageDump(page),'{}{}','sem consentimento nada é guardado');
  await page.click('#logout');await page.waitForSelector('#login:not([hidden])');
  // Consentimento + falha de login: nada é guardado.
  await page.fill('#email','pessoa@example.invalid');await tap('#rememberEmail');
  assert.equal(await page.isChecked('#rememberEmail'),true);
  await tap('#password');await page.keyboard.type('senha-errada');
  // ML06 · olho duas vezes preserva valor e foco.
  await tap('#togglePassword');await tap('#togglePassword');
  assert.equal(await page.inputValue('#password'),'senha-errada');
  if(options.hasTouch)assert.equal(await page.evaluate(()=>document.activeElement.id),'password','foco preservado');
  await tap('#enter');
  await page.waitForSelector('#message:not([hidden])');
  assert.equal(await storageDump(page),'{}{}','falha de login não guarda o e-mail');
  // Consentimento + sucesso: somente o e-mail é guardado.
  await page.fill('#password','senha-ficticia');await tap('#enter');
  await page.waitForSelector('#home:not([hidden])');
  const saved=await storageDump(page);
  assert.equal(saved,'{"genesis.login.email":"pessoa@example.invalid"}{}','somente o e-mail');
  assert.ok(!saved.includes('senha'),'nenhuma senha local');
  // Novo acesso: e-mail preenchido e opção marcada; senha vazia (a sessão não persiste).
  await page.reload();await page.waitForSelector('#enter:not([disabled])');
  assert.equal(await page.inputValue('#email'),'pessoa@example.invalid');
  assert.equal(await page.isChecked('#rememberEmail'),true);
  assert.equal(await page.inputValue('#password'),'');
  assert.equal(await page.isVisible('#login'),true,'sessão não mudou: login exigido');
  // Desmarcar remove imediatamente.
  await tap('#rememberEmail');
  assert.equal(await storageDump(page),'{}{}','desmarcar remove o valor local');
  await page.reload();await page.waitForSelector('#enter:not([disabled])');
  assert.equal(await page.inputValue('#email'),'');
  assert.equal(await page.isChecked('#rememberEmail'),false);
  // Recuperação, cadastro e Agenda Pública preservados.
  for(const href of ['/recuperar-senha/','/autocadastro/','/agenda-publica/'])assert.equal(await page.locator(`#login a[href="${href}"]`).count(),1,href);
  assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth===document.documentElement.clientWidth),true);
  await context.close();
  console.log(label+' · lembrar e-mail (consentimento, falha, sucesso, desmarcar), olho duas vezes, links: OK');
}
try{
  await scenario('iPhone 13 emulado',{...devices['iPhone 13']});
  await scenario('Desktop 1440',{viewport:{width:1440,height:900}});
}catch(error){failures.push(error.stack||String(error));}
await browser.close();server.close();
if(failures.length){console.error(failures.join('\n'));process.exit(1);}
