// Worship B5a · Repertório do culto e catálogo musical (módulo isolado, RPCs simulados, dados fictícios, sem rede).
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
<script src="/teste-boot.js"></script><script src="/repertorio.js"></script><script src="/teste-monta.js"></script>`;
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
const perfil=q.get('perfil')||'lider';
const amanha=new Date(Date.now()+864e5).toISOString().slice(0,10);
const futuro=new Date(Date.now()+20*3600e3).toISOString();
const agenda={ocorrencias:[{id:'o1',titulo:'Culto fictício de domingo',estado:'confirmada',inicio_local:amanha+'T19:00:00',fim_local:amanha+'T21:00:00',inicio_utc:futuro},
  {id:'o2',titulo:'Culto fictício cancelado',estado:'cancelada',inicio_local:amanha+'T08:00:00',inicio_utc:futuro}]};
const mus=(id,nome,extra={})=>({musica_id:id,nome,interprete:'Intérprete fictício',link:'https://example.invalid/'+id,tom_original:'D',ativa:true,...extra});
const catalogo={pode_gerir:perfil==='lider',musicas:[mus('mA','Música fictícia A'),mus('mB','Música fictícia B com nome comprido para quebrar linha em telas estreitas',{tom_original:null}),
  mus('mC','Canção fictícia C',{interprete:null,link:'javascript:alert(1)'}),...(perfil==='lider'?[mus('mR','Música fictícia retirada',{ativa:false})]:[])]};
const snap=(m,tom)=>({musica_id:m.musica_id,nome:m.nome,interprete:m.interprete,link:m.link,tom_original:m.tom_original,tom:tom||null});
const homologada={versao_id:'v1',versao:1,homologada_em:new Date().toISOString(),por:'Líder fictício',
  itens:[{tipo:'musica',...snap(catalogo.musicas[0],'E')},{tipo:'medley',itens:[snap(catalogo.musicas[1]),snap(catalogo.musicas[2],'C'),snap(catalogo.musicas[1])]}]};
const proposta={versao_id:'v2',versao:2,criada_em:new Date().toISOString(),autor:'Condutor fictício',itens:[{tipo:'musica',...snap(catalogo.musicas[2])}]};
const culto=()=>({ocorrencia:{id:'o1',dia:amanha,titulo:'Culto fictício de domingo',inicio_local:amanha+'T19:00:00',fim_local:amanha+'T21:00:00'},
  pode_editar:perfil==='lider'||perfil==='condutor',pode_homologar:perfil==='lider',urgente:perfil!=='leitor',
  homologada:perfil==='vazio'?null:homologada,proposta:perfil==='lider'||perfil==='condutor'?proposta:null,
  historico:perfil==='lider'||perfil==='condutor'?[{versao:2,criada_em:proposta.criada_em,autor:'Condutor fictício',homologada:false},{versao:1,criada_em:homologada.homologada_em,autor:'Condutor fictício',homologada:true}]:[]});
const rpc=async(nome,args)=>{window.chamadas.push([nome,args]);
  if(nome==='agenda_consultar')return agenda;
  if(nome==='musicas_catalogo'){if(perfil==='leitor')throw Error('Catálogo indisponível');return catalogo;}
  if(nome==='repertorio_culto'){if(perfil==='terceiro')throw Error('Repertório indisponível');return culto();}
  if(nome==='musica_salvar'){if(!args.musica){catalogo.musicas.push(mus('mN',args.nome,{interprete:args.interprete,link:args.link,tom_original:args.tom_original}));return 'mN';}return args.musica;}
  if(nome==='repertorio_salvar'&&perfil==='erro')throw Error('Um medley precisa de pelo menos duas músicas');
  return 'ok';};
window.monta=()=>{const alvo=document.getElementById('alvo');const service={rpc,notify,op:()=>'op-'+window.chamadas.length,reload:()=>window.monta()};
  const ui={el,button,panel,field,sel,form,moduleTabs};
  if(q.get('modo')==='culto')return window.genesisRepertorioCulto({target:alvo,campus:'b',ocorrencia:'o1',dia:amanha,isCurrent:()=>true,ui,service});
  return window.genesisRepertorio({target:alvo,campus:'b',local:'Campus fictício',state:window.estado||(window.estado={}),isCurrent:()=>true,ui,service})};`;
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
const ultima=(page,nome)=>page.evaluate(n=>window.chamadas.filter(c=>c[0]===n).at(-1)?.[1]??null,nome);
for(const [nome,opts] of cenarios){
  try{
    const context=await browser.newContext(opts);
    const page=await context.newPage();
    page.on('pageerror',e=>failures.push(nome+': '+e.message));
    const externos=[];
    await context.route('**/*',route=>route.request().url().startsWith(origin)?route.continue():(externos.push(route.request().url()),route.abort()));
    const layout=async rotulo=>{
      assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),'sem overflow '+rotulo);
      const pequenos=await page.$$eval('#alvo button, #alvo select, #alvo summary, #alvo input:not([type=checkbox]), #alvo a',x=>x.filter(b=>b.offsetParent&&b.getBoundingClientRect().height<44).map(b=>b.textContent||b.getAttribute('aria-label')));
      assert.deepEqual(pequenos,[],'alvos >= 44 px '+rotulo);
    };
    // Líder (Gestão): ocorrências da Agenda sem cancelada; urgência; homologada com medley, repetição, tons e links seguros.
    await page.goto(origin+'/teste.html');
    await page.waitForSelector('.gn-repertorio-versao');
    const ocorr=await page.$$eval('select[name=ocorrencia] option',o=>o.map(x=>x.textContent));
    assert.equal(ocorr.length,1);assert.match(ocorr[0],/Culto fictício de domingo/);
    const t=await page.textContent('#alvo');
    assert.match(t,/Urgente: faltam menos de 24 horas e há alteração aguardando homologação/);
    assert.match(t,/Versão homologada 1/);assert.match(t,/Homologada por Líder fictício/);
    assert.match(t,/Tom E \(original D\)/);assert.match(t,/Tom C/);
    assert.equal(await page.$$eval('[data-versao=homologada] .gn-repertorio-medley > li',l=>l.length),3);
    assert.match(await page.textContent('[data-versao=homologada] .gn-repertorio-medley > li:nth-child(3)'),/Música fictícia B/);
    const links=await page.$$eval('[data-versao=homologada] a',a=>a.map(x=>[x.getAttribute('href'),x.target,x.rel]));
    assert.ok(links.length>=2&&links.every(([h,tg,r])=>/^https:/.test(h)&&tg==='_blank'&&/noopener/.test(r)),'links externos seguros');
    assert.ok(!(await page.$$eval('#alvo a',a=>a.some(x=>/^javascript:/i.test(x.getAttribute('href'))))),'sem link javascript:');
    assert.match(t,/Proposta 2 · aguardando homologação/);assert.match(t,/A versão homologada anterior continua válida/);
    assert.match(t,/Histórico de versões \(2\)/);
    assert.equal(await page.$$eval('#alvo button',b=>b.filter(x=>x.textContent==='Compartilhar repertório no WhatsApp').length),1);
    await page.click('text=Homologar proposta 2');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='repertorio_homologar'&&c[1].versao==='v2'&&c[1].campus==='b'));
    // Catálogo: retirada visível ao líder, editar, retirar e reativar.
    assert.match(t,/Catálogo musical do campus/);assert.match(t,/Retirada do catálogo/);
    await page.click('.gn-equipe-item[data-ativa=true] >> text=Retirar do catálogo');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='musica_salvar'&&c[1].musica==='mA'&&c[1].ativa===false));
    await page.click('.gn-equipe-item[data-ativa=false] >> text=Reativar');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='musica_salvar'&&c[1].musica==='mR'&&c[1].ativa===true));
    // Editor: proposta como base, tom por item, caixa Medley, adicionar e repetir, ordenar, salvar e homologar.
    await page.click('text=Alterar repertório');
    await page.waitForSelector('.gn-repertorio-editor');
    assert.equal(await page.$$eval('.gn-repertorio-edicao > li',l=>l.length),1);
    await page.fill('.gn-repertorio-editor > .gn-repertorio-escolha input[type=search]','música fictícia a');
    assert.deepEqual(await page.$$eval('.gn-repertorio-editor > .gn-repertorio-escolha option',o=>o.map(x=>x.value)),['','mA'],'pesquisa sem acento e sem retiradas');
    await page.selectOption('.gn-repertorio-editor > .gn-repertorio-escolha select','mA');
    await page.click('.gn-repertorio-editor > .gn-repertorio-escolha button');
    await page.fill('.gn-repertorio-edicao > li:nth-child(2) .gn-repertorio-tom-campo','F#');
    await page.check('.gn-repertorio-edicao > li:nth-child(2) .gn-repertorio-caixa input');
    await page.waitForSelector('.gn-repertorio-edicao > li[data-tipo=medley]');
    assert.match(await page.textContent('.gn-repertorio-edicao > li[data-tipo=medley]'),/Um medley precisa de pelo menos duas músicas/);
    for(const v of ['mB','mA']){
      await page.selectOption('.gn-repertorio-edicao > li[data-tipo=medley] .gn-repertorio-escolha select',v);
      await page.click('.gn-repertorio-edicao > li[data-tipo=medley] .gn-repertorio-escolha button');
    }
    assert.equal(await page.$$eval('.gn-repertorio-edicao > li[data-tipo=medley] .gn-repertorio-medley > li',l=>l.length),3);
    await page.click('.gn-repertorio-edicao > li[data-tipo=medley] .gn-repertorio-medley > li:nth-child(3) button[aria-label^="Subir"]');
    await page.click('.gn-repertorio-edicao > li[data-tipo=medley] > .gn-actions button[aria-label="Subir medley"]');
    await page.click('text=Salvar e homologar');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='repertorio_salvar'));
    const s=await ultima(page,'repertorio_salvar');
    assert.equal(s.homologar,true);assert.equal(s.ocorrencia,'o1');
    assert.deepEqual(s.itens,[{tipo:'medley',itens:[{musica_id:'mA',tom:'F#'},{musica_id:'mA',tom:null},{musica_id:'mB',tom:null}]},{tipo:'musica',musica_id:'mC',tom:null}]);
    // Nova música no editor entra no catálogo e no repertório.
    await page.click('text=Alterar repertório');
    await page.click('.gn-repertorio-editor .gn-repertorio-nova summary');
    await page.fill('.gn-repertorio-editor input[name=nome]','Música fictícia nova');
    await page.click('.gn-repertorio-editor form button[type=submit]');
    await page.waitForFunction(()=>document.querySelectorAll('.gn-repertorio-edicao > li').length===2);
    assert.equal((await ultima(page,'musica_salvar')).musica,null);
    await layout('líder');
    // Condutor: edita e propõe; não homologa nem gere o catálogo.
    await page.goto(origin+'/teste.html?perfil=condutor');
    await page.waitForSelector('.gn-repertorio-versao');
    assert.equal(await page.$$eval('#alvo button',b=>b.filter(x=>/Homologar|Retirar do catálogo|Editar$/.test(x.textContent)).length),0);
    assert.ok(!(await page.textContent('#alvo')).includes('Catálogo musical do campus'));
    await page.click('text=Alterar repertório');
    assert.equal(await page.$$eval('.gn-repertorio-editor button',b=>b.filter(x=>x.textContent==='Salvar e homologar').length),0);
    await page.click('text=Salvar proposta');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='repertorio_salvar'&&c[1].homologar===false));
    await page.waitForFunction(()=>document.getElementById('aviso').textContent.includes('A versão homologada anterior continua válida'));
    // Erro do servidor aparece sem quebrar a tela.
    await page.goto(origin+'/teste.html?perfil=erro&modo=culto');
    await page.waitForSelector('.gn-repertorio-versao');
    assert.equal(await page.$$eval('#alvo button',b=>b.filter(x=>/Alterar repertório/.test(x.textContent)).length),0);
    // Escalado (Minha escala): só a homologada, sem proposta, histórico nem edição.
    await page.goto(origin+'/teste.html?perfil=integrante&modo=culto');
    await page.waitForSelector('[data-versao=homologada]');
    const ti=await page.textContent('#alvo');
    assert.ok(!/Proposta|Histórico|Alterar|Homologar|Compartilhar/.test(ti),'integrante só lê a homologada');
    await layout('integrante');
    await page.goto(origin+'/teste.html?perfil=vazio&modo=culto');
    await page.waitForFunction(()=>document.getElementById('alvo').textContent.includes('Ainda não há repertório homologado'));
    await page.goto(origin+'/teste.html?perfil=terceiro&modo=culto');
    await page.waitForFunction(()=>document.getElementById('alvo').textContent.includes('Repertório indisponível'));
    await page.goto(origin+'/teste.html?perfil=leitor');
    await page.waitForFunction(()=>document.getElementById('alvo').textContent.includes('gerido pela liderança do Worship Vocal'));
    assert.deepEqual(externos,[],'sem chamadas externas');
    console.log(nome+': OK');
    await context.close();
  }catch(error){failures.push(nome+': '+error.message);}
}
await browser.close();server.close();
if(failures.length){console.error(failures.join('\n'));process.exit(1);}
console.log('Repertório do culto e catálogo musical · Worship B5a: OK');
