// DIR-NOMEACOES-GESTAO-20261207 · painel "Nomear liderança" (módulo isolado, RPCs simulados, dados fictícios, sem rede).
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
<link rel="stylesheet" href="/app.css"><main class="gn-content" id="alvo"></main><p id="aviso" role="status"></p>
<script src="/teste-boot.js"></script><script src="/nomeacoes.js"></script><script src="/teste-monta.js"></script>`;
const boot=`const el=(t,p={},c=[])=>{const x=document.createElement(t);for(const[k,v]of Object.entries(p)){if(k==='class')x.className=v;else if(k==='text')x.textContent=v;else if(k.startsWith('on'))x.addEventListener(k.slice(2),v);else if(v!=null)x.setAttribute(k,String(v))}for(const ch of c)if(ch!=null)x.append(ch instanceof Node?ch:document.createTextNode(String(ch)));return x};
const notify=m=>{document.getElementById('aviso').textContent=m||''};
const button=(label,fn,secondary=true)=>el('button',{type:'button',class:secondary?'secondary small':'small',onclick:fn,text:label});
const panel=(label,children=[])=>el('section',{class:'gn-panel'},[el('h2',{text:label}),...children]);
const sel=(label,name,options,value='')=>{const i=el('select',{name},options.map(o=>el('option',{value:o[0],text:o[1]})));i.value=String(value??'');return el('label',{class:'gn-field'},[el('span',{text:label}),i])};
const form=(fields,label,action)=>{const f=el('form',{class:'gn-form'},[...fields,el('button',{type:'submit',class:'small',text:label})]);f.addEventListener('submit',async e=>{e.preventDefault();notify('');try{await action(Object.fromEntries(new FormData(f)))}catch(err){notify(err.message)}});return f};
window.chamadas=[];
const united=new URLSearchParams(location.search).get('escopo')==='united';
const ctxN={pode_nomear:true,pode_global:united,campus:united?null:'b',
  pastores:[{pessoa_id:'g1',nome:'Pastor United fictício',global:true,desde:'2026-11-01T12:00:00Z'},
    ...(united?[]:[{pessoa_id:'l1',nome:'Pastora local fictícia com nome bem comprido para testar quebra de linha em telas estreitas',global:false,desde:'2026-11-02T12:00:00Z'}])],
  componentes:united?[]:[{componente_id:'c1',nome:'Worship Vocal fictício',liderancas:[{pessoa_id:'v1',nome:'Líder vocal fictício',classe:'principal',desde:'2026-11-03T12:00:00Z'}]},
    {componente_id:'c2',nome:'Worship Instrumental fictício',liderancas:[]}],
  candidatos:[{pessoa_id:'p1',nome:'Ficha fictícia 1'},{pessoa_id:'p2',nome:'Ficha fictícia 2'}],
  secretaria:united||new URLSearchParams(location.search).get('perfil')==='secretaria'?null:{
    permitidas:[{pessoa_id:'s1',nome:'Secretária fictícia',desde:'2026-12-01T12:00:00Z',na_secretaria:true},
      {pessoa_id:'s2',nome:'Ex-secretária fictícia',desde:'2026-11-20T12:00:00Z',na_secretaria:false}],
    elegiveis:[{pessoa_id:'s3',nome:'Integrante da Secretaria fictícia'}],
    historico:[{pessoa_id:'s4',nome:'Ex-integrante fictícia',desde:'2026-11-01T12:00:00Z',revogado_em:'2026-12-05T12:00:00Z',causa:'perda_elegibilidade'},
      {pessoa_id:'s5',nome:'Ex-líder fictício',desde:'2026-10-01T12:00:00Z',revogado_em:'2026-11-05T12:00:00Z',causa:'manual'}]}};
