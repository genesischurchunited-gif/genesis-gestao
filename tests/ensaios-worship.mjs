// Worship B5b · Ensaios do Worship, Meus ensaios e proposta do Condutor (módulo isolado, RPCs simulados, dados fictícios, sem rede).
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
<script src="/teste-boot.js"></script><script src="/repertorio.js"></script><script src="/ensaios.js"></script><script src="/teste-monta.js"></script>`;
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
const dia=n=>new Date(Date.now()+n*864e5).toISOString().slice(0,10);
const futuro=new Date(Date.now()+3*864e5).toISOString();
const agenda={ocorrencias:[{id:'o1',titulo:'Culto fictício de domingo',estado:'confirmada',inicio_local:dia(3)+'T19:00:00',fim_local:dia(3)+'T21:00:00',inicio_utc:futuro},
  {id:'o2',titulo:'Ensaio · Worship conjunto',estado:'confirmada',inicio_local:dia(2)+'T19:00:00',inicio_utc:futuro},
  {id:'o3',titulo:'Culto fictício cancelado',estado:'cancelada',inicio_local:dia(3)+'T08:00:00',inicio_utc:futuro}]};
const pessoas=[{pessoa_id:'p5',nome:'Integrante fictício com nome comprido para quebrar linha em telas estreitas',justificativa:'Compromisso fictício de trabalho',presenca:null},
  {pessoa_id:'p6',nome:'Tecladista fictício',justificativa:null,presenca:'presente'}];
const painel={pode_homologar:perfil==='lider',componentes:perfil==='instrumental'?[{codigo:'worship_instrumental',nome:'Worship Instrumental'}]:[{codigo:'worship_vocal',nome:'Worship Vocal'}],
  espacos:[{id:'e1',nome:'Sala fictícia',compartilhavel:false}],
  ensaios:[{ensaio_id:'en1',titulo:'Worship conjunto',estado:'homologado',ministerios:['Worship Instrumental','Worship Vocal'],culto:{id:'o1',dia:dia(3),titulo:'Culto fictício de domingo'},
      local:'Sala fictícia',inicio_local:dia(2)+'T19:00:00',fim_local:dia(2)+'T21:00:00',frequencia:'unica',proposto_por:'Líder fictício',homologado_por:'Líder fictício',
      pode_homologar:false,pode_cancelar:true,convocados:3,datas:[{dia:dia(2),pode_registrar:false,pessoas}]},
    {ensaio_id:'en2',titulo:'Instrumental semanal fictício',estado:'homologado',ministerios:['Worship Instrumental'],culto:null,local:null,inicio_local:dia(0)+'T08:00:00',fim_local:dia(0)+'T10:00:00',
      frequencia:'semanal',limite_dia:dia(14),proposto_por:'Líder fictício',homologado_por:'Líder fictício',pode_homologar:false,pode_cancelar:true,convocados:3,
      datas:[{dia:dia(0),pode_registrar:true,pessoas},{dia:dia(7),pode_registrar:false,pessoas:[]}]},
    {ensaio_id:'en3',titulo:'Worship Vocal',estado:'proposto',ministerios:['Worship Vocal'],culto:{id:'o1',dia:dia(3),titulo:'Culto fictício de domingo'},local:'Sala fictícia',
      inicio_local:dia(2)+'T15:00:00',fim_local:dia(2)+'T16:00:00',frequencia:'unica',proposto_por:'Condutor fictício',pode_homologar:perfil==='lider',pode_cancelar:true,convocados:0,datas:[]}]};
const meus=[{ensaio_id:'en1',dia:dia(2),titulo:'Worship conjunto',estado:'homologado',campus_id:'b',campus:'Campus fictício',inicio_local:dia(2)+'T19:00:00',fim_local:dia(2)+'T21:00:00',
    local:'Sala fictícia',ministerios:['Worship Instrumental','Worship Vocal'],culto:{id:'o1',dia:dia(3),titulo:'Culto fictício de domingo'},justificativa:null,pode_justificar:true},
  {ensaio_id:'en2',dia:dia(7),titulo:'Instrumental semanal fictício',estado:'homologado',campus_id:'b',campus:'Campus fictício',inicio_local:dia(7)+'T08:00:00',fim_local:dia(7)+'T10:00:00',
    ministerios:['Worship Instrumental'],culto:null,justificativa:'Viagem fictícia',pode_justificar:true},
  {ensaio_id:'en4',dia:dia(2),titulo:'Worship Vocal',estado:'recusado',campus_id:'b',campus:'Campus fictício',inicio_local:dia(2)+'T13:00:00',fim_local:dia(2)+'T14:00:00',
    ministerios:['Worship Vocal'],culto:{id:'o1',dia:dia(3),titulo:'Culto fictício de domingo'},proposta:true,motivo:'Horário fictício indisponível',pode_cancelar:false},
  {ensaio_id:'en5',dia:dia(2),titulo:'Worship Vocal',estado:'proposto',campus_id:'b',campus:'Campus fictício',inicio_local:dia(2)+'T11:00:00',fim_local:dia(2)+'T12:00:00',
    ministerios:['Worship Vocal'],culto:{id:'o1',dia:dia(3),titulo:'Culto fictício de domingo'},proposta:true,pode_cancelar:true}];
const culto={ocorrencia:{id:'o1',dia:dia(3),titulo:'Culto fictício de domingo',inicio_local:dia(3)+'T19:00:00'},pode_editar:false,pode_homologar:false,urgente:false,
  homologada:{versao_id:'v1',versao:1,homologada_em:new Date().toISOString(),itens:[{tipo:'musica',musica_id:'m1',nome:'Música fictícia',tom:'D'}]},proposta:null,historico:[]};
const rpc=async(nome,args)=>{window.chamadas.push([nome,args]);
  if(nome==='ensaios_painel'){if(perfil==='terceiro')throw Error('Ensaios indisponíveis');return painel;}
  if(nome==='agenda_consultar')return agenda;
  if(nome==='agenda_espacos')return {espacos:[{id:'e1',nome:'Sala fictícia',ativo:true}]};
  if(nome==='meus_ensaios')return perfil==='vazio'?[]:meus;
  if(nome==='repertorio_culto')return culto;
  if(nome==='ensaio_salvar'&&perfil==='conflito')throw Error('O espaço já está ocupado em 01/01/2027');
  return 'ok';};
window.monta=()=>{const alvo=document.getElementById('alvo');const service={rpc,notify,op:()=>'op-'+window.chamadas.length,reload:()=>window.monta()};
  const ui={el,button,panel,field,sel,form,moduleTabs};
  if(q.get('modo')==='meus')return window.genesisMeusEnsaios({target:alvo,isCurrent:()=>true,ui,service,
    abrirRepertorio:(c,o,d)=>{const x=document.createElement('div');alvo.append(x);return window.genesisRepertorioCulto({target:x,campus:c,ocorrencia:o,dia:d,isCurrent:()=>true,ui,service});}});
  if(q.get('modo')==='propor')return window.genesisProporEnsaio({target:alvo,d:{campus_id:'b',ocorrencia_id:'o1',dia:dia(3)},isCurrent:()=>true,ui,service});
  return window.genesisEnsaios({target:alvo,campus:'b',local:'Campus fictício',isCurrent:()=>true,ui,service})};`;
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
      const pequenos=await page.$$eval('#alvo button, #alvo select, #alvo summary, #alvo input:not([type=checkbox])',x=>x.filter(b=>b.offsetParent&&b.getBoundingClientRect().height<44).map(b=>b.textContent||b.name||b.getAttribute('aria-label')));
      assert.deepEqual(pequenos,[],'alvos >= 44 px '+rotulo);
    };
    // Liderança: novo ensaio conjunto vinculado ao culto, com local; cultos sem cancelados nem ensaios.
    await page.goto(origin+'/teste.html');
    await page.waitForSelector('.gn-ensaios .gn-equipe-item');
    assert.deepEqual(await page.$$eval('select[name=culto] option',o=>o.map(x=>x.textContent.replace(/^.*· /,''))),['Sem culto vinculado','Culto fictício de domingo']);
    assert.equal(await page.isChecked('input[name=m_worship_vocal]'),true);
    assert.equal(await page.isChecked('input[name=m_worship_instrumental]'),false);
    await page.check('input[name=m_worship_instrumental]');
    await page.selectOption('select[name=culto]',{index:1});
    await page.fill('input[name=data]',d(2));await page.fill('input[name=inicio]','19:00');await page.fill('input[name=fim]','21:00');
    await page.selectOption('select[name=espaco_id]','e1');
    await page.click('form button[type=submit]:text-is("Cadastrar e homologar ensaio")');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='ensaio_salvar'));
    const s=(await ultima(page,'ensaio_salvar')).dados;
    assert.deepEqual(s.componentes,['worship_vocal','worship_instrumental']);
    assert.equal(s.culto_ocorrencia,'o1');assert.equal(s.culto_dia,d(3));assert.equal(s.inicio,d(2)+'T19:00');assert.equal(s.fim,d(2)+'T21:00');
    assert.equal(s.espaco_id,'e1');assert.equal(s.frequencia,'unica');assert.equal(s.limite_dia,null);
    // Recorrência semanal envia a data final; sem ministério, aviso.
    await page.fill('input[name=data]',d(2));await page.fill('input[name=inicio]','08:00');await page.fill('input[name=fim]','10:00');
    await page.uncheck('input[name=m_worship_vocal]');await page.uncheck('input[name=m_worship_instrumental]');
    await page.click('form button[type=submit]:text-is("Cadastrar e homologar ensaio")');
    await page.waitForFunction(()=>document.getElementById('aviso').textContent.includes('Marque pelo menos um ministério'));
    await page.check('input[name=m_worship_vocal]');
    await page.selectOption('select[name=frequencia]','semanal');await page.fill('input[name=limite_dia]',d(30));
    await page.click('form button[type=submit]:text-is("Cadastrar e homologar ensaio")');
    await page.waitForFunction(()=>window.chamadas.filter(c=>c[0]==='ensaio_salvar').length===2);
    const r=(await ultima(page,'ensaio_salvar')).dados;assert.equal(r.frequencia,'semanal');assert.equal(r.limite_dia,d(30));
    // Lista: estados, justificativa visível, presença só a partir do dia, homologar e recusar a proposta, cancelar com motivo.
    const t=await page.textContent('#alvo');
    assert.match(t,/Homologado/);assert.match(t,/Aguardando homologação/);assert.match(t,/toda semana até/);assert.match(t,/3 convocado\(s\)/);
    await page.click('[data-estado=homologado] >> nth=0 >> summary');
    assert.match(await page.textContent('[data-estado=homologado] >> nth=0'),/Justificativa: Compromisso fictício de trabalho/);
    assert.match(await page.textContent('[data-estado=homologado] >> nth=0'),/A presença é registrada a partir do dia do ensaio/);
    await page.click('[data-estado=homologado] >> nth=1 >> summary >> nth=0');
    await page.selectOption('[data-estado=homologado] >> nth=1 >> select >> nth=0','ausente');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='ensaio_presenca'&&c[1].situacao==='ausente'&&c[1].pessoa==='p5'&&c[1].ensaio==='en2'));
    await page.click('#alvo button:text-is("Homologar ensaio")');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='ensaio_homologar'&&c[1].ensaio==='en3'&&c[1].aprovar===true));
    await page.click('text=Recusar proposta');
    await page.click('form button[type=submit]:text-is("Confirmar recusa")');
    assert.equal(await page.evaluate(()=>window.chamadas.some(c=>c[0]==='ensaio_homologar'&&c[1].aprovar===false)),false,'motivo obrigatório');
    await page.fill('[data-estado=proposto] input[name=motivo]','Horário fictício indisponível');
    await page.click('form button[type=submit]:text-is("Confirmar recusa")');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='ensaio_homologar'&&c[1].aprovar===false&&c[1].motivo==='Horário fictício indisponível'));
    await page.click('[data-estado=homologado] >> nth=0 >> text=Cancelar ensaio');
    await page.fill('[data-estado=homologado] >> nth=0 >> input[name=motivo]','Cancelamento fictício');
    await page.click('form button[type=submit]:text-is("Confirmar cancelamento")');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='ensaio_cancelar'&&c[1].ensaio==='en1'&&c[1].motivo==='Cancelamento fictício'));
    await layout('liderança');
    // Erro de conflito do servidor aparece; Instrumental não homologa; terceiro sem painel.
    await page.goto(origin+'/teste.html?perfil=conflito');
    await page.waitForSelector('.gn-ensaios .gn-equipe-item');
    await page.fill('input[name=data]',d(2));await page.fill('input[name=inicio]','19:00');await page.fill('input[name=fim]','21:00');
    await page.click('form button[type=submit]:text-is("Cadastrar e homologar ensaio")');
    await page.waitForFunction(()=>document.getElementById('aviso').textContent.includes('O espaço já está ocupado'));
    await page.goto(origin+'/teste.html?perfil=instrumental');
    await page.waitForSelector('.gn-ensaios .gn-equipe-item');
    assert.equal(await page.$$eval('#alvo button',b=>b.filter(x=>/Homologar ensaio|Recusar proposta/.test(x.textContent)).length),0);
    await page.goto(origin+'/teste.html?perfil=terceiro');
    await page.waitForFunction(()=>document.getElementById('alvo').textContent.includes('geridos pelas lideranças do Worship'));
    // Meus ensaios: justificar, alterar e retirar; proposta recusada com motivo; cancelar proposta; abrir repertório do culto.
    await page.goto(origin+'/teste.html?modo=meus');
    await page.waitForSelector('[data-ensaio=convocado]');
    const m=await page.textContent('#alvo');
    assert.match(m,/Ausência justificada: Viagem fictícia/);assert.match(m,/Recusado · Horário fictício indisponível/);assert.match(m,/não retira você da escala/);
    await page.click('[data-ensaio=convocado] >> nth=0 >> text=Justificar ausência');
    await page.fill('[data-ensaio=convocado] >> nth=0 >> input[name=texto]','Compromisso fictício');
    await page.click('form button[type=submit]:text-is("Enviar justificativa")');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='ensaio_justificar'&&c[1].ensaio==='en1'&&c[1].texto==='Compromisso fictício'));
    await page.click('[data-ensaio=convocado] >> nth=1 >> text=Retirar justificativa');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='ensaio_justificar'&&c[1].ensaio==='en2'&&c[1].texto===null));
    assert.equal(await page.$$eval('[data-ensaio=proposta] >> nth=0',x=>0).catch(()=>0),0);
    await page.click('[data-ensaio=proposta]:has-text("Aguardando homologação") >> text=Cancelar proposta');
    await page.fill('[data-ensaio=proposta] input[name=motivo]','Proposta fictícia retirada');
    await page.click('form button[type=submit]:text-is("Confirmar cancelamento")');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='ensaio_cancelar'&&c[1].ensaio==='en5'));
    await page.click('[data-ensaio=convocado] >> nth=0 >> text=Repertório');
    await page.waitForFunction(()=>document.getElementById('alvo').textContent.includes('Versão homologada 1'));
    await layout('meus ensaios');
    await page.goto(origin+'/teste.html?modo=meus&perfil=vazio');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='meus_ensaios'));
    assert.equal((await page.textContent('#alvo')).trim(),'');
    // Condutor: proposta do próprio culto, conjunto opcional, com local.
    await page.goto(origin+'/teste.html?modo=propor');
    await page.waitForSelector('input[name=conjunto]');
    await page.check('input[name=conjunto]');
    await page.fill('input[name=data]',d(2));await page.fill('input[name=inicio]','15:00');await page.fill('input[name=fim]','16:00');
    await page.selectOption('select[name=espaco_id]','e1');
    await page.click('form button[type=submit]:text-is("Enviar proposta de ensaio")');
    await page.waitForFunction(()=>window.chamadas.some(c=>c[0]==='ensaio_salvar'));
    const p=(await ultima(page,'ensaio_salvar'));
    assert.deepEqual(p.dados.componentes,['worship_vocal','worship_instrumental']);assert.equal(p.dados.culto_ocorrencia,'o1');assert.equal(p.campus,'b');assert.equal(p.dados.frequencia,'unica');
    await layout('proposta');
    assert.deepEqual(externos,[],'sem chamadas externas');
    console.log(nome+': OK');
    await context.close();
  }catch(error){failures.push(nome+': '+error.message+(process.env.DBG?error.stack:''));}
}
await browser.close();server.close();
if(failures.length){console.error(failures.join('\n'));process.exit(1);}
console.log('Ensaios do Worship, Meus ensaios e proposta do Condutor · Worship B5b: OK');
