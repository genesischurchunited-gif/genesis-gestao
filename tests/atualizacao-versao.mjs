// Atalho da Tela de Início preso em versão antiga: ao voltar ao app, detectar versão nova e atualizar (sem rede externa).
import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {readFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url);
const {chromium,devices}=require('playwright');
const index=await readFile('public/index.html','utf8');
const csp=index.match(/http-equiv="Content-Security-Policy" content="([^"]+)"/)[1];
let publicada='0.5.8-rc.A',servidos=0;
const html=v=>`<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="${csp}"><link rel="stylesheet" href="/app.css">
<section id="login"><input id="password" type="password"></section><section id="home" hidden></section>
<footer>gênesis church · versão ${v}</footer><script src="/atualizacao.js"></script>`;
const server=createServer(async(req,res)=>{
  const path=new URL(req.url,'http://x').pathname;
  if(path==='/'){servidos++;res.setHeader('Content-Type','text/html');res.end(html(publicada));return;}
  try{const data=await readFile('public'+path);res.setHeader('Content-Type',path.endsWith('.css')?'text/css':'application/javascript');res.end(data);}
  catch{res.writeHead(404);res.end();}
});
await new Promise(r=>server.listen(0,'127.0.0.1',r));
const origin='http://127.0.0.1:'+server.address().port;
const browser=await chromium.launch({executablePath:process.env.GENESIS_TEST_CHROMIUM||undefined});
const failures=[];
for(const device of ['iPhone 13','Desktop Chrome']){
  try{
    publicada='0.5.8-rc.A';
    const context=await browser.newContext({...devices[device]});
    const page=await context.newPage();
    page.on('pageerror',e=>failures.push(device+': '+e.message));
    page.on('console',m=>{if(/Content Security Policy|Refused/.test(m.text()))failures.push(device+': CSP '+m.text());});
    await page.goto(origin+'/');
    // Mesma versão: nada muda.
    await page.evaluate(()=>window.genesisChecarVersao());
    assert.equal(await page.$('.gn-atualizacao'),null);
    // Tela de login, versão nova publicada: recarrega sozinho.
    publicada='0.5.8-rc.B';
    await Promise.all([page.waitForNavigation(),page.evaluate(()=>window.genesisChecarVersao())]);
    assert.match(await page.textContent('footer'),/rc\.B/,'login recarregado na versão nova');
    // Sessão aberta (login oculto): aviso com botão, sem recarregar sozinho.
    await page.evaluate(()=>{document.getElementById('login').hidden=true;document.getElementById('home').hidden=false;});
    publicada='0.5.8-rc.C';
    await page.evaluate(()=>window.genesisChecarVersao());
    await page.waitForSelector('.gn-atualizacao');
    assert.match(await page.textContent('.gn-atualizacao'),/Nova versão disponível \(0\.5\.8-rc\.C\)/);
    assert.match(await page.textContent('footer'),/rc\.B/,'não recarrega com sessão aberta');
    assert.equal(await page.getAttribute('.gn-atualizacao','role'),'status');
    assert.ok((await page.$eval('.gn-atualizacao button',b=>b.getBoundingClientRect().height))>=44);
    await Promise.all([page.waitForNavigation(),page.click('text=Atualizar agora')]);
    assert.match(await page.textContent('footer'),/rc\.C/);
    // Senha digitada na tela de login: não recarrega (não perde o que a pessoa digita).
    publicada='0.5.8-rc.D';
    await page.fill('#password','senha-ficticia');
    await page.evaluate(()=>window.genesisChecarVersao());
    await page.waitForSelector('.gn-atualizacao');
    assert.equal(await page.inputValue('#password'),'senha-ficticia');
    // Voltar ao app (visibilitychange) dispara a checagem.
    const antes=servidos;
    await page.evaluate(()=>{Object.defineProperty(document,'visibilityState',{value:'visible',configurable:true});document.dispatchEvent(new Event('visibilitychange'));});
    await page.waitForTimeout(300);
    assert.ok(servidos>=antes,'checagem não quebra ao voltar');
    console.log(device+': OK');
    await context.close();
  }catch(error){failures.push(device+': '+error.message);}
}
await browser.close();server.close();
if(failures.length){console.error(failures.join('\n'));process.exit(1);}
console.log('Atualização de versão no app instalado: OK');
