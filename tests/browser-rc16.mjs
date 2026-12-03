import assert from 'node:assert/strict';
import {readFile,mkdtemp,rm} from 'node:fs/promises';
import {createServer} from 'node:http';
import {spawn} from 'node:child_process';
import {join,extname} from 'node:path';
import {tmpdir} from 'node:os';
import {setTimeout as sleep} from 'node:timers/promises';

const dir=await mkdtemp(join(tmpdir(),'genesis-test-'));
const server=createServer(async (req,res)=>{
  const path=new URL(req.url,'http://localhost').pathname;
  const asset=path.endsWith('/')?path+'index.html':path;
  try{
    const data=await readFile((process.env.GENESIS_PUBLIC_DIR || 'public')+asset);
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
window.factors=[{id:'principal',status:'verified'}];
window.impactos=[{
  impacto_id:'11111111-aaaa-4111-8111-111111111111', regra_codigo:'PESSOAS-TESTE',
  processo:'Fluxo de teste', alteracao:'Alteração fictícia', documento:'Documento de teste',
  versao_anterior:'1', nova_versao:'2', responsavel_revisao:'A designar',
  data_alteracao:'2026-12-02', situacao:'necessita_revisao', versao_revisao:1
}];
window.supabase={
  createClient(endpoint,key){
    window.testRequests.push(['endpoint',endpoint,key.startsWith('sb_publishable_')]);
    const campus=[{campus_id:'bahia',codigo:'bahia',nome:'Gênesis Bahia',ler:true,escrever:true},{campus_id:'rio',codigo:'rio',nome:'Gênesis Rio',ler:true,escrever:true}];
    const publicForm=location.pathname==='/autocadastro/';
    return {
      auth:{
        mfa:{
          listFactors:async()=>({data:{totp:window.factors.filter(f=>f.status==='verified')}}),
          enroll:async()=>{
            window.factors.push({id:'reserva',status:'unverified'});
            window.testRequests.push(['mfa-enroll','reserva']);
            return {data:{id:'reserva',totp:{secret:'CHAVEFICTICIA'}}};
          },
          challengeAndVerify:async({factorId,code})=>{
            window.testRequests.push(['mfa-verify',factorId]);
            if(code!=='123456')return {error:{message:'Código incorreto'}};
            window.factors.find(f=>f.id===factorId).status='verified';
            return {};
          }
        },
        getUser:async()=>({data:{user:{email:'teste@example.invalid',email_confirmed_at:'2026-12-01'}}}),
        signInWithPassword:async()=>({data:{session:true}}),onAuthStateChange:()=>{},signOut:async()=>({}),
        resetPasswordForEmail:async(mail,opts)=>{testRequests.push(['recovery',mail,opts]);return {};}},
      from(name){return {select:()=>({order:async()=>({data:name==='eixos'?
        [{eixo_id:'axis',codigo:'adoracao',nome:'Adoração & Presença'}]:[{eixo_id:'axis',codigo:'worship',nome:'Genesis Worship'}]})})};},
      rpc:async function(name,args){
        if(name==='contexto_sessao_aplicacao'){
          const dados=await Promise.all(['contexto_pessoas','contexto_ficha_pessoas','campus_mapa_institucional','contexto_modo_sessao'].map(n=>this.rpc(n)));
          return {data:Object.fromEntries(['pessoas','ficha','campus_mapa','modo'].map((k,i)=>[k,dados[i].data]))};
        }
        if(name==='comunicacao_contexto')return {data:window.modoRestrito?[]:['bahia','rio']};
        if(name==='comunicacao_minhas_atribuicoes')return {data:[{
          titulo:'Demanda atribuída fictícia',descricao:'Descrição fictícia',finalidade:'Cobertura',tipo:'Transmissão',
          situacao:'em_producao',congregacao:'Gênesis Bahia',atribuida_em:'2026-12-02T11:00:00Z'
        }]};
        if(name==='comunicacao_painel'){
          testRequests.push([name,args]);
          if(window.modoRestrito)return {error:{message:'Painel indisponível'}};
          return {data:{lider:args.campus==='bahia',gestao:true,hoje:'2026-12-03',pessoa:'p1',eixos:[],equipe:[{id:'e1',nome:'Equipe fictícia',papel:'integrante'}],
            demandas:args.campus==='bahia'?(window.demandas||[]):[]}};
        }
        if(name==='comunicacao_indicadores'){
          testRequests.push([name,args]);
          return {data:{totais:{registradas:2,atendidas:1,nao_atendidas:0,pendentes:1,atrasadas:1},horas_medias:36,
            origens:[{nome:'Comunicação · interna',total:2}],solicitantes:[],tipos:[{nome:'Cobertura',total:2}],carga:[],
            filtros:{origens:[{id:'interna',nome:'Comunicação · interna'}],solicitantes:[],tipos:['Cobertura']}
          }};
        }
        if(name==='comunicacao_complementos'){
          testRequests.push([name,args]);
          const demand=window.demandas[0];
          demand.situacao='aguardando_informacoes';demand.versao++;
          demand.historico.unshift({situacao:demand.situacao,data:'2026-12-03T12:00:00Z',autor_nome:'Liderança de teste',mensagem_solicitante:args.mensagem});
          return {data:'d1'};
        }
        if(name==='comunicacao_abrir'){
          testRequests.push([name,args]);
          window.demandas=[{...args,id:'d1',versao:1,situacao:'nova',solicitante_nome:'Conta de teste',responsaveis:[],
            historico:[{situacao:'nova',data:'2026-12-03T12:00:00Z'}]}];
          return {data:'d1'};
        }
        if(name==='comunicacao_triar'){
          testRequests.push([name,args]);
          Object.assign(window.demandas[0],{situacao:args.situacao,prazo_acordado:args.prazo,responsaveis:args.responsaveis,versao:2});
          return {data:'d1'};
        }
        if(name==='gc_alertas_ausencias')return {data:[]};
        if(name==='gc_avisos_visitas')return {data:[{pessoa:'Visitante fictício',gc_origem:'GC fictício A',gc_visitado:'GC RJ fictício',congregacao_visitada:'Gênesis Rio',campus_origem:'bahia',dia:'2026-12-01'}]};
        if(name==='gc_meus_lembretes')return {data:[{nome:'GC fictício A',campus_id:'bahia',dia:'2026-12-01',cobranca:{mensagem:'Primeiro lembrete'}}]};
        if(name==='gc_historico_cobrancas')return {data:[]};
        if(name==='gc_cobrar_encontro'){testRequests.push([name,args]);return {data:'cobranca-1'};}
        if(name==='contexto_modo_sessao')return {data:{genesiano:!!window.modoRestrito,alternavel:true}};
        if(name==='alternar_modo_sessao'){window.modoRestrito=args.genesiano;return {data:{genesiano:args.genesiano}};}
        if(name==='contexto_pessoas'&&window.modoRestrito)return {data:{campus:[],gestao:false}};
        if(name==='contexto_ficha_pessoas'&&window.modoRestrito)return {data:{pessoa:true,admin:[]}};
        if(name==='campus_mapa_institucional'&&window.modoRestrito)return {data:campus.slice(0,1)};

        if(name==='gc_mapa_estrutura'||name==='gc_meus_avisos'||name==='gc_participantes_escopo'||name==='gc_multiplicacoes')return {data:[]};
        if(name==='gc_estrutura')return {data:{admin:true,supervisoes:[],coordenacoes:[],grupos:[
          {id:'gc-a',nome:'GC fictício A',ativo:true,vinculados:19,capacidade_contagem:17,capacidade:16,lideres:[],competencia:5}]}};
        if(name==='gc_diretorio')return {data:[{nome:'GC fictício A',bairro:'Bairro de teste',dia:3,horario:'19:00:00'}]};
        if(name==='gc_pendencias')return {data:[{id:'gc-a',previstos:3,sem_registro:1,realizados:1,nao_realizados:1}]};
        if(name==='gc_encontros')return {data:[{id:'occ-a',dia:'2026-12-01',situacao:'sem_registro',pendente:true,inicio:'2026-12-01T19:00',inicio_utc:'2026-12-01T22:00:00Z'}]};
        if(name==='agenda_espacos')return {data:{gerir:true,excepcao:false,
          espacos:[{id:'a',nome:'Templo fictício',ativo:true,compartilhavel:false},{id:'b',nome:'Sala fictícia',ativo:true}],
          ocupacao:[]}};
        if(name==='agenda_minha')return {data:{compromissos:[],avisos:[]}};
        if(name==='agenda_publico_realizado')return {data:{}};
        if(name==='agenda_publica')return {data:[{titulo:'Culto público de teste',descricao:'Evento fictício',
          inicio:'2027-01-22T18:00:00',campus:'Gênesis Bahia',fuso:'America/Bahia'}]};
        if(name==='agenda_modelos')return {data:[]};

        if(name==='escala_planejamento')return {data:{editavel:true,funcoes:[{id:'f9',nome:'Vocal',ministerio:'Worship'}],necessidades:[]}};
        if(name==='escala_ciclo_mensal')return {data:{mes_servico:'2027-01-01',abertura:'2026-12-21',ajustes:'2026-12-25',publicar_ate:'2026-12-28',fuso:'America/Bahia'}};
        if(name==='agenda_consultar')return {data:{
          campus:campus.find(c=>c.campus_id===args.campus_alvo).nome,fuso:'America/Bahia',hoje:args.de,gerir:true,
          tipos:[{id:'ag1',nome:'Formações',ativo:true,disponivel:true}],
          ocorrencias:[{id:'oc1',titulo:'Formação fictícia',tipo:'Formações',visibilidade:'campus',modalidade:'presencial',estado:'confirmada',
            inicio_local:args.de+'T18:30:00',fim_local:args.de+'T20:00:00',inicio_utc:args.de+'T21:30:00Z',
            fim_utc:args.de+'T23:00:00Z',descricao:'Evento fictício de homologação',fonte:'agenda'}]}};

        if(name==='mapa_institucional')return {data:{
          eixos:[{eixo_id:'axis',nome:'Conexão & Discipulado',liderancas:[],componentes:[
            {componente_id:'gc',codigo:'gc',nome:'Grupo de Crescimento',idade_minima_servico:18}
          ]}],
          processos:[{processo_id:'jornada',eixo_id:'axis',nome:'Jornada Oficial de Acolhimento',estado:'referencia',
            versao:1,edicao:1,conteudo:{descricao:'Acolhimento institucional',orientacoes:['Batismo'],
              caminhos:[{nome:'Cadastro antes da Trilha',etapas:['Cadastrar']},
                {nome:'Trilha antes do cadastro',etapas:['Participar']},{nome:'Menores',etapas:['Responsável']}]}}],
          edicao_united:true
        }};
        if(name==='campus_mapa_institucional')return {data:campus};
        if(name==='edicao_processo_institucional')return {data:null};
        testRequests.push([name,args]);
        if(name==='registrar_revisao_processo'){
          const item=window.impactos[0];
          Object.assign(item,{
            responsavel_revisao:args.responsavel,
            situacao:args.concluida?'atualizado_apos_alteracao':'em_revisao',
            revisado_em:args.concluida?'2026-12-02T14:30:00-03:00':null,
            evidencia_revisao:args.evidencia,versao_revisao:item.versao_revisao+1
          });
          return {data:item.impacto_id};
        }
        return {data:({
          impactos_processos: window.impactos,
          config_autocadastro:{pais:'BR',termos:{sistema:{termo_id:'privacidade',versao:'teste',conteudo:'Aviso fictício'}}},
          contexto_pessoas:{campus,gestao:true,tem_gestao:true},contexto_ficha_pessoas:{pessoa:true,admin:['bahia','rio']},
          meu_cadastro_pessoal:{nome:'Conta Fictícia',dados:{}},
          listar_autocadastros:[],resumo_autocadastros:{pendentes:0,aprovados:1,recusados:0,total:1},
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
  await setViewport(1440,900);
  await open('/#comunicacao');
  await until("document.getElementById('enter')&&!document.getElementById('enter').disabled");
  await evaluate("document.getElementById('email').value='admin@example.invalid';document.getElementById('password').value='teste123';document.getElementById('loginForm').requestSubmit()");
  await until("document.querySelector('#gn-content h1')?.textContent==='Comunicação'");
  assert.equal(await evaluate("document.querySelector('select[aria-label=\"Selecionar campus\"]').value"),'bahia');
  await until("document.querySelector('.gn-com-grid')?.textContent.includes('Cobertura')");
  await evaluate(`{const f=document.querySelector('#gn-content form');
    f.elements.tipo_servico.value='Cobertura';f.requestSubmit();}`);
  await until("testRequests.some(([n,p])=>n==='comunicacao_indicadores'&&p.tipo_servico==='Cobertura')");
  await until("[...document.querySelectorAll('.gn-com-tabs button')].some(b=>b.textContent==='Demandas')");
  await evaluate("[...document.querySelectorAll('.gn-com-tabs button')].find(b=>b.textContent==='Demandas').click()");
  await until("document.querySelector('.gn-com-toolbar button')?.textContent.includes('Nova solicitação')");
  await evaluate("document.querySelector('.gn-com-toolbar button').click()");
  await evaluate(`{const editor=document.querySelector('.gn-com-details');
    const form=editor.querySelector('form');
    for(const [key,value] of Object.entries({titulo:'Pedido de cobertura',tipo:'Cobertura',finalidade:'Divulgação',descricao:'Descrição do pedido',data_desejada:'2026-12-21'}))form.elements[key].value=value;
    form.requestSubmit();}`);
  await until("document.querySelector('.gn-com-card summary')?.textContent.includes('Pedido de cobertura')");
  assert.equal(await evaluate("testRequests.find(([n])=>n==='comunicacao_abrir')[1].campus"),'bahia');
  await evaluate(`{const demand=document.querySelector('.gn-com-card');demand.open=true;
    const form=demand.querySelector('form');form.elements.situacao.value='em_producao';
    form.elements.p_e1.checked=true;form.elements.prazo.value='2026-12-23';form.requestSubmit();}`);
  await until("document.querySelector('.gn-com-status')?.textContent==='Em produção'");
  assert.deepEqual(await evaluate("testRequests.find(([n])=>n==='comunicacao_triar')[1].responsaveis"),['e1']);
  await evaluate(`{const status=document.querySelector('[name=filtro_status]');
    status.value='concluida';status.dispatchEvent(new Event('change'));}`);
  assert.equal(await evaluate("document.querySelector('.gn-com-card').hidden"),true);
  await evaluate(`{const status=document.querySelector('[name=filtro_status]');
    status.value='';status.dispatchEvent(new Event('change'));
    const card=document.querySelector('.gn-com-card');card.open=true;
    const request=card.querySelector('.gn-com-history');request.open=true;
    const f=request.querySelector('form');f.elements.mensagem.value='Envie a referência';f.requestSubmit();}`);
  await until("document.querySelector('.gn-com-status')?.textContent==='Aguardando informações'");
  assert.equal(await evaluate("testRequests.find(([n])=>n==='comunicacao_complementos')[1].mensagem"),'Envie a referência');
  for(const [width,height] of [[1440,900],[768,1024],[390,844]]){
    await setViewport(width,height);
    await until("innerWidth==="+width);
    await evaluate("document.querySelector('.gn-com-card').open=true");
    assert.equal(await evaluate("document.documentElement.scrollWidth===document.documentElement.clientWidth"),true,width+' px');
  }
  await evaluate(`const campus=document.querySelector('select[aria-label="Selecionar campus"]');
    campus.value='rio';campus.dispatchEvent(new Event('change'));`);
  await until("document.querySelector('#gn-content').textContent.includes('Nenhuma demanda')");
  const selectedCampus=await evaluate("testRequests.filter(([n])=>n==='comunicacao_painel').at(-1)[1].campus");
  assert.equal(selectedCampus,'rio');
  await evaluate(`document.querySelector('.gn-user').open=true;
    [...document.querySelectorAll('.gn-user button')].find(b=>b.textContent==='Ativar Modo Genesiano').click();`);
  await until("window.modoRestrito&&document.querySelector('#gn-content')");
  await until("!document.querySelector('.gn-nav').textContent.includes('Central de demandas')");
  await evaluate("document.querySelector('.gn-user').open=true");
  await until("[...document.querySelectorAll('.gn-user button')].some(b=>!b.hidden&&b.textContent.includes('Minhas demandas da Comunicação (1)'))");
  await evaluate("[...document.querySelectorAll('.gn-user button')].find(b=>!b.hidden&&b.textContent.includes('Minhas demandas da Comunicação (1)')).click()");
  await until("document.querySelector('#gn-content').textContent.includes('Demanda atribuída fictícia')");
  console.log('Comunicação · indicadores, filtro, abertura, triagem, complementos, campus, modo pessoal e 390/768/1440 px: OK');
}finally{
  ws?.close();
  chrome.kill();
  server.close();
  await sleep(250);
  await rm(dir,{force:true,recursive:true});
}
