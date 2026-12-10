'use strict';
window.mountGenesis = function(client,ctx,root) {
 const el=(tag,props={},children=[])=>{const x=document.createElement(tag);for(const [k,v] of Object.entries(props)){if(k==='class')x.className=v;else if(k==='text')x.textContent=v;else if(k.startsWith('on'))x.addEventListener(k.slice(2),v);else if(v!==null&&v!==undefined)x.setAttribute(k,String(v))}for(const ch of children){if(ch!==null&&ch!==undefined)x.append(ch instanceof Node?ch:document.createTextNode(String(ch)))}return x};
 const button=(label,fn,secondary=true)=>el('button',{type:'button',class:secondary?'secondary small':'small',onclick:fn,text:label});
 const statusNames={frequentador:'Frequentador (legado)',genesiano:'Genesiano',genesiano_membro:'Genesiano membro',desligado:'Desligado'};
 const days=['Domingo','Segunda-feira','Terça-feira','Quarta-feira','Quinta-feira','Sexta-feira','Sábado'];
 const campusList=(ctx.campus||[]).filter(c=>c.ler);
 const united={campus_id:'united',nome:'Gênesis United'};const admins=new Set(ctx.ficha?.admin||[]);
 let perfisAvailable=false, perfisMount=null;
 const global=ctx.gestao===true, options=global?[united,...campusList]:campusList;
 const mapSites=Array.isArray(ctx.campusMapa)?ctx.campusMapa:[];
 const defaultPage=ctx.modoSessao?.genesiano?'genesiano':campusList.length?'inicio':mapSites.length?'mapa':'genesiano';
 const serviceCampuses=new Set();
 const serviceSites=()=>[...new Map([...mapSites,...campusList].map(site=>[site.campus_id,site])).values()]
   .filter(site=>serviceCampuses.has(site.campus_id));
 const connectCampuses=new Set();
 const connectSites=()=>[...new Map([...mapSites,...campusList].map(site=>[site.campus_id,site])).values()]
   .filter(site=>connectCampuses.has(site.campus_id));
 const pastoralCampuses=new Set();
 const pastoralSites=()=>[...new Map([...mapSites,...campusList].map(site=>[site.campus_id,site])).values()]
   .filter(site=>pastoralCampuses.has(site.campus_id));
 const cadastroCampuses=new Set();
 const cadastroSites=()=>[...new Map([...mapSites,...campusList].map(site=>[site.campus_id,site])).values()]
   .filter(site=>cadastroCampuses.has(site.campus_id));
 const communicationCampuses=new Set();
 const cursosCampuses=new Set();
const buscaNorm=t=>String(t??'').toLocaleLowerCase('pt-BR').normalize('NFD').replace(/\p{Diacritic}/gu,'');
const trilhaCampuses=new Set();
const batismoCampuses=new Set();
const batismoSites=()=>[...new Map([...mapSites,...campusList].map(site=>[site.campus_id,site])).values()]
  .filter(site=>batismoCampuses.has(site.campus_id));
const trilhaSites=()=>[...new Map([...mapSites,...campusList].map(site=>[site.campus_id,site])).values()]
  .filter(site=>trilhaCampuses.has(site.campus_id));
 const cursosSites=()=>[...new Map([...mapSites,...campusList].map(site=>[site.campus_id,site])).values()]
   .filter(site=>cursosCampuses.has(site.campus_id));
 const communicationSites=()=>[...new Map([...mapSites,...campusList].map(site=>[site.campus_id,site])).values()]
   .filter(site=>communicationCampuses.has(site.campus_id));
 const availableCampuses=()=>page==='voluntario'?serviceSites():page==='legacykids'?campusList:page==='connect'?connectSites():page==='pastoral'?pastoralSites():page==='cadastrobase'?cadastroSites():page==='comunicacao'?communicationSites():(page==='cursos'||page==='equipes'||page==='escalaculto'||page==='repertorio'||page==='ensaios'||page==='teatro'||page==='zeladoria')?cursosSites():page==='trilha'?trilhaSites():page==='batismo'?batismoSites():(page==='atribuicoescomunicacao'||page==='meuscursos'||page==='minhajornada'||page==='minhaescala')?[]:(['disponibilidade','gcpainel','gcorganograma','gcdiretorio','gclembretes'].includes(page))?mapSites:(page==='agenda'||page==='minhaagenda'||page==='mapa')?(global?[united,...mapSites]:mapSites):options;
 const initialCampus=[...options,...mapSites].find(site=>site.campus_id===ctx.ficha?.campus_vinculo);
 const fallbackCampus=options[0]||mapSites[0]||{campus_id:'proprio',nome:'Minha igreja'};
 let relacaoFiltro=null;
 let current=initialCampus||fallbackCampus, page=defaultPage, axisId=null, equipesRota=null, equipesRotaAplicada=null, serial=0, gcAbrir=null, filaRetorno=null;
 let mode='gestao', navSerial=0, catalogRequest, sidebarOpen=!window.matchMedia('(max-width: 850px)').matches;
 const agendaState={};
 const communicationState={};
 const connectStates=new Map();
 const pastoralStates=new Map();
 const cursosStates=new Map();
 const equipesStates=new Map();
 const zeladoriaStates=new Map();
 const teatroStates=new Map();
 let termosZeladoria=null; // A16 Z4: termos de empréstimo pendentes (null = verificar no servidor)
 const escalaStates=new Map();
const trilhaStates=new Map();
const batismoStates=new Map();
 const cadastroStates=new Map();
 const serviceState={};
 const mobile=window.matchMedia('(max-width: 850px)');
 const groups=[
   ['pessoas','Genesianos',[['painelgenesianos','Painel de Genesianos'],['pessoas','Relação de Genesianos'],['cadastro','Novo cadastro'],['solicitacoes','Cadastros em aprovação'],['vida','Vida eclesiástica']]],
   ['igrejas','Igrejas',[['estrutura','Estrutura institucional'],['espacos','Espaços'],['cultos','Catálogo e histórico de cultos']]],
   // DIR-GC-ENTREGA-FUNCIONAL-20261206 · o painel de GCs não tinha entrada no menu Gestão (só pelos Eixos); mesmas rotas e guardas.
   ['gc','Grupos de Crescimento',[['gcpainel','Painel de GCs'],['gcorganograma','Organograma de GCs'],['gcs','Cadastro e relação de GCs'],['gcdiretorio','Buscar GCs']]]
 ];
 const groupIcons={
   menu:'M4 6h16M4 12h16M4 18h16',
   fechar:'M6 6l12 12M18 6L6 18',
   agenda:'M4 6h16v14H4zM8 4v4m8-4v4M4 10h16',
   geral:'M4 4h16v16H4zM4 10h16M10 10v10',
   pessoas:'M8 11a3 3 0 1 0 0-6 3 3 0 0 0 0 6ZM2 20v-2a4 4 0 0 1 4-4h4a4 4 0 0 1 4 4v2M16 5a3 3 0 0 1 0 6m1 3a4 4 0 0 1 4 4v2',
   comunidade:'M4 20V9l8-5 8 5v11M2 20h20M10 20v-5h4v5',
   estrutura:'M12 3v6m-8 6v-4h16v4M2 15h4v5H2zm8 0h4v5h-4zm8 0h4v5h-4z',
   culto:'M4 20V9l8-5 8 5v11M2 20h20M12 3v5M10 5h4M10 20v-5h4v5',
   musica:'M9 18V5l11-2v13M9 18a3 2 0 1 1-6 0 3 2 0 0 1 6 0Zm11-2a3 2 0 1 1-6 0 3 2 0 0 1 6 0Z',
   producao:'M3 9h18v11H3zM3 9l-1-4 17-3 1 4M7 4l3 4m3-5 3 4',
   missao:'M12 20l-7-7a4 4 0 0 1 6-6l1 1 1-1a4 4 0 0 1 6 6z',
   usuario:'M12 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8ZM4 21v-2a6 6 0 0 1 6-6h4a6 6 0 0 1 6 6v2',
   inicio:'M3 11l9-8 9 8v10H3zM9 21v-7h6v7',
   sair:'M15 4h4v16h-4M10 8l-4 4 4 4M6 12h10',
   rede:'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18ZM3 12h18M12 3c3 3 3 15 0 18M12 3c-3 3-3 15 0 18'
 };
 function icon(kind){
   const svg=document.createElementNS('http://www.w3.org/2000/svg','svg');
   svg.setAttribute('viewBox','0 0 24 24');svg.setAttribute('aria-hidden','true');
   const path=document.createElementNS('http://www.w3.org/2000/svg','path');
   path.setAttribute('d',groupIcons[kind]);svg.append(path);return svg;
 }
 const expanded=new Set(['pessoas']);
 const nav=el('nav',{class:'gn-nav','aria-label':'Navegação institucional'});
 const content=el('div',{class:'gn-content',id:'gn-content',tabindex:'-1'});
 const notice=el('div',{class:'gn-notice',role:'status','aria-live':'polite',hidden:''});
 const cp=el('select',{'aria-label':'Selecionar campus'},options.map(c=>el('option',{value:c.campus_id,text:c.nome})));
 cp.value=current.campus_id;
 const affiliation=el('p',{class:'muted',text:'Consultando vínculo pessoal…'});
 const menuToggle=el('button',{type:'button',class:'gn-icon-control','aria-label':'Alternar menu lateral','aria-controls':'gn-sidebar',onclick:()=>setSidebar(!sidebarOpen)},[icon('menu')]);
 const userMenu=el('details',{class:'gn-user'});
 const lembretesGC=button('Pendências de GC',()=>go('gclembretes'));
 lembretesGC.hidden=true;
 const communicationAlerts=button('Minhas demandas da Comunicação',()=>go('atribuicoescomunicacao'));
 communicationAlerts.hidden=true;
 const initials=el('span',{class:'gn-avatar',text:'G'});
 userMenu.append(el('summary',{'aria-label':'Menu do usuário'},[initials,el('span',{class:'gn-user-chevron','aria-hidden':'true',text:'⌄'})]),
   el('div',{class:'gn-user-popover'},[
     affiliation,lembretesGC,communicationAlerts,
     ctx.modoSessao?.alternavel?button(ctx.modoSessao.genesiano?'Retornar ao Modo Gestão':'Ativar Modo Genesiano',
       ()=>ctx.alternarModo(!ctx.modoSessao.genesiano)):null,
     mapSites.length?button('Minha disponibilidade',()=>go('disponibilidade')):null,button('Meu GC',()=>go('meugc')),button('Meus cursos',()=>go('meuscursos')),button('Minha jornada',()=>go('minhajornada')),button('Minha escala',()=>go('minhaescala')),mapSites.length?button('Minha Agenda',()=>go('minhaagenda')):null,button('Meu cadastro',()=>go('meu')),button('Configurações',()=>go('configuracoes')),
     button('Sair',()=>document.getElementById('logout')?.click())
   ]));
 const modeControl=el('div',{class:'gn-modes',role:'group','aria-label':'Modalidade de navegação'},[
   button('Gestão',()=>chooseMode('gestao')),button('Eixos',()=>chooseMode('eixos'))
 ]);
 modeControl.hidden=!campusList.length&&!mapSites.length;
 const header=el('header',{class:'gn-head'},[
   el('div',{class:'gn-head-left'},[menuToggle,el('div',{class:'gn-identity'},[
     el('strong',{text:'gênesis'}),el('span',{text:'gestão'})
   ]),el('small',{class:'gn-mission',text:'Amamos, Acolhemos, Servimos e Influenciamos.'})]),
   el('div',{class:'gn-head-right'},[el('small',{class:'gn-current-mode',text:ctx.modoSessao?.genesiano?'Modo Genesiano':'Modo Gestão'}),options.length||mapSites.length?cp:null,userMenu])
 ]);
 const closeMenu=el('button',{type:'button',class:'gn-icon-control gn-close-menu','aria-label':'Fechar menu lateral',
   onclick:()=>{setSidebar(false);menuToggle.focus();}},[icon('fechar')]);
 const aside=el('aside',{class:'gn-sidebar',id:'gn-sidebar'},[closeMenu,ctx.modoSessao?.genesiano?null:modeControl,nav]);
 const skip=el('a',{class:'gn-skip',href:'#gn-content',text:'Ir para o conteúdo',onclick:event=>{
   event.preventDefault();content.focus();
 }});
 const managementAccess=ctx.modoSessao?.genesiano===true&&ctx.modoSessao.alternavel===true
   ?el('div',{class:'gn-management-access'},[
     el('p',{},[el('strong',{text:'Modo Genesiano'}),' · Seu acesso ao Modo Gestão já está disponível.']),
     button('Entrar no Modo Gestão',()=>ctx.alternarModo(false),false)
   ])
   :null;
 const scrim=el('div',{class:'gn-menu-scrim','aria-hidden':'true',onclick:()=>setSidebar(false)});
 const shell=el('div',{class:'gn-shell'},[skip,header,scrim,aside,el('section',{class:'gn-main'},[notice,managementAccess,content])]);
 root.replaceChildren(shell);
 function setSidebar(open){
   sidebarOpen=open;
   aside.hidden=!open;
   shell.classList.toggle('gn-menu-closed',!open);
   menuToggle.setAttribute('aria-expanded',String(open));
 }
 const onViewport=()=>setSidebar(!mobile.matches);
 mobile.addEventListener('change',onViewport);
 setSidebar(sidebarOpen);
 shell.addEventListener('keydown',event=>{
   if(event.key!=='Escape')return;
   if(userMenu.open){userMenu.open=false;userMenu.querySelector('summary').focus();}
   else if(mobile.matches&&sidebarOpen){setSidebar(false);menuToggle.focus();}
 });
 const notify=(s)=>{notice.textContent=s||'';notice.hidden=!s};
 const labels={nome:'Nome',nascimento:'Nascimento',email_contato:'E-mail',whatsapp:'WhatsApp',instagram:'Instagram',
   escolaridade:'Escolaridade',como_conheceu:'Como conheceu a Gênesis',origem_detalhe:'Outro motivo',estado_civil:'Estado civil',naturalidade:'Naturalidade',apelido:'Apelido',
   sexo:'Sexo',profissao:'Profissão',profissoes:'Profissões',profissao_outra:'Outra profissão',
   tipo_documento:'Tipo de documento',documento:'Documento',tipo_sanguineo:'Tipo sanguíneo',
   pais_residencia:'País',cep:'CEP',logradouro:'Logradouro',numero:'Número',complemento:'Complemento',
   bairro:'Bairro',cidade:'Cidade',estado:'Estado / província',endereco:'Endereço',
   familiar:'Familiar declarado',vinculo_familiar:'Relação familiar declarada',batismo_declarado:'Batismo declarado',
   igreja_batismo:'Igreja do batismo',data_batismo:'Data do batismo',aptidoes:'Aptidões',interesses:'Interesses',trilha:'Trilha declarada'};
 const entries=data=>Object.entries(data).filter(([key,value])=>labels[key]&&value?.length)
   .map(([key,value])=>[labels[key],Array.isArray(value)?value.join(', '):key==='nascimento'?dateLabel(value):value]);
 const totp=window.genesisTotp(client.auth);
 const rpc=async(name,args={})=>{
   let result=await client.rpc(name,args);
   if(result.error?.details==='GENESIS_TOTP_REQUIRED'){
     if(!(await totp.confirm()))throw Error('Confirmação cancelada. A operação não foi executada.');
     result=await client.rpc(name,args);
   }
   if(result.error)throw Error(result.error.message||'Operação não concluída');
   return result.data;
 };
 userMenu.addEventListener('toggle',()=>{
   if(!userMenu.open)return;
   rpc('comunicacao_minhas_atribuicoes').then(items=>{
     if(!userMenu.isConnected)return;
     communicationAlerts.hidden=!items.length;
     communicationAlerts.textContent='Minhas demandas da Comunicação ('+items.length+')';
   }).catch(()=>{communicationAlerts.hidden=true;});
 });
 userMenu.addEventListener('toggle',async()=>{
   if(!userMenu.open||!allowedPage('gclembretes'))return;
   try{
     const [lembretes,visitas,ausencias,interesses]=await Promise.all([rpc('gc_meus_lembretes'),rpc('gc_avisos_visitas'),rpc('gc_alertas_ausencias'),
       rpc('gc_interesses_recebidos').catch(()=>[])]);
     if(!userMenu.isConnected)return;
     const novos=interesses.filter(x=>x.estado==='aberto').length;
     lembretesGC.hidden=!lembretes.length&&!visitas.length&&!ausencias.length&&!interesses.length;
     lembretesGC.textContent='Pendências de GC ('+lembretes.length+')'+(visitas.length?' · Visitas ('+visitas.length+')':'')+(ausencias.length?' · Acompanhamento ('+ausencias.length+')':'')+(novos?' · Interesses ('+novos+')':'');
   }catch{lembretesGC.hidden=true;}
 });
 function title(name,description){
   const section=groups.find(([, ,routes])=>routes.some(([id])=>id===page))?.[1];
   const placement={agenda:['Gestão','Agenda'],mapa:['Gestão','Estrutura institucional'],comunicacao:['Eixos','Experiência & Produção']};
   const trail=placement[page]||(page==='eixo'?['Eixos',name]:page==='inicio'?['Início','Visão geral']:
     ['Início',...section&&section!==name?[section]:[],name]);
   content.dataset.page=page;
   content.append(el('header',{class:'gn-page-heading'},[
     el('p',{class:'gn-breadcrumb','aria-label':'Localização',text:trail.join(' / ')}),
     el('h1',{text:name}),el('p',{class:'muted',text:description})
   ]));
 }
 function moduleTabs(label,active,items,selectTab){
   return el('nav',{class:'gn-module-tabs','aria-label':label},items.map(([id,name,symbol])=>{
     const control=button(name,()=>selectTab(id),active!==id);
     control.prepend(icon(symbol));
     if(active===id)control.setAttribute('aria-current','page');
     return control;
   }));
 }
 function metrics(items){
   return el('div',{class:'gn-stats'},items.map(([name,value,tone])=>
     el('div',{class:'gn-stat','data-tone':tone||'orange'},[
       el('span',{text:name}),el('strong',{text:String(value??'—')})
     ])));
 }
 const panel=(label,children=[])=>el('section',{class:'gn-panel'},[el('h2',{text:label}),...children]);
 const table=(headers,rows)=>el('div',{class:'gn-scroll'},[el('table',{},[el('thead',{},[el('tr',{},headers.map(x=>el('th',{text:x})))]),el('tbody',{},rows.length?rows.map(r=>el('tr',{},r.map(v=>el('td',{},[v instanceof Node?v:String(v??'—')])))):[el('tr',{},[el('td',{colspan:headers.length,text:'Nenhum registro encontrado.'})])])])]);
 const field=(label,name,type='text',value='',attrs={})=>{const i=el('input',{name,type,value,...attrs});return el('label',{class:'gn-field'},[el('span',{text:label}),i])};
 const sel=(label,name,options,value='')=>{const i=el('select',{name},options.map(o=>el('option',{value:o[0],text:o[1]})));i.value=String(value??'');return el('label',{class:'gn-field'},[el('span',{text:label}),i])};
 const dayField=(value='',optional=false)=>sel('Dia da semana','dia',[...(optional?[['','A definir']]:[]),...days.map((d,i)=>[String(i),d])],value);
 const activeField=(v=true)=>sel('Situação','ativo',[['true','Ativo'],['false','Inativo']],String(v));
 const form=(fields,label,action)=>{const f=el('form',{class:'gn-form'},[...fields,el('button',{type:'submit',class:'small',text:label})]);f.addEventListener('submit',async e=>{e.preventDefault();const b=f.querySelector('button[type=submit]');if(b.disabled)return;b.disabled=true;notify('');try{await action(Object.fromEntries(new FormData(f)))}catch(err){notify(err.message||'Falha ao salvar.')}finally{b.disabled=false}});return f};
 const formBox=(label,fields,action)=>panel(label,[form(fields,'Salvar',action)]);
 const dateLabel=(v)=>v?String(v).slice(0,10).split('-').reverse().join('/'):'—';
 const timeLabel=(v)=>v?String(v).slice(0,5):'A definir';
 const stamp=(v)=>v?new Date(v).toLocaleString('pt-BR-u-ca-gregory-nu-latn'):'—';
 const extract=(s)=>{const p=el('pre',{class:'gn-extract',text:s});const b=button('Copiar extrato para WhatsApp',async()=>{try{await navigator.clipboard.writeText(s);notify('Extrato copiado.')}catch{notify('Selecione e copie o texto manualmente.')}});return el('div',{class:'gn-extract-box'},[p,b])};
 const afterSave=async(text)=>{await render();if(root.isConnected){content.prepend(panel('Registro concluído',[extract(text)]));notify('Salvo no banco institucional.')}};
 const getPeople=(c)=>rpc('listar_pessoas_campus',{campus_alvo:c});
 // CO-0007 V03: gráficos legíveis com números, proporções e denominador explícito; estados vazios sem dados fictícios.
 const chartColors={genesiano_membro:'#e98236',genesiano:'#363636',frequentador:'#c9c6c2',desligado:'#a5683d',outros:'#8f8f8f'};
 const pct=(n,total)=>total?Math.round(n*1000/total)/10:0;
 function situacaoChart(people,unidade='genesianos vinculados'){
   const total=people.length;
   if(!total)return [el('p',{class:'muted',text:'Nenhum genesiano vinculado para exibir.'})];
   const rows=Object.entries(statusNames).map(([k,v])=>[v,people.filter(x=>x.situacao===k).length,chartColors[k]||chartColors.outros]);
   const outros=total-rows.reduce((sum,[,n])=>sum+n,0);
   if(outros>0)rows.push(['Sem situação registrada',outros,chartColors.outros]);
   let acc=0;
   const stops=rows.map(([,n,cor])=>{const from=acc;acc+=n*100/total;return n?cor+' '+from+'% '+acc+'%':null;}).filter(Boolean);
   const donut=el('div',{class:'gn-donut',role:'img','aria-label':rows.map(([v,n])=>v+': '+n).join('; ')+'. Total: '+total},
     [el('div',{},[el('strong',{text:String(total)}),el('small',{text:'Total'})])]);
   donut.style.background='conic-gradient('+stops.join(',')+')';
   return [el('p',{class:'muted',text:'Total: '+total+' '+unidade+' (100%)'}),
     el('div',{class:'gn-chart-row'},[donut,el('ul',{class:'gn-chart-legend'},rows.map(([v,n,cor])=>el('li',{'data-valor':String(n)},[
       el('span',{class:'gn-chart-dot','aria-hidden':'true',style:'background:'+cor}),
       el('span',{},[el('span',{text:v}),el('strong',{text:n+' · '+String(pct(n,total)).replace('.',',')+'%'})])])))])];
 }
 function cultosChart(cultos){
   const lista=cultos.slice(0,5).slice().sort((a,b)=>String(a.data_culto).localeCompare(String(b.data_culto)));
   if(!lista.length)return [el('p',{class:'muted',text:'Nenhum culto registrado neste campus.'})];
   const max=Math.max(1,...lista.map(x=>Number(x.total_pessoas)||0));
   return [el('p',{class:'muted',text:'Últimos '+lista.length+(lista.length===1?' culto registrado':' cultos registrados')+' · '+dateLabel(lista[0].data_culto)+
       (lista.length>1?' a '+dateLabel(lista.at(-1).data_culto):'')+' · total de pessoas registrado no culto'}),
     el('ul',{class:'gn-bars'},lista.map(x=>{
       const n=Number(x.total_pessoas)||0, fill=el('span',{class:'gn-bar-fill'});
       fill.style.width=(n*100/max)+'%';
       return el('li',{class:'gn-bar','data-valor':String(n)},[
         el('span',{class:'gn-bar-label'},[el('strong',{text:dateLabel(x.data_culto).slice(0,5)}),el('small',{text:x.tipo_nome||'Culto'})]),
         el('span',{class:'gn-bar-track',role:'img','aria-label':(x.tipo_nome||'Culto')+' em '+dateLabel(x.data_culto)+': '+n+' pessoas'},[fill]),
         el('strong',{class:'gn-bar-value',text:String(n)}),
         el('small',{class:'gn-bar-extra',text:'Visitantes '+(x.visitantes??0)+' · Crianças '+(x.total_criancas??0)})]);
     })),
     el('details',{},[el('summary',{text:'Ver dados em tabela'}),
       table(['Culto','Data','Pessoas','Visitantes','Crianças'],lista.map(x=>[x.tipo_nome,dateLabel(x.data_culto),x.total_pessoas,x.visitantes,x.total_criancas]))])];
 }
 const getGcs=(c)=>rpc('listar_gcs',{campus_alvo:c});
 const getTypes=(c)=>rpc('listar_tipos_culto',{campus_alvo:c});
 const getCultos=(c)=>rpc('listar_cultos',{campus_alvo:c});
 const op=()=>crypto.randomUUID();
 function allowedPage(id){
   if(id==='perfis')return !ctx.modoSessao?.genesiano&&perfisAvailable===true;
   if(id==='meu'||id==='configuracoes'||id==='meugc'||id==='genesiano'||id==='contribuicoes'||id==='meuscursos'||id==='minhajornada'||id==='minhaescala')return true;
   if(id==='cursos'||id==='equipes'||id==='escalaculto'||id==='repertorio'||id==='ensaios'||id==='teatro')return !ctx.modoSessao?.genesiano&&cursosSites().length>0;
   // A16 Z1: a liderança e a supervisão entram pelo eixo (Modo Gestão); o integrante designado conta na área pessoal. O servidor decide.
   if(id==='zeladoria')return cursosSites().length>0;
   if(id==='trilha')return !ctx.modoSessao?.genesiano&&trilhaSites().length>0;
   if(id==='batismo')return !ctx.modoSessao?.genesiano&&batismoSites().length>0;
   if(id==='voluntario')return !ctx.modoSessao?.genesiano&&serviceSites().length>0;
   if(id==='legacykids')return global&&!ctx.modoSessao?.genesiano&&campusList.length>0;
   if(id==='connect')return !ctx.modoSessao?.genesiano&&connectSites().length>0;
   if(id==='pastoral')return !ctx.modoSessao?.genesiano&&pastoralSites().length>0;
   if(id==='cadastrobase')return !ctx.modoSessao?.genesiano&&cadastroSites().length>0;
   if(id==='comunicacao')return !ctx.modoSessao?.genesiano&&communicationSites().length>0;
   if(id==='atribuicoescomunicacao')return mapSites.length>0;
   if(id==='gcdiretorio')return mapSites.length>0;
   if(id==='gclembretes')return mapSites.length>0&&!ctx.modoSessao?.genesiano;
   if(id==='gcpainel'||id==='gcorganograma')return mapSites.length>0&&!ctx.modoSessao?.genesiano;
   if(id==='gcs')return campusList.length>0;
   if(id==='eixo')return !ctx.modoSessao?.genesiano&&(campusList.length>0||mapSites.length>0);
   if(id==='processos')return global;
   if(['mapa','agenda','minhaagenda'].includes(id))return mapSites.length>0;
   if(id==='disponibilidade')return mapSites.length>0;
   if(id==='funcoes')return global;
   if(id==='painelgenesianos')return global;
   if(id==='espacos')return global||admins.size>0;
   if(id==='cadastro'||id==='solicitacoes')return admins.size>0;
   return campusList.length>0 && (id==='inicio'||id==='eixo'||groups.some(([, ,items])=>items.some(([key])=>key===id)));
 }
 const componentPages=new Map([['connect',['connect','Abrir Connect']],['gc',['gcpainel','Abrir Grupos de Crescimento']],['secretaria',['pessoas','Abrir Genesianos']],['kids',['legacykids','Configurar turmas']],['voluntarios',['voluntario','Abrir Serviço Voluntário']],['midia',['comunicacao','Abrir Comunicação']],['comunicacao',['comunicacao','Abrir Comunicação']],
   // ML03: Trilha e Batismo no contexto ministerial do eixo, com as mesmas rotas e guardas já existentes.
   ['trilha',['trilha','Abrir Trilha e Gabinete']],['batismo',['batismo','Abrir Escola do Batismo']],
   ['zeladoria',['zeladoria','Abrir Zeladoria']],
   // DIR-ARQ-NAVEGACAO-EQUIPES §2: Worship Vocal e Instrumental já têm área própria (equipe, escala, repertório e ensaios).
   ['worship_vocal',['equipes','Abrir Equipes ministeriais']],['worship_instrumental',['equipes','Abrir Equipes ministeriais']],
   // SOL-ENG01-ADORACAO-ARTE-DANCA: Arte Profética e Dança usam Equipes e Escalas com liderança, equipe e escala próprias (grupo de escala por ministério no servidor).
   ['arte',['equipes','Abrir Equipes ministeriais']],['danca',['equipes','Abrir Equipes ministeriais']],
   // Teatro V01: área própria (apresentações, elenco, ensaios, agenda e histórico); atalho só com leitura confirmada em Equipes.
   ['teatro',['teatro','Abrir Teatro']]]);
 // Ministérios que o servidor libera em Equipes no campus que a tela usará (ministerio_equipes_contexto). null = consulta falhou:
 // sem confirmação não há atalho por ministério (revisão Codex rc.65). O link de um ministério sem leitura vira nome sem ação.
 const equipesLeitura=new Map();
 // Mesmo campus que a tela de Equipes adotará (syncCampuses): o atual, se elegível; senão o de vínculo; senão o primeiro.
 const campusEquipes=campus=>{const sites=cursosSites();
   return (sites.find(x=>x.campus_id===campus)||sites.find(x=>x.campus_id===initialCampus?.campus_id)||sites[0])?.campus_id||null;};
 const equipesLegiveis=(atual,refresh=false)=>{
   const campus=campusEquipes(atual);
   if(!campus||!allowedPage('equipes'))return Promise.resolve(null);
   if(refresh)equipesLeitura.delete(campus);
   if(!equipesLeitura.has(campus))equipesLeitura.set(campus,rpc('ministerio_equipes_contexto',{campus})
     .then(lista=>new Set((Array.isArray(lista)?lista:[]).map(m=>m.componente_id))).catch(()=>{equipesLeitura.delete(campus);return null;}));
   return equipesLeitura.get(campus);
 };
 const componenteUtil=(entry,legiveis)=>{const d=componentPages.get(entry.codigo);
   return !!d&&allowedPage(d[0])&&((d[0]!=='equipes'&&d[0]!=='teatro')||(!!legiveis&&legiveis.has(entry.componente_id)));};
 // Abre o destino do ministério; em Equipes, já seleciona o ministério clicado (sem misturar com outro ministério).
 const abrirComponente=(entry,campus=current?.campus_id)=>{const d=componentPages.get(entry.codigo);if(!d)return;
   const alvo=d[0]==='equipes'?campusEquipes(campus):null;
   if(alvo&&entry.componente_id){if(!equipesStates.has(alvo))equipesStates.set(alvo,{});equipesStates.get(alvo).componente=entry.componente_id;}
   go(d[0],null,alvo?entry.componente_id||null:null);};
 // Endereço do ministério para nova aba: #equipes/<componente_id> (a tela valida o ministério pelo servidor).
 const rotaComponente=entry=>{const d=componentPages.get(entry.codigo);return d?.[0]==='equipes'&&entry.componente_id?'#equipes/'+entry.componente_id:null;};
 const componentName=entry=>({gc:'Grupos de Crescimento',midia:'Comunicação',voluntarios:'Serviço Voluntário'})[entry.codigo]||entry.nome;
 // Indicadores do Painel de Genesianos que abrem a Relação filtrada (mesmos critérios de painel_genesianos no servidor).
 const relacaoFiltros=new Map([['ativos','Genesianos ativos'],['batizados','Membros batizados'],['menores','Menores com responsável'],
   ['ficha','Sem ficha'],['email','E-mail ausente'],['escolaridade','Escolaridade ausente']]);
 function currentRoute(){
   return page==='eixo'?'#eixo/'+axisId:page==='equipes'&&equipesRota?'#equipes/'+equipesRota:page==='pessoas'&&relacaoFiltro?'#pessoas/'+relacaoFiltro:'#'+page;
 }
 function readRoute(){
   // DIR-PAINEL-GENESIANOS-CARDS-FILTROS: #pessoas/<indicador> abre a Relação com o filtro do card.
   const match=location.hash.match(/^#([a-z]+)(?:\/([0-9a-f-]{36}|[a-z]+))?$/i);
   const id=match?.[1], uuid=/^[0-9a-f-]{36}$/i.test(match?.[2]||'');
   if(id&&allowedPage(id)&&(id==='eixo'?uuid:id==='equipes'?!match[2]||uuid:id==='pessoas'?!match[2]||relacaoFiltros.has(match[2]):!match[2])){
     page=id;axisId=id==='eixo'?match[2]:null;equipesRota=id==='equipes'?match[2]||null:null;equipesRotaAplicada=null;
     relacaoFiltro=id==='pessoas'?match[2]||null:null;
   }else{page=defaultPage;axisId=null;equipesRota=null;equipesRotaAplicada=null;relacaoFiltro=null;}
 }
 function go(id,axis=null,componente=null){
   if(!allowedPage(id))return;
   page=id;axisId=axis;equipesRota=id==='equipes'?componente:null;equipesRotaAplicada=null;
   relacaoFiltro=id==='pessoas'&&relacaoFiltros.has(componente)?componente:null;
   if(location.hash!==currentRoute())history.pushState(null,'',currentRoute());
   userMenu.open=false;
   if(mobile.matches)setSidebar(false);
   render();
 }
 let hasGifts=false, myName='';
 const homeSite=()=>mapSites.find(site=>site.campus_id===ctx.ficha?.campus_vinculo)||mapSites[0]||campusList.find(site=>site.campus_id===ctx.ficha?.campus_vinculo)||campusList[0]||null;
 // Navegação inferior do Modo Genesiano em telas pequenas (protótipo 15); Contribuições só quando houver dados divulgados.
 const bottomNav=ctx.modoSessao?.genesiano?el('nav',{class:'gn-bottom-nav','aria-label':'Navegação rápida'}):null;
 function syncBottomNav(){
   if(!bottomNav)return;
   const item=(labelText,id,symbol,fn)=>el('button',{type:'button','aria-current':page===id?'page':null,onclick:fn||(()=>go(id))},[icon(symbol),el('span',{text:labelText})]);
   bottomNav.replaceChildren(item('Início','genesiano','inicio'),
     allowedPage('agenda')?item('Agenda','agenda','agenda'):'',
     hasGifts?item('Contribuições','contribuicoes','missao'):'',
     item('Meu cadastro','meu','usuario'),
     item('Sair','sair','sair',()=>document.getElementById('logout')?.click()));
 }
 if(bottomNav){shell.append(bottomNav);shell.classList.add('gn-has-bottom');}
 const onHistory=()=>{readRoute();render();};
 window.addEventListener('popstate',onHistory);
 function fetchCatalog(refresh=false){
   if(!catalogRequest||refresh){
     catalogRequest=Promise.all([
       client.from('eixos').select('eixo_id,codigo,nome,ordem').order('ordem'),
       client.from('componentes_institucionais').select('componente_id,eixo_id,codigo,nome,tipo,idade_minima_servico,ativo').order('nome')
     ]).then(([axes,components])=>{
       if(axes.error||components.error)throw Error('Não foi possível consultar a estrutura institucional.');
       // Worship B4: componente preservado só para histórico (ativo=false) não é oferecido em novas operações.
       // DIR-FECHAMENTO-ADORACAO-PRESENCA §1: ordem aprovada dos seis ministérios de Adoração & Presença; os demais seguem por nome.
       const ordem=['worship_vocal','worship_instrumental','arte','danca','teatro','intercessao'];
       const pos=c=>{const i=ordem.indexOf(c.codigo);return i<0?ordem.length:i;};
       return {axes:axes.data||[],components:(components.data||[]).filter(c=>c.ativo!==false).sort((x,y)=>pos(x)-pos(y))};
     }).catch(error=>{catalogRequest=null;throw error;});
   }
   return catalogRequest;
 }
 function navItem(label,id,axis=null){
   const active=page===id&&axisId===axis;
   const route=axis?'#eixo/'+axis:'#'+id;
   return el('a',{class:'gn-nav-item'+(active?' selected':''),href:route,'aria-current':active?'page':null,
     text:label,onclick:event=>{if(event.ctrlKey||event.metaKey||event.shiftKey||event.altKey)return;event.preventDefault();go(id,axis)}});
 }
 function primaryNav(label,id,symbol){
   const item=navItem(label,id);
   item.prepend(icon(symbol));
   item.classList.add('gn-home-link');
   return item;
 }
 function navGroup(key,label,kind,items,active){
   const details=el('details',{class:'gn-nav-group'+(active?' active':''),open:expanded.has(key)||active?'':null});
   details.append(el('summary',{},[icon(kind),el('span',{text:label})]),el('div',{class:'gn-nav-sub'},items));
   details.addEventListener('toggle',()=>{if(details.open)expanded.add(key);else expanded.delete(key);});
   return details;
 }
 async function navRender(refresh=false){
   const token=++navSerial;
   [...modeControl.children].forEach((control,index)=>control.setAttribute('aria-pressed',String(index===(mode==='eixos'?1:0))));
   if(ctx.modoSessao?.genesiano||(!campusList.length&&mode==='gestao')){
     nav.replaceChildren(primaryNav('Início','genesiano','inicio'),navItem('Meu cadastro','meu'),navItem('Meu GC','meugc'));
     if(allowedPage('agenda'))nav.append(primaryNav('Agenda','agenda','agenda'));
     if(allowedPage('voluntario'))nav.append(navItem('Serviço Voluntário','voluntario'));
     if(allowedPage('connect'))nav.append(primaryNav('Connect','connect','missao'));
     if(allowedPage('pastoral'))nav.append(primaryNav('Equipe Pastoral','pastoral','pessoas'));
     if(allowedPage('cursos'))nav.append(primaryNav('Cursos','cursos','agenda'));
     if(allowedPage('trilha'))nav.append(primaryNav('Trilha e Gabinete','trilha','pessoas'));
     if(allowedPage('batismo'))nav.append(primaryNav('Escola do Batismo','batismo','pessoas'));
     if(allowedPage('perfis'))nav.append(primaryNav('Perfis e permissões','perfis','usuario'));
     nav.append(navItem('Meus cursos','meuscursos'),navItem('Minha jornada','minhajornada'),navItem('Minha escala','minhaescala'));
     if(allowedPage('cadastrobase'))nav.append(primaryNav('Cadastro Base','cadastrobase','estrutura'));
     if(allowedPage('comunicacao'))nav.append(navItem('Comunicação · Demandas','comunicacao'));
     if(allowedPage('gcpainel'))nav.append(navItem('Painel de GCs','gcpainel'));
     if(allowedPage('gcorganograma'))nav.append(navItem('Organograma de GCs','gcorganograma'));
     if(allowedPage('gcdiretorio'))nav.append(navItem('Buscar GCs','gcdiretorio'));
     if(allowedPage('mapa'))nav.append(navGroup('estrutura','Igrejas','estrutura',[navItem('Mapa Institucional','mapa')],page==='mapa'));
     return;
   }
   if(mode==='gestao'){
     // ML01–ML03 (DIR-ARQ-MENU-GESTAO-E-LOGIN): agrupamento do menu Gestão. Mesmas rotas e a mesma guarda (allowedPage);
     // nenhum acesso novo. Grupos sem item autorizado não aparecem.
     const links=items=>items.filter(([id])=>allowedPage(id)).map(([id,name])=>navItem(name,id));
     const group=(key,label,kind,items)=>{const list=links(items);return list.length?navGroup(key,label,kind,list,items.some(([id])=>id===page)):null;};
     const top=(id,label,kind)=>allowedPage(id)?primaryNav(label,id,kind):null;
     const ministries=el('div',{class:'gn-nav-ministerios'});
     nav.replaceChildren(...[el('p',{class:'gn-nav-label',text:'Gestão institucional'}),
       top('inicio','Visão geral','geral'),top('agenda','Agenda','agenda'),
       group('pessoas','Genesianos','pessoas',groups[0][2]),
       group('pastoral','Área Pastoral','pessoas',[['pastoral','Equipe Pastoral'],['trilha','Trilha e Gabinete']]),
       group('igrejas','Estrutura Institucional','estrutura',[['estrutura','Campus'],['espacos','Espaços'],['cultos','Catálogo e histórico de cultos'],
         ['mapa','Mapa institucional'],['processos','Processos institucionais'],['funcoes','Funções ministeriais']]),
       group('gcs','Grupos de Crescimento','comunidade',[['gcpainel','Painel de GCs'],['gcorganograma','Organograma de GCs'],['gcs','Cadastro e relação de GCs'],['gcdiretorio','Buscar GCs']]),
       ministries,
       top('cursos','Cursos','agenda'),top('cadastrobase','Cadastro Base','estrutura'),top('perfis','Perfis e permissões','usuario'),top('configuracoes','Configurações','usuario')
     ].filter(Boolean));
     // Ministérios: catálogo real agrupado pelos eixos, só entradas autorizadas; GC fica no próprio grupo (sem duplicação).
     if(allowedPage('eixo'))Promise.all([fetchCatalog(refresh),equipesLegiveis(current?.campus_id,refresh)]).then(([{axes,components},legiveis])=>{
       if(token!==navSerial||!shell.isConnected)return;
       const axisIcons=['musica','producao','estrutura','pessoas','missao','culto'];
       const axisGroups=axes.map((axis,index)=>{
         // DIR-ARQ-NAVEGACAO-EQUIPES §2: o eixo lista todos os componentes ativos do catálogo (GC fica no próprio grupo).
         // Com área implantada e autorizada: link; sem área: nome sem ação, sem simular funcionalidade nem ampliar acesso.
         const entries=components.filter(x=>x.eixo_id===axis.eixo_id&&x.codigo!=='gc').map(entry=>[entry,componentPages.get(entry.codigo)]);
         const usable=([entry])=>componenteUtil(entry,legiveis);
         const link=([entry,destination])=>{const a=navItem(componentName(entry),destination[0]);const rota=rotaComponente(entry);if(rota)a.href=rota;
           a.onclick=event=>{if(event.ctrlKey||event.metaKey||event.shiftKey||event.altKey)return;event.preventDefault();abrirComponente(entry);};return a;};
         return navGroup('ministerio-'+axis.eixo_id,axis.nome,axisIcons[index]||'estrutura',
           [navItem('Visão geral','eixo',axis.eixo_id),...entries.map(item=>usable(item)?link(item):
             el('span',{class:'gn-nav-pending',title:'Área ministerial ainda não implantada',text:componentName(item[0])}))],
           axisId===axis.eixo_id||entries.some(item=>usable(item)&&item[1][0]===page));
       });
       // Worship B1/B2: Equipes ministeriais e Escala do culto dentro de Ministérios, sem novo item no primeiro nível (ML01–ML03).
       const equipes=allowedPage('equipes')?[navItem('Equipes ministeriais','equipes'),navItem('Escala do culto','escalaculto'),navItem('Repertório do culto','repertorio'),navItem('Ensaios do Worship','ensaios')]:[];
       if(axisGroups.length||equipes.length)ministries.replaceChildren(navGroup('ministerios','Ministérios','missao',[...equipes,...axisGroups],
         page==='eixo'||page==='equipes'||page==='escalaculto'||page==='repertorio'||page==='ensaios'||axisGroups.some(g=>g.classList.contains('active'))));
     }).catch(()=>{});
     return;
   }
   nav.replaceChildren(el('p',{class:'muted',text:'Carregando eixos…'}));
   try{
     const [{axes,components},legiveis]=await Promise.all([fetchCatalog(refresh),equipesLegiveis(current?.campus_id,refresh)]);
     if(token!==navSerial||!shell.isConnected)return;
     const axisIcons=['musica','producao','estrutura','pessoas','missao','culto'];
     nav.replaceChildren(el('p',{class:'gn-nav-label',text:'Estrutura ministerial'}),...axes.map((axis,index)=>{
       const entries=components.filter(x=>x.eixo_id===axis.eixo_id);
       return navGroup(axis.eixo_id,axis.nome,axisIcons[index]||'estrutura',[
         navItem('Visão geral','eixo',axis.eixo_id),
         ...entries.map(entry=>{
           const destination=componentPages.get(entry.codigo);
           if(!componenteUtil(entry,legiveis))return el('span',{class:'gn-nav-pending',text:componentName(entry)});
           const a=navItem(componentName(entry),destination[0]);
           const rota=rotaComponente(entry);if(rota)a.href=rota;
           a.onclick=event=>{if(event.ctrlKey||event.metaKey||event.shiftKey||event.altKey)return;event.preventDefault();abrirComponente(entry);};
           return a;
         })
       ],axisId===axis.eixo_id||entries.some(entry=>componentPages.get(entry.codigo)?.[0]===page));
     }));
     if(!axes.length)nav.append(el('p',{class:'muted',text:'Catálogo indisponível para este perfil.'}));
   }catch(error){
     if(token===navSerial&&shell.isConnected)nav.replaceChildren(el('p',{class:'muted',text:error.message}),button('Tentar novamente',()=>navRender(true)));
   }
 }
 function chooseMode(next){
   if(next===mode)return;
   mode=next;
   navRender(next==='eixos');
   modeControl.children[next==='eixos'?1:0].focus();
 }
 function syncCampuses(){
   const available=availableCampuses();
   if(!available.some(site=>site.campus_id===current.campus_id)&&available.length){
     current=available.find(site=>site.campus_id===initialCampus?.campus_id)||available[0];
   }
   cp.replaceChildren(...available.map(site=>el('option',{value:site.campus_id,text:site.nome})));
   cp.hidden=!available.length;
   cp.value=current.campus_id;
 }
 cp.onchange=()=>{current=availableCampuses().find(c=>c.campus_id===cp.value)||current;render()};
 async function render(){perfisMount?.invalidate();perfisMount=null;syncCampuses();syncBottomNav();const token=++serial,c=current?.campus_id,local=current?.nome||'Campus';navRender();notify('');content.replaceChildren(el('p',{text:'Carregando…'}));if(!c){content.replaceChildren(el('p',{text:'Nenhum campus autorizado.'}));return}
 try{
 // A16 Z4 (A16-10): termo de empréstimo pendente bloqueia qualquer página até aceite ou contestação do próprio responsável.
 if(termosZeladoria===null){try{termosZeladoria=(await rpc('zeladoria_meus_emprestimos'))?.pendentes||[];}catch{termosZeladoria=[];}if(token!==serial)return;}
 if(termosZeladoria.length){
   if(!document.getElementById('connect-css'))document.head.append(el('link',{id:'connect-css',rel:'stylesheet',href:'/connect.css?v=a16-19'}));
   if(!window.genesisZeladoriaTermo)await import('/zeladoria.js?v=0.5.8-rc.53');
   if(token!==serial)return;
   window.genesisZeladoriaTermo({target:content,pendentes:termosZeladoria,ui:{el,button,panel,field,form},service:{rpc,notify,op},
     concluir:()=>{termosZeladoria=null;render();},sair:()=>document.getElementById('logout')?.click()});
   return;
 }
 if(page==='perfis'){
   if(!allowedPage('perfis')){content.replaceChildren(el('p',{text:'Acesso indisponível neste contexto.'}));return;}
   if(!document.getElementById('perfis-v02-css'))document.head.append(el('link',{id:'perfis-v02-css',rel:'stylesheet',href:'/perfis-v02.css'}));
   await import('/perfis-v02.js');
   const {mountIntegratedPerfis}=await import('/perfis-v02-integration.mjs');
   if(token!==serial||!root.contains(shell))return;
   const target=el('div');content.replaceChildren(target);
   const m=await mountIntegratedPerfis(target,rpc);
   if(token!==serial||!root.contains(shell)){m.invalidate();return;}
   perfisMount=m;return;
 }
 if(page==='voluntario'){
   content.replaceChildren();title('Serviço Voluntário',local);
   await window.renderServicoVoluntario({root:content,campus:c,rpc,state:serviceState,isCurrent:()=>token===serial,
     refresh:render,getPeople,ui:{el,button,form,field,sel,panel,table,metrics,dateLabel,stamp,moduleTabs,notify,op}});
   return;
 }
 if(page==='legacykids'){
   const nucleos=await rpc('kids_nucleos',{campus:c});
   if(token!==serial)return;
   content.replaceChildren();title('Legacy Kids',local);
   const editor=el('div');
   const saveNucleus=async(nucleus,settings)=>{
     await rpc('kids_salvar_nucleo',{
       op:op(),campus:c,alvo:nucleus?.nucleo_id||null,versao_esperada:nucleus?.versao||null,...settings
     });
     if(token===serial){await render();notify('Configuração salva.');}
   };
   const edit=nucleus=>{
     const fields=[
       field('Nome da turma','nome','text',nucleus?.nome||'',{required:'',maxlength:80}),
       field('Idade mínima','idade_minima','number',nucleus?.idade_minima??'',{required:'',min:0,max:17,step:1}),
       field('Idade máxima','idade_maxima','number',nucleus?.idade_maxima??'',{required:'',min:0,max:17,step:1}),
       field('Crianças por ministro (opcional)','limite','number',nucleus?.limite_por_ministro??'',{min:1,max:32767,step:1}),
       activeField(nucleus?.ativo??true)
     ];
     const editForm=form(fields,nucleus?'Salvar alterações':'Cadastrar turma',async values=>{
       const minimum=Number(values.idade_minima), maximum=Number(values.idade_maxima);
       if(minimum>maximum)throw Error('A idade mínima deve ser menor ou igual à máxima.');
       await saveNucleus(nucleus,{nome:values.nome,idade_minima:minimum,idade_maxima:maximum,
         limite_por_ministro:values.limite===''?null:Number(values.limite),ativo:values.ativo==='true'});
     });
     editor.replaceChildren(panel(nucleus?'Editar turma':'Nova turma',[editForm]));
     editor.querySelector('input')?.focus();
   };
   function nucleusCard(nucleus){
     const limit=nucleus.limite_por_ministro;
     const settings=el('div',{class:'gn-kids-settings'});
     const editButton=button('Editar',()=>edit(nucleus));
     if(limit!==null&&nucleus.ativo){
       const decrease=button('−',()=>adjust(-1));
       const increase=button('+',()=>adjust(1));
       decrease.setAttribute('aria-label','Reduzir limite de '+nucleus.nome);
       increase.setAttribute('aria-label','Aumentar limite de '+nucleus.nome);
       decrease.disabled=limit<=1;
       increase.disabled=limit>=32767;
       async function adjust(change){
         decrease.disabled=true;
         increase.disabled=true;
         editButton.disabled=true;
         notify('');
         try{
           await saveNucleus(nucleus,{nome:nucleus.nome,idade_minima:nucleus.idade_minima,
             idade_maxima:nucleus.idade_maxima,limite_por_ministro:limit+change,ativo:nucleus.ativo});
         }catch(error){
           if(token===serial)notify(error.message||'Não foi possível ajustar o limite.');
         }finally{
           decrease.disabled=limit<=1;
           increase.disabled=limit>=32767;
           editButton.disabled=false;
         }
       }
       settings.append(decrease,el('strong',{class:'gn-kids-limit',text:limit}),increase);
     }else{
       settings.append(el('strong',{class:'gn-kids-limit',text:limit??'A definir'}));
     }
     return el('article',{class:'gn-kids-card'},[
       el('header',{class:'gn-kids-card-head'},[
         el('h3',{text:nucleus.nome}),
         el('span',{class:'gn-status',text:nucleus.ativo?'Ativo':'Inativo'})
       ]),
       el('p',{class:'muted',text:nucleus.idade_minima+' a '+nucleus.idade_maxima+' anos'}),
       el('p',{class:'gn-kids-setting-label',text:'Crianças por ministro'}),
       settings,
       editButton
     ]);
   }
   const cards=nucleos.length?el('div',{class:'gn-kids-grid'},nucleos.map(nucleusCard)):
     el('p',{class:'muted',text:'Nenhuma turma cadastrada neste campus.'});
   content.append(panel('Turmas do campus',[
     el('div',{class:'gn-actions'},[button('Nova turma',()=>edit(null),false)]),
     cards
   ]),editor);
   return;
 }
 if(page==='connect'){
   if(!document.getElementById('connect-css')){
     document.head.append(el('link',{id:'connect-css',rel:'stylesheet',href:'/connect.css?v=a16-19'}));
   }
   if(!window.genesisConnect)await import('/connect.js?v=0.5.8-rc.72');
   if(token!==serial)return;
   if(!connectStates.has(c))connectStates.set(c,{});
   await window.genesisConnect({target:content,campus:c,local,state:connectStates.get(c),
     isCurrent:()=>token===serial&&shell.isConnected,
     ui:{el,button,panel,field,sel,form,moduleTabs,metrics},service:{rpc,notify,op,reload:render,getPeople}});
   return;
 }
 if(page==='pastoral'){
   if(!document.getElementById('connect-css')){
     document.head.append(el('link',{id:'connect-css',rel:'stylesheet',href:'/connect.css?v=a16-19'}));
   }
   if(!window.genesisPastoral)await import('/pastoral.js?v=0.5.8-rc.14');
   if(token!==serial)return;
   if(!pastoralStates.has(c))pastoralStates.set(c,{});
   await window.genesisPastoral({target:content,campus:c,local,state:pastoralStates.get(c),
     isCurrent:()=>token===serial&&shell.isConnected,
     ui:{el,button,panel,field,sel,form,moduleTabs,metrics},service:{rpc,notify,op,reload:render,getPeople}});
   return;
 }
 if(page==='minhajornada'){
   if(!document.getElementById('connect-css')){
     document.head.append(el('link',{id:'connect-css',rel:'stylesheet',href:'/connect.css?v=a16-19'}));
   }
   if(!document.getElementById('jornada-css')){
     document.head.append(el('link',{id:'jornada-css',rel:'stylesheet',href:'/jornada.css?v=0.5.8-rc.44'}));
   }
   if(!window.genesisMinhaJornada)await import('/jornada.js?v=0.5.8-rc.44');
   if(token!==serial)return;
   await window.genesisMinhaJornada({target:content,ui:{el,button,panel,field,sel,form,moduleTabs,metrics},
     service:{rpc,notify,op,reload:render,getPeople},isCurrent:()=>token===serial&&shell.isConnected});
   return;
 }
 if(page==='cursos'||page==='meuscursos'){
   if(!document.getElementById('connect-css')){
     document.head.append(el('link',{id:'connect-css',rel:'stylesheet',href:'/connect.css?v=a16-19'}));
   }
   if(!window.genesisCursos)await import('/cursos.js?v=0.5.8-rc.30');
   if(token!==serial)return;
   const service={rpc,notify,op,reload:render,getPeople};
   const isCurrent=()=>token===serial&&shell.isConnected;
   const ui={el,button,panel,field,sel,form,moduleTabs,metrics};
   if(page==='meuscursos'){
     await window.genesisMeusCursos({target:content,ui,service,isCurrent});
     if(!isCurrent())return;
     if(!window.genesisMinhaTrilha)await import('/trilha.js?v=0.5.8-rc.70');
     if(isCurrent())await window.genesisMinhaTrilha({target:content,ui,service,isCurrent});
     if(!isCurrent())return;
     if(!window.genesisMeuBatismo)await import('/batismo.js?v=0.5.8-rc.71');
     if(isCurrent())await window.genesisMeuBatismo({target:content,ui,service,isCurrent});
     return;
   }
   if(!cursosStates.has(c))cursosStates.set(c,{});
   await window.genesisCursos({target:content,campus:c,local,state:cursosStates.get(c),isCurrent,ui,service});
   return;
 }
 if(page==='equipes'){
   // Worship B1: equipe e funções por ministério; autorização no servidor (ministerio_equipe).
   if(!document.getElementById('connect-css')){
     document.head.append(el('link',{id:'connect-css',rel:'stylesheet',href:'/connect.css?v=a16-19'}));
   }
   if(!window.genesisEquipes)await import('/equipes.js?v=0.5.8-rc.54');
   if(token!==serial)return;
   if(!equipesStates.has(c))equipesStates.set(c,{});
   // Endereço #equipes/<ministério>: aplicado na navegação (link, nova aba, voltar); a troca de aba depois atualiza o endereço.
   const estadoEquipes=equipesStates.get(c);
   if(equipesRota&&equipesRota!==equipesRotaAplicada)estadoEquipes.componente=equipesRota;
   else if(estadoEquipes.componente&&estadoEquipes.componente!==equipesRota){equipesRota=estadoEquipes.componente;history.replaceState(null,'',currentRoute());}
   equipesRotaAplicada=equipesRota;
   content.replaceChildren();
   await window.genesisEquipes({target:content,campus:c,local,state:equipesStates.get(c),
     isCurrent:()=>token===serial&&shell.isConnected,
     ui:{el,button,panel,field,sel,form,moduleTabs,metrics},service:{rpc,notify,op,reload:render,getPeople}});
   return;
 }
 if(page==='teatro'){
   // Teatro V01: autorização no servidor (teatro_painel; liderança vigente do campus).
   if(!document.getElementById('connect-css')){
     document.head.append(el('link',{id:'connect-css',rel:'stylesheet',href:'/connect.css?v=a16-19'}));
   }
   if(!window.genesisTeatro)await import('/teatro.js?v=0.5.8-rc.78');
   if(token!==serial)return;
   if(!teatroStates.has(c))teatroStates.set(c,{});
   content.replaceChildren();
   await window.genesisTeatro({target:content,campus:c,local,state:teatroStates.get(c),
     isCurrent:()=>token===serial&&shell.isConnected,
     ui:{el,button,panel,field,sel,form,moduleTabs,metrics},service:{rpc,notify,op,reload:render}});
   return;
 }
 if(page==='zeladoria'){
   // A16 Z1: estoque, conferência mensal e extrato de necessidade; autorização no servidor (zeladoria_contexto).
   if(!document.getElementById('connect-css')){
     document.head.append(el('link',{id:'connect-css',rel:'stylesheet',href:'/connect.css?v=a16-19'}));
   }
   if(!window.genesisZeladoria)await import('/zeladoria.js?v=0.5.8-rc.53');
   if(token!==serial)return;
   if(!zeladoriaStates.has(c))zeladoriaStates.set(c,{});
   content.replaceChildren();
   await window.genesisZeladoria({target:content,campus:c,local,state:zeladoriaStates.get(c),
     isCurrent:()=>token===serial&&shell.isConnected,
     ui:{el,button,panel,field,sel,form,moduleTabs,metrics,table},service:{rpc,notify,op,reload:render}});
   return;
 }
 if(page==='escalaculto'||page==='minhaescala'||page==='repertorio'||page==='ensaios'){
   // Worship B2: escala por ministério e Minha escala; autorização no servidor (escala_culto, minha_escala).
   if(!document.getElementById('connect-css')){
     document.head.append(el('link',{id:'connect-css',rel:'stylesheet',href:'/connect.css?v=a16-19'}));
   }
   if(!window.genesisEscala)await import('/escala.js?v=0.5.8-rc.78');
   if(page==='repertorio'&&!window.genesisRepertorio)await import('/repertorio.js?v=0.5.8-rc.36');
   if(page==='ensaios'&&!window.genesisEnsaios)await import('/ensaios.js?v=0.5.8-rc.78');
   if(token!==serial)return;
   content.replaceChildren();
   const isCurrent=()=>token===serial&&shell.isConnected;
   const ui={el,button,panel,field,sel,form,moduleTabs,metrics};
   const service={rpc,notify,op,reload:render,getPeople};
   if(page==='minhaescala'){await window.genesisMinhaEscala({target:content,ui,service,isCurrent});return;}
   if(!escalaStates.has(c))escalaStates.set(c,{});
   if(page==='ensaios'){await window.genesisEnsaios({target:content,campus:c,local,ui,service,isCurrent});return;}
   if(page==='repertorio'){await window.genesisRepertorio({target:content,campus:c,local,state:escalaStates.get(c),ui,service,isCurrent});return;}
   await window.genesisEscala({target:content,campus:c,local,state:escalaStates.get(c),ui,service,isCurrent});
   return;
 }
 if(page==='trilha'){
   if(!document.getElementById('connect-css')){
     document.head.append(el('link',{id:'connect-css',rel:'stylesheet',href:'/connect.css?v=a16-19'}));
   }
   if(!window.genesisTrilha)await import('/trilha.js?v=0.5.8-rc.70');
   if(token!==serial)return;
   if(!trilhaStates.has(c))trilhaStates.set(c,{});
   await window.genesisTrilha({target:content,campus:c,local,state:trilhaStates.get(c),
     isCurrent:()=>token===serial&&shell.isConnected,
     ui:{el,button,panel,field,sel,form,moduleTabs,metrics},service:{rpc,notify,op,reload:render,getPeople}});
   return;
 }
 if(page==='batismo'){
   if(!document.getElementById('connect-css')){
     document.head.append(el('link',{id:'connect-css',rel:'stylesheet',href:'/connect.css?v=a16-19'}));
   }
   if(!window.genesisBatismo)await import('/batismo.js?v=0.5.8-rc.71');
   if(token!==serial)return;
   if(!batismoStates.has(c))batismoStates.set(c,{});
   await window.genesisBatismo({target:content,campus:c,local,state:batismoStates.get(c),
     isCurrent:()=>token===serial&&shell.isConnected,
     ui:{el,button,panel,field,sel,form,moduleTabs,metrics},service:{rpc,notify,op,reload:render,getPeople}});
   return;
 }
 if(page==='cadastrobase'){
   if(!document.getElementById('connect-css')){
     document.head.append(el('link',{id:'connect-css',rel:'stylesheet',href:'/connect.css?v=a16-19'}));
   }
   if(!window.genesisCadastroBase)await import('/cadastro-base.js?v=0.5.8-rc.61');
   if(token!==serial)return;
   if(!cadastroStates.has(c))cadastroStates.set(c,{});
   await window.genesisCadastroBase({target:content,campus:c,local,state:cadastroStates.get(c),
     isCurrent:()=>token===serial&&shell.isConnected,
     ui:{el,button,panel,field,sel,form,moduleTabs,metrics},
     service:{rpc,notify,op,reload:render,getPeople,goPage:go,canOpen:allowedPage}});
   return;
 }
 if(page==='comunicacao'||page==='atribuicoescomunicacao'){
   content.replaceChildren();
   const operational=page==='comunicacao';
   title(operational?'Comunicação':'Minhas demandas da Comunicação',operational?local:'Minhas atribuições');
   const args={root:content,campus:c,local,isCurrent:()=>token===serial,reload:render,rpc,getPeople,state:communicationState,
     openAgenda:date=>{agendaState.date=date;go('agenda');},
     ui:{el,panel,field,sel,form,dateLabel,stamp,button,notify,op,metrics,moduleTabs}};
   await window.genesisComunicacao[operational?'dashboard':'assignments'](args);
   return;
 }
 if(page==='funcoes'){
   const {components}=await fetchCatalog();
   if(token!==serial)return;
   content.replaceChildren();
   title('Funções ministeriais','Catálogo institucional · United');
   content.append(panel('Cadastrar função',[form([
     sel('Componente institucional','componente',components.map(x=>[x.componente_id,x.nome])),
     field('Nome da função','nome','text','',{required:'',maxlength:120})
   ],'Cadastrar com 2FA',async v=>{
     await rpc('cadastrar_funcao_ministerial',{op:op(),componente:v.componente,nome:v.nome});
     if(token===serial){await render();notify('Função cadastrada no catálogo.');}
   })]));
   return;
 }
 // A15-C01-R009 · Início Genesiano (protótipo 15): atalhos compactos com destinos reais; nada inventado.
 if(page==='genesiano'||page==='contribuicoes'){
   const site=homeSite();
   const today=new Date().toISOString().slice(0,10);
   const until=new Date(Date.now()+30*86400000).toISOString().slice(0,10);
   const [gifts,events,networks]=await Promise.all([
     site?rpc('contribuicoes_campus',{campus:site.campus_id}).catch(()=>[]):[],
     page==='genesiano'?rpc('agenda_publica',{de:today,ate:until}).catch(()=>[]):[],
     page==='genesiano'&&site?rpc('campus_redes_ativas',{campus:site.campus_id}).catch(()=>[]):[]
   ]);
   if(token!==serial)return;
   hasGifts=gifts.length>0;
   syncBottomNav();
   content.replaceChildren();
   if(page==='contribuicoes'){
     title('Contribuições',site?.nome||'Campus de vínculo');
     const copy=(text,labelText)=>button('Copiar '+labelText,async()=>{try{await navigator.clipboard.writeText(text);notify('Copiado.');}catch{notify('Selecione e copie o texto manualmente.');}});
     content.append(panel('Formas de contribuição',[
       el('p',{class:'muted',text:'Dados informados pela Tesouraria do campus. A plataforma não processa pagamentos.'}),
       ...(gifts.length?gifts.map(g=>el('div',{class:'gn-gift'},[
         el('strong',{text:g.finalidade}),
         el('p',{class:'muted',text:'Titular: '+g.titular}),
         ...(g.modalidade==='pix'?[el('p',{text:'Pix · '+g.pix_chave}),copy(g.pix_chave,'chave Pix')]
           :[el('p',{text:g.banco+' · Agência '+g.agencia+' · '+(g.tipo_conta==='poupanca'?'Poupança':'Conta corrente')+' '+g.conta})])
       ])):[el('p',{class:'muted',text:'Nenhuma forma de contribuição divulgada para este campus.'})])
     ]));
     return;
   }
   const first=(myName||'').trim().split(/\s+/)[0];
   const hero=el('div',{class:'gn-gen-hero'},[
     el('div',{},[el('p',{class:'gn-gen-eyebrow',text:'Modo Genesiano'+(site?' · '+site.nome:'')}),el('h1',{text:first?'Olá, '+first+'!':'Olá, Genesiano!'})]),
     el('button',{type:'button',class:'gn-gen-profile','aria-label':'Meu cadastro',onclick:()=>go('meu')},[icon('usuario')])
   ]);
   const shortcut=(labelText,id,symbol)=>allowedPage(id)?el('button',{type:'button',class:'gn-gen-tile',onclick:()=>go(id)},[icon(symbol),el('span',{text:labelText})]):null;
   const tiles=[
     shortcut('Agenda','agenda','agenda'),
     hasGifts?shortcut('Contribuições','contribuicoes','missao'):null,
     shortcut('Meu GC','meugc','pessoas'),
     shortcut('Meus cursos','meuscursos','agenda'),
     shortcut('Minha jornada','minhajornada','pessoas'),
     shortcut('Minha escala','minhaescala','agenda'),
     shortcut('Buscar GCs','gcdiretorio','comunidade'),
     shortcut('Minha Agenda','minhaagenda','agenda'),
     shortcut('Disponibilidade','disponibilidade','agenda'),
     shortcut('Serviço Voluntário','voluntario','pessoas'),
     shortcut('Meu cadastro','meu','usuario'),
     shortcut('Mapa institucional','mapa','estrutura')
   ].filter(Boolean);
   const fmtDay=new Intl.DateTimeFormat('pt-BR-u-ca-gregory-nu-latn',{day:'2-digit',month:'short',timeZone:'UTC'});
   const upcoming=(events||[]).filter(e=>!site||e.campus===site.nome).slice(0,3);
   content.dataset.page=page;
   const quick=el('div',{class:'gn-gen-quick'},tiles);
   // A16 Z1: atalho da contagem só para quem o servidor reconhece como designado (ou liderança) da Zeladoria no campus.
   if(site?.campus_id&&allowedPage('zeladoria'))rpc('zeladoria_contexto',{campus:site.campus_id}).then(z=>{
     if(token===serial&&(z?.perfil?.contagem||z?.perfil?.entrega||z?.perfil?.gestor||z?.perfil?.solicitante||z?.perfil?.obreiro))quick.append(el('button',{type:'button',class:'gn-gen-tile',onclick:()=>go('zeladoria')},[icon('missao'),el('span',{text:'Zeladoria'})]));
   }).catch(()=>{});
   // A16 Z4: consulta pessoal dos empréstimos sob a própria responsabilidade (aparece só quando houver).
   const meusEmprestimos=el('div',{});
   rpc('zeladoria_meus_emprestimos').then(m=>{const l=m?.emprestimos||[];if(token!==serial||!l.length)return;
     const d=v=>v?String(v).slice(0,10).split('-').reverse().join('/'):'prazo indeterminado';
     meusEmprestimos.replaceChildren(panel('Meus empréstimos',l.map(e=>el('p',{},[el('strong',{text:e.codigo+' · '+e.destino}),
       ' — '+(e.itens||[]).filter(i=>i.pendente>0).map(i=>i.descricao+': '+i.pendente).join('; ')+' · devolução: '+d(e.previsao)
       +(e.aceite_em?' · termo aceito':e.estado==='contestado'?' · contestado, em apuração':'')]))));
   }).catch(()=>{});
   // A16-15: as próprias escalas de limpeza (aparece só quando houver), em qualquer modo.
   const minhaLimpeza=el('div',{});
   rpc('zeladoria_limpeza_minha').then(m=>{const l=(m?.ocorrencias||[]).slice(0,6);if(token!==serial||!l.length)return;
     const d=v=>String(v).slice(0,10).split('-').reverse().join('/')+' · '+String(v).slice(11,16);
     minhaLimpeza.replaceChildren(panel('Minha escala de limpeza',l.map(o=>el('p',{},[el('strong',{text:d(o.inicio)+'–'+String(o.fim).slice(11,16)+' · '+o.equipe}),
       ' — '+(o.cancelada?'cancelada':(o.ambientes||'ambientes a definir')+(o.sou_lider?' · você é o líder desta limpeza':o.lider?' · líder: '+o.lider:''))+(o.campus?' · '+o.campus:'')]))));
   }).catch(()=>{});
   // A16-17: o líder da data registra a frequência das limpezas realizadas (aparece só quando houver).
   const minhasLideradas=el('div',{});
   const situacoesLimpeza=[['','Sem registro'],['presente','Presente'],['ausencia_justificada','Ausência justificada'],['ausencia_nao_justificada','Ausência não justificada']];
   const carregarLideradas=()=>rpc('zeladoria_limpeza_lideradas').then(m=>{const l=(m?.ocorrencias||[]).slice(0,8);if(token!==serial)return;
     if(!l.length){minhasLideradas.replaceChildren();return;}
     const d=v=>String(v).slice(0,10).split('-').reverse().join('/')+' · '+String(v).slice(11,16);
     const area=el('div',{});
     const abrir=async o=>{
       const f=await rpc('zeladoria_limpeza_frequencia',{campus:o.campus_id,equipe:o.equipe,atividade:o.atividade,data_original:o.data_original});
       if(token!==serial)return;
       const integ=f.integrantes||[];
       area.replaceChildren(el('h3',{text:f.equipe+' · '+d(f.inicio)}),f.pode_registrar?form(integ.flatMap(i=>[sel(i.nome,'s_'+i.pessoa,situacoesLimpeza,i.situacao||''),
         field('Justificativa (opcional)','j_'+i.pessoa,'text',i.justificativa||'',{maxlength:'300'})]),'Salvar frequência',async v=>{
         const registros=integ.filter(i=>v['s_'+i.pessoa]).map(i=>({pessoa:i.pessoa,situacao:v['s_'+i.pessoa],justificativa:v['j_'+i.pessoa]||null}));
         if(!registros.length)throw new Error('Marque a situação de pelo menos um integrante.');
         await rpc('zeladoria_limpeza_frequencia_registrar',{op:op(),campus:o.campus_id,equipe:o.equipe,atividade:o.atividade,data_original:o.data_original,registros});
         if(token!==serial)return;notify('Frequência registrada.');await carregarLideradas();
       }):el('p',{class:'muted',text:'Registro indisponível para esta data.'}),
         el('p',{class:'muted',text:'Sem registro não conta como falta. Não há punição automática.'}));
     };
     minhasLideradas.replaceChildren(panel('Frequência das limpezas que você lidera',[...l.map(o=>el('p',{},[el('strong',{text:d(o.inicio)+' · '+o.nome}),
       ' — '+o.registrados+' de '+o.total+' registrados'+(o.campus?' · '+o.campus:'')+' ',
       button(Number(o.registrados)<Number(o.total)?'Registrar frequência':'Revisar frequência',()=>abrir(o).catch(error=>notify(error.message)))])),area]));
   }).catch(()=>{});
   carregarLideradas();
   const meusMutiroes=el('div',{});
   const apresentarMutirao=m=>el('div',{},[
     el('strong',{text:m.nome}),
     el('p',{text:dateLabel(m.inicio)+' · '+m.inicio.slice(11,16)+'–'+m.fim.slice(11,16)
       +(m.fim.slice(0,10)!==m.inicio.slice(0,10)?' de '+dateLabel(m.fim):'')+' · '+m.campus+' · '+m.locais}),
     el('p',{text:m.cancelado?'Cancelado':m.presente?'Presença registrada':m.inscrito?'Inscrição confirmada':m.futuro?'Inscrições abertas':'Inscrições encerradas'})
   ]);
   if(ctx.modoSessao?.genesiano){
     const convite=new URLSearchParams(location.search).get('mutirao');
     const id=convite&&/^[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}$/i.test(convite)?convite:null;
     if(convite){
       const abrir=async()=>{
         const lista=id?await rpc('zeladoria_mutirao_pessoal',{alvo:id}):[];
         if(token!==serial)return;
         const m=lista[0];
         const status=el('p',{role:'status'});
         const inscrever=m?.futuro&&!m.cancelado&&!m.inscrito?button('Inscrever-me',async ev=>{
           const btn=ev.currentTarget;
           btn.disabled=true;
           try{
             await rpc('zeladoria_mutirao_inscrever',{op:op(),alvo:m.id});
             await abrir();
           }catch(error){status.textContent=error.message;btn.disabled=false;}
         },false):null;
         meusMutiroes.replaceChildren(panel('Convite para mutirão',[m?apresentarMutirao(m):
           el('p',{text:'Convite indisponível para este vínculo.'}),inscrever,status]));
       };
       meusMutiroes.append(panel('Convite para mutirão',[el('p',{text:'Consultando convite…'})]));
       abrir().catch(error=>{if(token===serial)meusMutiroes.replaceChildren(panel('Convite para mutirão',[el('p',{text:error.message})]));});
     }else{
       rpc('zeladoria_mutirao_pessoal').then(lista=>{
         if(token===serial&&lista.length)meusMutiroes.replaceChildren(panel('Meus mutirões',lista.map(apresentarMutirao)));
       }).catch(()=>{});
     }
   }
   content.append(hero,meusMutiroes,el('h2',{class:'gn-gen-title',text:'Acesso rápido'}),quick,meusEmprestimos,minhaLimpeza,minhasLideradas,
     panel('Próximas atividades',[
       ...(upcoming.length?upcoming.map(e=>{const d=new Date(String(e.inicio).slice(0,19)+'Z');
         return el('p',{},[el('strong',{text:fmtDay.format(d).replace('.','')+' · '+String(e.inicio).slice(11,16)}),' — '+e.titulo]);})
         :[el('p',{class:'muted',text:'Nenhuma atividade pública nos próximos 30 dias.'})]),
       allowedPage('agenda')?button('Ver agenda',()=>go('agenda')):el('a',{class:'gn-link-button',href:'/agenda-publica/',text:'Ver agenda pública'})
     ]),
     networks.length?el('nav',{class:'gn-gen-networks','aria-label':'Redes sociais do campus'},networks.map(r=>{
       const name=r.rotulo||({instagram:'Instagram',youtube:'YouTube',facebook:'Facebook',tiktok:'TikTok',x:'X',site:'Site'})[r.plataforma]||'Rede';
       return el('a',{href:r.url,target:'_blank',rel:'noopener noreferrer','aria-label':name,title:name},[icon('rede'),el('span',{text:name})]);
     })):'');
   return;
 }
 if(page==='disponibilidade'){
   const registros=await rpc('minha_disponibilidade',{campus_alvo:c});
   if(token!==serial)return;
   content.replaceChildren();title('Minha disponibilidade',local);
   const edit=el('div');
   const tipos={habitual:'Disponibilidade habitual',indisponivel:'Indisponibilidade',preferencia:'Preferência mensal'};
   const resumo=r=>r.tipo==='habitual'?days[r.dia]+' · '+timeLabel(r.hora_inicio)+'–'+timeLabel(r.hora_fim):
     r.tipo==='indisponivel'?r.inicio.replace('T',' ').slice(0,16)+' a '+r.fim.replace('T',' ').slice(0,16):r.frequencia+' vez(es) por mês';
   const salvar=async(alvo,dados)=>{
     await rpc('salvar_disponibilidade',{op:op(),campus_alvo:c,alvo,dados});
     if(token===serial){await render();notify('Disponibilidade atualizada.');}
   };
   function novo(tipo){
     const campos=tipo==='habitual'?[dayField(),field('Das','hora_inicio','time','',{required:''}),field('Até','hora_fim','time','',{required:''})]:
       tipo==='indisponivel'?[field('Início','inicio','datetime-local','',{required:''}),field('Fim','fim','datetime-local','',{required:''}),
         field('Observação privada (opcional)','observacao','text','',{maxlength:500})]:
       [field('Vezes por mês','frequencia','number','',{required:'',min:0})];
     edit.replaceChildren(formBox(tipos[tipo],campos,v=>salvar(null,{tipo,...v})));
   }
   content.append(panel('Registros ativos',[
     el('div',{class:'gn-actions'},Object.entries(tipos).map(([tipo,nome])=>button(nome,()=>novo(tipo)))),
     table(['Tipo','Período ou preferência','Ação'],registros.map(r=>[tipos[r.tipo],resumo(r),
       button('Remover registro',()=>edit.replaceChildren(panel('Retirar '+tipos[r.tipo].toLowerCase(),[
         button('Confirmar retirada',()=>salvar(r.disponibilidade_id,{}))])))])),edit
   ]));
   return;
 }
 if(page==='meugc'){
   const [grupos,avisos,visitas]=await Promise.all([rpc('meus_gcs'),rpc('gc_meus_avisos'),rpc('gc_avisos_visitas',{pessoal:true})]);
   if(token!==serial)return;
   content.replaceChildren();title('Meu GC','Grupos de Crescimento vinculados ao seu cadastro');
   const linhas=grupos.map(g=>[g.nome,g.campus,days[g.dia]+' · '+timeLabel(g.horario)]);
   const semVinculo=!grupos.some(g=>g.principal);
   content.append(panel('Vínculo ativo',linhas.length?[table(['GC','Campus','Encontro'],linhas)]:
     allowedPage('gcdiretorio')?[el('p',{text:'Você ainda não tem um vínculo ativo com um GC. Conheça os GCs do seu campus e peça contato da liderança.'})]:
     [el('p',{text:'Seu cadastro ainda não está vinculado como Genesiano a um campus. Procure a Secretaria do campus para regularizar; depois você poderá buscar GCs.'})]));
   if(allowedPage('gcdiretorio'))content.append(button(semVinculo?'Buscar GCs e pedir contato':'Buscar GCs no campus',()=>go('gcdiretorio')));
   if(avisos.length)content.append(panel('Avisos de transferência',avisos.map(a=>el('div',{},[
     el('p',{text:'Seu vínculo mudou de '+a.origem+' para '+a.destino+' por uma multiplicação aprovada.'}),
     button('Marcar como lido',async()=>{try{await rpc('gc_marcar_aviso',{plano:a.id});await render();}catch(err){notify(err.message);}})
   ]))));
   if(visitas.length)content.append(panel('Minhas visitas',[
     table(['Encontro','GC visitado','Congregação'],visitas.map(v=>[dateLabel(v.dia),v.gc_visitado,v.congregacao_visitada]))
   ]));
   return;
 }
 if(page==='configuracoes'){
   content.replaceChildren();title('Configurações','Aparência e segurança da conta');
   content.append(panel('Aparência',[button('Alternar tema claro ou escuro',()=>document.getElementById('theme')?.click())]));
   const backup=button('Configurar autenticador de reserva',async()=>{
     backup.disabled=true;
     notify('');
     try {
       const result=await totp.addBackup();
       if(token!==serial)return;
       if(result==='already')notify('Sua conta já tem dois autenticadores verificados.');
       else if(result)notify('Autenticador de reserva configurado.');
     } catch {
       if(token===serial)notify('Não foi possível consultar os autenticadores.');
     } finally {
       backup.disabled=false;
     }
   });
   content.append(panel('Segurança da conta',[
     el('p',{text:'Configure um segundo autenticador para usar se perder o acesso ao principal.'}),
     backup
   ]));
   return;
 }
 if(page==='processos'){
   const impacts=await rpc('impactos_processos');
   if(token!==serial)return;
   const statuses={atualizado:'Atualizado',necessita_revisao:'Necessita revisão',em_revisao:'Em revisão',atualizado_apos_alteracao:'Atualizado após a alteração'};
   content.replaceChildren();
   title('Revisão de processos','Alterações do sistema que afetam documentos e procedimentos institucionais');
   content.append(metrics([
     ['Necessitam revisão',impacts.filter(item=>item.situacao==='necessita_revisao').length],
     ['Em revisão',impacts.filter(item=>item.situacao==='em_revisao').length,'neutral']
   ]));
   for(const item of impacts){
     const aberto=['necessita_revisao','em_revisao'].includes(item.situacao);
     const responsavel=item.responsavel_revisao==='A designar'?'':item.responsavel_revisao;
     const campoResponsavel=()=>field('Responsável pela revisão','responsavel','text',responsavel,{required:'',maxlength:150});
     const salvarRevisao=async (d,concluida)=>{
       await rpc('registrar_revisao_processo',{
         op:op(),alvo:item.impacto_id,versao_esperada:item.versao_revisao,
         responsavel:d.responsavel,concluida,evidencia:d.evidencia||null
       });
       if(token!==serial)return;
       await render();
       notify(concluida?'Revisão concluída e registrada.':'Revisão em andamento registrada.');
     };
     const acoes=aberto&&item.impacto_id?el('div',{class:'gn-section'},[
       form([campoResponsavel()], 'Registrar revisão em andamento', d=>salvarRevisao(d,false)),
       el('details',{class:'gn-section'},[
         el('summary',{text:'Concluir revisão'}),
         form([campoResponsavel(),field('Evidência da atualização','evidencia','text','',{required:'',maxlength:2000})],
           'Registrar conclusão', d=>salvarRevisao(d,true))
       ])
     ]):null;
     content.append(panel(item.processo,[
       el('p',{text:item.alteracao}),
       table(['Documento ou fluxo','Regra','Responsável','Versões','Data e situação'],[[
         item.documento,item.regra_codigo,item.responsavel_revisao,item.versao_anterior+' → '+item.nova_versao,
         dateLabel(item.data_alteracao)+' · '+statuses[item.situacao]
       ]]),
       item.revisado_em?el('p',{text:'Revisão registrada em '+stamp(item.revisado_em)}):null,
       item.evidencia_revisao?el('p',{text:'Evidência da atualização: '+item.evidencia_revisao}):null,
       acoes
     ]));
   }
   if(!impacts.length)content.append(el('p',{class:'gn-empty',text:'Nenhum impacto registrado.'}));
   return;
 }
 if(page==='painelgenesianos'){
   content.replaceChildren();
   // SOL-ENG01-PAINEL-GENESIANOS-V02: números do RPC painel_genesianos. Série mensal (DIR-PAINEL-GENESIANOS-SERIE-MENSAL) e
   // cards que abrem a Relação filtrada (DIR-PAINEL-GENESIANOS-CARDS-FILTROS) vêm do servidor; nada é estimado no navegador.
   const hoje=new Date();
   title('Painel de Genesianos',local+' · posição em '+hoje.toLocaleDateString('pt-BR-u-ca-gregory-nu-latn'));
   if(allowedPage('pessoas'))content.append(moduleTabs('Genesianos','painel',[['painel','Visão geral','geral'],['relacao','Relação de Genesianos','pessoas']],id=>{if(id==='relacao')go('pessoas');}));
   if(c==='united'){content.append(el('p',{class:'gn-panel',text:'Selecione um campus no cabeçalho para consultar os indicadores.'}));return;}
   const [dados,serie]=await Promise.all([rpc('painel_genesianos',{campus_alvo:c}),
     rpc('painel_genesianos_serie',{campus_alvo:c}).catch(()=>null)]);
   if(token!==serial)return;
   const NS='http://www.w3.org/2000/svg';
   const svgEl=(tag,attrs={},kids=[])=>{const x=document.createElementNS(NS,tag);for(const [k,v] of Object.entries(attrs))x.setAttribute(k,String(v));x.append(...kids);return x;};
   const simbolos={ativos:'M8 11a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM2 20v-1a6 6 0 0 1 12 0v1M16 11a3 3 0 1 0 0-6M22 20v-1a6 6 0 0 0-4-5.6',
     batizados:'M5 12l5 5L20 7',menores:'M3 11l9-8 9 8v10H3zM9 21v-6h6v6',ficha:'M6 3h9l4 4v14H6zM14 3v5h5M9 13h7M9 17h5',
     email:'M3 6h18v12H3zM3 7l9 7 9-7',escolaridade:'M2 9l10-5 10 5-10 5zM6 11v5c3 2 9 2 12 0v-5'};
   const simbolo=k=>el('span',{class:'gn-gp-symbol','aria-hidden':'true'},[svgEl('svg',{viewBox:'0 0 24 24'},[svgEl('path',{d:simbolos[k]})])]);
   // Card abre a Relação com o filtro correspondente só quando a Relação é permitida; sem permissão, fica informativo (sem link).
   const filtroDe={ativos:'ativos',batizados:'batizados',menores:'menores',ficha:'ficha',email:'email',escolaridade:'escolaridade'};
   const card=([k,rotulo,valor])=>{
     const kids=[simbolo(k),el('span',{class:'gn-gp-label',text:rotulo}),el('strong',{class:'gn-gp-number',text:String(valor??'—')})];
     if(!allowedPage('pessoas')||!filtroDe[k])return el('div',{class:'gn-gp-card','data-indicador':k},kids);
     return el('a',{class:'gn-gp-card gn-gp-link','data-indicador':k,href:'#pessoas/'+filtroDe[k],'aria-label':rotulo+': '+(valor??'—')+'. Abrir a Relação filtrada',
       onclick:e=>{if(e.ctrlKey||e.metaKey||e.shiftKey||e.button)return;e.preventDefault();go('pessoas',null,filtroDe[k]);}},kids);
   };
   const cartoes=(itens,classe)=>el('div',{class:'gn-gp-cards'+(classe?' '+classe:'')},itens.map(card));
   // Série mensal: estoque no fechamento (linha) e novos ingressos (barras). Mês sem fonte = "—" (nunca zero).
   const nomesMes=['Janeiro','Fevereiro','Março','Abril','Maio','Junho','Julho','Agosto','Setembro','Outubro','Novembro','Dezembro'];
   const rotuloMes=m=>nomesMes[Number(m.mes.slice(5,7))-1].slice(0,3);
   const meses=serie?.meses||[];
   const grafico=(chave,tipo,aria)=>{
     const W=360,H=210,x0=20,larg=W-2*x0,passo=meses.length?larg/meses.length:larg,base=170,topo=40;
     const vals=meses.map(m=>m.disponivel?Number(m[chave]):null);
     const max=Math.max(1,...vals.filter(v=>v!=null));
     const y=v=>base-(v/max)*(base-topo);
     const cx=i=>x0+passo*(i+.5);
     const marcas=[];
     if(tipo==='linha'){
       let trecho=[];const trechos=[];
       vals.forEach((v,i)=>{if(v==null){if(trecho.length)trechos.push(trecho);trecho=[];}else trecho.push([cx(i),y(v)]);});
       if(trecho.length)trechos.push(trecho);
       trechos.forEach(t=>{
         marcas.push(svgEl('path',{d:'M'+t.map(p=>p.join(' ')).join(' L')+' L'+t[t.length-1][0]+' '+base+' L'+t[0][0]+' '+base+' Z',fill:'url(#gn-gp-fade)'}));
         marcas.push(svgEl('polyline',{points:t.map(p=>p.join(',')).join(' '),class:'gn-gp-line'}));
       });
       vals.forEach((v,i)=>{if(v!=null)marcas.push(svgEl('circle',{cx:cx(i),cy:y(v),r:3,class:'gn-gp-dot'+(meses[i].parcial?' gn-gp-partial':'')}));});
     }else{
       vals.forEach((v,i)=>{if(v!=null)marcas.push(svgEl('rect',{x:cx(i)-passo*.3,y:y(v),width:passo*.6,height:Math.max(0,base-y(v)),rx:2,class:'gn-gp-bar'+(meses[i].parcial?' gn-gp-partial':'')}));});
     }
     return svgEl('svg',{viewBox:'0 0 '+W+' '+H,class:'gn-gp-chart gn-gp-serie','data-serie':chave,role:'img','aria-label':aria+': '+meses.map((m,i)=>rotuloMes(m)+' '+(vals[i]??'indisponível')+(m.parcial?' (parcial)':'')).join(', ')},[
       tipo!=='linha'?'':svgEl('defs',{},[svgEl('linearGradient',{id:'gn-gp-fade',x1:0,y1:0,x2:0,y2:1},[svgEl('stop',{offset:0,'stop-color':'#16834b','stop-opacity':'.16'}),svgEl('stop',{offset:1,'stop-color':'#16834b','stop-opacity':'.02'})])]),
       ...[topo,(topo+base)/2,base].map(yy=>svgEl('line',{x1:x0,x2:W-x0,y1:yy,y2:yy,class:'gn-gp-grid'})),
       ...marcas,
       ...vals.map((v,i)=>svgEl('text',{x:cx(i),y:v==null?base-6:y(v)-7,'text-anchor':'middle',class:'gn-gp-value'+(v==null?' gn-gp-na':'')},[v==null?'—':String(v)])),
       ...meses.map((m,i)=>svgEl('text',{x:cx(i),y:188,'text-anchor':'middle',class:'gn-gp-axis'},[rotuloMes(m)])),
       ...meses.map((m,i)=>m.parcial?svgEl('text',{x:cx(i),y:202,'text-anchor':'middle',class:'gn-gp-hint'},['parcial']):null).filter(Boolean)]);
   };
   const inicioCobertura=serie?.cobertura_inicio?new Date(serie.cobertura_inicio).toLocaleDateString('pt-BR-u-ca-gregory-nu-latn',{timeZone:serie.fuso}):null;
   const notaCobertura=inicioCobertura?'Histórico registrado no sistema desde '+inicioCobertura+'. Meses sem histórico aparecem como "—" (indisponível, não zero).':'Sem histórico registrado.';
   const aniversarios=dados.aniversariantes.length?el('div',{class:'gn-gp-people'},dados.aniversariantes.map(a=>el('div',{class:'gn-gp-person'},[
       el('span',{class:'gn-gp-day',text:String(a.dia).padStart(2,'0')}),el('span',{text:a.nome})]))):
     el('p',{class:'muted',text:'Nenhum aniversário registrado para o mês.'});
   const mesNome=nomesMes[((Number(dados.mes)||hoje.getMonth()+1)-1)%12];
   const raiz=el('div',{class:'gn-gp'});
   content.append(raiz);
   raiz.append(
     el('h2',{class:'gn-gp-heading',text:'Resumo de Genesianos'}),
     cartoes([['ativos','Genesianos ativos',dados.total],['batizados','Membros batizados',dados.batizados],['menores','Menores com responsável',dados.menores_vinculados]],'gn-gp-main'),
     el('div',{class:'gn-gp-grid'},[
       el('section',{class:'gn-panel gn-gp-evolucao'},[el('h2',{text:'Evolução de Genesianos ativos'}),
         el('p',{class:'muted gn-gp-sub',text:'Total no fechamento de cada mês · últimos 12 meses'}),
         serie?el('div',{class:'gn-gp-chartwrap'},[grafico('ativos','linha','Genesianos ativos no fechamento do mês')]):el('p',{class:'muted',text:'Série indisponível no momento.'}),
         el('p',{class:'muted gn-gp-sub gn-gp-sub2',text:'Novos Genesianos por mês'}),
         serie?el('div',{class:'gn-gp-chartwrap'},[grafico('novos','barras','Novos Genesianos ingressantes no mês')]):null,
         el('p',{class:'gn-gp-note',text:'Ativos: vínculo com o campus e situação Genesiano ou membro no fechamento do mês. Novos: pessoas distintas com o primeiro registro como Genesiano no mês, inclusive cadastro feito já como Genesiano; transferências e reativações não contam. O mês atual é parcial até hoje. '+notaCobertura})]),
       el('section',{class:'gn-panel gn-gp-aniversarios'},[el('div',{class:'gn-gp-paneltitle'},[el('h2',{text:'Aniversariantes do mês'}),el('small',{class:'muted',text:mesNome})]),aniversarios])
     ]),
     el('section',{class:'gn-panel gn-gp-qualidade'},[el('h2',{text:'Qualidade cadastral'}),
       cartoes([['ficha','Sem ficha',dados.sem_ficha],['email','E-mail ausente',dados.sem_email],['escolaridade','Escolaridade ausente',dados.sem_escolaridade]],'gn-gp-quality')])
   );
   return;
 }
 if(page==='espacos'){
   content.replaceChildren();
   title('Espaços',local);
   const dia=new Date().toISOString().slice(0,10);
   if(c==='united'||(!global&&!admins.has(c))){
     content.append(el('p',{text:'Selecione um campus autorizado no cabeçalho.'}));
     return;
   }
   const dados=await rpc('agenda_espacos',{campus_alvo:c,de:dia,ate:dia});
   if(token!==serial)return;
   const area=el('div');
   function editar(espaco){
     area.replaceChildren(form([
       field('Nome do espaço','nome','text',espaco?.nome||'',{required:'',maxlength:'120'}),
       sel('Uso simultâneo','compartilhavel',[['false','Exclusivo'],['true','Compartilhamento autorizado']],String(espaco?.compartilhavel??false)),
       sel('Situação','ativo',[['true','Ativo'],['false','Inativo']],String(espaco?.ativo??true))
     ],'Salvar espaço',async v=>{
       await rpc('igrejas_salvar_espaco',{op:op(),campus_alvo:c,alvo:espaco?.id||null,nome:v.nome,
         compartilhavel:v.compartilhavel==='true',ativo:v.ativo==='true'});
       if(token===serial){await render();notify('Espaço salvo no cadastro de Igrejas.');}
     }));
     area.querySelector('input').focus();
   }
   // CO-0007 V05: um ambiente por linha, com ícone, uso, ocupação do dia e situação; mesmo cadastro e mesmas ações.
   const ocupacoes=nome=>(dados.ocupacao||[]).filter(row=>row.espaco===nome).length;
   const linha=espaco=>{
     const n=ocupacoes(espaco.nome);
     const predio=document.createElementNS('http://www.w3.org/2000/svg','svg');
     predio.setAttribute('viewBox','0 0 24 24');predio.setAttribute('aria-hidden','true');
     predio.innerHTML='<path d="M3 21h18M6 21V4l12-2v19M14 12h.01"/>';
     const simbolo=el('span',{class:'gn-space-symbol'},[predio]);
     return el('div',{class:'gn-space-row','data-ativo':String(espaco.ativo)},[simbolo,
       el('div',{class:'gn-space-name'},[el('strong',{text:espaco.nome}),
         el('small',{text:espaco.compartilhavel?'Compartilhamento autorizado':'Uso exclusivo'})]),
       el('span',{class:'gn-space-use',text:n?n+(n===1?' ocupação hoje':' ocupações hoje'):'Sem ocupação hoje'}),
       // A16-14: suspensão vigente pela Zeladoria (o cadastro continua com a Secretaria; liberar é na Zeladoria).
       el('span',{class:'gn-space-state'+(espaco.ativo&&!espaco.suspenso?'':' gn-space-off'),text:!espaco.ativo?'Inativo':espaco.suspenso?'Suspenso pela Zeladoria':'Ativo'}),
       button('Editar',()=>editar(espaco))]);
   };
   content.append(panel('Ambientes cadastrados',[
     el('div',{class:'gn-space-head'},[el('small',{class:'muted',text:dados.espacos.length+(dados.espacos.length===1?' espaço':' espaços')}),
       button('＋ Novo espaço',()=>editar(null),false)]),
     dados.espacos.length?el('div',{class:'gn-space-list'},dados.espacos.map(linha)):
       el('p',{class:'muted',text:'Nenhum espaço cadastrado para este campus.'}),area
   ]));
   return;
 }
 if(page==='agenda'||page==='minhaagenda'){
   content.replaceChildren();
   title(page==='minhaagenda'?'Minha Agenda':'Agenda',local);
   window.genesisAgenda({target:content,campuses:mapSites,campus:current,el,panel,button,rpc,notify,
     isCurrent:()=>token===serial&&shell.isConnected,state:agendaState,personalOnly:page==='minhaagenda'});
   return;
 }
 if(page==='gclembretes'){
   const [dados,visitas,ausencias,interesses]=await Promise.all([rpc('gc_meus_lembretes'),rpc('gc_avisos_visitas'),rpc('gc_alertas_ausencias'),rpc('gc_interesses_recebidos')]);
   if(token!==serial)return;
   content.replaceChildren();
   title('Pendências de GC',local);
   // Quero participar v1.0: interesse privado de contato, só para a liderança vigente do GC. Não é vínculo, visita nem aprovação.
   const recebidos=interesses.filter(x=>x.campus_id===c);
   if(recebidos.length){
     const tratar=(x,acao)=>button(acao==='ciente'?'Registrar ciência':'Encerrar',async()=>{
       try{await rpc('gc_interesse_tratar',{op:op(),interesse:x.id,acao});if(token===serial)await render();}catch(err){notify(err.message);}
     });
     content.append(panel('Interesses de participação recebidos',[
       el('p',{class:'muted',text:'Genesianos sem GC que pediram contato da liderança. O interesse não cria vínculo nem visita; a inclusão segue o fluxo do líder.'}),
       table(['Genesiano','GC','Recebido em','Situação','Ações'],recebidos.map(x=>[x.pessoa,x.gc,dateLabel(String(x.criado_em).slice(0,10)),
         x.estado==='aberto'?'Novo':'Ciência registrada',el('div',{class:'gn-actions'},[x.estado==='aberto'?tratar(x,'ciente'):null,tratar(x,'encerrar')])]))
     ]));
   }
   const pendentes=dados.filter(x=>x.campus_id===c);
   content.append(panel('Encontros aguardando lançamento',pendentes.length?[
     table(['GC','Encontro previsto','Última cobrança'],pendentes.map(x=>[
       x.nome,dateLabel(x.dia),x.cobranca?(x.cobranca.mensagem||'Lembrete de lançamento'):'—'
     ])),button('Abrir painel de GCs',()=>go('gcpainel'))
   ]:[el('p',{text:'Sem lançamentos pendentes neste campus.'})]));
   const acompanhar=ausencias.filter(v=>v.campus_id===c);
   if(acompanhar.length)content.append(panel('Acompanhamento após três ausências consecutivas',[
     table(['Genesiano','GC','Última ausência'],acompanhar.map(v=>[v.participante,v.nome,dateLabel(v.dia)]))
   ]));
   const recebidas=visitas.filter(v=>v.campus_origem===c);
   if(recebidas.length)content.append(panel('Visitas de Genesianos acompanhados',[
     table(['Genesiano','GC de origem','GC visitado','Congregação visitada','Encontro'],
       recebidas.map(v=>[v.pessoa,v.gc_origem||'—',v.gc_visitado,v.congregacao_visitada,dateLabel(v.dia)]))
   ]));
   return;
 }
 if(page==='gcorganograma'){
   // GC11–GC17: mesma fonte e campus do Painel; o servidor recorta o escopo.
   const data=await rpc('gc_estrutura',{campus_alvo:c});
   if(!window.genesisOrganogramaGC)await import('/gc-organograma.js?v=0.5.8-rc.26');
   if(token!==serial||!shell.isConnected)return;
   content.replaceChildren();
   title('Organograma de GCs',local);
   content.append(panel('Estrutura de GCs',[
     el('div',{class:'gn-actions'},[button('Painel de GCs',()=>go('gcpainel'))]),
     window.genesisOrganogramaGC({el,data,abrirGrupo:id=>{gcAbrir=id;go('gcpainel');}})]));
   return;
 }
 if(page==='gcpainel'||page==='gcdiretorio'){
   const abrir=page==='gcpainel'?gcAbrir:null;gcAbrir=null;
   content.replaceChildren();
   title(page==='gcdiretorio'?'Buscar GCs':'Painel de Grupos de Crescimento',local);
   const semVinculo=page==='gcdiretorio'?!(await rpc('meus_gcs')).some(g=>g.principal):false;
   if(token!==serial)return;
   await window.genesisPainelGC({target:content,campus:c,el,panel,button,rpc,notify,go,reload:render,
     isCurrent:()=>token===serial&&shell.isConnected,directory:page==='gcdiretorio',semVinculo,abrir});
   if(page==='gcpainel'&&token===serial&&shell.isConnected){
     try{
       if(!window.genesisConnectRecebidos)await import('/connect.js?v=0.5.8-rc.72');
       await window.genesisConnectRecebidos({target:content,campus:c,el,panel,form,sel,button,rpc,op,notify,reload:render,
         isCurrent:()=>token===serial&&shell.isConnected});
     }catch(error){if(token===serial&&shell.isConnected)notify(error.message);}
   }
   return;
 }
 if(page==='mapa'){
   const sites=c==='united'?mapSites:[current];
   const [maps,groups]=await Promise.all([
     Promise.all(sites.map(site=>rpc('mapa_institucional',{campus_alvo:site.campus_id}))),
     Promise.all(sites.map(site=>rpc('gc_mapa_estrutura',{campus_alvo:site.campus_id})))
   ]);
   const data=maps[0],hierarquia=groups.flat();
   if(c==='united'){
     const distinct=items=>[...new Map(items.map(item=>[JSON.stringify(item),item])).values()];
     data.eixos=data.eixos.map(eixo=>{
       const equivalents=maps.flatMap(map=>map.eixos.filter(item=>item.eixo_id===eixo.eixo_id));
       return {...eixo,liderancas:distinct(equivalents.flatMap(item=>item.liderancas)).filter(leader=>leader.global),
         componentes:eixo.componentes.map(component=>({...component,
           liderancas:distinct(equivalents.flatMap(item=>item.componentes.find(entry=>entry.codigo===component.codigo)?.liderancas||[]))
         }))};
     });
   }
   for(const eixo of data.eixos)for(const item of eixo.componentes){
     item.nome=componentName(item);
     if(item.codigo==='gc'){
       item.estrutura=hierarquia.map(grupo=>({nome:grupo.gc}));
       item.liderancas=[...new Set(hierarquia.flatMap(grupo=>Array.isArray(grupo.lideres)?grupo.lideres:[]))]
         .map(nome=>({nome}));
     }
   }
   if(token!==serial)return;
   content.replaceChildren();
   title('Mapa institucional',local);
   const legiveisMapa=await equipesLegiveis(c);
   if(token!==serial)return;
   window.exibirMapaInstitucional({target:content,data,campus:local,el,panel,button,rpc,go,notify,icon,componentPages,
     abrirComponente:item=>abrirComponente(item,c),
     canOpen:(id,item)=>((id!=='equipes'&&id!=='teatro')||!item||(!!legiveisMapa&&legiveisMapa.has(item.componente_id)))&&allowedPage(id)&&(id==='connect'?connectSites().some(site=>site.campus_id===c):id==='comunicacao'?communicationSites().some(site=>site.campus_id===c):
       id==='voluntario'?serviceSites().some(site=>site.campus_id===c):id==='gcpainel'?mapSites.some(site=>site.campus_id===c):
       campusList.some(site=>site.campus_id===c)),
     isCurrent:()=>token===serial&&shell.isConnected,refresh:render});
   const fluxosGC=[
     ['Vinculação',['Localizar o cadastro único no campus','Registrar a concordância','Ativar um vínculo formal e preservar o histórico']],
     ['Encontro semanal',['Consultar o encontro previsto','Registrar realização, justificar não realização ou reagendar','Lançar frequência e visitas após realização']],
     ['Acompanhamento de pendências',['Identificar encontro sem lançamento','Acompanhar por grupo e coordenação','Revisar o indicador de 30 dias sem realização']],
     ['Multiplicação',['Planejar a distribuição','Revisar e efetivar dentro da competência','Registrar a genealogia e avisar os participantes transferidos']]
   ];
   content.append(panel('Grupos de Crescimento',[
     hierarquia.length?table(['GC','Pastor','Supervisão','Coordenação','Lideranças'],hierarquia.map(g=>[g.gc,g.pastor,
       [g.supervisao,g.supervisor].filter(Boolean).join(' · '),[g.coordenacao,g.coordenador].filter(Boolean).join(' · '),g.lideres])):null,
     ...fluxosGC.map(([nome,passos])=>el('details',{},[el('summary',{text:nome}),el('ol',{},passos.map(text=>el('li',{text})))]))
   ]));
   return;
 }
 if(page==='eixo'||page==='estrutura'){
   const {axes,components}=await fetchCatalog();
   if(token!==serial)return;
   content.replaceChildren();
   if(page==='estrutura'){
     title('Estrutura institucional','Catálogo oficial da Gênesis');
     for(const axis of axes)content.append(panel(axis.nome,[
       button('Abrir visão do eixo',()=>go('eixo',axis.eixo_id)),
       table(['Componente','Tipo','Idade mínima para servir'],components.filter(entry=>entry.eixo_id===axis.eixo_id).map(entry=>[entry.nome,entry.tipo,entry.idade_minima_servico==null?'Sem idade mínima específica':entry.idade_minima_servico+' anos']))
     ]));
     return;
   }
   const axis=axes.find(entry=>entry.eixo_id===axisId);
   if(!axis){title('Eixo indisponível','Consulte a Estrutura institucional.');return;}
   const entries=components.filter(entry=>entry.eixo_id===axis.eixo_id);
   title(axis.nome,local);
   const leaders=await rpc('liderancas_eixo',{eixo_alvo:axis.eixo_id,campus_alvo:c==='united'?null:c})
     .catch(()=>null);
   if(token!==serial)return;
   content.append(metrics([
     ['Componentes',entries.length],['Implantados',null,'neutral'],
     ['Lideranças',leaders?.length||null,'neutral'],['Integrantes',null,'neutral']
   ]));
   // DIR-ARQ-NAVEGACAO-EQUIPES §2: liderança ministerial por componente, pela mesma consulta autorizada do Mapa institucional.
   const [mapaEixo,legiveisEixo]=await Promise.all([c==='united'?null:rpc('mapa_institucional',{campus_alvo:c}).catch(()=>null),equipesLegiveis(c)]);
   if(token!==serial)return;
   const lideresDe=codigo=>mapaEixo?.eixos?.find(x=>x.eixo_id===axis.eixo_id)?.componentes?.find(x=>x.codigo===codigo)?.liderancas;
   const nomeLider=l=>l.classe==='principal'?l.nome+' · Líder principal':l.classe==='compartilhada'?l.nome+' · Liderança compartilhada':l.nome;
   const cards=entries.map(entry=>{
     const destination=componentPages.get(entry.codigo);
     const available=componenteUtil(entry,legiveisEixo);
     const lideres=lideresDe(entry.codigo);
     const body=el('div',{},[
       el('strong',{text:componentName(entry)}),
       el('p',{class:'muted',text:destination?'Área ministerial disponível':'Área ministerial ainda não implantada'}),
       c==='united'?null:el('p',{class:'gn-component-lideres',text:'Liderança ministerial: '+(lideres?.length?lideres.map(nomeLider).join(', '):mapaEixo?'sem registro':'não disponível')}),
       el('p',{class:'muted',text:entry.idade_minima_servico==null?'Sem idade mínima específica · a liderança avalia':'Serviço a partir de '+entry.idade_minima_servico+' anos'})
     ]);
     if(!available)return el('li',{class:'gn-component-card'},[body]);
     return el('li',{},[el('button',{type:'button',class:'gn-component-card',onclick:()=>abrirComponente(entry,c)},
       [body,el('span',{class:'gn-component-link',text:destination[1]+' ›'})])]);
   });
   content.append(el('section',{class:'gn-section'},[
     el('h2',{text:'Componentes do eixo'}),el('ul',{class:'gn-components'},cards)
   ]));
   if(entries.some(entry=>entry.codigo==='gc')&&allowedPage('gcs')){
     try{
       const sites=c==='united'?campusList:[current];
       const counts=await Promise.all(sites.map(async site=>[site.nome,(await getGcs(site.campus_id)).filter(group=>group.ativo).length]));
       if(token!==serial)return;
       content.append(panel(c==='united'?'GCs ativos por campus':'GCs ativos',[table(['Campus','GCs ativos'],counts)]));
     }catch{
       if(token!==serial)return;
       content.append(panel('GCs ativos',[el('p',{text:'Não foi possível consultar o indicador neste contexto.'})]));
     }
   }
   const leaderDetails=leaders?.length
     ? table(['Nome','Escopo'],leaders.map(leader=>[leader.nome,leader.global?'Gênesis United':leader.campus]))
     : el('p',{class:'muted',text:leaders?'Nenhuma liderança disponível neste contexto.':'Não foi possível consultar as lideranças.'});
   content.append(panel('Lideranças',[leaderDetails]));
   // DIR-NOMEACOES-GESTAO-20261207: nomeação de pastor(a) de eixo e de liderança de ministério. Competência decidida no
   // servidor (nomeacoes_contexto, eixo_lideranca_definir, ministerio_lideranca_definir); a tela só reflete o que ele devolve.
   const nomeacoes=await rpc('nomeacoes_contexto',{eixo:axis.eixo_id,campus:c==='united'?null:c}).catch(()=>null);
   if(token!==serial)return;
   if(nomeacoes?.pode_nomear){
     if(!window.genesisNomeacoes)await import('/nomeacoes.js?v=0.5.8-rc.45');
     if(token!==serial)return;
     content.append(window.genesisNomeacoes({axis,ctxN:nomeacoes,campus:c==='united'?null:c,local,
       ui:{el,button,panel,form,sel},service:{rpc,op,notify,reload:render}}));
   }
   if(c!=='united'&&allowedPage('equipes'))content.append(panel('Liderados',[
     el('p',{class:'muted',text:'Pastores de eixo e líderes vinculam os próprios liderados em Equipes ministeriais. Esse caminho não nomeia liderança.'}),
     button('Abrir Equipes ministeriais',()=>go('equipes'))]));
   content.append(panel('Acompanhamento ministerial',[el('p',{text:'Implantação, integrantes e equipes ainda aguardam integração.'})]));
   return;
 }
 if(page==='meu'){
 const self=await rpc('meu_cadastro_pessoal');if(token!==serial)return;if(!self)throw Error('Seu vínculo não foi localizado.');
 const d=self.dados||{};content.replaceChildren();title('Meu cadastro','Seu cadastro pessoal · o vínculo e a situação eclesiástica não serão alterados.');
 const civil=[['nao_informado','Não informado'],['solteiro','Solteiro(a)'],['casado','Casado(a)'],['divorciado','Divorciado(a)'],['viuvo','Viúvo(a)'],['outro','Outro']];
 const {schooling,professionPicker}=window.GenesisPessoas;
 const schoolingOptions=[['','Selecione'],...schooling.map(value=>[value,value])];
 if(d.escolaridade&&!schooling.includes(d.escolaridade))schoolingOptions.push([d.escolaridade,d.escolaridade+' (registro anterior)']);
 const savedProfessions=window.GenesisPessoas.savedProfessions(d);
 const profession=professionPicker(savedProfessions);
 const extra=field('Outra profissão','profissao_outra','text',d.profissao_outra||'',{maxlength:120});
 const schoolingField=sel('Escolaridade','escolaridade',schoolingOptions,d.escolaridade||'');
 schoolingField.querySelector('select').required=true;
 const specs=[['Identificação',[field('Nome completo (alteração administrativa)','nome','text',self.nome,{readonly:''}),field('Data de nascimento','nascimento','date',d.nascimento||'',{required:'',...(d.nascimento?{readonly:''}:{})}),field('Apelido','apelido','text',d.apelido||'',{maxlength:80}),sel('Sexo','sexo',[['nao_informado','Não informado'],['masculino','Masculino'],['feminino','Feminino']],d.sexo||'nao_informado'),field('Naturalidade','naturalidade','text',d.naturalidade||'',{maxlength:120}),sel('Estado civil','estado_civil',civil,d.estado_civil||'nao_informado'),schoolingField,profession.box,extra]],['Contato',[field('E-mail de contato (não altera o login)','email_contato','email',d.email_contato||'',{maxlength:254}),field('WhatsApp','whatsapp','tel',d.whatsapp||'',{maxlength:40}),field('Instagram','instagram','text',d.instagram||'',{maxlength:120})]],['Endereço',[field('País','pais_residencia','text',d.pais_residencia||'',{maxlength:80}),field('CEP / código postal','cep','text',d.cep||'',{maxlength:20}),field('Logradouro','logradouro','text',d.logradouro||d.endereco||'',{maxlength:160}),field('Número','numero','text',d.numero||'',{maxlength:30}),field('Complemento','complemento','text',d.complemento||'',{maxlength:120}),field('Bairro','bairro','text',d.bairro||'',{maxlength:120}),field('Cidade','cidade','text',d.cidade||'',{maxlength:120}),field('Estado / província','estado','text',d.estado||'',{maxlength:120})]]];
 const submit=el('button',{type:'submit',class:'small',text:'Salvar meus dados'});
 const fm=el('form',{},[...specs.map(([n,fields])=>panel(n,[el('div',{class:'gn-form'},fields)])),submit]);
 const initial=Object.fromEntries(new FormData(fm));
 fm.onsubmit=async e=>{
   e.preventDefault();
   if(submit.disabled)return;
   const changed=Object.fromEntries([...new FormData(fm)].filter(([k,v])=>v!==initial[k]&&k!=='nome'));
   const selected=[...profession.chosen];
   if(JSON.stringify(selected)!==JSON.stringify(savedProfessions)||Object.hasOwn(changed,'profissao_outra')){
     changed.profissoes=selected;
     changed.profissao_outra=fm.elements.profissao_outra.value;
   }
   if(!Object.keys(changed).length){notify('Nenhuma alteração para salvar.');return;}
   submit.disabled=true;
   try{
     await rpc('atualizar_meu_cadastro',{op:op(),alteracoes:changed});
     if(token===serial){await render();notify('Dados pessoais salvos no cadastro existente.');}
   }catch(error){if(token===serial)notify(error.message);}
   finally{submit.disabled=false;}
 };
 content.append(fm,panel('Próximas etapas',[el('p',{text:'Fotografia, documentos, família, aptidões, batismo, Trilha e aceites ainda não estão habilitados neste formulário.'})]));return;
 }
 if(page==='cadastro'||page==='solicitacoes'){
   const creating=page==='cadastro';
   const choices=campusList.filter(site=>admins.has(site.campus_id));
   const sites=c==='united'?choices:choices.filter(site=>site.campus_id===c);
   content.replaceChildren();
   title(creating?'Novo cadastro':'Autocadastros',local);
   if(!sites.length){
     content.append(el('p',{text:'Seu perfil não possui acesso administrativo a esta fila no campus selecionado.'}));
     return;
   }
   if(creating){
     const site=sites.find(item=>item.campus_id===c);
     if(!site){
       content.append(panel('Campus do cadastro',[el('p',{text:'Selecione no cabeçalho a igreja à qual a pessoa será vinculada.'})]));
       return;
     }
     const holder=el('div');
     content.append(holder);
     const draw=async()=>{
       const people=await getPeople(c);
       if(token!==serial)return;
       const country=/paraguai/i.test(site.nome)?'PY':/argentina|buenos aires/i.test(site.nome)?'AR':'BR';
       window.GenesisPessoas.wizard(holder,{people,country,submit:async(dados,responsavel,operation)=>{
         await rpc('cadastrar_ficha_pessoa',{op:operation,campus_alvo:c,dados,responsavel});
         if(token!==serial)return;
         holder.replaceChildren(panel('Cadastro concluído',[button('Cadastrar outra pessoa',()=>render())]));
         notify('Cadastro salvo no Supabase.');
       }});
     };
     await draw();
     return;
   }
   const results=await Promise.all(sites.map(async site=>{
     const [data,summary]=await Promise.all([
       rpc('listar_autocadastros',{campus_alvo:site.campus_id}),
       rpc('resumo_autocadastros',{campus_alvo:site.campus_id})
     ]);
     return { data:data.map(submission=>({...submission,site})), summary };
   }));
   if(token!==serial)return;
   const submissions=results.flatMap(result=>result.data).sort((a,b)=>String(b.enviado_em).localeCompare(String(a.enviado_em)));
   const hasAptitudes=submissions.some(item=>item.dados.aptidoes_ids?.length);
   const catalog=hasAptitudes?await rpc('catalogo_aptidoes').catch(()=>[]):[];
   if(token!==serial)return;
   const aptitudeNames=new Map(catalog.map(({id,nome})=>[id,nome]));
   const count=key=>results.reduce((total,result)=>total+result.summary[key],0);
   const capped=count('pendentes')>submissions.length;
   content.append(metrics([
     ['Em aprovação',count('pendentes')],['Aprovados',count('aprovados'),'success'],
     ['Total recebido',count('total'),'neutral'],['Não aprovados',count('recusados'),'neutral']
   ]));
   const search=el('input',{type:'search',placeholder:'Pesquisar por nome…','aria-label':'Pesquisar autocadastros por nome'});
   const records=el('div',{class:'gn-request-list','aria-live':'polite'});
   const note=el('p',{class:'muted',text:'A lista mostra as solicitações em aprovação.'});
   // DIR-AUTOCADASTRO-RETORNO-APROVACAO-20261206: após confirmação real, a fila volta com campus e busca preservados e o aviso visível.
   const retorno=el('p',{class:'gn-fila-retorno',role:'status','aria-live':'polite',hidden:''});
   if(filaRetorno&&filaRetorno.campus===c){search.value=filaRetorno.busca||'';retorno.textContent=filaRetorno.texto;retorno.hidden=false;}
   filaRetorno=null;
   if(capped)note.textContent+=' Exibindo até 100 solicitações por campus.';
   function draw(){
     const term=buscaNorm(search.value.trim());
     const found=submissions.filter(item=>buscaNorm(item.dados.nome).includes(term));
     records.replaceChildren(...found.map(submission=>{
       const d=submission.dados;
       const identification=[stamp(submission.enviado_em),...(c==='united'?[submission.site.nome]:[])].join(' · ');
       const details=el('details',{class:'gn-request'},[
         el('summary',{},[
           icon('usuario'),el('div',{},[el('strong',{text:d.nome}),el('p',{class:'muted',text:identification}),
             el('span',{class:'gn-status',text:'Em aprovação'})])
         ]),
         table(['Campo','Informação'],[
           ...entries(d),
           ...(d.aptidoes_ids?.length?[['Aptidões e Habilidades',d.aptidoes_ids.map(id=>aptitudeNames.get(id)||id).join(', ')]]:[])
         ])
       ]);
       const falha=el('p',{class:'gn-fila-falha',role:'alert',hidden:''});
       const actions=[true,false].map(approve=>{
         const operation=op();
         const action=button(approve?'Aprovar cadastro':'Recusar solicitação',async()=>{
           if(action.disabled)return;
           if(!approve&&!confirm('Recusar esta solicitação e remover os dados enviados?'))return;
           const controls=[...details.querySelectorAll('button')];
           const label=action.textContent;
           controls.forEach(control=>control.disabled=true);notify('');falha.hidden=true;
           action.textContent=approve?'Aprovando…':'Recusando…';
           try{
             // A mesma operação é reaproveitada em nova tentativa: o servidor não repete a gravação.
             await rpc('revisar_autocadastro',{op:operation,solicitacao:submission.solicitacao_id,
               campus_alvo:submission.site.campus_id,aprovar:approve});
             if(token!==serial)return;
             filaRetorno={campus:c,busca:search.value,texto:(approve?'Cadastro aprovado: ':'Solicitação recusada: ')+d.nome+'.'};
             details.open=false;
             await render();
             notify(filaRetorno?.texto||(approve?'Cadastro aprovado.':'Solicitação recusada.'));
           }catch(error){
             if(!details.isConnected)return;
             const incerto=!error.code&&/fetch|network|rede|Failed/i.test(error.message||'');
             falha.textContent=incerto
               ?'Não foi possível confirmar a resposta. Atualize a fila antes de tentar de novo; uma nova tentativa não duplica a operação.'
               :(error.message||'Não foi possível concluir.')+' A ficha continua aberta, sem alterações.';
             falha.hidden=false;details.open=true;notify(falha.textContent);
           }finally{action.textContent=label;controls.forEach(control=>control.disabled=false);}
         });
         return action;
       });
       details.append(falha,el('div',{class:'gn-actions'},actions));
       return details;
     }));
     if(!found.length)records.append(el('p',{class:'gn-empty',text:term?'Nenhum cadastro corresponde à busca.':'Nenhuma solicitação pendente.'}));
   }
   search.oninput=draw;
   content.append(el('section',{class:'gn-section'},[
     el('div',{class:'gn-section-header'},[el('h2',{text:'Cadastros recebidos'}),button('+ Novo',()=>go('cadastro'))]),
     retorno, search, note, records
   ]));
   draw();return;
 }
 if(c==='united'&&page!=='estrutura'){
 if(page==='inicio'||page==='pessoas'||page==='vida'){
 const groups=await Promise.all(campusList.map(async x=>({site:x,p:await getPeople(x.campus_id),g:page==='inicio'?await getGcs(x.campus_id):[],t:page==='inicio'?await getTypes(x.campus_id):[],cu:page==='inicio'?await getCultos(x.campus_id):[]})));if(token!==serial)return;
 const all=groups.flatMap(x=>x.p.map(p=>({...p,site:x.site})));const unique=new Map(all.map(x=>[x.pessoa_id,x]));
 content.replaceChildren();title(page==='inicio'?'Visão geral — United':page==='pessoas'?'Genesianos — United':'Vida eclesiástica — United','Consolidado dos campus autorizados');
 if(page==='inicio'){const stats=[['Genesianos únicos',unique.size],['GCs ativos',groups.reduce((s,x)=>s+x.g.filter(z=>z.ativo).length,0)],['Tipos de culto ativos',groups.reduce((s,x)=>s+x.t.filter(z=>z.ativo).length,0)],['Cultos recentes',groups.reduce((s,x)=>s+x.cu.length,0)]];
 content.append(metrics(stats),panel('Resumo por campus',[table(['Campus','Genesianos','GCs','Tipos de culto','Cultos recentes','Ação'],groups.map(x=>[x.site.nome,x.p.length,x.g.filter(z=>z.ativo).length,x.t.filter(z=>z.ativo).length,x.cu.length,button('Abrir campus',()=>{current=x.site;cp.value=x.site.campus_id;render()})]))]),panel('Situação eclesiástica',situacaoChart([...unique.values()],'genesianos únicos')));
 showPendencias(token);
 try {
   const impacts=await rpc('impactos_processos');
   if(token!==serial)return;
   const abertas=impacts.filter(i=>['necessita_revisao','em_revisao'].includes(i.situacao)).length;
   if(abertas)content.prepend(panel('Revisão de processos',[
     el('p',{text:abertas===1?'1 alteração requer acompanhamento.':abertas+' alterações requerem acompanhamento.'}),
     button('Ver revisões',()=>go('processos'))
   ]));
 } catch {
   if(token===serial)notify('Não foi possível consultar os alertas de revisão de processos.');
 }}
 else{const s=el('input',{type:'search',placeholder:'Buscar Genesiano','aria-label':'Buscar Genesiano'}),grid=el('div');const draw=()=>grid.replaceChildren(table(['Nome','Campus de vínculo','Situação','Ação'],all.filter(x=>buscaNorm(x.nome).includes(buscaNorm(s.value.trim()))).map(x=>[x.nome,x.site.nome,statusNames[x.situacao]||'—',button('Abrir campus',()=>{current=x.site;cp.value=x.site.campus_id;render()})])));s.oninput=draw;draw();content.append(panel('Cadastros dos campus',[s,grid]));}
 }else if(page==='gcs'||page==='cultos'){
 const groups=await Promise.all(campusList.map(async x=>({site:x,items:page==='gcs'?await getGcs(x.campus_id):await getTypes(x.campus_id)})));if(token!==serial)return;content.replaceChildren();title(page==='gcs'?'Grupos de Crescimento — United':'Cultos e voluntários — United','Consulta global. Selecione o campus para administrar os registros.');
 content.append(panel('Campus',[table(['Campus',page==='gcs'?'GCs ativos':'Tipos ativos','Ações'],groups.map(x=>[x.site.nome,x.items.filter(z=>z.ativo).length,button('Administrar',()=>{current=x.site;cp.value=x.site.campus_id;render()})]))]));
 }else{content.replaceChildren();title('Módulo','Gênesis United');content.append(panel('Ainda não operacional',[el('p',{text:'Módulo previsto. A implementação funcional permanece pendente.'})]));}
 return;
 }
 if(page==='inicio'){
 const [p,g,t,cu]=await Promise.all([getPeople(c),getGcs(c),getTypes(c),getCultos(c)]);if(token!==serial)return;
 content.replaceChildren();title('Visão geral',local+' · dados reais registrados');
 const stats=[['Genesianos vinculados',p.length],['GCs ativos',g.filter(x=>x.ativo).length],['Tipos de culto ativos',t.filter(x=>x.ativo).length],['Cultos registrados (até 500 recentes)',cu.length]];
 content.append(metrics(stats),el('div',{class:'gn-chart-grid'},[panel('Situação eclesiástica',situacaoChart(p)),panel('Últimos cultos',cultosChart(cu))]));
 showPendencias(token);
 }else if(page==='pessoas'||page==='vida'){
 const p=await getPeople(c);if(token!==serial)return;content.replaceChildren();title(page==='pessoas'?'Genesianos':'Vida eclesiástica',local+' · cadastro e histórico real');
 if(page==='pessoas'&&admins.has(c))content.append(panel('Cadastro',[button('+ Novo cadastro',()=>{go('cadastro')},false)]));
 // DIR-PAINEL-GENESIANOS-CARDS-FILTROS: filtro do card aplicado pelo servidor (mesmos critérios do painel), visível e removível.
 const filtroAtivo=page==='pessoas'&&relacaoFiltro?relacaoFiltro:null;
 let filtroIds=null;
 if(filtroAtivo){
   try{filtroIds=new Set(await rpc('painel_genesianos_relacao',{campus_alvo:c,indicador:filtroAtivo}));}
   catch(error){if(token!==serial)return;notify(error.message);go('pessoas');return;}
   if(token!==serial)return;
 }
 const search=el('input',{type:'search',placeholder:'Buscar Genesiano por nome','aria-label':'Buscar Genesiano'});const grid=el('div');const details=el('div');
 const filtroBarra=filtroAtivo?el('div',{class:'gn-rel-filtro'},[el('span',{class:'gn-rel-chip',text:'Filtro: '+relacaoFiltros.get(filtroAtivo)+' · '+filtroIds.size}),
   button('Remover filtro',()=>go('pessoas'),false)]):null;
 const draw=()=>grid.replaceChildren(table(['Nome','Situação','Ações'],p.filter(x=>!filtroIds||filtroIds.has(x.pessoa_id)).filter(x=>buscaNorm(x.nome).includes(buscaNorm(search.value.trim()))).map(x=>[x.nome,statusNames[x.situacao]||'Sem registro',button('Detalhar',async()=>{try{const d=await rpc('detalhar_pessoa',{alvo:x.pessoa_id});if(!d)throw Error('Pessoa indisponível.');const cadastro=admins.has(c)?await rpc('ficha_pessoa',{alvo:x.pessoa_id,campus_alvo:c}):null;details.replaceChildren(personDetail(d,c,local,cadastro));details.scrollIntoView({behavior:'smooth',block:'start'})}catch(e){notify(e.message)}})])));
 search.oninput=draw;draw();content.append(panel('Genesianos do campus',[filtroBarra,search,grid].filter(Boolean)),details);
 if(page==='vida')content.append(panel('Fluxos pendentes',[el('p',{text:'Batismo, aprovação da Trilha, consentimento LGPD e exceções eclesiásticas dependem de implementação e homologação. A alteração direta de situação não está liberada nesta interface.'})]));
 }else if(page==='gcs'){
 const [g,p]=await Promise.all([getGcs(c),getPeople(c)]);if(token!==serial)return;content.replaceChildren();title('Grupos de Crescimento',local+' · cadastro, liderança, dia, horário e localização');
 const edit=el('div');
 const painelParticipantes=el('div');
 const participantes=async x=>{
   try{
     const [rows,indicadores]=await Promise.all([rpc('gc_participantes',{campus_alvo:c,grupo:x.gc_id}),
       rpc('gc_acompanhamento',{campus_alvo:c,grupo:x.gc_id})]);
     if(token!==serial)return;
     const confiaveis=p.filter(z=>['genesiano','genesiano_membro'].includes(z.situacao));
     const encerrar=el('div');
     painelParticipantes.replaceChildren(panel('Participantes · '+x.nome,[
       indicadores?el('p',{text:'Último encontro: '+dateLabel(indicadores.ultimo)+' · Encontros registrados: '+indicadores.encontros+' · Visitantes: '+indicadores.visitantes}):null,
       indicadores?.revisar?el('p',{class:'gn-notice',text:'Acompanhamento necessário. O GC está há pelo menos 30 dias sem registro de encontro.'}):null,
       form([field('Data do encontro','dia','date','',{required:''}),field('Tema','tema','text','',{required:'',maxlength:200}),
         field('Visitantes','visitantes','number',0,{required:'',min:0})],'Registrar encontro realizado',async v=>{
         await rpc('gc_registrar_encontro',{op:op(),campus_alvo:c,grupo:x.gc_id,dia:v.dia,tema:v.tema,visitantes:Number(v.visitantes)});
         await participantes(x);
       }),
       table(['Genesiano','Ação'],rows.map(row=>[row.nome,
         button('Encerrar vínculo',()=>encerrar.replaceChildren(form([
           field('Motivo','motivo','text','',{required:'',maxlength:500})
         ],'Confirmar encerramento',async v=>{
           await rpc('gc_encerrar_participacao',{op:op(),campus_alvo:c,alvo:row.id,motivo:v.motivo});
           await participantes(x);
         })))])),encerrar,
       x.ativo&&confiaveis.length?form([
         sel('Genesiano','pessoa',confiaveis.map(z=>[z.pessoa_id,z.nome]))
       ],'Vincular participante',async v=>{
         // DIR-GC-SEM-CAMPO-CONCORDANCIA-20261206: inclusão inicial sem campo textual; nenhum aceite é fabricado.
         await rpc('gc_vincular',{op:op(),campus_alvo:c,grupo:x.gc_id,pessoa:v.pessoa,principal:true,concordancia:null});
         await participantes(x);
       }):null
     ]));
     painelParticipantes.scrollIntoView({block:'nearest'});
   }catch(e){if(token===serial)notify(e.message);}
 };
 // GC06–GC09: seletor de ponto no mapa, carregado só a pedido; preenche latitude/longitude, e gravar exige Salvar.
 const mapaGC=()=>{const slot=el('div',{class:'gn-mapa-slot'});const open=el('button',{type:'button',class:'secondary small',text:'Escolher no mapa',onclick:async()=>{
   open.disabled=true;try{if(!window.genesisMapaGC)await import('/mapa-gc.js?v=0.5.8-rc.25');const f=slot.closest('form');
     slot.replaceChildren(window.genesisMapaGC({el,onPick:(lat,lon)=>{f.elements.lat.value=lat;f.elements.lon.value=lon;}}));}
   catch{slot.replaceChildren(el('p',{class:'muted',text:'Mapa indisponível. Informe as coordenadas manualmente.'}));}}});slot.append(open);return slot;};
 const gcForm=(x={})=>formBox(x.gc_id?'Editar GC':'Novo GC',[field('Nome do GC','nome','text',x.nome||'',{required:'',maxlength:120}),field('Bairro / área','bairro','text',x.bairro||'',{required:'',maxlength:160}),field('Endereço (acesso restrito)','endereco','text',x.endereco||'',{maxlength:400}),field('Latitude (opcional)','lat','number',x.latitude??'',{step:'any',min:-90,max:90}),field('Longitude (opcional)','lon','number',x.longitude??'',{step:'any',min:-180,max:180}),mapaGC(),dayField(x.dia_semana??2),field('Horário','hora','time',timeLabel(x.horario)==='A definir'?'':timeLabel(x.horario),{required:''}),sel('Líder cadastrado','lider',[['','A definir'],...p.map(z=>[z.pessoa_id,z.nome])],x.lider_pessoa_id||''),activeField(x.ativo??true)],async v=>{
 if((v.lat==='')!==(v.lon===''))throw Error('Informe as duas coordenadas ou deixe ambas em branco.');
 await rpc('salvar_gc',{op:op(),campus_alvo:c,alvo:x.gc_id||null,versao_esperada:x.versao||null,nome_gc:v.nome,bairro_gc:v.bairro,endereco_gc:v.endereco||null,lat:v.lat===''?null:Number(v.lat),lon:v.lon===''?null:Number(v.lon),dia:Number(v.dia),hora:v.hora,lider:v.lider||null,esta_ativo:v.ativo==='true'});
 await afterSave('*'+local+'*\n*GC — '+v.nome+'*\nBairro: '+v.bairro+'\nDia: '+days[Number(v.dia)]+'\nHorário: '+v.hora+'\nSituação: '+(v.ativo==='true'?'Ativo':'Inativo')+'\nConsulte a plataforma para detalhes.');});
 content.append(edit);edit.replaceChildren(gcForm());content.append(panel('GCs cadastrados',[table(['GC','Bairro','Dia / horário','Líder','Situação','Ações'],g.map(x=>[x.nome,x.bairro,days[x.dia_semana]+' · '+timeLabel(x.horario),x.lider_nome,x.ativo?'Ativo':'Inativo',el('div',{class:'gn-actions'},[button('Participantes',()=>participantes(x)),button('Editar',()=>{edit.replaceChildren(gcForm(x));edit.scrollIntoView({behavior:'smooth'})}),button('Extrato',()=>{content.prepend(panel('Extrato',[extract('*'+local+'*\n*GC — '+x.nome+'*\nBairro: '+x.bairro+'\nDia: '+days[x.dia_semana]+'\nHorário: '+timeLabel(x.horario))]))})])]))]),panel('Próximas integrações',[el('p',{text:'Mapa prata de consulta, pontos precisos para usuários autorizados, QR Code, crianças, visitantes, notificações e frequência ainda não estão operacionais. Coordenadas são armazenadas com acesso administrativo restrito.'})]));
 content.append(painelParticipantes);
 }else if(page==='cultos'){
 const [types,cu]=await Promise.all([getTypes(c),getCultos(c)]);if(token!==serial)return;content.replaceChildren();title('Cultos e voluntários',local+' · tipos de culto e contagem de participação');
 const editT=el('div');const typeForm=(x={})=>formBox(x.tipo_id?'Editar tipo de culto':'Novo tipo de culto',[field('Identificação do culto','nome','text',x.nome||'',{required:'',maxlength:120}),dayField(x.dia_semana??'',true),field('Horário habitual (opcional)','hora','time',x.horario?timeLabel(x.horario):''),activeField(x.ativo??true)],async v=>{await rpc('salvar_tipo_culto',{op:op(),campus_alvo:c,alvo:x.tipo_id||null,versao_esperada:x.versao||null,nome_tipo:v.nome,dia:v.dia===''?null:Number(v.dia),hora:v.hora||null,esta_ativo:v.ativo==='true'});await afterSave('*'+local+'*\n*TIPO DE CULTO*\n'+v.nome+'\n'+(v.dia===''?'Dia a definir':days[Number(v.dia)])+'\nHorário: '+(v.hora||'A definir')+'\nSituação: '+(v.ativo==='true'?'Ativo':'Inativo'));});
 content.append(panel('Contagem anterior',[
   allowedPage('voluntario')?button('Abrir Serviço Voluntário',()=>go('voluntario')):null,
   table(['Culto','Data / hora','Público','Visitantes','Crianças'],cu.map(x=>[x.tipo_nome,
     dateLabel(x.data_culto)+' · '+timeLabel(x.horario),x.total_pessoas,x.visitantes,x.total_criancas]))
 ]));
 content.append(editT);editT.replaceChildren(typeForm());content.append(panel('Catálogo de cultos do campus',[table(['Culto','Dia','Horário','Situação','Ação'],types.map(t=>[t.nome,t.dia_semana===null?'A definir':days[t.dia_semana],timeLabel(t.horario),t.ativo?'Ativo':'Inativo',button('Editar',()=>{editT.replaceChildren(typeForm(t));editT.scrollIntoView({behavior:'smooth'})})]))]));


 }else{
 if(token!==serial)return;content.replaceChildren();title('Módulo',local);content.append(panel('Ainda não operacional',[el('p',{text:'Este módulo está previsto no planejamento aprovado, mas ainda não possui fluxo funcional homologado. Não há dados fictícios nem formulários que simulem gravações.'})]));
 }
 }catch(e){if(token===serial){content.replaceChildren(el('h1',{text:'Não foi possível carregar'}),el('p',{text:e.message||'Erro de acesso.'}),button('Tentar novamente',render))}}
 }
 // A15-C01-R002 · Pendências clicáveis do Cadastro Base na visão geral (por campus; consolidado para Gestor/Master).
 async function showPendencias(token){
   if(page!=='inicio'||!cadastroSites().length||content.querySelector('.gn-pendencias'))return;
   let resumo;
   try{resumo=await rpc('cadastro_pendencias_resumo');}catch{return;}
   if(token!==serial||page!=='inicio'||content.querySelector('.gn-pendencias'))return;
   const united=current.campus_id==='united';
   const rows=resumo.filter(r=>united||r.campus===current.campus_id);
   if(!rows.length)return;
   const site=id=>[...mapSites,...campusList].find(x=>x.campus_id===id);
   const openItem=(campusId,destino)=>{
     if(site(campusId)&&current.campus_id!==campusId)current=site(campusId);
     if((destino==='cultos'||destino==='espacos')&&allowedPage(destino)&&!united){go(destino);return;}
     if(!cadastroStates.has(campusId))cadastroStates.set(campusId,{});
     cadastroStates.get(campusId).tab=destino;
     go('cadastrobase');
   };
   const item=(r,p)=>el('div',{class:'gn-pendencia-item'},[
     el('span',{class:'gn-status','data-nivel':p.nivel,text:p.nivel==='obrigatorio'?'Obrigatório':'Complementar'}),
     el('span',{class:'gn-pendencia-texto',text:(united?r.nome+' · ':'')+p.titulo}),
     button('Regularizar',()=>openItem(r.campus,p.destino))]);
   const total=rows.reduce((n,r)=>n+r.obrigatorias,0), extra=rows.reduce((n,r)=>n+r.complementares,0);
   const box=panel('Pendências do Cadastro Base',[
     el('p',{class:'muted',text:total+' obrigatória(s) · '+extra+' complementar(es)'+(total+extra?'':' · cadastro completo')}),
     ...(united?[table(['Campus','Obrigatórias','Complementares','Ação'],rows.map(r=>[r.nome,r.obrigatorias,r.complementares,
       button('Abrir',()=>openItem(r.campus,r.itens[0]?.destino||'dados'))]))]:[]),
     ...rows.flatMap(r=>r.itens.filter(p=>!united||p.nivel==='obrigatorio').map(p=>item(r,p)))
   ]);
   box.classList.add('gn-pendencias');
   const heading=content.querySelector('.gn-page-heading');
   if(heading)heading.after(box);else content.prepend(box);
 }
 function personDetail(d,c,local,cadastro){const children=[el('p',{text:'Cadastro: '+d.nome}),...(cadastro?[table(['Campo','Informação'],entries(cadastro))]:[el('p',{text:'Cadastro anterior sem dados complementares. Atualização complementar ainda pendente.'})]),table(['Campus','Início','Fim'],(d.vinculos||[]).map(v=>[v.nome,stamp(v.inicio_em),stamp(v.fim_em)])),table(['Situação','Registro'],(d.historico||[]).map(v=>[statusNames[v.situacao_codigo]||v.situacao_codigo,stamp(v.registrada_em)])),form([field('Corrigir nome','nome','text',d.nome,{required:'',maxlength:160})],'Salvar correção',async v=>{await rpc('corrigir_cadastro_minimo',{op:op(),alvo:d.pessoa_id,nome_pessoa:v.nome,versao_esperada:d.versao,campus_alvo:c});await afterSave('*'+local+'*\nCorreção cadastral concluída.\nConsulte o registro autorizado na plataforma.');})];
 const origin=(d.vinculos||[]).find(v=>!v.fim_em&&v.campus_id===c);const dest=campusList.filter(z=>z.campus_id!==c);if(origin&&dest.length)children.push(form([sel('Transferir para','destino',dest.map(z=>[z.campus_id,z.nome]),dest[0].campus_id)],'Transferir vínculo',async v=>{if(!confirm('Confirmar transferência? O histórico será preservado.'))return;await rpc('transferir_vinculo',{op:op(),alvo:d.pessoa_id,origem:c,destino:v.destino,versao_esperada:d.versao});await afterSave('*GÊNESIS UNITED*\nTransferência de vínculo concluída.\nOrigem: '+local+'\nDestino: '+dest.find(z=>z.campus_id===v.destino).nome+'\nConsulte o registro autorizado na plataforma.');}));if(cadastro?.nascimento&&admins.has(c))children.push(formBox('Corrigir nascimento',[
   field('Data de nascimento','nascimento','date',cadastro.nascimento,{required:''}),
   field('Motivo da correção','motivo','text','',{required:'',minlength:5,maxlength:250})
 ],async value=>{
   await rpc('corrigir_nascimento_pessoa',{op:op(),alvo:d.pessoa_id,campus_alvo:c,versao_esperada:d.versao,nascimento_novo:value.nascimento,motivo:value.motivo});
   await render();notify('Nascimento corrigido. Reabra a ficha para conferir.');
 }));return panel('Detalhes da pessoa',children)}
 rpc('meu_contexto').then(p=>{
   myName=p?.nome||'';
   const names=p?.nome?.trim().split(/\s+/).filter(Boolean)||[];
   if(page==='genesiano'&&myName){const h=content.querySelector('.gn-gen-hero h1');if(h)h.textContent='Olá, '+myName.trim().split(/\s+/)[0]+'!';}
   if(names.length)initials.textContent=(names[0][0]+(names.length>1?names.at(-1)[0]:'')).toUpperCase();
   affiliation.textContent=p?.nome? p.nome+' · '+(p.campus||[]).join(', ')+' · '+(statusNames[p.situacao]||'Situação não informada'):'Vínculo pessoal não localizado.'}).catch(()=>{affiliation.textContent='Não foi possível consultar o vínculo pessoal.'});
 const directService=location.hash==='#voluntario';
 if(!ctx.modoSessao?.genesiano){
   const initial=page;
   rpc('voluntario_campus').then(ids=>{
     if(!root.contains(shell)||!Array.isArray(ids))return;
     ids.forEach(id=>serviceCampuses.add(id));
     if(directService&&page===initial&&allowedPage('voluntario'))go('voluntario');
     else navRender();
   }).catch(()=>{});
 }
 const directConnect=location.hash==='#connect';
 if(!ctx.modoSessao?.genesiano){
   const initialPage=page;
   rpc('connect_contexto').then(ids=>{
     if(!root.contains(shell)||!Array.isArray(ids))return;
     ids.forEach(id=>connectCampuses.add(id));
     if(directConnect&&page===initialPage&&allowedPage('connect'))go('connect');
     else navRender();
   }).catch(()=>{});
 }
 const directPastoral=location.hash==='#pastoral';
 if(!ctx.modoSessao?.genesiano){
   const initialPage=page;
   rpc('pastoral_contexto').then(ids=>{
     if(!root.contains(shell)||!Array.isArray(ids))return;
     ids.forEach(id=>pastoralCampuses.add(id));
     if(directPastoral&&page===initialPage&&allowedPage('pastoral'))go('pastoral');
     else navRender();
   }).catch(()=>{});
 }
 const directCadastro=location.hash==='#cadastrobase';
 if(!ctx.modoSessao?.genesiano){
   const initialPage=page;
   rpc('cadastro_base_contexto').then(ids=>{
     if(!root.contains(shell)||!Array.isArray(ids))return;
     ids.forEach(id=>cadastroCampuses.add(id));
     if(directCadastro&&page===initialPage&&allowedPage('cadastrobase'))go('cadastrobase');
     else{navRender();if(page==='inicio')showPendencias(serial);}
   }).catch(()=>{});
 }
 // A15-12 · Cursos: a navegação aparece só nos campus em que cursos_contexto devolve liderança, designação ou atuação.
 const directCursos=location.hash==='#cursos';
 if(!ctx.modoSessao?.genesiano){
   const initialPage=page;
   const sites=[...new Map([...mapSites,...campusList].map(site=>[site.campus_id,site])).values()];
   Promise.all(sites.map(site=>rpc('cursos_contexto',{campus:site.campus_id}).then(data=>{
     if(data&&Object.keys(data).length)cursosCampuses.add(site.campus_id);
   }).catch(()=>{}))).then(()=>{
     if(!root.contains(shell))return;
     if(directCursos&&page===initialPage&&allowedPage('cursos'))go('cursos');
     else navRender();
   });
 }
 // A15-15/16 · Trilha e Gabinete: navegação só nos campus em que trilha_contexto devolve liderança, pastor designado ou admin.
 const directTrilha=location.hash==='#trilha';
 if(!ctx.modoSessao?.genesiano){
   const initialPage=page;
   const sites=[...new Map([...mapSites,...campusList].map(site=>[site.campus_id,site])).values()];
   Promise.all(sites.map(site=>rpc('trilha_contexto',{campus:site.campus_id}).then(data=>{
     if(data&&data.papel)trilhaCampuses.add(site.campus_id);
   }).catch(()=>{}))).then(()=>{
     if(!root.contains(shell))return;
     if(directTrilha&&page===initialPage&&allowedPage('trilha'))go('trilha');
     else navRender();
   });
 }
 // A15-18/19/20 · Escola do Batismo: navegação só nos campus em que batismo_contexto devolve liderança ou admin.
 const directBatismo=location.hash==='#batismo';
 if(!ctx.modoSessao?.genesiano){
   const initialPage=page;
   const sites=[...new Map([...mapSites,...campusList].map(site=>[site.campus_id,site])).values()];
   Promise.all(sites.map(site=>rpc('batismo_contexto',{campus:site.campus_id}).then(data=>{
     if(data&&data.papel)batismoCampuses.add(site.campus_id);
   }).catch(()=>{}))).then(()=>{
     if(!root.contains(shell))return;
     if(directBatismo&&page===initialPage&&allowedPage('batismo'))go('batismo');
     else navRender();
   });
 }
 const directCommunication=location.hash==='#comunicacao';
 if(!ctx.modoSessao?.genesiano){
   const initialPage=page;
   rpc('comunicacao_contexto').then(ids=>{
     if(!root.contains(shell)||!Array.isArray(ids))return;
     ids.forEach(id=>communicationCampuses.add(id));
     if(directCommunication&&page===initialPage&&allowedPage('comunicacao'))go('comunicacao');
     else navRender();
   }).catch(()=>{});
 }
 const directPerfis=location.hash==='#perfis';
 // Never derive governance access from old labels. Absence/error means closed.
 if(!ctx.modoSessao?.genesiano){
   const initialPage=page;
   rpc('perfis_v02_disponivel').then(allowed=>{
     if(!root.contains(shell))return;
     perfisAvailable=allowed===true;
     if(directPerfis&&page===initialPage&&allowedPage('perfis'))go('perfis');
     else navRender();
   }).catch(()=>{perfisAvailable=false;});
 }
 readRoute();
 history.replaceState(null,'',currentRoute());
 render();
 return ()=>{
   perfisMount?.invalidate();perfisMount=null;
   totp.destroy();
   ++serial;
   ++navSerial;
   mobile.removeEventListener('change',onViewport);
   window.removeEventListener('popstate',onHistory);
 };
};
