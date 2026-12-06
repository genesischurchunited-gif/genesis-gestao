// GC06–GC09 · seletor de ponto do GC (blocos do mapa simulados; sem rede; nenhum dado real).
import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {readFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url);
const {chromium,devices}=require('playwright');
const index=await readFile('public/index.html','utf8');
const csp=index.match(/http-equiv="Content-Security-Policy" content="([^"]+)"/)[1];
const page_=`<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="${csp}"><meta name="referrer" content="no-referrer">
<link rel="stylesheet" href="/app.css"><form class="gn-form" id="f"><input name="lat"><input name="lon"></form>
<script src="/teste-boot.js"></script><script src="/mapa-gc.js"></script><script src="/teste-monta.js"></script>`;
const boot=`window.genesisConfig={};const el=(t,p={},c=[])=>{const x=document.createElement(t);for(const[k,v]of Object.entries(p)){if(k==='class')x.className=v;else if(k==='text')x.textContent=v;else if(k.startsWith('on'))x.addEventListener(k.slice(2),v);else if(v!=null)x.setAttribute(k,String(v))}for(const ch of c)if(ch!=null)x.append(ch instanceof Node?ch:document.createTextNode(String(ch)));return x};window.el=el;`;
const monta=`const f=document.getElementById('f');f.append(window.genesisMapaGC({el,pais:'BR',onPick:(a,b)=>{f.elements.lat.value=a;f.elements.lon.value=b;}}));`;
const server=createServer(async(req,res)=>{
  const path=new URL(req.url,'http://x').pathname;
  if(path==='/teste.html'){res.setHeader('Content-Type','text/html');res.end(page_);return;}
  if(path==='/teste-boot.js'){res.setHeader('Content-Type','application/javascript');res.end(boot);return;}
  if(path==='/teste-monta.js'){res.setHeader('Content-Type','application/javascript');res.end(monta);return;}
  try{const data=await readFile('public'+path);res.setHeader('Content-Type',path.endsWith('.css')?'text/css':'application/javascript');res.end(data);}
  catch{res.writeHead(404);res.end();}
});
await new Promise(r=>server.listen(0,'127.0.0.1',r));
const origin='http://127.0.0.1:'+server.address().port;
const png=Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8DwHwAFBQIAX8jx0gAAAABJRU5ErkJggg==','base64');
const browser=await chromium.launch({executablePath:process.env.GENESIS_TEST_CHROMIUM||undefined});
const failures=[];
for(const device of ['iPhone 13','Desktop Chrome']){
  try{
    const context=await browser.newContext({...devices[device]});
    const page=await context.newPage();
    page.on('pageerror',e=>failures.push(device+': '+e.message));
    const tiles=[],externos=[];let falhar=false;
    await context.route('**/*',async route=>{
      const url=route.request().url();
      if(url.startsWith(origin))return route.continue();
      if(url.startsWith('https://tile.openstreetmap.org/')){tiles.push([url,route.request().headers().referer||'']);
        return falhar?route.abort():route.fulfill({contentType:'image/png',body:png});}
      externos.push(url);return route.abort();
    });
    await page.goto(origin+'/teste.html');
    await page.waitForFunction(()=>document.querySelectorAll('.gn-mapa-blocos img').length>0);
    // Abre numa região pública (país, zoom 4) e só carrega os blocos visíveis.
    const iniciais=tiles.map(t=>t[0]);
    assert.ok(iniciais.length>0&&iniciais.every(u=>/\/4\/\d+\/\d+\.png$/.test(u)),'abre no zoom 4 do país');
    assert.ok(iniciais.length<=12,'sem pré-carga: '+iniciais.length+' blocos');
    // Referer só com a origem (sem caminho) e atribuição visível com link.
    assert.ok(tiles.every(([,r])=>r===''||r===origin+'/'),'referer restrito à origem');
    assert.equal(await page.getAttribute('.gn-mapa-blocos img','referrerpolicy'),'strict-origin');
    assert.match(await page.textContent('.gn-mapa-atribuicao'),/OpenStreetMap/);
    assert.equal(await page.getAttribute('.gn-mapa-atribuicao a','href'),'https://www.openstreetmap.org/copyright');
    assert.ok(await page.$eval('.gn-mapa-atribuicao',x=>parseFloat(getComputedStyle(x).fontSize)>=12));
    // Marcar ponto exige aproximação; nada vai ao formulário antes disso.
    await page.click('text=Usar este ponto');
    assert.match(await page.textContent('.gn-mapa-status'),/Aproxime o mapa/);
    assert.equal(await page.inputValue('[name=lat]'),'');
    for(let i=0;i<11;i++)await page.click('[aria-label=Aproximar]');
    await page.click('text=Usar este ponto');
    const lat=Number(await page.inputValue('[name=lat]')),lon=Number(await page.inputValue('[name=lon]'));
    assert.ok(Math.abs(lat-(-14.2))<0.01&&Math.abs(lon-(-51.9))<0.01,'coordenada do centro: '+lat+','+lon);
    assert.ok(lat>=-90&&lat<=90&&lon>=-180&&lon<=180);
    assert.match(await page.textContent('.gn-mapa-status'),/salve para gravar/);
    // Teclado: setas movem, + e − mudam o zoom; controles com 44 px.
    await page.focus('.gn-mapa-viewport');
    const antes=await page.textContent('.gn-mapa-coord');
    await page.keyboard.press('ArrowRight');await page.keyboard.press('-');
    assert.notEqual(await page.textContent('.gn-mapa-coord'),antes);
    assert.match(await page.textContent('.gn-mapa-coord'),/zoom 14/);
    const alvos=await page.$$eval('.gn-mapa-acoes button',b=>b.map(x=>Math.min(x.getBoundingClientRect().width,x.getBoundingClientRect().height)));
    assert.ok(alvos.every(v=>v>=44),'alvos de 44 px: '+alvos);
    // Nenhuma busca de endereço externa (Nominatim desligado) e nenhum outro host.
    assert.deepEqual(externos,[],'sem chamadas externas além dos blocos');
    assert.ok(!tiles.some(([u])=>u.includes('nominatim')));
    assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth===document.documentElement.clientWidth),true);
    // Falha do provedor: mensagem e preenchimento manual continua.
    falhar=true;
    await page.reload();
    await page.waitForFunction(()=>document.querySelector('.gn-mapa-status')?.textContent.includes('Mapa indisponível'));
    await page.fill('[name=lat]','-12.9');await page.fill('[name=lon]','-38.5');
    assert.equal(await page.inputValue('[name=lat]'),'-12.9');
    await context.close();
    console.log('Mapa do GC · '+device+': região pública, sem pré-carga, referer só da origem, atribuição, zoom mínimo para marcar, teclado, 44 px, sem Nominatim, falha com manual: OK');
  }catch(error){failures.push(device+': '+(error.stack||String(error)));}
}
// Provedor configurável: false desliga o mapa e mantém o cadastro manual.
try{
  const context=await browser.newContext();const page=await context.newPage();
  await context.route('**/teste-boot.js',r=>r.fulfill({contentType:'application/javascript',body:boot.replace('window.genesisConfig={}','window.genesisConfig={mapaBlocos:false}')}));
  await page.goto(origin+'/teste.html');
  await page.waitForSelector('.gn-mapa-gc');
  assert.match(await page.textContent('.gn-mapa-gc'),/Mapa desativado neste ambiente/);
  assert.equal(await page.$('.gn-mapa-blocos img'),null);
  await context.close();
  console.log('Mapa do GC · provedor desligado por configuração mantém o cadastro manual: OK');
}catch(error){failures.push('config: '+(error.stack||String(error)));}
await browser.close();server.close();
if(failures.length){console.error(failures.join('\n'));process.exit(1);}
