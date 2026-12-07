// A16 Z1 · tela da Zeladoria (módulo isolado, RPCs simulados, dados fictícios, sem rede).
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
<script src="/teste-boot.js"></script><script src="/zeladoria.js"></script><script src="/teste-monta.js"></script>`;
const boot=`const el=(t,p={},c=[])=>{const x=document.createElement(t);for(const[k,v]of Object.entries(p)){if(k==='class')x.className=v;else if(k==='text')x.textContent=v;else if(k.startsWith('on'))x.addEventListener(k.slice(2),v);else if(v!=null)x.setAttribute(k,String(v))}for(const ch of c)if(ch!=null)x.append(ch instanceof Node?ch:document.createTextNode(String(ch)));return x};
const notify=m=>{document.getElementById('aviso').textContent=m||''};
const button=(label,fn,secondary=true)=>el('button',{type:'button',class:secondary?'secondary small':'small',onclick:fn,text:label});
const panel=(label,children=[])=>el('section',{class:'gn-panel'},[el('h2',{text:label}),...children]);
const field=(label,name,type='text',value='',attrs={})=>{const i=el('input',{name,type,value,...attrs});return el('label',{class:'gn-field'},[el('span',{text:label}),i])};
const sel=(label,name,options,value='')=>{const i=el('select',{name},options.map(o=>el('option',{value:o[0],text:o[1]})));i.value=String(value??'');return el('label',{class:'gn-field'},[el('span',{text:label}),i])};
const form=(fields,label,action)=>{const f=el('form',{class:'gn-form'},[...fields,el('button',{type:'submit',class:'small',text:label})]);f.addEventListener('submit',async e=>{e.preventDefault();notify('');try{await action(Object.fromEntries(new FormData(f)))}catch(err){notify(err.message)}});return f};
const moduleTabs=(label,active,items,go)=>el('nav',{class:'gn-module-tabs','aria-label':label},items.map(([id,name])=>{const b=button(name,()=>go(id),active!==id);if(active===id)b.setAttribute('aria-current','page');return b}));
const metrics=items=>el('div',{class:'gn-stats'},items.map(([n,v,t])=>el('div',{class:'gn-stat','data-tone':t||'orange'},[el('span',{text:n}),el('strong',{text:String(v??'—')})])));
const table=(h,rows)=>el('div',{class:'gn-scroll'},[el('table',{},[el('thead',{},[el('tr',{},h.map(x=>el('th',{text:x})))]),el('tbody',{},rows.length?rows.map(r=>el('tr',{},r.map(v=>el('td',{},[v instanceof Node?v:String(v??'—')])))):[el('tr',{},[el('td',{colspan:h.length,text:'Nenhum registro encontrado.'})])])])]);
window.confirm=()=>true;window.impressoes=0;window.print=()=>{window.impressoes++;window.relatorioVisivel=!document.querySelector('.gn-zel-relatorio').hidden&&document.body.classList.contains('gn-print-indicadores');window.dispatchEvent(new Event('afterprint'));};
window.chamadas=[];
const perfil=new URLSearchParams(location.search).get('perfil')||'gestor';
const materiais=[{id:'m1',nome:'Papel toalha fictício com nome longo para testar quebra em telas estreitas',descricao:'Folha dupla',unidade:'pacote',saldo:2,minimo:3,abaixo:true},
  {id:'m2',nome:'Desinfetante fictício',descricao:null,unidade:'litro',saldo:0,minimo:0,abaixo:true}];
const conferencia=perfil==='supervisor'?null:{id:'cf',estado:'em_andamento',iniciada_em:'2026-12-01T12:00:00Z',concluida_em:null,
  itens:[{material:'m1',nome:'Papel toalha fictício',unidade:'pacote',saldo_sistema:2,contagem:1,divergencia:-1},{material:'m2',nome:'Desinfetante fictício',unidade:'litro',saldo_sistema:0,contagem:null,divergencia:null}]};
