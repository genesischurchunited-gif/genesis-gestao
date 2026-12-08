// A16 Z1 a Z5 · tela da Zeladoria (módulo isolado, RPCs simulados, dados fictícios, sem rede).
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
const ctx={perfil:{gestor:perfil==='gestor',contagem:perfil==='contagem',entrega:perfil==='entrega',supervisor:perfil==='supervisor',designa_obreiro:perfil==='gestor'},hoje:'2026-12-07',competencia:'2026-12-01',
  dia_conferencia:31,dia_efetivo:31,conferencia_pendente:false,materiais,conferencia,
  historico_conferencias:perfil==='contagem'?[]:[{id:'h1',competencia:'2026-11-01',estado:'concluida',concluida_em:'2026-11-30T15:00:00Z',divergencias:2}],
  integrantes:perfil==='gestor'?[{pessoa:'p1',nome:'Integrante fictício 1',contagem:true},{pessoa:'p2',nome:'Integrante fictício 2',contagem:false}]:null};
const rpc=async(nome,args)=>{window.chamadas.push([nome,args]);
  if(nome==='zeladoria_contexto')return perfil==='nenhum'?{perfil:{gestor:false,contagem:false,supervisor:false}}:perfil==='solicitante'?{perfil:{gestor:false,contagem:false,entrega:false,supervisor:false,solicitante:true}}
    :perfil==='obreiro'?{perfil:{gestor:false,contagem:false,entrega:false,supervisor:false,solicitante:false,obreiro:true,designa_obreiro:false},hoje:'2026-12-07',materiais}:ctx;
  if(nome==='zeladoria_obreiros')return {obreiros:[{pessoa:'o1',nome:'Obreiro fictício 1',inicio:'2026-12-01T12:00:00Z',autor:'Pastor fictício',vinculo:true}],
    historico:[{nome:'Obreiro fictício antigo',inicio:'2026-10-01T12:00:00Z',fim:'2026-11-01T12:00:00Z',autor:'Pastor fictício',encerrado_por:'Gestor fictício'}]};
  if(nome==='agenda_consultar')return {ocorrencias:[
    {fonte:'agenda',tipo:'Mutirão da Zeladoria',estado:'confirmada',titulo:'Mutirão fictício na Agenda',
      inicio_utc:new Date(Date.now()+86400000).toISOString(),inicio_local:'2026-12-19T08:00:00',descricao:'Sala fictícia'},
    {fonte:'agenda',tipo:'Mutirão da Zeladoria',estado:'cancelada',titulo:'Mutirão cancelado',
      inicio_utc:new Date(Date.now()+86400000).toISOString()},
    {fonte:'agenda',tipo:'Celebração',estado:'confirmada',titulo:'Outro evento',
      inicio_utc:new Date(Date.now()+86400000).toISOString()}
  ]};
  if(nome==='zeladoria_ambientes'){const det=perfil==='gestor'||perfil==='supervisor';return {perfil:{gestor:perfil==='gestor',supervisor:perfil==='supervisor',obreiro:perfil==='obreiro'},agora:'2026-12-07T10:00',
    espacos:[{id:'e1',nome:'Sala fictícia 1',compartilhavel:false,suspenso:true,programada:false},{id:'e2',nome:'Sala fictícia 2',compartilhavel:true,suspenso:false,programada:true}],
    suspensoes:[{id:'s1',espaco:'e1',nome:'Sala fictícia 1',inicio:'2026-12-07T08:00',fim:'2026-12-10T18:00',motivo:'Reforma elétrica fictícia',vigente:true,autor:'Líder fictício',criado_em:'2026-12-07T11:00:00Z',
      afetadas:det?[{reserva:'r1',titulo:'Atividade fictícia aberta',inicio:'2026-12-08T19:00',fim:'2026-12-08T21:00'},{reserva:'r2',titulo:'Atividade reservada à gestão',inicio:'2026-12-09T19:00',fim:'2026-12-09T20:00'}]:null,n_afetadas:2},
      {id:'s2',espaco:'e2',nome:'Sala fictícia 2',inicio:'2026-12-20T08:00',fim:null,motivo:'Dedetização fictícia',vigente:false,autor:'Líder fictício',criado_em:'2026-12-07T11:00:00Z',afetadas:det?[]:null,n_afetadas:0}],
    pedidos:[{id:'pd1',espaco:'e2',nome:'Sala fictícia 2',inicio:'2026-12-12T08:00',fim:'2026-12-13T08:00',motivo:'Infiltração fictícia',estado:'pendente',resposta:null,solicitante:'Obreiro fictício 1',criado_em:'2026-12-07T09:00:00Z'},
      {id:'pd2',espaco:'e1',nome:'Sala fictícia 1',inicio:'2026-12-15T08:00',fim:null,motivo:'Piso solto fictício',estado:'recusado',resposta:'Piso seguro (fictício)',solicitante:'Obreiro fictício 1',criado_em:'2026-12-06T09:00:00Z'}],
    historico:det?[{id:'s0',nome:'Sala fictícia 1',inicio:'2026-11-01T08:00',fim:'2026-11-05T18:00',motivo:'Pintura fictícia',autor:'Líder fictício',liberado_em:'2026-11-03T12:00:00Z',liberado_por:'Líder fictício',liberacao_motivo:'Concluída antes (fictício)'}]:null};}
  if(nome==='zeladoria_mutirao_gestao')return {espacos:[{id:'e1',nome:'Sala fictícia 1'},{id:'e2',nome:'Sala fictícia 2'}],
    mutiroes:[{id:'013277d6-7d5c-4d39-9400-97695dc7fd56',nome:'Mutirão fictício',campus:'Campus fictício',locais:'Sala fictícia 1',
      inicio:'2026-12-19T08:00:00',fim:'2026-12-19T10:00:00',futuro:true,cancelado:false,espacos:['e1'],inscritos:[]}]};
  if(nome==='zeladoria_mutirao_salvar')return '013277d6-7d5c-4d39-9400-97695dc7fd56';
  if(nome==='zeladoria_limpeza'){const g=perfil==='gestor';return {perfil:{gestor:g,supervisor:perfil==='supervisor',obreiro:perfil==='obreiro'},campus:'Campus fictício',agora:'2026-12-07T10:00',
    espacos:g?[{id:'e1',nome:'Sala fictícia 1'},{id:'e2',nome:'Sala fictícia 2'}]:null,
    equipes:[{id:'q1',nome:'Equipe fictícia de sábado',ambientes:[{id:'e1',nome:'Sala fictícia 1'}],
      integrantes:[{pessoa:'g1',nome:'Genesiano fictício 1',desde:'2026-12-01T12:00:00Z',lider:true,vinculo:true},{pessoa:'g2',nome:'Genesiano fictício 2',desde:'2026-12-01T12:00:00Z',lider:false,vinculo:true}],
      programacao:{atividade:'a1',inicio:'2026-12-12T08:00',fim:'2026-12-12T10:00',frequencia:'semanal',intervalo:1,limite:null}}],
    ocorrencias:[{equipe:'q1',nome:'Equipe fictícia de sábado',atividade:'a1',data_original:'2026-12-12',inicio:'2026-12-12T08:00',fim:'2026-12-12T10:00',cancelada:false,alterada:false,ambientes:'Sala fictícia 1',participantes:['Genesiano fictício 1','Genesiano fictício 2'],lider:'Genesiano fictício 1'},
      {equipe:'q1',nome:'Equipe fictícia de sábado',atividade:'a1',data_original:'2026-12-19',inicio:'2026-12-19T08:00',fim:'2026-12-19T10:00',cancelada:true,alterada:true,ambientes:'Sala fictícia 1',participantes:['Genesiano fictício 1'],lider:'Genesiano fictício 1'}],
    encerradas:g?[{id:'q0',nome:'Equipe fictícia antiga',encerrada_em:'2026-11-30T12:00:00Z',motivo:'Reorganização fictícia',por:'Líder fictício'}]:null};}
  if(nome==='zeladoria_limpeza_realizadas')return {ocorrencias:[{equipe:'q1',nome:'Equipe fictícia de sábado',atividade:'a1',data_original:'2026-12-05',inicio:'2026-12-05T08:00',fim:'2026-12-05T10:00',
      lider:'Genesiano fictício 1',total:3,registrados:2,presentes:1,nao_justificadas:1}],
    sequencias:[{nome:'Genesiano fictício 2',equipe:'Equipe fictícia de sábado',desde:'2026-11-28T08:00',quantidade:2}]};
  if(nome==='zeladoria_limpeza_frequencia'){const g=perfil==='gestor';return {equipe:'Equipe fictícia de sábado',equipe_id:'q1',atividade:args.atividade,data_original:args.data_original,
    inicio:args.data_original+'T08:00',fim:args.data_original+'T10:00',cancelada:false,realizada:args.data_original<'2026-12-07',lider:'Genesiano fictício 1',lider_pessoa:'g1',lider_ocorrencia:false,
    pode_registrar:g&&args.data_original<'2026-12-07',pode_designar:g,
    integrantes:[{pessoa:'g1',nome:'Genesiano fictício 1',lider:true,situacao:'presente',justificativa:null,por:'Líder fictício',em:'2026-12-05T12:00:00Z'},
      {pessoa:'g2',nome:'Genesiano fictício 2',lider:false,situacao:null,justificativa:null,por:null,em:null}],
    historico:[{nome:'Genesiano fictício 1',situacao:'ausencia_nao_justificada',por:'Líder fictício',em:'2026-12-05T11:00:00Z',substituido_em:'2026-12-05T12:00:00Z'},
      {nome:'Genesiano fictício 1',situacao:'presente',por:'Líder fictício',em:'2026-12-05T12:00:00Z',substituido_em:null}]};}
  if(nome==='zeladoria_limpeza_pessoas')return [{id:'g1',nome:'Genesiano fictício 1',menor:false},{id:'g3',nome:'Genesiano fictício 3',menor:false},{id:'g4',nome:'Menor fictício',menor:true}];
  if(nome==='zeladoria_obreiro_pessoas')return [{id:'o1',nome:'Obreiro fictício 1'},{id:'o2',nome:'Genesiano fictício 2'}];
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
  if(nome==='zeladoria_emprestimos')return {perfil:{gestor:perfil==='gestor',entrega:perfil==='entrega',supervisor:perfil==='supervisor'},hoje:'2026-12-07',
    emprestimos:[{id:'em1',codigo:'EMP-000001',estado:'ativo',responsavel:{id:'r1',nome:'Responsável Fictício Silva'},destino_tipo:'externo',destino:'Externo: Igreja fictícia receptora',
      finalidade:'Conferência fictícia',data:'2026-11-20',previsao:'2026-12-01',atrasado:true,entregue_por:'Líder fictício',
      itens:[{id:'it1',bem:'b1',codigo:'PAT-000001',descricao:'Cadeira fictícia',espaco:null,local:'Templo',estado:'bom',quantidade:3,devolvido:1,pendente:2,observacao:'Riscada no encosto',
        devolucoes:[{quantidade:1,estado:'bom',observacao:null,conferente:'Líder fictício',em:'2026-12-02T12:00:00Z'}]}],
      termos:[{id:'t1',versao:1,responsavel:'Responsável Fictício Silva',gerado_em:'2026-11-20T12:00:00Z',aceite_em:null,contestado_em:'2026-11-21T12:00:00Z',contestacao:'Não retirei (fictício)',texto:'GÊNESIS CHURCH — TERMO (fictício)'}]}],
    disponiveis:perfil==='supervisor'?null:[{bem:'b1',codigo:'PAT-000001',descricao:'Cadeira fictícia',espaco:null,local:'Templo',estado:'bom',disponivel:4}],
    ministerios:perfil==='supervisor'?null:[{id:'c1',nome:'Ministério fictício'}],gcs:perfil==='supervisor'?null:[{id:'g1',nome:'GC fictício'}]};
  if(nome==='zeladoria_emp_pessoas')return [{id:'r9',nome:'Pessoa fictícia Busca'}];
  if(nome==='zeladoria_manutencoes')return {total_pendentes:301,perfil:{gestor:perfil==='gestor',supervisor:perfil==='supervisor',solicitante:perfil==='solicitante',obreiro:perfil==='obreiro'},hoje:'2026-12-07',
    espacos:[{id:'e1',nome:'Sala fictícia 1'}],
    manutencoes:[{id:'m1',codigo:'MAN-000001',origem:'solicitacao',titulo:'Lâmpada queimada',descricao:'Sala sem luz (fictício)',espaco:'e1',local:'Sala fictícia 1',
      equipamento:'Luminária 2',prioridade:'critica',estado:'encaminhada',responsavel:'Eletricista fictício',solicitante:'Líder fictício de outro ministério',resolucao:null,
      criado_em:'2026-12-06T12:00:00Z',encerrado_em:null,eventos:[
        {estado_anterior:null,estado:'pendente',prioridade_anterior:null,prioridade:'urgente',responsavel:null,observacao:'Registro de solicitação.',autor:'Líder fictício de outro ministério',em:'2026-12-06T12:00:00Z'},
        {estado_anterior:'pendente',estado:'encaminhada',prioridade_anterior:'urgente',prioridade:'critica',responsavel:'Eletricista fictício',observacao:null,autor:'Líder fictício',em:'2026-12-06T13:00:00Z'}]},
      {id:'m2',codigo:'MAN-000002',origem:'inspecao',titulo:'Porta emperrada',descricao:'Porta lateral (fictício)',espaco:null,local:'Templo',equipamento:null,prioridade:'normal',
        estado:'concluida',responsavel:null,solicitante:'Líder fictício',anterior:null,resolucao:'Dobradiça ajustada',criado_em:'2026-11-20T12:00:00Z',encerrado_em:'2026-11-21T12:00:00Z',eventos:[]}],
    preventivas:perfil==='solicitante'?null:[{id:'pv1',servico:'Filtros fictícios do ar',espaco:'e1',local:'Sala fictícia 1',recorrencia:'mensal',inicio:'2026-12-07',proxima_data:'2027-01-07'}]};
  return null;};
