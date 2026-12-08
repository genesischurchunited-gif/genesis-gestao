// Worship B1 · tela Equipes ministeriais (módulo isolado, RPCs simulados, dados fictícios, sem rede).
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
<script src="/teste-boot.js"></script><script src="/equipes.js"></script><script src="/teste-monta.js"></script>`;
const boot=`const el=(t,p={},c=[])=>{const x=document.createElement(t);for(const[k,v]of Object.entries(p)){if(k==='class')x.className=v;else if(k==='text')x.textContent=v;else if(k.startsWith('on'))x.addEventListener(k.slice(2),v);else if(v!=null)x.setAttribute(k,String(v))}for(const ch of c)if(ch!=null)x.append(ch instanceof Node?ch:document.createTextNode(String(ch)));return x};
const notify=m=>{document.getElementById('aviso').textContent=m||''};
const button=(label,fn,secondary=true)=>el('button',{type:'button',class:secondary?'secondary small':'small',onclick:fn,text:label});
const panel=(label,children=[])=>el('section',{class:'gn-panel'},[el('h2',{text:label}),...children]);
const field=(label,name,type='text',value='',attrs={})=>{const i=el('input',{name,type,value,...attrs});return el('label',{class:'gn-field'},[el('span',{text:label}),i])};
const sel=(label,name,options,value='')=>{const i=el('select',{name},options.map(o=>el('option',{value:o[0],text:o[1]})));i.value=String(value??'');return el('label',{class:'gn-field'},[el('span',{text:label}),i])};
const form=(fields,label,action)=>{const f=el('form',{class:'gn-form'},[...fields,el('button',{type:'submit',class:'small',text:label})]);f.addEventListener('submit',async e=>{e.preventDefault();notify('');try{await action(Object.fromEntries(new FormData(f)))}catch(err){notify(err.message)}});return f};
const moduleTabs=(label,active,items,go)=>el('nav',{class:'gn-module-tabs','aria-label':label},items.map(([id,name])=>{const b=button(name,()=>go(id),active!==id);if(active===id)b.setAttribute('aria-current','page');return b}));
window.chamadas=[];
const perfil=new URLSearchParams(location.search).get('perfil')||'gestor';
const equipe={componente:{nome:'Worship Instrumental fictício'},pode_gerir:perfil==='gestor',
  funcoes:[{funcao_id:'f1',nome:'Teclado fictício'},{funcao_id:'f2',nome:'Violão fictício'}],
  integrantes:[{pessoa_id:'p1',nome:'Integrante fictício com nome bem comprido para testar quebra de linha em telas estreitas',desde:'2026-11-01T12:00:00Z',funcoes:[{funcao_id:'f1',nome:'Teclado fictício'}]},
    {pessoa_id:'p2',nome:'Integrante fictício 2',desde:'2026-11-02T12:00:00Z',funcoes:[]}],
  historico:perfil==='gestor'?[{nome:'Ex-integrante fictício',inicio:'2026-01-01T12:00:00Z',fim:'2026-10-01T12:00:00Z',motivo:'Motivo fictício'}]:[],
  candidatos:perfil==='gestor'?[{pessoa_id:'p3',nome:'Candidato fictício batizado',batismo:true},{pessoa_id:'p4',nome:'Candidato fictício sem batismo',batismo:false}]:[]};
const rpc=async(nome,args)=>{window.chamadas.push([nome,args]);
  if(nome==='ministerio_equipes_contexto')return perfil==='nenhum'?[]:[{componente_id:'c1',nome:'Worship Vocal fictício'},{componente_id:'c2',nome:'Worship Instrumental fictício'}];
  if(nome==='ministerio_equipe')return equipe;
  if(nome==='pessoas_ficticias'){if(perfil==='leitor')throw Error('falha simulada');return ['p2','p3'];}
  if(nome==='servir_requisitos')return {requisitos:[{rotulo:'Batismo em igreja evangélica',estado:'atendido'},{rotulo:'Termo do Genesiano',estado:'pendente'}]};
  return 'ok';};
