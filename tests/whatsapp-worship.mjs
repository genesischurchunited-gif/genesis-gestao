// Worship B6 · extrato para WhatsApp da escala e do repertório (módulo isolado, dados fictícios, sem rede).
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
<link rel="stylesheet" href="/app.css"><link rel="stylesheet" href="/connect.css"><main class="gn-content" id="alvo"></main><p id="aviso" role="status"></p>
<script src="/teste-boot.js"></script><script src="/whatsapp.js"></script><script src="/teste-monta.js"></script>`;
const boot=`const el=(t,p={},c=[])=>{const x=document.createElement(t);for(const[k,v]of Object.entries(p)){if(k==='class')x.className=v;else if(k==='text')x.textContent=v;else if(k.startsWith('on'))x.addEventListener(k.slice(2),v);else if(v!=null)x.setAttribute(k,String(v))}for(const ch of c)if(ch!=null)x.append(ch instanceof Node?ch:document.createTextNode(String(ch)));return x};
const notify=m=>{document.getElementById('aviso').textContent=m||''};
const button=(label,fn,secondary=true)=>el('button',{type:'button',class:secondary?'secondary small':'small',onclick:fn,text:label});
const panel=(label,children=[])=>el('section',{class:'gn-panel'},[el('h2',{text:label}),...children]);
const field=(label,name,type='text',value='',attrs={})=>{const i=el('input',{name,type,value,...attrs});return el('label',{class:'gn-field'},[el('span',{text:label}),i])};
const sel=(label,name,options,value='')=>{const i=el('select',{name},options.map(o=>el('option',{value:o[0],text:o[1]})));i.value=String(value??'');return el('label',{class:'gn-field'},[el('span',{text:label}),i])};
const form=(fields,label,action)=>{const f=el('form',{class:'gn-form'},[...fields,el('button',{type:'submit',class:'small',text:label})]);f.addEventListener('submit',async e=>{e.preventDefault();notify('');try{await action(Object.fromEntries(new FormData(f)))}catch(err){notify(err.message)}});return f};
const moduleTabs=(label,active,items,go)=>el('nav',{class:'gn-module-tabs','aria-label':label},items.map(([id,name])=>{const b=button(name,()=>go(id),active!==id);if(active===id)b.setAttribute('aria-current','page');return b}));
window.chamadas=[];
const q=new URLSearchParams(location.search);
const amanha=new Date(Date.now()+864e5).toISOString().slice(0,10);
const culto={id:'o1',dia:amanha,titulo:'Culto fictício de domingo',inicio_local:amanha+'T19:00:00',fim_local:amanha+'T21:00:00'};
const ministerio={componente_id:'cV',nome:'Worship Vocal fictício',estado:q.get('estado')||'publicada',pode_editar:true,
  vagas:[{funcao:'Voz fictícia',vagas:3,preenchidas:2},{funcao:'Backing fictício',vagas:1,preenchidas:0}],
  designacoes:[{nome:'Integrante fictícia A',funcao:'Voz fictícia',publicada:true,resposta:'confirmada'},{nome:'Integrante fictício B',funcao:'Voz fictícia',publicada:true,resposta:null},
    {nome:'Rascunho fictício',funcao:'Voz fictícia',publicada:false},{nome:'Recusou fictício',funcao:'Condutor do Culto',publicada:true,resposta:'recusada'},
    {nome:'Condutor fictício',funcao:'Condutor do Culto',publicada:true,resposta:'confirmada'}]};
const repertorio={ocorrencia:culto,homologada:{versao:2,itens:[{tipo:'musica',nome:'Música fictícia A',interprete:'Intérprete fictício',tom:'E',link:'https://example.invalid/a'},
  {tipo:'medley',itens:[{nome:'Música fictícia B',tom_original:'D'},{nome:'Música fictícia C',tom:'C',link:'javascript:alert(1)'},{nome:'Música fictícia B',tom_original:'D'}]}]}};