window.montaTermo=()=>window.genesisZeladoriaTermo({target:document.getElementById('alvo'),
  pendentes:[{termo:'t9',codigo:'EMP-000009',campus:'Campus fictício',texto:'GÊNESIS CHURCH — TERMO DE RESPONSABILIDADE POR EMPRÉSTIMO DE BENS. Eu, Pessoa fictícia, declaro assumir a responsabilidade pelos bens.'}],
  ui:{el,button,panel,field,form},service:{rpc,notify,op:()=>'op-termo'},concluir:()=>{window.concluido=true;},sair:()=>{window.saiu=true;}});
window.monta=()=>{if(perfil==='termo')return window.montaTermo();const alvo=document.getElementById('alvo');return window.genesisZeladoria({target:alvo,campus:'b',local:'Campus fictício',state:window.estado||(window.estado={}),
  isCurrent:()=>true,ui:{el,button,panel,field,sel,form,moduleTabs,metrics,table},service:{rpc,notify,op:()=>'op-'+window.chamadas.length,reload:()=>window.monta()}})};`;
const conviteBoot=`
window.genesisTotp=()=>({destroy(){}});
const evento={id:'013277d6-7d5c-4d39-9400-97695dc7fd56',nome:'Mutirão fictício',
  inicio:'2026-12-19T08:00:00',fim:'2026-12-19T10:00:00',locais:'Sala fictícia 1',campus:'Campus fictício',futuro:true};
