// Teatro V01 · painel, apresentações, elenco, ensaios, agenda e histórico (módulo isolado, RPCs simulados, dados fictícios, sem rede).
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
<link rel="stylesheet" href="/app.css"><link rel="stylesheet" href="/connect.css"><link rel="stylesheet" href="/ds21.css"><main class="gn-content" id="alvo"></main><p id="aviso" role="status"></p>
<script src="/teste-boot.js"></script><script src="/teatro.js"></script><script src="/teste-monta.js"></script>`;
const boot=`const el=(t,p={},c=[])=>{const x=document.createElement(t);for(const[k,v]of Object.entries(p)){if(k==='class')x.className=v;else if(k==='text')x.textContent=v;else if(k.startsWith('on'))x.addEventListener(k.slice(2),v);else if(v!=null)x.setAttribute(k,String(v))}for(const ch of c)if(ch!=null)x.append(ch instanceof Node?ch:document.createTextNode(String(ch)));return x};
const notify=m=>{document.getElementById('aviso').textContent=m||''};
const button=(label,fn,secondary=true)=>el('button',{type:'button',class:secondary?'secondary small':'small',onclick:fn,text:label});
const panel=(label,children=[])=>el('section',{class:'gn-panel'},[el('h2',{text:label}),...children]);
const field=(label,name,type='text',value='',attrs={})=>{const i=el('input',{name,type,value,...attrs});return el('label',{class:'gn-field'},[el('span',{text:label}),i])};
const sel=(label,name,options,value='')=>{const i=el('select',{name},options.map(o=>el('option',{value:o[0],text:o[1]})));i.value=String(value??'');return el('label',{class:'gn-field'},[el('span',{text:label}),i])};
const form=(fields,label,action)=>{const f=el('form',{class:'gn-form'},[...fields,el('button',{type:'submit',class:'small',text:label})]);f.addEventListener('submit',async e=>{e.preventDefault();notify('');try{await action(Object.fromEntries(new FormData(f)))}catch(err){notify(err.message)}});return f};
const moduleTabs=(label,active,items,go)=>el('nav',{class:'gn-module-tabs','aria-label':label},items.map(([id,name])=>{const b=button(name,()=>go(id),active!==id);if(active===id)b.setAttribute('aria-current','page');return b}));
const metrics=items=>el('div',{class:'gn-stats'},items.map(([n,v])=>el('div',{class:'gn-stat'},[el('span',{text:n}),el('strong',{text:String(v)})])));
window.chamadas=[];
const q=new URLSearchParams(location.search);
const perfil=q.get('perfil')||'lider';
const dia=n=>new Date(Date.now()+n*864e5).toISOString().slice(0,10);
const futuro=new Date(Date.now()+5*864e5).toISOString();
const agenda={ocorrencias:[{id:'o1',titulo:'Culto fictício de domingo',estado:'confirmada',inicio_local:dia(5)+'T19:00:00',fim_local:dia(5)+'T21:00:00',inicio_utc:futuro},
  {id:'o2',titulo:'Ensaio · Teatro',estado:'confirmada',inicio_local:dia(2)+'T19:00:00',inicio_utc:futuro},
  {id:'o3',titulo:'Culto fictício cancelado',estado:'cancelada',inicio_local:dia(5)+'T08:00:00',inicio_utc:futuro}]};
const integrantes=[{pessoa_id:'p1',nome:'Atriz fictícia com nome comprido para quebrar linha em telas estreitas',pendencias:[]},
  {pessoa_id:'p2',nome:'Ator fictício',pendencias:[]},
  {pessoa_id:'p3',nome:'Menor fictício',pendencias:['Autorização do responsável legal para o serviço']}];
const painel={lideranca:[{nome:'Líder fictício',classe:'principal'}],integrantes,
  apresentacoes:perfil==='vazio'?[]:[{apresentacao_id:'a1',titulo:'Peça fictícia de Natal',estado:'prevista',propria:false,versao:2,vinculo:{titulo:'Culto fictício de domingo'},
      inicio_local:dia(5)+'T19:00:00',fim_local:dia(5)+'T21:00:00',observacoes:'Figurino fictício',elenco:[{pessoa_id:'p1',nome:'Atriz fictícia'}]},
    {apresentacao_id:'a2',titulo:'Esquete fictício própria',estado:'prevista',propria:true,versao:1,vinculo:null,inicio_local:dia(9)+'T15:00:00',fim_local:dia(9)+'T16:00:00',elenco:[]},
    {apresentacao_id:'a3',titulo:'Apresentação fictícia cancelada',estado:'cancelada',propria:true,versao:3,vinculo:null,inicio_local:dia(4)+'T10:00:00',fim_local:dia(4)+'T11:00:00',motivo:'Chuva fictícia',elenco:[]}],
  historico:[{quando:new Date().toISOString(),acao:'apresentacao_elenco_definir',registro:'Peça fictícia de Natal',ator:'Líder fictício'},{quando:new Date().toISOString(),acao:'acao_desconhecida'}]};