window.monta=()=>{const alvo=document.getElementById('alvo');const ui={el,button,panel,field,sel,form,moduleTabs};
  if(q.get('modo')==='repertorio')return alvo.replaceChildren(window.genesisWhatsapp.repertorio({ui,notify,repertorio,campus:'Campus fictício'}));
  alvo.replaceChildren(window.genesisWhatsapp.escala({ui,notify,ministerio,culto,campus:'Campus fictício'}));};`;
const monta=`window.monta();`;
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
    const context=await browser.newContext({...opts,permissions:['clipboard-read','clipboard-write']});
    const page=await context.newPage();
    page.on('pageerror',e=>failures.push(nome+': '+e.message));
    const externos=[];
    await context.route('**/*',route=>route.request().url().startsWith(origin)?route.continue():(externos.push(route.request().url()),route.abort()));
    const layout=async rotulo=>{
      assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),'sem overflow '+rotulo);
      const pequenos=await page.$$eval('#alvo button, #alvo select, #alvo a',x=>x.filter(b=>b.offsetParent&&b.getBoundingClientRect().height<44).map(b=>b.textContent));
      assert.deepEqual(pequenos,[],'alvos >= 44 px '+rotulo);
    };
    await page.goto(origin+'/teste.html');
    await page.waitForSelector('.gn-whatsapp-texto');
    const texto=()=>page.inputValue('.gn-whatsapp-texto');
    let t=await texto();
    // Cabeçalho, congregação, ministério, culto, data e hora, funções agrupadas, situação e link autenticado.
    assert.match(t,/^\*GÊNESIS \| WORSHIP VOCAL FICTÍCIO\*\nCampus fictício\n\n\*ESCALA DEFINITIVA\*\n\*Culto fictício de domingo\*\n.+ · 19:00–21:00/);
    assert.match(t,/Voz fictícia: Integrante fictícia A\nVoz fictícia: Integrante fictício B\nCondutor do Culto: Condutor fictício/);
    assert.ok(!t.includes('Rascunho fictício')&&!t.includes('Recusou fictício'),'sem rascunho nem recusa');
    assert.ok(!t.includes('EM ABERTO'),'quantitativo de referência não gera vaga');
    assert.ok(t.endsWith('\n'+origin+'/#minhaescala'),'link autenticado');
    // EM ABERTO só quando o líder marca; situação escolhida pelo líder.
    await page.check('.gn-whatsapp-form input[value="Backing fictício"]');
    await page.selectOption('select[name=situacao]','Parcial');
    t=await texto();
    assert.match(t,/\*ESCALA PARCIAL\*/);assert.match(t,/Backing fictício: \*EM ABERTO\*/);assert.match(t,/Há funções em aberto/);
    // WhatsApp com texto preenchido, sem API; cópia do texto.
    const href=await page.getAttribute('.gn-whatsapp-abrir','href');
    assert.ok(href.startsWith('https://wa.me/?text='));assert.equal(decodeURIComponent(href.slice('https://wa.me/?text='.length)),t);
    assert.equal(await page.getAttribute('.gn-whatsapp-abrir','target'),'_blank');
    await page.click('text=Copiar texto');
    await page.waitForFunction(()=>document.getElementById('aviso').textContent.length>0);
    await layout('escala');
    await page.goto(origin+'/teste.html?estado=publicada_com_alteracoes');
    await page.waitForSelector('.gn-whatsapp-texto');
    assert.match(await texto(),/\*ESCALA ATUALIZADA\*/);
    // Repertório: sequência, medley com ordem interna e repetição, intérprete, tom e só links seguros.
    await page.goto(origin+'/teste.html?modo=repertorio');
    await page.waitForSelector('.gn-whatsapp-texto');
    t=await texto();
    assert.match(t,/\*REPERTÓRIO · VERSÃO 2 HOMOLOGADA\*/);
    assert.match(t,/1\. Música fictícia A — Intérprete fictício · Tom E\n   https:\/\/example\.invalid\/a\n2\. \*Medley\*\n   2\.1 Música fictícia B · Tom D\n   2\.2 Música fictícia C · Tom C\n   2\.3 Música fictícia B · Tom D/);
    assert.ok(!t.includes('javascript:'),'sem link inseguro');
    await layout('repertório');
    assert.deepEqual(externos,[],'sem chamadas externas');
    console.log(nome+': OK');
    await context.close();
  }catch(error){failures.push(nome+': '+error.message);}
}
await browser.close();server.close();
if(failures.length){console.error(failures.join('\n'));process.exit(1);}
console.log('Extrato para WhatsApp · Worship B6: OK');