const rpc=async(nome,args)=>{window.chamadas.push([nome,args]);if(args.pessoa==='p2')throw Error('A pessoa precisa possuir vínculo ativo neste campus');return 'id';};
window.monta=()=>{const alvo=document.getElementById('alvo');alvo.replaceChildren(window.genesisNomeacoes({axis:{eixo_id:'e1',nome:'Eixo fictício'},ctxN,
  campus:united?null:'b',local:'Campus fictício',ui:{el,button,panel,form,sel},service:{rpc,notify,op:()=>'op-'+window.chamadas.length,reload:async()=>window.monta()}}))};`;
const server=createServer(async(req,res)=>{
  const path=new URL(req.url,'http://x').pathname;
  if(path==='/teste.html'){res.setHeader('Content-Type','text/html');res.end(page_);return;}
  if(path==='/teste-boot.js'){res.setHeader('Content-Type','application/javascript');res.end(boot);return;}
  if(path==='/teste-monta.js'){res.setHeader('Content-Type','application/javascript');res.end('window.monta();');return;}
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
    let dialogos=[];let aceitar=true;
    page.on('dialog',d=>{dialogos.push(d.message());aceitar?d.accept():d.dismiss();});
    await page.goto(origin+'/teste.html');
    await page.waitForSelector('.gn-nomeacao-bloco');
    const texto=await page.textContent('#alvo');
    assert.match(texto,/Pastor\(a\) de eixo/);assert.match(texto,/Liderança de ministério/);
    assert.match(texto,/Worship Instrumental fictício.*Sem liderança vigente/s);
    // Pastor United não pode ser encerrado na visão de campus; o local pode.
    const linhas=await page.$$eval('.gn-nomeacao-bloco:first-of-type .gn-nomeacao-linha',x=>x.map(l=>[l.textContent.includes('United'),!!l.querySelector('button')]));
    assert.deepEqual(linhas,[[true,false],[false,true]]);
    // Validação na tela, sem chamada ao servidor.
    await page.click('button[type=submit]:text-is("Nomear liderança")');
    assert.match(await page.textContent('#aviso'),/Selecione o ministério/);
    assert.equal(await page.evaluate(()=>window.chamadas.length),0);
    // Cancelar a confirmação não chama o servidor.
    aceitar=false;
    await page.selectOption('select[name=componente]','c2');await page.selectOption('.gn-nomeacao-bloco:nth-of-type(2) select[name=pessoa]','p1');await page.selectOption('select[name=classe]','principal');
    await page.click('button[type=submit]:text-is("Nomear liderança")');
    assert.match(dialogos.at(-1),/Nomear Ficha fictícia 1 como líder principal de Worship Instrumental fictício em Campus fictício\?/);
    assert.equal(await page.evaluate(()=>window.chamadas.length),0);
    // Confirmar chama o servidor com campus, ministério, ficha e classe.
    aceitar=true;
    await page.click('button[type=submit]:text-is("Nomear liderança")');
    await page.waitForFunction(()=>window.chamadas.length===1);
    const [n1,a1]=await page.evaluate(()=>window.chamadas[0]);
    assert.equal(n1,'ministerio_lideranca_definir');assert.deepEqual({...a1,op:undefined},{op:undefined,campus:'b',componente:'c2',pessoa:'p1',ativo:true,classe:'principal'});
    assert.match(await page.textContent('#aviso'),/Liderança nomeada/);
    // Pastor(a) de eixo local; recusa do servidor aparece na tela.
    await page.selectOption('.gn-nomeacao-bloco:first-of-type select[name=pessoa]','p2');
    await page.click('button[type=submit]:text-is("Nomear pastor(a) de eixo")');
    await page.waitForFunction(()=>window.chamadas.length===2);
    assert.deepEqual(await page.evaluate(()=>{const a=window.chamadas[1];return [a[0],a[1].campus,a[1].eixo,a[1].ativo];}),['eixo_lideranca_definir','b','e1',true]);
    assert.match(await page.textContent('#aviso'),/vínculo ativo neste campus/);
    // Encerrar liderança de ministério.
    await page.click('.gn-nomeacao-bloco:nth-of-type(2) .gn-nomeacao-linha button:text-is("Encerrar")');
    await page.waitForFunction(()=>window.chamadas.length===3);
    assert.deepEqual(await page.evaluate(()=>{const a=window.chamadas[2];return [a[0],a[1].pessoa,a[1].ativo];}),['ministerio_lideranca_definir','v1',false]);
    // Quarto perfil: bloco da Secretaria autorizada (Master/Gestor). Validação, concessão e revogação.
    const ts=await page.textContent('.gn-nomeacao-bloco:nth-of-type(3)');
    assert.match(ts,/Secretaria autorizada a nomear/);assert.match(ts,/Ex-secretária fictícia.*Fora da Secretaria: permissão sem efeito/s);
    await page.click('button[type=submit]:text-is("Conceder permissão")');
    assert.match(await page.textContent('#aviso'),/Selecione a ficha/);
    assert.equal(await page.evaluate(()=>window.chamadas.length),3);
    await page.selectOption('.gn-nomeacao-bloco:nth-of-type(3) select[name=pessoa]','s3');
    await page.click('button[type=submit]:text-is("Conceder permissão")');
    await page.waitForFunction(()=>window.chamadas.length===4);
    assert.match(dialogos.at(-1),/Conceder a Integrante da Secretaria fictícia permissão para nomear liderança em Campus fictício\? Será pedido o código do autenticador/);
    assert.deepEqual(await page.evaluate(()=>{const a=window.chamadas[3];return [a[0],a[1].campus,a[1].pessoa,a[1].ativo];}),['secretaria_nomeacao_definir','b','s3',true]);
    assert.match(await page.textContent('#aviso'),/Permissão concedida/);
    await page.click('.gn-nomeacao-bloco:nth-of-type(3) .gn-nomeacao-linha button:text-is("Revogar")');
    await page.waitForFunction(()=>window.chamadas.length===5);
    assert.deepEqual(await page.evaluate(()=>{const a=window.chamadas[4];return [a[0],a[1].pessoa,a[1].ativo];}),['secretaria_nomeacao_definir','s1',false]);
    // Complemento rc.42: histórico com data e causa, sem ação de reativar.
    const hist=await page.textContent('.gn-nomeacao-bloco:nth-of-type(3)');
    assert.match(hist,/Histórico recente/);
    assert.match(hist,/Revogada automaticamente: saiu da Secretaria/);
    assert.match(hist,/Revogada por Master ou Gestor/);
    assert.match(hist,/retorno exige nova concessão/);
    assert.equal(await page.$$eval('.gn-nomeacao-bloco:nth-of-type(3) .gn-nomeacao-linha button',x=>x.map(b=>b.textContent).filter(t=>t!=='Revogar').length),0,'histórico sem botão');
    // Sem rolagem horizontal e sem rede externa.
    assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=window.innerWidth),'sem rolagem horizontal');
    assert.equal(externos.length,0);
    // Visão United: só pastor(a) de eixo United, encerramento disponível ao Master.
    // Secretaria com permissão: nomeia, mas não vê o bloco de concessão.
    await page.goto(origin+'/teste.html?perfil=secretaria');
    await page.waitForSelector('.gn-nomeacao-bloco');
    assert.doesNotMatch(await page.textContent('#alvo'),/Secretaria autorizada a nomear/);
    assert.equal(await page.$$eval('.gn-nomeacao-bloco',x=>x.length),2);
    await page.goto(origin+'/teste.html?escopo=united');
    await page.waitForSelector('.gn-nomeacao-bloco');
    const tu=await page.textContent('#alvo');
    assert.match(tu,/selecione um campus/);assert.doesNotMatch(tu,/Liderança de ministério/);assert.doesNotMatch(tu,/Secretaria autorizada/);
    assert.equal(await page.$$eval('.gn-nomeacao-linha button',x=>x.length),1);
    await context.close();
  }catch(e){failures.push(nome+': '+e.message);}
}
await browser.close();server.close();
if(failures.length){console.error(failures.join('\n'));process.exit(1);}
console.log('nomeacoes-gestao: OK (iPhone 13, 320, 390, 1440)');
