import assert from 'node:assert/strict';
import {readFile,mkdtemp,rm} from 'node:fs/promises';
import {createServer} from 'node:http';
import {spawn} from 'node:child_process';
import {join,extname} from 'node:path';
import {tmpdir} from 'node:os';
import {setTimeout as sleep} from 'node:timers/promises';
import {fileURLToPath} from 'node:url';

const publicDirectory=fileURLToPath(new URL('../public/',import.meta.url));

const dir=await mkdtemp(join(tmpdir(),'genesis-test-'));
const server=createServer(async (req,res)=>{
  const path=new URL(req.url,'http://localhost').pathname;
  const asset=path.endsWith('/')?path+'index.html':path;
  try{
    const data=await readFile(join(publicDirectory, asset));
    res.setHeader('Content-Type', {'.js':'application/javascript','.css':'text/css','.html':'text/html'}[extname(asset)]);
    res.end(data);
  }catch{res.writeHead(404);res.end();}
});
await new Promise(done=>server.listen(0,'127.0.0.1',done));
const origin='http://127.0.0.1:'+server.address().port;
const chrome=spawn(process.env.GENESIS_TEST_CHROMIUM || 'chromium',['--headless','--no-sandbox','--disable-dev-shm-usage','--disable-background-networking','--remote-debugging-port=0','--user-data-dir='+dir,'about:blank'],{stdio:'ignore'});
let ws;
try{
  let port;
  for(let count=0;count<100&&!port;count++){
    try{port=(await readFile(join(dir,'DevToolsActivePort'),'utf8')).split('\n')[0];}
    catch{await sleep(50);}
  }
  const [tab]=await fetch('http://127.0.0.1:'+port+'/json/list').then(r=>r.json());
  ws=new WebSocket(tab.webSocketDebuggerUrl);
  await new Promise(r=>ws.addEventListener('open',r,{once:true}));
  let seq=0;
  const pending=new Map();
  function call(method,params={}){
    const id=++seq;
    ws.send(JSON.stringify({id,method,params}));
    return new Promise((resolve,reject)=>pending.set(id,{resolve,reject}));
  }
  const stub=`
window.testRequests=[];
let reviewed=false;
let reinforced=false;
window.supabase={
  createClient(endpoint,key){
    window.testRequests.push(['endpoint',endpoint,key.startsWith('sb_publishable_')]);
    const campus=[{campus_id:'bahia',codigo:'bahia',nome:'Gênesis Bahia',ler:true,escrever:true},{campus_id:'rio',codigo:'rio',nome:'Gênesis Rio',ler:true,escrever:true}];
    return {
      auth:{getUser:async()=>({data:{user:{email:'teste@example.invalid',email_confirmed_at:'2026-12-01'}}}),
        signInWithPassword:async()=>({data:{session:true}}),onAuthStateChange:()=>{},signOut:async()=>({}),
        mfa:{
          listFactors:async()=>({data:{totp:[{status:'verified',id:'test-factor'}]}}),
          challengeAndVerify:async({code})=>{
            if(code!=='123456')return {error:{message:'Invalid code'}};
            reinforced=true;
            return {data:{}};
          }
        },
        resetPasswordForEmail:async(mail,opts)=>{testRequests.push(['recovery',mail,opts]);return {};}},
      from(name){return {select:()=>({order:async()=>({data:name==='eixos'?
        [{eixo_id:'axis',codigo:'adoracao',nome:'Adoração & Presença'}]:[{eixo_id:'axis',codigo:'worship',nome:'Genesis Worship'}]})})};},
      rpc:async(name,args)=>{
        testRequests.push([name,args]);
        if(name==='revisar_autocadastro'){
          if(!reinforced)return {error:{details:'GENESIS_TOTP_REQUIRED'}};
          reviewed=true;
          return {data:'solicitacao-teste'};
        }
        return {data:({
          config_autocadastro:{pais:'BR',termos:{sistema:{termo_id:'privacidade',versao:'teste',conteudo:'Aviso fictício'}}},
          contexto_pessoas:{campus,gestao:true,tem_gestao:true},contexto_ficha_pessoas:{pessoa:true,admin:['bahia','rio']},
          meu_cadastro_pessoal:{nome:'Conta Fictícia',dados:{}},
          listar_autocadastros:!reviewed&&args?.campus_alvo==='bahia'?[{solicitacao_id:'solicitacao-teste',enviado_em:'2026-12-02T00:00:00Z',dados:{nome:'Solicitante fictício'}}]:[],
          resumo_autocadastros:{pendentes:!reviewed&&args?.campus_alvo==='bahia'?1:0,aprovados:1,recusados:0,total:1},
          impactos_processos:[{processo:'Cadastro Único',alteracao:'Aprovação com TOTP',documento:'Acolhimento',versao_anterior:'0.5.0-rc.1',nova_versao:'0.5.0-rc.2',responsavel_revisao:'A designar',data_alteracao:'2026-12-02',situacao:'necessita_revisao'}],
          liderancas_eixo:[{nome:'Liderança de teste',campus:'Gênesis Bahia',global:false}]
        })[name]??[]};
      }
    };
  }
};`;
  ws.addEventListener('message',e=>{
    const packet=JSON.parse(e.data);
    if(packet.id){const p=pending.get(packet.id);pending.delete(packet.id);if(packet.error)p?.reject(packet.error);else p?.resolve(packet.result);}
    if(packet.method==='Fetch.requestPaused')call('Fetch.fulfillRequest',{
      requestId:packet.params.requestId,responseCode:200,
      responseHeaders:[{name:'Content-Type',value:'application/javascript'}],
      body:Buffer.from(stub).toString('base64')
    }).catch(console.error);
  });
  await call('Fetch.enable',{patterns:[{urlPattern:'https://cdn.jsdelivr.net/*'}]});
  await call('Page.enable');
  async function evaluate(expression){
    const r=await call('Runtime.evaluate',{expression,returnByValue:true,awaitPromise:true});
    if(r.exceptionDetails)throw Error(r.exceptionDetails.exception.description);
    return r.result.value;
  }
  async function until(expression){
    for(let i=0;i<80;i++){try{if(await evaluate(expression))return;}catch{} await sleep(75);}
    throw Error('Timed out: '+expression);
  }
  const open=path=>call('Page.navigate',{url:origin+path});
  const setViewport=(width,height)=>call('Emulation.setDeviceMetricsOverride',{width,height,deviceScaleFactor:1,mobile:false});
  await setViewport(390,844);
  await open('/autocadastro/');
  await until("document.getElementById('gp-campus')?.options.length===5");
  assert.deepEqual(await evaluate("[...document.getElementById('gp-campus').options].map(x=>x.value)"),['','bahia','rio','buenos_aires','paraguai']);
  await evaluate("document.getElementById('gp-campus').value='bahia';document.querySelector('#gp-content form').requestSubmit()");
  await until("document.querySelector('[name=nome]')");
  await evaluate(`window.form=document.querySelector('#gp-content form');
    window.next=()=>[...form.querySelectorAll('button')].find(b=>!b.hidden&&b.textContent==='Continuar').click();
    form.elements.nome.value='Cadastro Fictício';form.elements.nascimento.value='1990-01-01';next();
    next();`);
  assert.match(await evaluate("form.querySelector('.gp-step:not([hidden]) legend').textContent"),/Formação/);
  await evaluate("form.elements.escolaridade.value='Superior completo';next();next()");
  assert.match(await evaluate("form.querySelector('.gp-step:not([hidden]) legend').textContent"),/Contato/);
  await evaluate("form.elements.cep.value='44000-000';next();next()");
  assert.deepEqual(await evaluate("[form.elements.como_conheceu.value,form.elements.batismo_declarado.value]"),['','']);
  assert.match(await evaluate("document.getElementById('gp-bapt-note').textContent"),/igreja evangélica/);
  await evaluate("form.elements.como_conheceu.value='Convite de amigo';form.elements.batismo_declarado.value='Não';next();next();next();form.requestSubmit()");
  assert.equal(await evaluate("testRequests.some(([name])=>name==='enviar_autocadastro')"),false);
  await evaluate("form.elements.sistema.checked=true;form.requestSubmit()");
  await until("document.getElementById('gp-status').textContent.includes('enviada para análise')");
  const sent=await evaluate("testRequests.find(([name])=>name==='enviar_autocadastro')[1]");
  assert.equal(sent.codigo_campus,'bahia');
  assert.equal(sent.genesiano,null);
  assert.equal(sent.dados.whatsapp,'');
  assert.equal(sent.dados.instagram,'');
  assert.equal(sent.dados.email_contato,'teste@example.invalid');
  assert.equal(sent.dados.cep,'44000-000');
  assert.equal(await evaluate("document.documentElement.scrollWidth===innerWidth"),true);
  console.log('Autocadastro · seletor, obrigatórios, aceite, envio e celular: OK');

  await open('/recuperar-senha/');
  await until("document.getElementById('send')&&!document.getElementById('send').disabled");
  await evaluate("document.getElementById('email').value='teste@example.invalid';document.getElementById('request').requestSubmit()");
  await until("document.getElementById('status').textContent.includes('caixa de entrada')");
  assert.equal(await evaluate("testRequests.find(x=>x[0]==='recovery')[2].redirectTo"),origin+'/recuperar-senha/');
  console.log('Recuperação · encaminhamento à API simulada e retorno: OK');

  await setViewport(1440,900);
  await open('/#solicitacoes');
  await until("document.getElementById('enter')&&!document.getElementById('enter').disabled");
  await evaluate("document.getElementById('email').value='admin@example.invalid';document.getElementById('password').value='teste123';document.getElementById('togglePassword').click()");
  assert.equal(await evaluate("document.getElementById('password').type"),'text');
  await evaluate("document.getElementById('loginForm').requestSubmit()");
  await until("document.querySelector('.gn-section-header')?.textContent.includes('Cadastros recebidos')");
  assert.equal(await evaluate("[...document.querySelectorAll('.gn-stat strong')].map(x=>x.textContent).join(',')"),'1,2,2,0');
  const approve="Array.from(document.querySelectorAll('.gn-request button')).find(b=>b.textContent==='Aprovar cadastro')";
  await evaluate("document.querySelector('.gn-request summary').click()");
  await evaluate(approve+".click()");
  await until("document.querySelector('.gn-totp[open] input')?.offsetWidth>0");
  await evaluate("document.querySelector('.gn-totp input').value='000000';document.querySelector('.gn-totp form').requestSubmit()");
  await until("document.querySelector('.gn-totp [role=status]').textContent.includes('não foi confirmado')");
  await evaluate("document.querySelector('.gn-totp button[type=button]').click()");
  await until(approve+" && !("+approve+").disabled");
  assert.equal(await evaluate("testRequests.filter(x=>x[0]==='revisar_autocadastro').length"),1);
  await evaluate(approve+".click()");
  await until("document.querySelector('.gn-totp[open] input')?.offsetWidth>0");
  await evaluate("document.querySelector('.gn-totp input').value='123456';document.querySelector('.gn-totp form').requestSubmit()");
  await until("document.querySelector('#gn-content').textContent.includes('Nenhuma solicitação pendente')");
  assert.equal(await evaluate("new Set(testRequests.filter(x=>x[0]==='revisar_autocadastro').map(x=>x[1].op)).size"),1);
  console.log('TOTP · código incorreto, cancelamento e repetição da mesma operação: OK');
  await evaluate("[...document.querySelectorAll('.gn-modes button')].find(b=>b.textContent==='Eixos').click()");
  await until("document.querySelector('.gn-nav').textContent.includes('Adoração & Presença')");
  assert.equal(await evaluate("document.querySelector('select[aria-label=\"Selecionar campus\"]').value"),'united');
  assert.equal(await evaluate("location.hash"),'#solicitacoes');
  assert.equal(await evaluate("document.querySelectorAll('.gn-section-header h2').length"),1);
  for(const [width,height] of [[1440,900],[768,1024],[390,844]]){
    await setViewport(width,height);
    await until("innerWidth==="+width);
    const layout=await evaluate("({scroll:document.documentElement.scrollWidth,inner:innerWidth,client:document.documentElement.clientWidth})");
    console.log(width+' px',layout);
    assert.equal(layout.scroll,layout.client,width+' px');
  }
  const menu='document.querySelector(".gn-icon-control")';
  await until(menu+'.getAttribute("aria-expanded")==="false"');
  await evaluate(menu+'.click()');
  await until(menu+'.getAttribute("aria-expanded")==="true"');
  assert.match(await evaluate("document.querySelector('.gn-nav').textContent"),/Adoração & Presença/);
  await setViewport(1440,900);
  await until("innerWidth===1440");
  await evaluate("document.querySelector('.gn-nav summary').click()");
  await until("document.querySelector('.gn-nav a[href=\"#eixo/axis\"]')?.getClientRects().length");
  await evaluate("document.querySelector('.gn-nav a[href=\"#eixo/axis\"]').click()");
  await until("document.querySelector('.gn-content')?.textContent.includes('Liderança de teste')");
  assert.match(await evaluate("document.querySelector('.gn-content h1').textContent"),/Adoração/);
  console.log('Gestão + Eixos · indicadores, rota/campus preservados, liderança e 1440/768/390 px: OK');
  await evaluate("[...document.querySelectorAll('.gn-modes button')].find(b=>b.textContent==='Gestão').click()");
  await evaluate("document.querySelector('.gn-nav a[href=\"#processos\"]').click()");
  await until("document.querySelector('#gn-content').textContent.includes('Aprovação com TOTP')");
  assert.match(await evaluate("document.querySelector('#gn-content').innerText"),/Necessita revisão/);
  console.log('Impactos institucionais · leitura e alerta: OK');
}finally{
  ws?.close();
  chrome.kill();
  server.close();
  await sleep(250);
  await rm(dir,{force:true,recursive:true});
}