const ep={espacos:[{id:'e1',nome:'Sala fictícia'}],ensaios:[
  {ensaio_id:'en1',titulo:'Ensaio fictício da peça',codigos:['teatro'],estado:'homologado',inicio_local:dia(3)+'T19:00:00',fim_local:dia(3)+'T21:00:00',local:'Praça fictícia, 100',local_externo:'Praça fictícia, 100',
    apresentacao:{titulo:'Peça fictícia de Natal'},convocados:1,pode_cancelar:true},
  {ensaio_id:'en2',titulo:'Ensaio do Worship',codigos:['worship_vocal'],estado:'homologado',inicio_local:dia(3)+'T19:00:00',fim_local:dia(3)+'T21:00:00',convocados:3,pode_cancelar:true}]};
const rpc=async(nome,args)=>{window.chamadas.push([nome,args]);
  if(nome==='teatro_painel'){if(perfil==='terceiro')throw Error('Acesso negado');return painel;}
  if(nome==='ensaios_painel')return ep;
  if(nome==='agenda_consultar')return agenda;
  if(nome==='ensaio_salvar'&&perfil==='conflito')throw Error('O espaço já está ocupado em 01/01/2027');
  return 'ok';};
const state={tab:q.get('aba')||'painel'};
window.monta=()=>{const alvo=document.getElementById('alvo');const service={rpc,notify,op:()=>'op-'+window.chamadas.length,reload:()=>window.monta()};
  return window.genesisTeatro({target:alvo,campus:'b',local:'Campus fictício',isCurrent:()=>true,ui:{el,button,panel,field,sel,form,moduleTabs,metrics},service,state})};`;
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
const cenarios=(process.env.DBG?[['1440 px',{viewport:{width:1440,height:900}}]]:null)||[['iPhone 13',{...devices['iPhone 13']}],['320 px',{viewport:{width:320,height:640}}],['390 px',{viewport:{width:390,height:844}}],['1440 px',{viewport:{width:1440,height:900}}]];
const ultima=(page,nome)=>page.evaluate(n=>window.chamadas.filter(c=>c[0]===n).at(-1)?.[1]??null,nome);
const d=n=>new Date(Date.now()+n*864e5).toISOString().slice(0,10);
for(const [nome,opts] of cenarios){
  try{
    const context=await browser.newContext(opts);
    const page=await context.newPage();
    page.on('pageerror',e=>failures.push(nome+': '+e.message));
    const externos=[];
    await context.route('**/*',route=>route.request().url().startsWith(origin)?route.continue():(externos.push(route.request().url()),route.abort()));
    const layout=async rotulo=>{
      assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),'sem overflow '+rotulo);
      const pequenos=await page.$$eval('#alvo button, #alvo select, #alvo input:not([type=checkbox])',x=>x.filter(b=>b.offsetParent&&b.getBoundingClientRect().height<44).map(b=>b.textContent||b.name));
      assert.deepEqual(pequenos,[],'alvos >= 44 px '+rotulo);
    };
    const aba=async rotulo=>{await page.click('nav.gn-module-tabs button:text-is("'+rotulo+'")');await page.waitForSelector('nav.gn-module-tabs button[aria-current=page]:text-is("'+rotulo+'")');};
    // Painel: métricas, próxima apresentação vinculada e liderança.
    await page.goto(origin+'/teste.html');
    await page.waitForSelector('.gn-teatro .gn-stats');
    const painelTxt=await page.textContent('#alvo');
    assert.match(painelTxt,/Apresentações previstas2/);assert.match(painelTxt,/Elenco da próxima apresentação1/);assert.match(painelTxt,/Ensaios agendados1/);
    assert.match(painelTxt,/Vinculada a: Culto fictício de domingo/);assert.match(painelTxt,/Liderança principal: Líder fictício/);
    await layout('painel');
    // Apresentações: própria exige horário; vinculada usa a ocorrência sem nova agenda; edição envia versão; cancelamento exige motivo.
    await aba('Apresentações');
    assert.deepEqual(await page.$$eval('select[name=vinculo] option',o=>o.map(x=>x.textContent.replace(/^.*· /,''))),['atividade própria','Culto fictício de domingo']);
    await page.fill('input[name=titulo]','Nova peça fictícia');
    await page.click('form button[type=submit]:text-is("Registrar apresentação")');
    await page.waitForFunction(()=>document.getElementById('aviso').textContent.includes('Informe a data e os horários da apresentação'));
    await page.fill('input[name=data]',d(10));await page.fill('input[name=inicio]','18:00');await page.fill('input[name=fim]','17:00');
    await page.click('form button[type=submit]:text-is("Registrar apresentação")');
    await page.waitForFunction(()=>document.getElementById('aviso').textContent.includes('O término deve ser depois do início'));
    await page.fill('input[name=fim]','19:30');
    await page.click('form button[type=submit]:text-is("Registrar apresentação")');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='apresentacao_salvar'));
    let s=(await ultima(page,'apresentacao_salvar')).dados;
    assert.equal(s.inicio,d(10)+'T18:00');assert.equal(s.fim,d(10)+'T19:30');assert.equal(s.ocorrencia_id,undefined);
    await page.waitForFunction(()=>document.getElementById('aviso').textContent.includes('Monte o elenco'));
    await page.fill('input[name=titulo] >> nth=0','Peça vinculada fictícia');
    await page.selectOption('select[name=vinculo]',{index:1});
    await page.click('form button[type=submit]:text-is("Registrar apresentação")');
    await page.waitForFunction(()=>window.chamadas.filter(c=>c[0]==='apresentacao_salvar').length===2);
    s=(await ultima(page,'apresentacao_salvar')).dados;
    assert.equal(s.ocorrencia_id,'o1');assert.equal(s.ocorrencia_dia,d(5));assert.equal(s.inicio,undefined);
    const lista_=await page.textContent('#alvo');
    assert.match(lista_,/Cancelada/);assert.match(lista_,/Motivo: Chuva fictícia/);assert.match(lista_,/Atividade própria/);
    assert.equal(await page.$$eval('[data-estado=cancelada] button',b=>b.length),0,'cancelada sem ações');
    await page.click('[data-estado=prevista] >> nth=1 >> button:text-is("Editar")');
    assert.equal(await page.inputValue('[data-estado=prevista] >> nth=1 >> .gn-equipe-slot input[name=inicio]'),'15:00');
    await page.fill('[data-estado=prevista] >> nth=1 >> .gn-equipe-slot input[name=titulo]','Esquete fictício revisado');
    await page.click('form button[type=submit]:text-is("Salvar alterações")');
    await page.waitForFunction(()=>window.chamadas.filter(c=>c[0]==='apresentacao_salvar').length===3);
    s=(await ultima(page,'apresentacao_salvar')).dados;
    assert.equal(s.apresentacao_id,'a2');assert.equal(s.versao,1);assert.equal(s.titulo,'Esquete fictício revisado');assert.equal(s.inicio,d(9)+'T15:00');
    await page.click('[data-estado=prevista] >> nth=0 >> button:text-is("Editar")');
    assert.equal(await page.$$eval('[data-estado=prevista] >> nth=0 >> .gn-equipe-slot input[name=data]',x=>x.length),0,'vinculada não edita horário');
    await page.click('[data-estado=prevista] >> nth=0 >> button:text-is("Cancelar apresentação")');
    await page.click('form button[type=submit]:text-is("Confirmar cancelamento")');
    assert.equal(await page.evaluate(()=>window.chamadas.some(c=>c[0]==='apresentacao_cancelar')),false,'motivo obrigatório');
    await page.fill('[data-estado=prevista] >> nth=0 >> input[name=motivo]','Cancelamento fictício');
    await page.click('form button[type=submit]:text-is("Confirmar cancelamento")');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='apresentacao_cancelar'&&c[1].apresentacao==='a1'&&c[1].motivo==='Cancelamento fictício'));
    await layout('apresentações');
    // Elenco: pendente desabilitado com o motivo; envio com versão; troca de apresentação.
    await aba('Elenco');
    assert.equal(await page.isChecked('input[name=p_p1]'),true);
    assert.equal(await page.isDisabled('input[name=p_p3]'),true);
    assert.match(await page.textContent('[data-elegivel="0"]'),/Pendente: Autorização do responsável legal/);
    await page.check('input[name=p_p2]');
    await page.click('form button[type=submit]:text-is("Salvar elenco")');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='apresentacao_elenco_definir'));
    const el_=await ultima(page,'apresentacao_elenco_definir');
    assert.deepEqual(el_.pessoas,['p1','p2']);assert.equal(el_.apresentacao,'a1');assert.equal(el_.versao,2);
    await page.selectOption('select[name=apresentacao]','a2');
    await page.waitForFunction(()=>document.querySelector('select[name=apresentacao]')?.value==='a2'&&!document.querySelector('input[name=p_p1]').checked);
    await layout('elenco');
    // Ensaios: local externo obrigatório quando escolhido; convocados ou elenco; espaço interno; só ensaios do Teatro.
    await aba('Ensaios');
    const ens=await page.textContent('#alvo');
    assert.match(ens,/Local externo: Praça fictícia, 100/);assert.match(ens,/Apresentação: Peça fictícia de Natal/);assert.doesNotMatch(ens,/Ensaio do Worship/);
    assert.equal(await page.isVisible('input[name=local_externo]'),false);
    await page.fill('input[name=data]',d(3));await page.fill('input[name=inicio]','19:00');await page.fill('input[name=fim]','21:00');
    await page.click('form button[type=submit]:text-is("Registrar ensaio e convocar")');
    await page.waitForFunction(()=>document.getElementById('aviso').textContent.includes('Selecione os convocados'));
    await page.selectOption('select[name=apresentacao]','a1');
    await page.selectOption('select[name=local]','externo');
    assert.equal(await page.isVisible('input[name=local_externo]'),true);
    await page.click('form button[type=submit]:text-is("Registrar ensaio e convocar")');
    await page.waitForFunction(()=>document.getElementById('aviso').textContent.includes('Informe o local externo'));
    await page.fill('input[name=local_externo]','  Teatro fictício municipal  ');
    await page.click('form button[type=submit]:text-is("Registrar ensaio e convocar")');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='ensaio_salvar'));
    let e=(await ultima(page,'ensaio_salvar')).dados;
    assert.deepEqual(e.componentes,['teatro']);assert.equal(e.apresentacao_id,'a1');assert.equal(e.local_externo,'Teatro fictício municipal');assert.equal(e.espaco_id,null);
    assert.equal(e.convocados,undefined,'sem marcação, o servidor usa o elenco');assert.equal(e.inicio,d(3)+'T19:00');assert.equal(e.frequencia,'unica');
    await page.fill('input[name=data]',d(4));await page.fill('input[name=inicio]','08:00');await page.fill('input[name=fim]','09:00');
    await page.selectOption('select[name=local]','e1');await page.check('input[name=c_p2]');
    await page.click('form button[type=submit]:text-is("Registrar ensaio e convocar")');
    await page.waitForFunction(()=>window.chamadas.filter(c=>c[0]==='ensaio_salvar').length===2);
    e=(await ultima(page,'ensaio_salvar')).dados;
    assert.equal(e.espaco_id,'e1');assert.equal(e.local_externo,null);assert.deepEqual(e.convocados,['p2']);assert.equal(e.apresentacao_id,null);
    await page.click('#alvo button:text-is("Cancelar ensaio")');
    await page.fill('.gn-equipe-slot input[name=motivo]','Ensaio fictício cancelado');
    await page.click('form button[type=submit]:text-is("Confirmar cancelamento")');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='ensaio_cancelar'&&c[1].ensaio==='en1'));
    await layout('ensaios');
    // Agenda combinada em ordem; histórico com rótulos.
    await aba('Agenda');
    const ag=await page.$$eval('.gn-teatro-agenda li',x=>x.map(i=>i.textContent));
    assert.equal(ag.length,3);assert.match(ag[0],/Ensaio · Ensaio fictício da peça/);assert.match(ag[0],/Local externo: Praça fictícia/);
    assert.match(ag[1],/Apresentação · Peça fictícia de Natal/);assert.match(ag[2],/Apresentação · Esquete fictício própria/);
    await layout('agenda');
    await aba('Histórico');
    const h=await page.textContent('#alvo');
    assert.match(h,/Elenco atualizado · Peça fictícia de Natal · Líder fictício/);assert.match(h,/acao_desconhecida/);
    await layout('histórico');
    // Conflito do servidor aparece; sem apresentação, elenco orienta; terceiro sem painel.
    await page.goto(origin+'/teste.html?perfil=conflito&aba=ensaios');
    await page.waitForSelector('input[name=c_p1]');
    await page.check('input[name=c_p1]');await page.fill('input[name=data]',d(3));await page.fill('input[name=inicio]','19:00');await page.fill('input[name=fim]','21:00');
    await page.click('form button[type=submit]:text-is("Registrar ensaio e convocar")');
    await page.waitForFunction(()=>document.getElementById('aviso').textContent.includes('O espaço já está ocupado'));
    await page.goto(origin+'/teste.html?perfil=vazio&aba=elenco');
    await page.waitForFunction(()=>document.getElementById('alvo').textContent.includes('Registre uma apresentação antes de montar o elenco'));
    await page.goto(origin+'/teste.html?perfil=terceiro');
    await page.waitForFunction(()=>document.getElementById('alvo').textContent.includes('gerido pela liderança vigente'));
    assert.equal(await page.evaluate(()=>window.chamadas.some(c=>c[0]==='ensaios_painel')),false,'negado não consulta mais nada');
    await layout('negado');
    assert.deepEqual(externos,[],'sem chamadas externas');
    console.log(nome+': OK');
    await context.close();
  }catch(error){failures.push(nome+': '+error.message+(process.env.DBG?error.stack:''));}
}
await browser.close();server.close();
if(failures.length){console.error(failures.join('\n'));process.exit(1);}
console.log('Teatro V01 · painel, apresentações, elenco, ensaios, agenda e histórico: OK');
