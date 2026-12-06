// GC11–GC17 · organograma de GC (módulo isolado, dados fictícios, sem rede).
import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {readFile} from 'node:fs/promises';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url);
const {chromium,devices}=require('playwright');
const index=await readFile('public/index.html','utf8');
const csp=index.match(/http-equiv="Content-Security-Policy" content="([^"]+)"/)[1];
const page_=`<!doctype html><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="${csp}">
<link rel="stylesheet" href="/app.css"><main class="gn-content" id="alvo"></main>
<script src="/teste-boot.js"></script><script src="/gc-organograma.js"></script><script src="/teste-monta.js"></script>`;
const boot=`const el=(t,p={},c=[])=>{const x=document.createElement(t);for(const[k,v]of Object.entries(p)){if(k==='class')x.className=v;else if(k==='text')x.textContent=v;else if(k.startsWith('on'))x.addEventListener(k.slice(2),v);else if(v!=null)x.setAttribute(k,String(v))}for(const ch of c)if(ch!=null)x.append(ch instanceof Node?ch:document.createTextNode(String(ch)));return x};window.el=el;window.abertos=[];
window.dadosOrg={admin:true,
 supervisoes:[
  {id:'s1',nome:'Supervisão fictícia Norte',pastor:'Pastor fictício A',supervisor:'Pastor fictício A',pastor_id:'pA',supervisor_id:'pA'},
  {id:'s2',nome:'Supervisão fictícia Sul',pastor:'Pastor fictício A',supervisor:'Supervisor fictício B',pastor_id:'pA',supervisor_id:'pB'},
  {id:'s3',nome:'Supervisão fictícia Leste',pastor:'Pastor fictício A',supervisor:'Supervisor fictício C',pastor_id:'pX',supervisor_id:'pC'}],
 coordenacoes:[
  {id:'c1',nome:'Coordenação fictícia 1',supervisao:'s1',coordenador:'Coord. fictício 1'},
  {id:'c2',nome:'Coordenação fictícia 2',supervisao:'s1',coordenador:'Coord. fictício 2'},
  {id:'c3',nome:'Coordenação fictícia 3',supervisao:'s2',coordenador:'Coord. fictício 3'},
  {id:'c9',nome:'Coordenação fictícia sem supervisão',supervisao:'s-encerrada',coordenador:'Coord. fictício 9'}],
 grupos:[
  {id:'g1',nome:'GC fictício Horizonte',ativo:true,coordenacao:'c1',endereco_autorizado:true,lideres:[{id:'l1',nome:'Líder fictício 1'},{id:'l2',nome:'Líder fictício 2'}]},
  {id:'g2',nome:'GC fictício Caminho',ativo:true,coordenacao:'c1',lideres:[]},
  {id:'g3',nome:'GC fictício Esperança',ativo:false,coordenacao:'c3',lideres:[{id:'l3',nome:'Líder fictício 3'}]},
  {id:'g4',nome:'GC fictício órfão',ativo:true,coordenacao:null,lideres:[]}]};`;