const campus={campus_id:'ficticio',nome:'Campus fictício',ler:true};
window.mountGenesis({async rpc(nome,args){
  if(nome==='zeladoria_mutirao_pessoal')return {data:args.alvo===evento.id||sessionStorage.inscrito?
    [{...evento,inscrito:sessionStorage.inscrito===evento.id}]:[]};
  if(nome==='zeladoria_mutirao_inscrever'){sessionStorage.inscrito=args.alvo;return {data:args.alvo};}
  if(nome==='zeladoria_meus_emprestimos')return {data:{pendentes:[]}};
  if(nome==='zeladoria_limpeza_lideradas')return {data:{ocorrencias:[{campus_id:'ficticio',campus:'Campus fictício',equipe:'q1',nome:'Equipe fictícia de sábado',atividade:'a1',
    data_original:'2026-12-05',inicio:'2026-12-05T08:00',fim:'2026-12-05T10:00',total:2,registrados:sessionStorage.freq?2:0}]}};
  if(nome==='zeladoria_limpeza_frequencia')return {data:{equipe:'Equipe fictícia de sábado',inicio:'2026-12-05T08:00',fim:'2026-12-05T10:00',pode_registrar:true,
    integrantes:[{pessoa:'g1',nome:'Genesiano fictício 1',situacao:null},{pessoa:'g2',nome:'Genesiano fictício 2',situacao:null}]}};
  if(nome==='zeladoria_limpeza_frequencia_registrar'){sessionStorage.freq=JSON.stringify(args);return {data:2};}
  return {data:[]};
}},{modoSessao:{genesiano:true},campus:[campus],campusMapa:[campus],ficha:{campus_vinculo:'ficticio'}},document.querySelector('main'));
`;
const server=createServer(async(req,res)=>{
  const path=new URL(req.url,'http://x').pathname;
  if(path==='/convite.html'){res.setHeader('Content-Type','text/html');
    res.end('<!doctype html><meta charset="utf-8"><main></main><script src="/app.js"></script><script src="/convite-boot.js"></script>');return;}
  if(path==='/convite-boot.js'){res.setHeader('Content-Type','application/javascript');res.end(conviteBoot);return;}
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
    await page.getByRole('heading',{name:'Visão geral da Zeladoria',exact:true}).waitFor();
    const indicadores=page.locator('.gn-zel-indicadores .gn-stat');
    assert.equal(await indicadores.count(),6);
    assert.equal(await indicadores.filter({hasText:'Manutenções pendentes'}).locator('strong').textContent(),'301');
    assert.equal(await indicadores.filter({hasText:'Materiais no mínimo ou abaixo'}).locator('strong').textContent(),'2');
    assert.equal(await indicadores.filter({hasText:'Ambientes suspensos'}).locator('strong').textContent(),'1');
    assert.equal(await indicadores.filter({hasText:'Empréstimos com saldo aberto'}).locator('strong').textContent(),'1');
    assert.equal(await indicadores.filter({hasText:'Inventário semestral'}).locator('strong').textContent(),'Em andamento');
    assert.equal(await indicadores.filter({hasText:'Próximas atividades de limpeza'}).locator('strong').textContent(),'2');
    const requisicoes=await page.evaluate(()=>window.chamadas.map(x=>x[1]?.campus||x[1]?.campus_alvo).filter(Boolean));
    assert.equal(new Set(requisicoes).size,1);
    await semOverflow(page,'visão geral');
    await page.getByRole('button',{name:'Abrir Estoque',exact:true}).click();
    await page.getByText('Alerta de estoque mínimo',{exact:true}).waitFor();
    let texto=await page.textContent('#alvo');
    assert.match(texto,/Alerta de estoque mínimo/);
    assert.match(texto,/No mínimo ou abaixo2/);
    assert.equal(await page.$$eval('.gn-module-tabs button',b=>b.map(x=>x.textContent).join()),'Visão geral,Estoque,Conferência,Inventário,Patrimônio,Empréstimos,Manutenção,Limpeza,Ambientes,Atividades,Designações,Obreiros');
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
    await page.click('.gn-module-tabs button:text-is("Designações")');
    await page.click('button:text-is("Designar contagem")');
    await page.click('button:text-is("Designar entrega") >> nth=0');
    const des=await chamou(page,'zeladoria_designar');
    assert.deepEqual(des.map(d=>[d.pessoa,d.atividade,d.ativo]),[['p2','contagem',true],['p1','entrega',true]]);
    // Z4 · Empréstimos: lembrete cordial, responsável do Cadastro Único, bens, destino externo, devolução.
    await page.click('.gn-module-tabs button:text-is("Empréstimos")');
    await page.waitForSelector('text=EMP-000001');
    assert.match(await page.textContent('#alvo'),/Ativo · vencido/);
    await page.click('button:text-is("Lembrete")');
    const lem=await page.inputValue('.gn-zel-texto');
    assert.match(lem,/^Olá, Responsável! A paz! Tudo bem\?.*\(Cadeira fictícia: 2\)\. A previsão de devolução era 01\/12\/2026\..*Zeladoria \| Gênesis Church\.$/);
    await page.fill('input[name=busca]','Busca');
    await page.click('form button[type=submit]:text-is("Buscar")');
    await page.click('button:text-is("Selecionar")');
    await page.waitForSelector('button:text-is("Trocar")');
    await page.fill('input[name=quantidade]','5');
    await page.click('form button[type=submit]:text-is("Incluir bem")');
    assert.match(await page.textContent('#aviso'),/maior que a disponível/);
    await page.fill('input[name=quantidade]','2');
    await page.fill('input[name=observacao]','Uma riscada');
    await page.click('form button[type=submit]:text-is("Incluir bem")');
    await page.waitForSelector('button:text-is("Remover")');
    await page.click('button:text-is("Externo")');
    await page.waitForSelector('input[name=destinatario]');
    assert.equal((await page.$$('select[name=componente]')).length,0,'externo sem ministério');
    await page.fill('input[name=destinatario]','Igreja fictícia vizinha');
    await page.fill('input[name=finalidade]','Retiro fictício');
    await page.fill('input[name=previsao]','2026-12-20');
    await page.click('form button[type=submit]:text-is("Registrar empréstimo e gerar termo")');
    await page.waitForSelector('button:text-is("Trocar")',{state:'detached'});
    const reg=(await chamou(page,'zeladoria_emprestimo_registrar'))[0];
    assert.deepEqual([reg.responsavel,reg.destino_tipo,reg.componente,reg.gc,reg.destinatario,reg.finalidade,reg.data_emprestimo,reg.previsao],
      ['r9','externo',null,null,'Igreja fictícia vizinha','Retiro fictício','2026-12-07','2026-12-20']);
    assert.deepEqual(reg.itens,[{bem:'b1',espaco:'',estado:'bom',quantidade:2,observacao:'Uma riscada'}]);
    await page.click('button:text-is("Detalhes")');
    await page.waitForSelector('text=Contestado: Não retirei (fictício)');
    assert.equal((await page.$$('text=Corrigir responsável')).length,1,'liderança corrige contestado');
    await page.click('button:text-is("Registrar devolução")');
    await page.selectOption('select[name=estado]','regular');
    await page.click('form button[type=submit]:text-is("Registrar devolução")');
    const dv=(await chamou(page,'zeladoria_emprestimo_devolver'))[0];
    assert.deepEqual([dv.item,dv.quantidade,dv.estado,dv.observacao],['it1',2,'regular',null]);
    await semOverflow(page,'empréstimos');
    // Z5 · Manutenção: triagem, conclusão com resolução, inspeção e recorrência preventiva.
    await page.click('.gn-module-tabs button:text-is("Manutenção")');
    await page.waitForSelector('text=MAN-000001');
    assert.match(await page.textContent('#alvo'),/Críticas1/);
    await page.click('button:text-is("Detalhes")');
    await page.waitForSelector('text=Pendente → Encaminhada');
    assert.match(await page.textContent('#alvo'),/Urgente → Crítica/);
    await page.selectOption('select[name=estado]','concluida');
    await page.fill('input[name=observacao]','Lâmpada trocada');
    await page.click('form button[type=submit]:text-is("Salvar atualização")');
    const at=(await chamou(page,'zeladoria_manutencao_atualizar'))[0];
    assert.deepEqual([at.manutencao,at.estado,at.prioridade,at.responsavel,at.observacao],['m1','concluida','critica','Eletricista fictício','Lâmpada trocada']);
    const ins=page.locator('form:has(button:text-is("Registrar inspeção"))');
    await ins.locator('input[name=titulo]').fill('Fiação exposta');
    await ins.locator('select[name=espaco]').selectOption('e1');
    await ins.locator('select[name=prioridade]').selectOption('urgente');
    await ins.locator('input[name=descricao]').fill('Tomada solta (fictício)');
    await ins.locator('button[type=submit]').click();
    const rg=(await chamou(page,'zeladoria_manutencao_registrar'))[0];
    assert.deepEqual([rg.espaco,rg.equipamento,rg.titulo,rg.descricao,rg.prioridade],['e1',null,'Fiação exposta','Tomada solta (fictício)','urgente']);
    const pf=page.locator('form:has(button:text-is("Programar recorrência"))');
    await pf.locator('input[name=servico]').fill('Revisão elétrica fictícia');
    await pf.locator('select[name=recorrencia]').selectOption('trimestral');
    await pf.locator('button[type=submit]').click();
    const pv=(await chamou(page,'zeladoria_preventiva_salvar'))[0];
    assert.deepEqual([pv.preventiva,pv.servico,pv.espaco,pv.recorrencia,pv.inicio],[null,'Revisão elétrica fictícia',null,'trimestral','2026-12-07']);
    await page.click('button:text-is("Encerrar")');
    assert.equal((await chamou(page,'zeladoria_preventiva_encerrar'))[0].preventiva,'pv1');
    await semOverflow(page,'manutenção');
    // Reincidência: novo registro ligado à manutenção encerrada; sem atualização do encerrado.
    await page.click('button:text-is("Detalhes") >> nth=1');
    await page.waitForSelector('text=O problema voltou?');
    assert.equal((await page.$$('button:text-is("Salvar atualização")')).length,0,'encerrada não reabre');
    const ri=page.locator('form:has(button:text-is("Registrar reincidência"))');
    assert.equal(await ri.locator('input[name=titulo]').inputValue(),'Porta emperrada');
    await ri.locator('input[name=descricao]').fill('Voltou a travar (fictício)');
    await ri.locator('button[type=submit]').click();
    const rr=(await chamou(page,'zeladoria_manutencao_registrar')).at(-1);
    assert.deepEqual([rr.anterior,rr.titulo,rr.espaco],['m2','Porta emperrada',null]);
    // A16-15 Limpeza: próximas limpezas, alteração de uma ocorrência, extrato, equipe (integrantes, líder, busca com menor), programação, encerramento.
    await page.click('.gn-module-tabs button:text-is("Limpeza")');
    await page.waitForSelector('text=Próximas limpezas');
    texto=await page.textContent('#alvo');
    assert.match(texto,/Equipe fictícia de sábado/);assert.match(texto,/Cancelada/);assert.match(texto,/Equipe fictícia antiga/);assert.match(texto,/Semanal · 08:00–10:00/);
    await page.click('button:text-is("Alterar")');
    const ao=page.locator('form:has(button:text-is("Salvar novo horário"))');
    await ao.locator('input[name=fim]').fill('2026-12-12T11:00');
    await ao.locator('input[name=motivo]').fill('Ajuste fictício');
    await ao.locator('button[type=submit]').click();
    const lo=(await chamou(page,'zeladoria_limpeza_ocorrencia'))[0];
    assert.deepEqual([lo.equipe,lo.atividade,lo.data_original,lo.inicio,lo.fim,lo.cancelar],['q1','a1','2026-12-12','2026-12-12T08:00','2026-12-12T11:00',false]);
    await page.click('button:text-is("Extrato para WhatsApp")');
    await page.waitForSelector('.gn-whatsapp-texto');
    const wz=await page.inputValue('.gn-whatsapp-texto');
    assert.match(wz,/ESCALA DE LIMPEZA/);assert.match(wz,/Participantes: Genesiano fictício 1, Genesiano fictício 2/);assert.match(wz,/\*CANCELADA\*/);
    await page.click('button:text-is("Gerenciar")');
    await page.waitForSelector('text=Equipe · Equipe fictícia de sábado');
    await page.click('button:text-is("Tornar líder")');
    assert.deepEqual((await chamou(page,'zeladoria_limpeza_lider'))[0].pessoa,'g2');
    await page.click('button:text-is("Gerenciar")');
    await page.waitForSelector('text=Equipe · Equipe fictícia de sábado');
    await page.fill('input[name=busca]','fictício');
    await page.click('form button[type=submit]:text-is("Buscar")');
    await page.waitForSelector('text=Menor de 18 anos');
    assert.equal((await page.$$('text=Já integra')).length,1);
    await page.click('button:text-is("Adicionar")');
    const la=(await chamou(page,'zeladoria_limpeza_participante')).at(-1);
    assert.deepEqual([la.equipe,la.pessoa,la.ativo],['q1','g3',true]);
    await page.click('button:text-is("Gerenciar")');
    await page.waitForSelector('text=Equipe · Equipe fictícia de sábado');
    const pg=page.locator('form:has(button:text-is("Reprogramar a partir desta data"))');
    await pg.locator('input[name=inicio]').fill('2026-12-26T09:00');
    await pg.locator('input[name=fim]').fill('2026-12-26T11:00');
    await pg.locator('select[name=frequencia]').selectOption('quinzenal');
    await pg.locator('button[type=submit]').click();
    const lpg=(await chamou(page,'zeladoria_limpeza_programar'))[0];
    assert.deepEqual([lpg.equipe,lpg.inicio,lpg.fim,lpg.frequencia,lpg.intervalo,lpg.limite],['q1','2026-12-26T09:00','2026-12-26T11:00','quinzenal',1,null]);
    const nf=page.locator('form:has(button:text-is("Criar equipe"))');
    await nf.locator('input[name=nome]').fill('Equipe fictícia de quarta');
    await nf.locator('input[value=e2]').check();
    await nf.locator('button[type=submit]').click();
    const le=(await chamou(page,'zeladoria_limpeza_equipe_salvar')).at(-1);
    assert.deepEqual([le.equipe,le.nome,le.espacos],[null,'Equipe fictícia de quarta',['e2']]);
    await semOverflow(page,'limpeza');
    // A16-17: frequência das realizadas, sequências, registro e líder da data.
    await page.waitForSelector('text=Frequência · últimos 60 dias');
    texto=await page.textContent('#alvo');
    assert.match(texto,/2 de 3/);assert.match(texto,/Ausências não justificadas seguidas/);assert.match(texto,/Genesiano fictício 2Equipe fictícia de sábado2/);
    await page.click('button:text-is("Frequência")');
    await page.waitForSelector('button:text-is("Salvar frequência")');
    assert.match(await page.textContent('#alvo'),/Correções anteriores/);
    await page.selectOption('select[name="s_g2"]','ausencia_justificada');
    await page.fill('input[name="j_g2"]','Motivo fictício');
    await page.click('button:text-is("Salvar frequência")');
    const fr=(await chamou(page,'zeladoria_limpeza_frequencia_registrar')).at(-1);
    assert.deepEqual([fr.equipe,fr.atividade,fr.data_original],['q1','a1','2026-12-05']);
    assert.deepEqual(fr.registros,[{pessoa:'g1',situacao:'presente',justificativa:null},{pessoa:'g2',situacao:'ausencia_justificada',justificativa:'Motivo fictício'}]);
    await page.click('button:text-is("Líder da data")');
    const ld=page.locator('form:has(button:text-is("Definir líder desta data"))');
    await ld.waitFor();
    assert.equal(await page.$$eval('button:text-is("Salvar frequência")',b=>b.length),0,'data futura sem registro');
    await ld.locator('select[name=pessoa]').selectOption('g2');
    await ld.locator('button[type=submit]').click();
    const lo2=(await chamou(page,'zeladoria_limpeza_lider_ocorrencia')).at(-1);
    assert.deepEqual([lo2.equipe,lo2.atividade,lo2.data_original,lo2.pessoa],['q1','a1','2026-12-12','g2']);
    await semOverflow(page,'frequência');
    // A16-14 Ambientes: situação, remanejamentos, suspensão com confirmação, liberação com motivo, decisão de pedido, histórico.
    await page.click('.gn-module-tabs button:text-is("Ambientes")');
    await page.waitForSelector('text=Suspensões vigentes e programadas');
    texto=await page.textContent('#alvo');
    assert.match(texto,/Suspenso pela Zeladoria/);assert.match(texto,/Disponível · suspensão programada/);
    assert.match(texto,/Remanejamentos pendentes2/);assert.match(texto,/sem data de término/);assert.match(texto,/Concluída antes \(fictício\)/);
    await page.click('button:text-is("Detalhes") >> nth=0');
    await page.waitForSelector('text=Reservas a remanejar');
    texto=await page.textContent('#alvo');
    assert.match(texto,/Atividade fictícia aberta/);assert.match(texto,/Atividade reservada à gestão/);assert.match(texto,/não foram canceladas/);
    const lib=page.locator('form:has(button:text-is("Liberar ambiente"))');
    await lib.locator('input[name=motivo]').fill('Reforma concluída (fictício)');
    await lib.locator('button[type=submit]').click();
    const lb=(await chamou(page,'zeladoria_espaco_liberar'))[0];
    assert.deepEqual([lb.campus,lb.suspensao,lb.motivo],['b','s1','Reforma concluída (fictício)']);
    const su=page.locator('form:has(button:text-is("Suspender ambiente"))');
    await su.locator('select[name=espaco]').selectOption('e2');
    await su.locator('input[name=fim]').fill('2026-12-08T18:00');
    await su.locator('input[name=motivo]').fill('Troca de piso fictícia');
    await su.locator('button[type=submit]').click();
    const sp=(await chamou(page,'zeladoria_espaco_suspender'))[0];
    assert.deepEqual([sp.espaco,sp.inicio,sp.fim,sp.motivo],['e2','2026-12-07T10:00','2026-12-08T18:00','Troca de piso fictícia']);
    await page.click('button:text-is("Decidir")');
    await page.click('button:text-is("Atender e suspender")');
    const dc=(await chamou(page,'zeladoria_suspensao_decidir'))[0];
    assert.deepEqual([dc.pedido,dc.aprovar],['pd1',true]);
    await semOverflow(page,'ambientes');
    // Obreiros: lista, destituição, busca e designação (2FA pedido pelo serviço); histórico.
    await page.click('.gn-module-tabs button:text-is("Obreiros")');
    await page.waitForSelector('text=Obreiro fictício 1');
    assert.match(await page.textContent('#alvo'),/Obreiro fictício antigo/);
    await page.click('button:text-is("Destituir")');
    const ox=(await chamou(page,'zeladoria_obreiro_definir'))[0];
    assert.deepEqual([ox.campus,ox.pessoa,ox.ativo],['b','o1',false]);
    await page.fill('input[name=busca]','fictício');
    await page.click('form button[type=submit]:text-is("Buscar")');
    await page.waitForSelector('text=Genesiano fictício 2');
    assert.equal((await page.$$('text=Já é Obreiro')).length,1);
    await page.click('button:text-is("Designar")');
    const od=(await chamou(page,'zeladoria_obreiro_definir')).at(-1);
    assert.deepEqual([od.pessoa,od.ativo],['o2',true]);
    await semOverflow(page,'obreiros');
    await page.close();

    // Obreiro (COMPLEMENTO OBREIRO): estoque só consulta e manutenção do campus; sem conferência, triagem ou preventiva.
    page=await abrir('obreiro');
    assert.equal(await page.$$eval('.gn-module-tabs button',b=>b.map(x=>x.textContent).join()),'Visão geral,Estoque,Manutenção,Limpeza,Ambientes,Atividades');
    await page.getByRole('heading',{name:'Painel operacional do Obreiro',exact:true}).waitFor();
    assert.equal(await page.locator('.gn-zel-indicadores .gn-stat').count(),4);
    assert.ok(!/Empréstimos com saldo aberto|Inventário semestral/.test(await page.textContent('#alvo')));
    assert.equal((await page.evaluate(()=>window.chamadas.filter(x=>/zeladoria_emprestimos|zeladoria_inventario/.test(x[0])).length)),0);
    await page.getByRole('button',{name:'Abrir Atividades',exact:true}).click();
    await page.getByText('Mutirão fictício na Agenda',{exact:true}).waitFor();
    assert.equal(await page.getByText('Mutirão cancelado',{exact:true}).count(),0);
    assert.equal(await page.getByText('Outro evento',{exact:true}).count(),0);
    assert.equal(await page.getByRole('button',{name:'Novo mutirão',exact:true}).count(),0);
    await page.getByRole('button',{name:'Estoque',exact:true}).click();
    await page.waitForSelector('text=Consulta de Obreiro');
    assert.equal((await page.$$('button:text-is("Movimentar"), button:text-is("Histórico"), form')).length,0,'estoque só consulta');
    assert.ok(!/Conferência de/.test(await page.textContent('#alvo')));
    await page.click('.gn-module-tabs button:text-is("Manutenção")');
    await page.waitForSelector('text=Inspeções e manutenção');
    await page.waitForSelector('text=Filtros fictícios do ar');
    assert.equal((await page.$$('button:text-is("Encerrar"), button:text-is("Programar recorrência")')).length,0,'preventiva só consulta');
    await page.click('button:text-is("Detalhes")');
    assert.equal((await page.$$('button:text-is("Salvar atualização")')).length,0,'sem triagem');
    const io=page.locator('form:has(button:text-is("Registrar inspeção"))');
    await io.locator('input[name=titulo]').fill('Vazamento');
    await io.locator('input[name=descricao]').fill('Bebedouro pingando (fictício)');
    await io.locator('button[type=submit]').click();
    const ro=(await chamou(page,'zeladoria_manutencao_registrar'))[0];
    assert.deepEqual([ro.titulo,ro.anterior],['Vazamento',null]);
    // A16-15: Obreiro consulta a escala de limpeza; não organiza.
    await page.click('.gn-module-tabs button:text-is("Limpeza")');
    await page.waitForSelector('text=Obreiro: consulta a escala de limpeza');
    assert.equal((await page.$$('text=Frequência · últimos 60 dias, button:text-is("Líder da data")')).length,0,'Obreiro sem frequência');
    assert.equal((await page.$$('button:text-is("Alterar"), button:text-is("Gerenciar"), button:text-is("Criar equipe")')).length,0,'Obreiro não organiza');
    assert.equal((await page.$$('button:text-is("Extrato para WhatsApp")')).length,1);
    // A16-14: Obreiro consulta e solicita; não suspende, não libera, não decide.
    await page.click('.gn-module-tabs button:text-is("Ambientes")');
    await page.waitForSelector('text=Meus pedidos de suspensão');
    assert.equal((await page.$$('button:text-is("Suspender ambiente"), button:text-is("Decidir"), button:text-is("Liberar ambiente")')).length,0,'Obreiro não determina');
    const sol=page.locator('form:has(button:text-is("Enviar solicitação"))');
    await sol.locator('input[name=motivo]').fill('Vazamento no teto fictício');
    await sol.locator('button[type=submit]').click();
    const ss=(await chamou(page,'zeladoria_suspensao_solicitar'))[0];
    assert.deepEqual([ss.espaco,ss.fim,ss.motivo],['e1',null,'Vazamento no teto fictício']);
    await semOverflow(page,'obreiro ambientes');
    await semOverflow(page,'obreiro');
    await page.close();

    // Integrante designado para entrega: só Empréstimos, registra e não corrige responsável.
    page=await abrir('entrega');
    await page.waitForSelector('text=Novo empréstimo');
    assert.equal((await page.$$('.gn-module-tabs')).length,0,'uma única área');
    await page.click('button:text-is("Detalhes")');
    assert.equal((await page.$$('text=Corrigir responsável')).length,0);
    assert.equal((await page.$$('button:text-is("Registrar devolução")')).length,1);
    await page.close();

    // Termo pendente: só o próprio responsável aceita ou contesta; contestação exige motivo.
    page=await context.newPage();page.on('pageerror',e=>failures.push(nome+' termo: '+e.message));
    await page.goto(origin+'/teste.html?perfil=termo');await page.waitForSelector('.gn-zel-termo-tela');
    assert.match(await page.textContent('.gn-zel-termo'),/^GÊNESIS CHURCH — TERMO DE RESPONSABILIDADE/);
    await page.click('button:text-is("Não reconheço este empréstimo")');
    await page.fill('input[name=motivo]','Não retirei estes bens');
    await page.click('form button[type=submit]:text-is("Enviar contestação")');
    await page.waitForFunction(()=>window.concluido===true);
    assert.deepEqual((await chamou(page,'zeladoria_termo_contestar'))[0],{op:'op-termo',termo:'t9',motivo:'Não retirei estes bens'});
    await page.evaluate(()=>{window.concluido=false;window.montaTermo();});
    await page.click('button:text-is("Li e aceito o termo")');
    await page.waitForFunction(()=>window.concluido===true);
    assert.deepEqual((await chamou(page,'zeladoria_termo_aceitar'))[0],{op:'op-termo',termo:'t9'});
    await page.click('button:text-is("Sair da conta")');
    assert.equal(await page.evaluate(()=>window.saiu),true);
    await semOverflow(page,'termo');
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
    await page.click('.gn-module-tabs button:text-is("Empréstimos")');
    await page.waitForSelector('text=Consulta. Empréstimos');
    assert.equal((await page.$$('form')).length,0,'empréstimos só consulta');
    await page.click('.gn-module-tabs button:text-is("Manutenção")');
    await page.waitForSelector('text=MAN-000001');
    assert.equal((await page.$$('form')).length,0,'manutenção só consulta');
    await page.waitForSelector('text=Filtros fictícios do ar');
    assert.equal((await page.$$('button:text-is("Encerrar")')).length,0);
    await page.click('.gn-module-tabs button:text-is("Conferência")');
    await page.waitForSelector('text=A liderança ainda não iniciou');
    assert.equal((await page.$$('button:text-is("Iniciar conferência")')).length,0);
    await page.close();

    // Liderança de outro ministério (A10 §20): só as próprias solicitações, sem estoque, triagem nem preventiva.
    page=await abrir('solicitante');
    await page.waitForSelector('text=Minhas solicitações de manutenção');
    assert.equal((await page.$$('.gn-module-tabs')).length,0,'uma única área');
    assert.equal((await page.$$('text=Manutenção preventiva')).length,0);
    await page.click('button:text-is("Detalhes")');
    assert.equal((await page.$$('button:text-is("Salvar atualização")')).length,0,'sem triagem');
    await page.fill('input[name=titulo]','Porta emperrada');
    await page.fill('input[name=descricao]','Porta lateral não fecha (fictício)');
    await page.click('form button[type=submit]:text-is("Enviar solicitação")');
    const so=(await chamou(page,'zeladoria_manutencao_registrar'))[0];
    assert.deepEqual([so.espaco,so.titulo,so.prioridade],[null,'Porta emperrada','normal']);
    await semOverflow(page,'solicitante');
    await page.close();

    // A16-16: liderança abre o convite, seleciona local e envia a edição.
    page=await abrir('gestor');
    await page.getByRole('button',{name:'Atividades',exact:true}).click();
    await page.getByRole('button',{name:'Convite para WhatsApp',exact:true}).click();
    const convite=await page.locator('.gn-extract').last().textContent();
    assert.match(convite,/19\/12\/2026/);
    assert.match(convite,/08:00 até 10:00/);
    assert.match(convite,/Sala fictícia 1/);
    assert.ok(convite.includes(origin+'/?mutirao=013277d6-7d5c-4d39-9400-97695dc7fd56'));
    await page.getByRole('button',{name:'Editar',exact:true}).click();
    assert.equal(await page.getByLabel('Sala fictícia 1').isChecked(),true);
    await page.getByLabel('Sala fictícia 2').check();
    await page.getByLabel('Nome',{exact:true}).fill('Mutirão fictício atualizado');
    await page.getByRole('button',{name:'Salvar mutirão',exact:true}).click();
    const m=(await chamou(page,'zeladoria_mutirao_salvar'))[0];
    assert.deepEqual([m.alvo,m.nome,m.locais],['013277d6-7d5c-4d39-9400-97695dc7fd56','Mutirão fictício atualizado',['e1','e2']]);
    await semOverflow(page,'mutirão');
    await page.close();
    page=await abrir('obreiro');
    assert.equal(await page.getByRole('button',{name:'Mutirões',exact:true}).count(),0);
    await page.close();

    page=await context.newPage();
    await page.goto(origin+'/convite.html?mutirao=013277d6-7d5c-4d39-9400-97695dc7fd56');
    await page.getByRole('button',{name:'Inscrever-me',exact:true}).click({timeout:5000});
    await page.getByText('Inscrição confirmada',{exact:true}).waitFor({timeout:5000});
    await page.goto(origin+'/convite.html');
    await page.getByRole('heading',{name:'Meus mutirões',exact:true}).waitFor({timeout:5000});
    await page.getByText('Inscrição confirmada',{exact:true}).waitFor({timeout:5000});
    // A16-17: o líder da data registra a frequência pelo Início.
    await page.getByRole('heading',{name:'Frequência das limpezas que você lidera',exact:true}).waitFor({timeout:5000});
    await page.getByRole('button',{name:'Registrar frequência',exact:true}).click();
    await page.locator('select[name="s_g1"]').selectOption('presente');
    await page.locator('select[name="s_g2"]').selectOption('ausencia_nao_justificada');
    await page.getByRole('button',{name:'Salvar frequência',exact:true}).click();
    await page.getByRole('button',{name:'Revisar frequência',exact:true}).waitFor({timeout:5000});
    const fi=JSON.parse(await page.evaluate(()=>sessionStorage.freq));
    assert.deepEqual([fi.campus,fi.equipe,fi.atividade,fi.data_original],['ficticio','q1','a1','2026-12-05']);
    assert.deepEqual(fi.registros,[{pessoa:'g1',situacao:'presente',justificativa:null},{pessoa:'g2',situacao:'ausencia_nao_justificada',justificativa:null}]);
    await semOverflow(page,'início do líder');
    await page.close();

    // Sem perfil: mensagem, nada mais.
    page=await abrir('nenhum');
    assert.match(await page.textContent('#alvo'),/não tem liderança, designação ou supervisão/);
    assert.equal((await page.$$('table')).length,0);
    await page.close();

    assert.deepEqual(externos,[],'sem chamadas externas');
    console.log(nome+': OK');
    await context.close();
  }catch(error){failures.push(nome+': '+error.message);}
}
await browser.close();server.close();
if(failures.length){console.error(failures.join('\n'));process.exit(1);}
console.log('Zeladoria · A16 Z1 a Z5, A16-14 a A16-17 e Obreiro: OK');