const ctx={perfil:{gestor:perfil==='gestor',contagem:perfil==='contagem',supervisor:perfil==='supervisor'},hoje:'2026-12-07',competencia:'2026-12-01',
  dia_conferencia:31,dia_efetivo:31,conferencia_pendente:false,materiais,conferencia,
  historico_conferencias:perfil==='contagem'?[]:[{id:'h1',competencia:'2026-11-01',estado:'concluida',concluida_em:'2026-11-30T15:00:00Z',divergencias:2}],
  integrantes:perfil==='gestor'?[{pessoa:'p1',nome:'Integrante fictício 1',contagem:true},{pessoa:'p2',nome:'Integrante fictício 2',contagem:false}]:null};
const rpc=async(nome,args)=>{window.chamadas.push([nome,args]);
  if(nome==='zeladoria_contexto')return perfil==='nenhum'?{perfil:{gestor:false,contagem:false,supervisor:false}}:ctx;
  if(nome==='zeladoria_patrimonio')return {perfil:{gestor:perfil==='gestor',supervisor:perfil==='supervisor'},espacos:[{id:'e1',nome:'Sala fictícia 1'},{id:'e2',nome:'Sala fictícia 2'}],
    bens:[{id:'b1',codigo:'PAT-000001',descricao:'Cadeira plástica fictícia branca com descrição longa para quebra',valor_aquisicao:null,novo:false,origem:'legado',total:7,
      saldos:[{espaco:'e1',local:'Sala fictícia 1',estado:'bom',quantidade:5},{espaco:null,local:'Templo',estado:'regular',quantidade:2}]}],
    baixas:[{codigo:'PAT-000001',descricao:'Cadeira fictícia',quantidade:1,local:'Sala fictícia 2',estado:'ruim',justificativa:'Quebrada (fictício)',autor:'Líder fictício',em:'2026-12-03T12:00:00Z'}]};
  if(nome==='zeladoria_inventario'){const enc=perfil==='supervisor';return {perfil:{gestor:perfil==='gestor',contagem:perfil==='contagem',supervisor:enc},campus:'Campus fictício',
    competencia:'2026-12-01',situacao:enc?'encerrado':'em_andamento',espacos:[{id:'e1',nome:'Sala fictícia 1'},{id:'e2',nome:'Sala fictícia 2'}],
    bens:enc?null:[{id:'b1',codigo:'PAT-000001',descricao:'Cadeira fictícia'},{id:'b2',codigo:'PAT-000002',descricao:'Mesa fictícia'}],
    inventario:{id:'inv1',competencia:'2026-12-01',estado:enc?'encerrado':'em_andamento',encerrado_em:enc?'2026-12-20T15:00:00Z':null,encerrado_por:enc?'Líder fictício':null,
      itens:[{bem:'b1',codigo:'PAT-000001',descricao:'Cadeira fictícia',valor_aquisicao:89.9,espaco:'e1',local:'Sala fictícia 1',anterior:{bom:5,regular:0,ruim:0},
        contagem:{bom:4,regular:1,ruim:0},inventario_anterior:{bom:5,regular:0,ruim:0},divergente:true,observacao:'Risco (fictício)'},
        {bem:'b2',codigo:'PAT-000002',descricao:'Mesa fictícia',valor_aquisicao:null,espaco:null,local:'Templo',anterior:{bom:0,regular:0,ruim:1},contagem:enc?{bom:0,regular:0,ruim:1}:null,inventario_anterior:null,divergente:false,observacao:null}]},
    historico:perfil==='contagem'?null:[{id:'inv1',competencia:'2026-12-01',estado:enc?'encerrado':'em_andamento',encerrado_em:null,divergencias:1}]};}
  if(nome==='zeladoria_bem_historico')return [{tipo:'cadastro',quantidade:5,origem:null,destino:'Sala fictícia 1 · bom',justificativa:null,autor:'Líder fictício',em:'2026-12-01T12:00:00Z'}];
  if(nome==='zeladoria_movimentos')return [{tipo:'entrada',quantidade:10,saldo_anterior:0,saldo_posterior:10,motivo:null,autor:'Líder fictício',em:'2026-12-02T12:00:00Z'}];
  if(nome==='zeladoria_movimentar'&&args.tipo==='saida'&&args.quantidade>2)throw Error('Saída maior que o saldo disponível (2 pacote).');
  if(nome==='zeladoria_conferencia_concluir')return {campus:'Campus fictício',competencia:'2026-12-01',necessidade:[{nome:'Papel toalha fictício',unidade:'pacote',saldo:1,minimo:3,faltam:2}]};
  return null;};