window.monta=()=>{const alvo=document.getElementById('alvo');return window.genesisEquipes({target:alvo,campus:'b',local:'Campus fictício',state:window.estado||(window.estado={componente:'c2'}),
  isCurrent:()=>true,ui:{el,button,panel,field,sel,form,moduleTabs},service:{rpc,notify,op:()=>'op-'+window.chamadas.length,reload:()=>window.monta()}})};`;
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
    const context=await browser.newContext(opts);
    const page=await context.newPage();
    page.on('pageerror',e=>failures.push(nome+': '+e.message));
    const externos=[];
    await context.route('**/*',route=>route.request().url().startsWith(origin)?route.continue():(externos.push(route.request().url()),route.abort()));
    await page.goto(origin+'/teste.html');
    await page.waitForSelector('.gn-equipe-lista');
    const texto=await page.textContent('#alvo');
    // Abas por ministério; integrantes, funções e alerta de quem ainda não pode ser escalado.
    assert.equal(await page.getAttribute('.gn-module-tabs [aria-current=page]','aria-current'),'page');
    assert.match(texto,/Teclado fictício/);
    assert.match(texto,/Sem função atribuída: ainda não pode ser escalado/);
    assert.match(texto,/habilidade declarada não basta/);
    // Candidatos: só batizados no seletor; aviso de quem não pode por falta de batismo.
    const opcoes=await page.$$eval('select[name=pessoa] option',o=>o.map(x=>x.textContent));
    assert.deepEqual(opcoes,['Selecione','Candidato fictício batizado · TESTE/FICTÍCIO']);
    // Selo TESTE/FICTÍCIO pelo ID do registro estruturado (p2), não pelo nome; p1 sem selo.
    assert.equal(await page.$$eval('.gn-equipe-item',x=>x.map(i=>!!i.querySelector('.gn-selo-ficticio')).join()),'false,true');
    assert.equal(await page.getAttribute('.gn-equipe-item:nth-child(2)','data-ficticio'),'1');
    assert.ok(await page.evaluate(()=>window.chamadas.some(c=>c[0]==='pessoas_ficticias'&&c[1].campus==='b')));
    assert.match(texto,/1 Genesiano sem batismo reconhecido não pode receber vínculo/);
    // DIR-ARQ-NAVEGACAO-EQUIPES §1: atalho "Adicionar integrante" no topo leva ao mesmo formulário de vínculo.
    await page.click('.gn-actions button:text-is("Adicionar integrante")');
    assert.ok(await page.evaluate(()=>document.querySelector('.gn-equipe-adicionar').contains(document.activeElement)),'foco no formulário');
    // Vincular sem as confirmações: bloqueado na tela, sem chamada ao servidor.
    await page.selectOption('select[name=pessoa]','p3');
    await page.click('form button[type=submit]:text-is("Adicionar integrante")');
    assert.match(await page.textContent('#aviso'),/alinhamento pastoral e a concordância/);
    assert.ok(!(await page.evaluate(()=>window.chamadas.some(c=>c[0]==='ministerio_vinculo_definir'))));
    await page.check('input[name=alinhamento]');await page.check('input[name=concordancia]');
    await page.click('form button[type=submit]:text-is("Adicionar integrante")');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='ministerio_vinculo_definir'));
    const v=await page.evaluate(()=>window.chamadas.find(c=>c[0]==='ministerio_vinculo_definir')[1]);
    assert.equal(v.pessoa,'p3');assert.equal(v.ativo,true);assert.equal(v.concordancia,true);assert.equal(v.alinhamento,true);assert.equal(v.componente,'c2');
    // Atribuir só função ainda não atribuída; retirar; requisitos; encerramento com motivo.
    await page.click('.gn-equipe-item:first-child >> text=Atribuir função');
    assert.deepEqual(await page.$$eval('.gn-equipe-item:first-child select[name=funcao] option',o=>o.map(x=>x.textContent)),['Selecione','Violão fictício']);
    await page.click('.gn-equipe-item:first-child >> text=Ver requisitos');
    assert.match(await page.textContent('.gn-equipe-item:first-child .gn-equipe-req'),/Termo do Genesiano: pendente/);
    await page.click('.gn-equipe-item:first-child >> text=Encerrar vínculo');
    assert.equal(await page.getAttribute('.gn-equipe-item:first-child input[name=motivo]','required'),'');
    await page.click('.gn-equipe-funcoes >> text=Retirar');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='ministerio_funcao_atribuir'&&c[1].ativo===false));
    assert.match(await page.textContent('#alvo'),/Histórico de vínculos encerrados[\s\S]*Ex-integrante fictício/);
    // Layout: sem rolagem horizontal; controles com 44 px.
    assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),'sem overflow');
    const pequenos=await page.$$eval('#alvo button, #alvo select, .gn-equipe-check',x=>x.filter(b=>b.offsetParent&&b.getBoundingClientRect().height<44).map(b=>b.textContent));
    assert.deepEqual(pequenos,[],'alvos >= 44 px');
    // Liderança que só consulta: sem ações de gestão.
    await page.goto(origin+'/teste.html?perfil=leitor');
    await page.waitForSelector('.gn-equipe-lista');
    assert.equal(await page.$$eval('#alvo button',b=>b.filter(x=>/Adicionar|Vincular|Atribuir|Encerrar|Retirar|requisitos/.test(x.textContent)).length),0);
    assert.match(await page.textContent('#alvo'),/Consulta da equipe/);
    assert.equal(await page.$$eval('.gn-selo-ficticio',x=>x.length),0,'falha da marca não quebra a tela');
    // Sem liderança vigente.
    await page.goto(origin+'/teste.html?perfil=nenhum');
    assert.match(await page.textContent('#alvo'),/Nenhuma liderança ministerial vigente/);
    assert.deepEqual(externos,[],'sem chamadas externas');
    console.log(nome+': OK');
    await context.close();
  }catch(error){failures.push(nome+': '+error.message);}
}
await browser.close();server.close();
if(failures.length){console.error(failures.join('\n'));process.exit(1);}
console.log('Equipes ministeriais · Worship B1: OK');
