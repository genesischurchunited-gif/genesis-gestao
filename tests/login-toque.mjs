// A15-C01-R007 · Olho da senha por toque (emulação de iPhone no Chromium; o Safari iOS real exige aparelho físico).
// Execução: node tests/login-toque.mjs  (sem rede; API simulada; nenhum dado real).
import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {readFile} from 'node:fs/promises';
import {extname} from 'node:path';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url);
const {chromium,devices}=require('playwright');
const server=createServer(async(req,res)=>{
  const path=new URL(req.url,'http://x').pathname;
  // CDX-02: config.js recusa endereços desconhecidos (127.0.0.1). Os testes de interface usam uma configuração fictícia, sem banco real;
  // a seleção de ambientes é verificada em tests/config-ambientes.mjs.
  if(path==='/config.js'){res.setHeader('Content-Type','application/javascript');res.end("window.genesisConfig=Object.freeze({endpoint:'https://teste.invalid',key:'sb_publishable_teste',ambiente:'teste'});");return;}
  try{const data=await readFile('public'+(path.endsWith('/')?path+'index.html':path));
    res.setHeader('Content-Type',{'.js':'application/javascript','.css':'text/css','.html':'text/html'}[extname(path)]||'text/html');res.end(data);}
  catch{res.writeHead(404);res.end();}
});
await new Promise(r=>server.listen(0,'127.0.0.1',r));
const origin='http://127.0.0.1:'+server.address().port;
const fake=`window.signins=0;window.supabase={createClient(){return {rpc:async()=>({data:null}),
  auth:{signInWithPassword:async()=>{signins++;return {error:{message:'x'}}},getUser:async()=>({data:{}}),onAuthStateChange(){},signOut:async()=>({})}};}};`;
const browser=await chromium.launch();
const failures=[];
try{
  const context=await browser.newContext({...devices['iPhone 13']});
  const page=await context.newPage();
  page.on('pageerror',e=>failures.push(e.message));
  await page.route('**/vendor/supabase-js-*',r=>r.fulfill({contentType:'application/javascript',body:fake}));
  await page.goto(origin+'/');
  await page.waitForSelector('#enter:not([disabled])');
  await page.tap('#password');
  await page.keyboard.type('senha-ficticia');
  await page.tap('#togglePassword');
  assert.equal(await page.inputValue('#password'),'senha-ficticia','toque não limpa a senha');
  assert.equal(await page.getAttribute('#password','type'),'text');
  assert.equal(await page.getAttribute('#togglePassword','aria-pressed'),'true');
  assert.notEqual(await page.$eval('#togglePassword .gl-slash',x=>getComputedStyle(x).display),'none','traço visível');
  assert.equal(await page.evaluate(()=>document.activeElement.id),'password','foco permanece no campo');
  await page.tap('#togglePassword');
  assert.equal(await page.getAttribute('#password','type'),'password');
  assert.equal(await page.$eval('#togglePassword .gl-slash',x=>getComputedStyle(x).display),'none');
  assert.equal(await page.evaluate(()=>signins),0,'toque não envia o formulário');
  assert.equal(await page.$eval('#password',x=>parseFloat(getComputedStyle(x).fontSize)),16,'16 px evita o zoom do iPhone');
  const box=await page.$eval('#togglePassword',x=>{const r=x.getBoundingClientRect();return [r.width,r.height];});
  assert.ok(box[0]>=44&&box[1]>=44,'área de toque mínima de 44 px');
  assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth===document.documentElement.clientWidth),true);
  console.log('Login · olho por toque (iPhone 13 emulado), traço, foco, sem envio, sem limpar, 16 px e 44 px: OK');
}catch(error){failures.push(error.stack||String(error));}
await browser.close();server.close();
if(failures.length){console.error(failures.join('\n'));process.exit(1);}
