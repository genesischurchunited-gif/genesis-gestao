// Worship B2/B3 · Escala do culto, Minha escala e permutas (módulo isolado, RPCs simulados, dados fictícios, sem rede).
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
<script src="/teste-boot.js"></script><script src="/escala.js"></script><script src="/teste-monta.js"></script>`;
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
const perfil=q.get('perfil')||'gestor';
const edita=perfil==='gestor'||perfil==='bloqueio';
const amanha=new Date(Date.now()+864e5).toISOString().slice(0,10);
const futuro=new Date(Date.now()+2*864e5).toISOString();
const agenda={ocorrencias:[{id:'o1',titulo:'Culto fictício de domingo',estado:'confirmada',inicio_local:amanha+'T19:00:00',fim_local:amanha+'T21:00:00',inicio_utc:futuro},
  {id:'o2',titulo:'Culto fictício cancelado',estado:'cancelada',inicio_local:amanha+'T08:00:00',inicio_utc:futuro}]};
const culto={ocorrencia:{id:'o1',dia:amanha,titulo:'Culto fictício de domingo',inicio_local:amanha+'T19:00:00',fim_local:amanha+'T21:00:00',estado:'confirmada'},
  ministerios:[
    {componente_id:'cI',nome:'Worship Instrumental fictício',pode_editar:false,estado:'publicada',vagas:[],candidatos:[],
      designacoes:[{designacao_id:'dI',nome:'Tecladista fictício',funcao:'Teclado fictício',publicada:true,resposta:'confirmada',bloqueada:null}]},
    {componente_id:'cV',nome:'Worship Vocal fictício',pode_editar:edita,estado:'publicada_com_alteracoes',
      vagas:[{funcao_id:'fv',funcao:'Voz fictícia',vagas:3,preenchidas:2}],
      designacoes:[{designacao_id:'d1',pessoa_id:'p1',nome:'Integrante fictício publicado com nome comprido para quebrar linha em telas estreitas',funcao:'Voz fictícia',publicada:true,resposta:null,prazo:futuro,bloqueada:false,disponibilidade_informada:true},
        {designacao_id:'d2',pessoa_id:'p2',nome:'Integrante fictício em rascunho',funcao:'Voz fictícia',publicada:false,resposta:null,bloqueada:true,disponibilidade_informada:false}],
      candidatos:edita?[{pessoa_id:'p3',nome:'Apto fictício',funcoes:[{funcao_id:'fv',nome:'Voz fictícia'},{funcao_id:'fb',nome:'Backing fictício'}],pendencias:[]},
        {pessoa_id:'p4',nome:'Pendente fictício',funcoes:[{funcao_id:'fv',nome:'Voz fictícia'}],pendencias:['Termo do Genesiano','Trilha ou excepcionalidade vigente']}]:[]}]};
const minha=[{designacao_id:'m1',campus_id:'b',campus:'Campus fictício',ocorrencia_id:'o1',dia:amanha,titulo:'Culto fictício de domingo',inicio_local:amanha+'T19:00:00',
  ministerio:'Worship Vocal fictício',funcao:'Voz fictícia',resposta:null,prazo:futuro,iniciada:false},
  {designacao_id:'m2',campus_id:'b',campus:'Campus fictício',ocorrencia_id:'o1',dia:amanha,titulo:'Culto fictício de domingo',inicio_local:amanha+'T19:00:00',
  ministerio:'Worship Instrumental fictício',funcao:'Teclado fictício',resposta:'confirmada',prazo:futuro,iniciada:false}];
const pv={titulo:'Culto fictício de quarta',dia:amanha,inicio_local:amanha+'T20:00:00',ministerio:'Worship Vocal fictício',funcao:'Voz fictícia'};
const pm={titulo:'Culto fictício de domingo',dia:amanha,inicio_local:amanha+'T19:00:00',ministerio:'Worship Vocal fictício',funcao:'Voz fictícia'};
const permutas=[{permuta_id:'pr',estado:'pendente',recebida:true,outro:'Colega que propõe',minha:pm,outra:pv},
  {permuta_id:'pe',estado:'pendente',recebida:false,outro:'Colega convidado',minha:pm,outra:pv},
  {permuta_id:'px',estado:'invalidada',recebida:false,outro:'Colega antigo',motivo:'Designação trocada em outra permuta',minha:pm,outra:pv}];
const rpc=async(nome,args)=>{window.chamadas.push([nome,args]);
  if(nome==='agenda_consultar')return perfil==='vazio'?{ocorrencias:[]}:agenda;
  if(nome==='escala_culto')return culto;
  if(nome==='pessoas_ficticias')return ['p1','p4'];
  if(nome==='minha_escala')return perfil==='vazio'?[]:minha;
  if(nome==='minhas_permutas')return perfil==='vazio'?[]:permutas;
  if(nome==='escala_permuta_opcoes')return perfil==='semtroca'?[]:[{designacao_id:'o9',nome:'Colega fictício',titulo:'Culto fictício de quarta',dia:amanha,inicio_local:amanha+'T20:00:00',ministerio:'Worship Vocal fictício',funcao:'Voz fictícia'}];
  if(nome==='escala_publicar'&&perfil==='bloqueio')throw Error('Revise antes de publicar; temporariamente não elegível: Integrante fictício em rascunho');
  return 'ok';};
window.monta=()=>{const alvo=document.getElementById('alvo');const service={rpc,notify,op:()=>'op-'+window.chamadas.length,reload:()=>window.monta()};
  const ui={el,button,panel,field,sel,form,moduleTabs};
  if(q.get('modo')==='minha')return window.genesisMinhaEscala({target:alvo,isCurrent:()=>true,ui,service});
  return window.genesisEscala({target:alvo,campus:'b',local:'Campus fictício',state:window.estado||(window.estado={}),isCurrent:()=>true,ui,service})};`;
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
    const layout=async rotulo=>{
      assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),'sem overflow '+rotulo);
      const pequenos=await page.$$eval('#alvo button, #alvo select, #alvo summary',x=>x.filter(b=>b.offsetParent&&b.getBoundingClientRect().height<44).map(b=>b.textContent));
      assert.deepEqual(pequenos,[],'alvos >= 44 px '+rotulo);
    };
    // Gestão: ocorrências válidas da Agenda; cancelada fora do seletor.
    await page.goto(origin+'/teste.html');
    await page.waitForSelector('.gn-escala-estado');
    const ocorr=await page.$$eval('select[name=ocorrencia] option',o=>o.map(x=>x.textContent));
    assert.equal(ocorr.length,1);assert.match(ocorr[0],/Culto fictício de domingo/);
    const texto=await page.textContent('#alvo');
    // Estado por ministério; Instrumental só leitura; vagas; situação de cada designação.
    assert.match(texto,/Publicada · alterações em rascunho/);
    assert.match(texto,/Somente leitura: parte publicada/);
    assert.match(texto,/Voz fictícia: 2 de 3/);
    assert.match(texto,/Aguardando confirmação até/);
    assert.match(texto,/Temporariamente não elegível\. Revise antes de publicar\./);
    assert.match(texto,/Sem disponibilidade informada/);
    // Selo TESTE/FICTÍCIO pelo ID (p1 marcado; p2 não).
    assert.equal(await page.getAttribute('.gn-equipe-item[data-resposta=pendente]','data-ficticio'),'1');
    assert.equal(await page.$$eval('.gn-equipe-item[data-resposta=pendente] .gn-selo-ficticio',x=>x.map(i=>i.textContent).join()),'TESTE · FICTÍCIO');
    assert.equal(await page.$$eval('.gn-equipe-item[data-resposta=rascunho] .gn-selo-ficticio',x=>x.length),0);
    // Seletor só com aptos (uma opção por função atribuída); pendentes com rótulos funcionais.
    assert.deepEqual(await page.$$eval('select[name=escolha] option',o=>o.map(x=>x.textContent)),['Selecione','Apto fictício · Voz fictícia','Apto fictício · Backing fictício']);
    assert.match(texto,/1 integrante temporariamente não elegível/);
    await page.click('.gn-escala-pendentes summary');
    assert.match(await page.textContent('.gn-escala-pendentes'),/Pendente fictício · TESTE\/FICTÍCIO: Pendente: Termo do Genesiano, Trilha ou excepcionalidade vigente/);
    await page.click('form button[type=submit]:text-is("Designar")');
    assert.match(await page.textContent('#aviso'),/Selecione o integrante e a função/);
    await page.selectOption('select[name=escolha]','p3|fv');
    await page.click('form button[type=submit]:text-is("Designar")');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='escala_designar'));
    const d=await page.evaluate(()=>window.chamadas.find(c=>c[0]==='escala_designar')[1]);
    assert.equal(d.pessoa,'p3');assert.equal(d.funcao,'fv');assert.equal(d.componente,'cV');assert.equal(d.ocorrencia,'o1');assert.equal(d.campus,'b');
    // Publicação só do ministério editável.
    assert.equal(await page.$$eval('#alvo button',b=>b.filter(x=>/^Publicar escala do /.test(x.textContent)).map(x=>x.textContent).join('|')),'Publicar escala do Worship Vocal fictício');
    await page.click('#alvo button:has-text("Publicar escala do")');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='escala_publicar'));
    assert.equal(await page.evaluate(()=>window.chamadas.find(c=>c[0]==='escala_publicar')[1].componente),'cV');
    // B6: extrato para WhatsApp só no ministério editável, sem a parte do outro ministério.
    assert.equal(await page.$$eval('#alvo button',b=>b.filter(x=>x.textContent==='Compartilhar no WhatsApp').length),1);
    await page.click('#alvo button:text-is("Compartilhar no WhatsApp")');
    await page.waitForSelector('.gn-whatsapp-texto');
    const wt=await page.inputValue('.gn-whatsapp-texto');
    assert.match(wt,/WORSHIP VOCAL FICTÍCIO/);assert.match(wt,/estreitas \[TESTE\]/,'extrato marca a ficha fictícia');assert.ok(!wt.includes('Tecladista fictício')&&!wt.includes('Integrante fictício em rascunho'),'sem outro ministério nem rascunho');
    // Retirada: rascunho direto; publicada pede motivo.
    await page.click('.gn-equipe-item[data-resposta=rascunho] >> text=Retirar');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='escala_remover'&&c[1].designacao==='d2'&&c[1].motivo===null));
    await page.click('.gn-equipe-item[data-resposta=pendente] >> text=Retirar');
    assert.equal(await page.getAttribute('input[name=motivo]','required'),'');
    assert.ok(!(await page.evaluate(()=>window.chamadas.some(c=>c[0]==='escala_remover'&&c[1].designacao==='d1'))));
    await layout('gestão');
    // Erro do servidor na publicação aparece sem quebrar a tela.
    await page.goto(origin+'/teste.html?perfil=bloqueio');
    await page.waitForSelector('.gn-escala-estado');
    await page.click('#alvo button:has-text("Publicar escala do")');
    await page.waitForFunction(()=>document.getElementById('aviso').textContent.includes('Revise antes de publicar'));
    // Leitura: sem ações.
    await page.goto(origin+'/teste.html?perfil=leitor');
    await page.waitForSelector('.gn-escala-estado');
    assert.equal(await page.$$eval('#alvo button',b=>b.filter(x=>/Designar|Publicar|Retirar|Compartilhar/.test(x.textContent)).length),0);
    await page.goto(origin+'/teste.html?perfil=vazio');
    await page.waitForFunction(()=>document.getElementById('alvo').textContent.includes('Nenhuma ocorrência na Agenda'));
    // Minha escala: confirmar ou recusar; visão do culto integrada.
    await page.goto(origin+'/teste.html?modo=minha');
    await page.waitForSelector('.gn-escala-estado');
    const mt=await page.textContent('#alvo');
    assert.match(mt,/Aguardando sua confirmação até/);assert.match(mt,/Confirmada/);
    assert.equal(await page.$$eval('.gn-equipe-item[data-resposta=pendente] button',b=>b.map(x=>x.textContent).join('|')),'Confirmar|Recusar|Propor permuta|Ver escala do culto|Repertório');
    assert.equal(await page.$$eval('.gn-equipe-item[data-resposta=confirmada] button',b=>b.map(x=>x.textContent).join('|')),'Recusar|Propor permuta|Ver escala do culto|Repertório');
    await page.click('.gn-equipe-item[data-resposta=pendente] >> text=Confirmar');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='escala_responder'&&c[1].designacao==='m1'&&c[1].resposta==='confirmada'));
    await page.click('.gn-equipe-item[data-resposta=pendente] >> text=Ver escala do culto');
    await page.waitForFunction(()=>document.getElementById('alvo').textContent.includes('Tecladista fictício · Teclado fictício'));
    // Permutas (A09 §14): recebidas com aceitar/recusar; enviadas com cancelar; proposta só com opções já validadas.
    assert.match(mt,/Colega que propõe propõe trocar/);assert.match(mt,/Você assume: Culto fictício de quarta/);
    assert.match(mt,/Proposta a Colega antigo: .*Sem efeito · Designação trocada em outra permuta/);
    await page.click('text=Aceitar permuta');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='escala_permuta_responder'&&c[1].permuta==='pr'&&c[1].aceitar===true));
    await page.click('text=Recusar permuta');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='escala_permuta_responder'&&c[1].permuta==='pr'&&c[1].aceitar===false));
    await page.click('text=Cancelar proposta');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='escala_permuta_cancelar'&&c[1].permuta==='pe'));
    await page.click('.gn-equipe-item[data-resposta=pendente] >> text=Propor permuta');
    await page.waitForSelector('select[name=outra]');
    await page.click('form button[type=submit]:text-is("Enviar proposta")');
    assert.match(await page.textContent('#aviso'),/Selecione com quem trocar/);
    await page.selectOption('select[name=outra]','o9');
    await page.click('form button[type=submit]:text-is("Enviar proposta")');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='escala_permuta_solicitar'&&c[1].designacao==='m1'&&c[1].outra==='o9'));
    await layout('minha escala');
    await page.goto(origin+'/teste.html?modo=minha&perfil=semtroca');
    await page.waitForSelector('.gn-escala-estado');
    await page.click('.gn-equipe-item[data-resposta=pendente] >> text=Propor permuta');
    await page.waitForFunction(()=>document.getElementById('alvo').textContent.includes('Nenhuma troca possível agora'));
    await page.goto(origin+'/teste.html?modo=minha&perfil=vazio');
    await page.waitForFunction(()=>document.getElementById('alvo').textContent.includes('Nenhuma escala publicada para você'));
    assert.deepEqual(externos,[],'sem chamadas externas');
    console.log(nome+': OK');
    await context.close();
  }catch(error){failures.push(nome+': '+error.message);}
}
await browser.close();server.close();
if(failures.length){console.error(failures.join('\n'));process.exit(1);}
console.log('Escala do culto, Minha escala e permutas · Worship B2/B3: OK');