const monta=`const p=new URLSearchParams(location.search);const d=p.get('vazio')?{admin:p.get('vazio')==='admin',supervisoes:[],coordenacoes:[],grupos:[]}:window.dadosOrg;
document.getElementById('alvo').append(window.genesisOrganogramaGC({el,data:d,abrirGrupo:id=>window.abertos.push(id)}));`;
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
const browser=await chromium.launch({executablePath:process.env.GENESIS_TEST_CHROMIUM||undefined});
const failures=[];
const cenarios=[['iPhone 13',{...devices['iPhone 13']}],['320 px',{viewport:{width:320,height:640}}],['390 px',{viewport:{width:390,height:844}}],['1440 px',{viewport:{width:1440,height:900}}]];
for(const [nome,opts] of cenarios){
  try{
    const context=await browser.newContext(opts);
    const page=await context.newPage();
    page.on('pageerror',e=>failures.push(nome+': '+e.message));
    const externos=[];
    await context.route('**/*',route=>route.request().url().startsWith(origin)?route.continue():(externos.push(route.request().url()),route.abort()));
    await page.goto(origin+'/teste.html');
    await page.waitForSelector('.gn-ogc-arvore');
    const estreito=(opts.viewport?.width||390)<=700;
    // GC12: raízes pelo ID pastoral (mesmo nome com IDs distintos = duas raízes; mesmo ID = uma raiz).
    const raizes=await page.$$eval('.gn-ogc-arvore > .gn-ogc-raiz > .gn-ogc-card strong',x=>x.map(n=>n.textContent));
    assert.deepEqual(raizes,['Pastor fictício A','Pastor fictício A'],'duas atribuições pastorais distintas');
    const supsA=await page.$$eval('.gn-ogc-arvore > .gn-ogc-raiz:first-child > .gn-ogc-filhos > .gn-ogc-no > .gn-ogc-card strong',x=>x.map(n=>n.textContent));
    assert.deepEqual(supsA,['Supervisão fictícia Norte','Supervisão fictícia Sul'],'supervisões irmãs sob a mesma raiz');
    // GC13: GC10 com dois papéis e uma ficha; nenhum cartão de pessoa extra.
    assert.match(await page.textContent('.gn-ogc-arvore'),/Mesma ficha do Pastor responsável/);
    assert.equal(await page.$$eval('.gn-ogc-card',x=>x.filter(c=>c.textContent.includes('Supervisão fictícia Norte')).length),1);
    // GC16: entidade sem pai fica fora da árvore, sem pai inventado.
    const arvore=await page.textContent('.gn-ogc-arvore');
    assert.ok(!arvore.includes('GC fictício órfão')&&!arvore.includes('sem supervisão'),'órfãos fora da árvore');
    const sem=await page.textContent('.gn-ogc-sem');
    assert.match(sem,/GC fictício órfão[\s\S]*Sem coordenação atribuída/);
    assert.match(sem,/Coordenação fictícia sem supervisão[\s\S]*Sem supervisão vigente/);
    // GC14: sem endereço, participantes ou parecer; liderança mostrada só como veio do servidor.
    const tudo=await page.textContent('.gn-ogc');
    assert.ok(!/endere|Rua|participante|parecer/i.test(tudo.replace('Itens cadastrados sem vínculo com o nível superior. Não há pai presumido.','')),'sem dado privado');
    assert.match(tudo,/Líder fictício 1, Líder fictício 2/);
    assert.match(tudo,/Sem liderança cadastrada/);
    assert.match(tudo,/Inativo/);
    // GC15: vista padrão (lista no celular, diagrama no desktop), sem rolagem horizontal da página, alvos de 44 px.
    assert.equal(await page.getAttribute('.gn-ogc-acoes [aria-pressed]','aria-pressed'),String(estreito),'vista inicial');
    assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),'sem overflow de página');
    const pequenos=await page.$$eval('.gn-ogc button',x=>x.filter(b=>b.offsetParent&&b.getBoundingClientRect().height<44).map(b=>b.textContent));
    assert.deepEqual(pequenos,[],'controles >= 44 px');
    // Diagrama: irmãos no mesmo nível (mesmo topo) e rolagem só dentro do painel.
    if(estreito)await page.click('text=Vista em diagrama');
    const topos=await page.$$eval('.gn-ogc-arvore > .gn-ogc-raiz:first-child > .gn-ogc-filhos > .gn-ogc-no > .gn-ogc-card',x=>x.map(c=>Math.round(c.getBoundingClientRect().top)));
    assert.equal(new Set(topos).size,1,'irmãos no mesmo nível');
    assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),'diagrama não estoura a página');
    assert.equal(await page.getAttribute('.gn-ogc-viewport','role'),'region');
    // Recolher/expandir: aria-expanded, teclado e botões globais.
    const sup='.gn-ogc-arvore > .gn-ogc-raiz:first-child > .gn-ogc-filhos > .gn-ogc-no:first-child > .gn-ogc-card';
    assert.equal(await page.getAttribute(sup,'aria-expanded'),'true');
    await page.focus(sup);await page.keyboard.press('Enter');
    assert.equal(await page.getAttribute(sup,'aria-expanded'),'false');
    assert.match(await page.textContent('.gn-ogc-detalhe'),/Pastor fictício A → Supervisão fictícia Norte/,'caminho hierárquico');
    assert.match(await page.textContent('.gn-ogc-detalhe'),/papéis distintos sobre um único cadastro/);
    await page.click('text=Expandir tudo');
    assert.equal(await page.$$eval('.gn-ogc-card[aria-controls]',x=>x.every(b=>b.getAttribute('aria-expanded')==='true')),true);
    await page.click('text=Recolher ramos');
    assert.equal(await page.$$eval('.gn-ogc-card[aria-controls]',x=>x.every(b=>b.getAttribute('aria-expanded')==='false')),true);
    // GC17: detalhe do GC abre a área existente pelo ID.
    await page.click('text=Expandir tudo');
    await page.click('.gn-ogc-arvore .gn-ogc-card:has-text("GC fictício Horizonte")');
    await page.click('text=Abrir no Painel de GCs');
    assert.deepEqual(await page.evaluate(()=>window.abertos),['g1']);
    assert.deepEqual(externos,[],'sem chamadas externas');
    // Estados vazios.
    await page.goto(origin+'/teste.html?vazio=admin');
    assert.match(await page.textContent('.gn-ogc-vazio'),/Nenhuma estrutura de GC cadastrada/);
    await page.goto(origin+'/teste.html?vazio=restrito');
    assert.match(await page.textContent('.gn-ogc-vazio'),/Nenhuma estrutura de GC autorizada/);
    console.log(nome+': OK');
    await context.close();
  }catch(error){failures.push(nome+': '+error.message);}
}
await browser.close();server.close();
if(failures.length){console.error(failures.join('\n'));process.exit(1);}
console.log('Organograma de GC · GC11–GC17: OK');