window.monta=()=>{const alvo=document.getElementById('alvo');return window.genesisZeladoria({target:alvo,campus:'b',local:'Campus fictício',state:window.estado||(window.estado={}),
  isCurrent:()=>true,ui:{el,button,panel,field,sel,form,moduleTabs,metrics,table},service:{rpc,notify,op:()=>'op-'+window.chamadas.length,reload:()=>window.monta()}})};`;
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
const cenarios=[['iPhone 13',{...devices['iPhone 13']}],['320 px',{viewport:{width:320,height:640}}],['1440 px',{viewport:{width:1440,height:900}}]];
const chamou=(page,nome)=>page.evaluate(n=>window.chamadas.filter(c=>c[0]===n).map(c=>c[1]),nome);
for(const [nome,opts] of cenarios){
  try{
    const context=await browser.newContext(opts);
    const externos=[];
    await context.route('**/*',route=>route.request().url().startsWith(origin)?route.continue():(externos.push(route.request().url()),route.abort()));
    const abrir=async perfil=>{const page=await context.newPage();page.on('pageerror',e=>failures.push(nome+' '+perfil+': '+e.message));
      await page.goto(origin+'/teste.html?perfil='+perfil);await page.waitForSelector('.gn-zeladoria');return page;};
    const semOverflow=async(page,o)=>assert.ok(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),'sem overflow '+o);

    // Liderança: estoque com alerta, movimento recusado pelo servidor, cadastro, conferência e extrato.
    let page=await abrir('gestor');
    let texto=await page.textContent('#alvo');
    assert.match(texto,/Alerta de estoque mínimo/);
    assert.match(texto,/No mínimo ou abaixo2/);
    assert.equal(await page.$$eval('.gn-module-tabs button',b=>b.map(x=>x.textContent).join()),'Estoque,Conferência,Inventário,Patrimônio,Contagem');
    await semOverflow(page,'estoque');
    await page.click('button:text-is("Movimentar")');
    assert.equal(await page.inputValue('select[name=tipo]'),'entrada','tipo com padrão');
    await page.selectOption('select[name=tipo]','saida');
    await page.fill('input[name=quantidade]','5');
    await page.click('form button[type=submit]:text-is("Registrar")');
    assert.match(await page.textContent('#aviso'),/Saída maior que o saldo/);
    await page.fill('input[name=nome] >> nth=-1','Sabão fictício');
    await page.fill('input[name=unidade] >> nth=-1','barra');
    await page.fill('input[name=minimo] >> nth=-1','4');
    await page.click('form button[type=submit]:text-is("Cadastrar")');
    const salvo=(await chamou(page,'zeladoria_material_salvar'))[0];
    assert.deepEqual([salvo.material,salvo.nome,salvo.unidade,salvo.minimo],[null,'Sabão fictício','barra',4]);
    assert.equal((await page.$$('button:text-is("Desativar")')).length,1,'desativar só com saldo zero');
    await page.click('.gn-module-tabs button:text-is("Conferência")');
    await page.waitForSelector('.gn-zel-contagem');
    texto=await page.textContent('#alvo');
    assert.match(texto,/1 material\(is\) sem contagem/);
    assert.match(texto,/Conferências anteriores/);
    await page.fill('.gn-zel-contagem >> nth=1','4');
    await page.click('button:text-is("Salvar") >> nth=1');
    const contou=(await chamou(page,'zeladoria_conferencia_contar'))[0];
    assert.deepEqual([contou.conferencia,contou.material,contou.contagem],['cf','m2',4]);
    await page.click('button:text-is("Concluir conferência")');
    await page.waitForSelector('.gn-whatsapp-texto');
    const msg=await page.inputValue('.gn-whatsapp-texto');
    assert.match(msg,/GÊNESIS \| ZELADORIA/);assert.match(msg,/Papel toalha fictício: atual 1 pacote · mínimo 3 · repor 2 pacote/);
    assert.match(msg,/Não é autorização de despesa/);
    assert.match(await page.getAttribute('.gn-whatsapp-abrir','href'),/^https:\/\/wa\.me\/\?text=/);
    await semOverflow(page,'conferência');
    // Inventário (Z3): contar item pendente, incluir bem em outro local, encerrar.
    await page.click('.gn-module-tabs button:text-is("Inventário")');
    await page.waitForSelector('button:text-is("Encerrar inventário")');
    texto=await page.textContent('#alvo');
    assert.match(texto,/1 item\(ns\) sem contagem/);
    assert.match(texto,/4 \/ 1 \/ 0 = 5/);
    await semOverflow(page,'inventário');
    await page.click('button:text-is("Contar")');
    await page.fill('input[name=bom] >> nth=0','0');await page.fill('input[name=regular] >> nth=0','0');await page.fill('input[name=ruim] >> nth=0','1');
    await page.click('form button[type=submit]:text-is("Registrar contagem")');
    const ic=(await chamou(page,'zeladoria_inventario_contar'))[0];
    assert.deepEqual([ic.inventario,ic.bem,ic.espaco,ic.bom,ic.regular,ic.ruim],['inv1','b2',null,0,0,1]);
    await page.waitForSelector('#aviso:text-is("Contagem registrada.")');
    await page.click('summary:text-is("Bem encontrado em outro local")');
    await page.selectOption('select[name=bem]','b2');await page.selectOption('select[name=local]','e2');
    await page.fill('details input[name=bom]','2');
    await page.click('form button[type=submit]:text-is("Incluir no inventário")');
    const ic2=(await chamou(page,'zeladoria_inventario_contar'))[1];
    assert.deepEqual([ic2.bem,ic2.espaco,ic2.bom,ic2.regular,ic2.ruim],['b2','e2',2,0,0]);
    await page.waitForSelector('#aviso:text-is("Item incluído.")');
    await page.click('button:text-is("Encerrar inventário")');
    assert.equal((await chamou(page,'zeladoria_inventario_encerrar'))[0].inventario,'inv1');
    await page.waitForSelector('#aviso:text-is("Inventário encerrado.")');
    // Patrimônio (Z2): transferência com origem do saldo, baixa com justificativa, cadastro com quantidades por conservação.
    await page.click('.gn-module-tabs button:text-is("Patrimônio")');
    await page.waitForSelector('text=PAT-000001');
    await semOverflow(page,'patrimônio');
    await page.click('button:text-is("Transferir")');
    assert.deepEqual(await page.$$eval('select[name=origem] option',o=>o.map(x=>x.value)),['e1|bom','|regular']);
    await page.selectOption('select[name=origem]','|regular');
    await page.fill('input[name=quantidade]','2');
    await page.selectOption('select[name=destino]','e2');
    await page.selectOption('select[name=estado]','ruim');
    await page.click('form button[type=submit]:text-is("Transferir")');
    const tr=(await chamou(page,'zeladoria_bem_transferir'))[0];
    assert.deepEqual([tr.bem,tr.quantidade,tr.espaco_origem,tr.estado_origem,tr.espaco_destino,tr.estado_destino],['b1',2,null,'regular','e2','ruim']);
    await page.waitForSelector('#aviso:text-is("Transferência registrada.")');
    await page.click('button:text-is("Baixar")');
    await page.fill('input[name=quantidade]','1');
    await page.fill('input[name=justificativa]','Quebrada sem conserto');
    await page.click('form button[type=submit]:text-is("Registrar baixa")');
    const bx=(await chamou(page,'zeladoria_bem_baixar'))[0];
    assert.deepEqual([bx.espaco,bx.estado,bx.quantidade,bx.justificativa],['e1','bom',1,'Quebrada sem conserto']);
    await page.waitForSelector('#aviso:text-is("Baixa registrada.")');
    await page.fill('input[name=descricao] >> nth=-1','Mesa dobrável fictícia');
    await page.selectOption('select[name=local] >> nth=-1','e2');
    await page.fill('input[name=bom] >> nth=-1','3');
    await page.fill('input[name=ruim] >> nth=-1','1');
    await page.click('form button[type=submit]:text-is("Cadastrar bem")');
    const cb=(await chamou(page,'zeladoria_bem_salvar'))[0];
    assert.deepEqual([cb.bem,cb.descricao,cb.valor,cb.novo,cb.saldos.map(x=>x.espaco+':'+x.estado+':'+x.quantidade).join()],
      [null,'Mesa dobrável fictícia',null,false,'e2:bom:3,e2:regular:0,e2:ruim:1']);
    await page.click('.gn-module-tabs button:text-is("Contagem")');
    await page.click('button:text-is("Designar")');
    const des=(await chamou(page,'zeladoria_designar'))[0];
    assert.deepEqual([des.pessoa,des.atividade,des.ativo],['p2','contagem',true]);
    await page.close();

    // Integrante designado: só a conferência, conta e não conclui nem movimenta.
    page=await abrir('contagem');
    texto=await page.textContent('#alvo');
    assert.equal((await page.$$('.gn-module-tabs button[aria-current=page]')).length,1);
    assert.equal(await page.textContent('.gn-module-tabs [aria-current=page]'),'Conferência');
    assert.equal((await page.$$('button:text-is("Concluir conferência")')).length,0);
    assert.equal((await page.$$('button:text-is("Salvar dia")')).length,0);
    assert.ok(!/Conferências anteriores/.test(texto));
    assert.equal((await page.$$('.gn-zel-contagem')).length,2);
    await page.click('.gn-module-tabs button:text-is("Estoque")');
    await page.waitForSelector('text=Consulta. Saldo e mínimo');
    assert.equal((await page.$$('button:text-is("Movimentar")')).length,0);
    await semOverflow(page,'contagem');
    await page.close();

    // Supervisão: consulta e histórico, sem formulários.
    page=await abrir('supervisor');
    assert.equal((await page.$$('form')).length,0,'sem formulários');
    await page.click('button:text-is("Histórico") >> nth=0');
    await page.waitForSelector('text=Líder fictício');
    // Inventário encerrado: consulta, PDF com o relatório visível só na impressão.
    await page.click('.gn-module-tabs button:text-is("Inventário")');
    await page.waitForSelector('button:text-is("Exportar PDF")');
    assert.equal((await page.$$('button:text-is("Contar"), button:text-is("Encerrar inventário"), form')).length,0,'inventário só consulta');
    assert.equal(await page.isHidden('.gn-zel-relatorio'),true);
    await page.click('button:text-is("Exportar PDF")');
    assert.deepEqual(await page.evaluate(()=>[window.impressoes,window.relatorioVisivel]),[1,true]);
    assert.equal(await page.isHidden('.gn-zel-relatorio'),true,'relatório oculto após imprimir');
    const rel=await page.textContent('.gn-zel-relatorio');
    assert.match(rel,/Campus fictício · competência 12\/2026 · encerrado/);assert.match(rel,/R\$\s?89,90/);
    await page.click('.gn-module-tabs button:text-is("Patrimônio")');
    await page.waitForSelector('text=PAT-000001');
    assert.equal((await page.$$('button:text-is("Transferir"), button:text-is("Baixar"), form')).length,0,'patrimônio só consulta');
    assert.match(await page.textContent('#alvo'),/Quebrada \(fictício\)/);
    await page.click('.gn-module-tabs button:text-is("Conferência")');
    await page.waitForSelector('text=A liderança ainda não iniciou');
    assert.equal((await page.$$('button:text-is("Iniciar conferência")')).length,0);
    await page.close();

    // Sem perfil: mensagem, nada mais.
    page=await abrir('nenhum');
    assert.match(await page.textContent('#alvo'),/não tem liderança, designação de contagem ou supervisão/);
    assert.equal((await page.$$('table')).length,0);
    await page.close();

    assert.deepEqual(externos,[],'sem chamadas externas');
    console.log(nome+': OK');
    await context.close();
  }catch(error){failures.push(nome+': '+error.message);}
}
await browser.close();server.close();
if(failures.length){console.error(failures.join('\n'));process.exit(1);}
console.log('Zeladoria · A16 Z1 a Z3: OK');
