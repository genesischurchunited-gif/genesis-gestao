// A15 Etapa 02 · Formulário público, QR Code, biblioteca, indicadores, ciência e alertas (navegador, API simulada).
// Execução: node tests/connect-etapa02.mjs  (Chromium do Playwright pré-instalado; sem dados reais).
import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {readFile} from 'node:fs/promises';
import {extname} from 'node:path';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url);
const {chromium}=require('playwright');

const server=createServer(async(req,res)=>{
  const path=new URL(req.url,'http://x').pathname;
  // CDX-02: config.js recusa endereços desconhecidos (127.0.0.1). Os testes de interface usam uma configuração fictícia, sem banco real;
  // a seleção de ambientes é verificada em tests/config-ambientes.mjs.
  if(path==='/config.js'){res.setHeader('Content-Type','application/javascript');res.end("window.genesisConfig=Object.freeze({endpoint:'https://teste.invalid',key:'sb_publishable_teste',ambiente:'teste'});");return;}
  try{
    const data=await readFile('public'+(path.endsWith('/')?path+'index.html':path));
    res.setHeader('Content-Type',{'.js':'application/javascript','.css':'text/css','.html':'text/html'}[extname(path)]||'text/html');
    res.end(data);
  }catch{res.writeHead(404);res.end();}
});
await new Promise(r=>server.listen(0,'127.0.0.1',r));
const origin='http://127.0.0.1:'+server.address().port;

// Cliente Supabase simulado: registra chamadas RPC e responde com dados fictícios.
const fake=`window.calls=[];window.supabase={createClient(){return {
  rpc:async(name,args)=>{calls.push([name,args]);const r=window.answers[name];return typeof r==='function'?r(args):{data:r===undefined?null:r};},
  auth:{getSession:async()=>({data:{session:null}}),onAuthStateChange(){return {data:{subscription:{unsubscribe(){}}}}}}
};}};`;

const browser=await chromium.launch();
const failures=[];
async function page(answers,viewport={width:390,height:844}){
  const p=await browser.newPage({viewport,deviceScaleFactor:1,isMobile:true,hasTouch:true});
  p.on('pageerror',e=>failures.push(e.message));
  await p.route('**/vendor/supabase-js-*',r=>r.fulfill({contentType:'application/javascript',body:fake+'window.answers='+answers+';'}));
  return p;
}
const overflow=p=>p.evaluate(()=>document.documentElement.scrollWidth>document.documentElement.clientWidth);
try{
  // 1. Link sem campus: orientação, sem formulário.
  let p=await page('{}');
  await p.goto(origin+'/conhecer/');
  await p.waitForFunction(()=>document.getElementById('kc-status').textContent.includes('não identifica'));
  assert.equal(await p.locator('form').count(),0);

  // 2. Campus inativo: sem formulário.
  p=await page(`{connect_publico_config:{nome:'Gênesis Bahia',idioma:'pt',ativo:false,instagram:null,aviso:null}}`);
  await p.goto(origin+'/conhecer/?campus=bahia&origem=recepcao');
  await p.waitForFunction(()=>document.getElementById('kc-status').textContent.includes('ainda não está disponível'));
  assert.equal(await p.locator('form').count(),0);
  console.log('Formulário público · link sem campus e campus inativo: OK');

  // 3. Campus ativo a 390 px: envio completo, origem do QR, aviso vigente, menor com ciência do responsável.
  p=await page(`{connect_publico_config:{nome:'Gênesis Bahia',idioma:'pt',ativo:true,instagram:'https://www.instagram.com/conta_ficticia/',
    aviso:{id:'aviso-1',versao:'teste',conteudo:'Aviso fictício de privacidade.'}},connect_publico_enviar:{recebido:true}}`);
  await p.goto(origin+'/conhecer/?campus=bahia&origem=sala_pastoral&celebracao=Domingo%2018h');
  await p.waitForSelector('form.kc-form');
  assert.equal(await p.locator('text=Instagram').count(),1);
  assert.equal(await p.getByText('batismo',{exact:false}).count(),0,'não pergunta batismo');
  assert.equal(await p.getByText('GC',{exact:false}).count(),0,'não pergunta GC');
  await p.click('button[type=submit]');
  assert.equal(await p.evaluate(()=>calls.filter(c=>c[0]==='connect_publico_enviar').length),0,'não envia incompleto');
  await p.fill('#kc-nome','Visitante Fictício Teste');
  await p.selectOption('#kc-sexo','feminino');
  const minor=new Date(Date.now()-15*365.25*86400000).toISOString().slice(0,10);
  await p.fill('#kc-nascimento',minor);
  await p.dispatchEvent('#kc-nascimento','change');
  await p.waitForSelector('text=menos de 18 anos');
  await p.fill('#kc-telefone','(75) 98888-7777');
  await p.fill('#kc-cidade','Feira de Santana');
  await p.fill('#kc-bairro','Centro');
  await p.check('input[name=primeira_visita][value=sim]');
  await p.check('input[name=classificacao][value=novo_convertido]');
  await p.check('input[name=intencao][value=integrar]');
  await p.check('input[name=ciente]');
  await p.click('button[type=submit]');
  assert.equal(await p.evaluate(()=>calls.filter(c=>c[0]==='connect_publico_enviar').length),0,'menor sem ciência não envia');
  await p.check('input[name=responsavel_ciente]');
  assert.equal(await overflow(p),false,'sem rolagem horizontal a 390 px');
  await p.click('button[type=submit]');
  await p.waitForSelector('.kc-done');
  const sent=await p.evaluate(()=>calls.find(c=>c[0]==='connect_publico_enviar')[1]);
  assert.equal(sent.codigo_campus,'bahia');
  assert.equal(sent.ficha.origem,'sala_pastoral');
  assert.equal(sent.ficha.celebracao,'Domingo 18h');
  assert.equal(sent.ficha.aviso,'aviso-1');
  assert.equal(sent.ficha.ciente,true);
  assert.equal(sent.ficha.responsavel_ciente,true);
  assert.equal(sent.ficha.primeira_visita,true);
  assert.equal(sent.ficha.site,'');
  console.log('Formulário público · 390 px, validações, menor, origem/celebração do QR, aviso e envio: OK');

  // 4. Espanhol para campus AR/PY.
  p=await page(`{connect_publico_config:{nome:'Gênesis Argentina — Buenos Aires',idioma:'es',ativo:true,instagram:null,aviso:{id:'a',versao:'t',conteudo:'Aviso.'}}}`);
  await p.goto(origin+'/conhecer/?campus=buenos_aires');
  await p.waitForSelector('form.kc-form');
  assert.equal(await p.textContent('#kc-title'),'Queremos conocerte');
  console.log('Formulário público · idioma espanhol: OK');
}catch(error){failures.push(error.stack||String(error));}
await browser.close();server.close();
if(failures.length){console.error(failures.join('\n'));process.exit(1);}
console.log('Etapa 02 · formulário público: todas as verificações OK');
