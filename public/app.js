'use strict';
window.mountGenesis = function(client,ctx,root) {
 const el=(tag,props={},children=[])=>{const x=document.createElement(tag);for(const [k,v] of Object.entries(props)){if(k==='class')x.className=v;else if(k==='text')x.textContent=v;else if(k.startsWith('on'))x.addEventListener(k.slice(2),v);else if(v!==null&&v!==undefined)x.setAttribute(k,String(v))}for(const ch of children){if(ch!==null&&ch!==undefined)x.append(ch instanceof Node?ch:document.createTextNode(String(ch)))}return x};
 const button=(label,fn,secondary=true)=>el('button',{type:'button',class:secondary?'secondary small':'small',onclick:fn,text:label});
 const statusNames={frequentador:'Frequentador',genesiano:'Gênesiano',genesiano_membro:'Gênesiano membro',desligado:'Desligado'};
 const days=['Domingo','Segunda-feira','Terça-feira','Quarta-feira','Quinta-feira','Sexta-feira','Sábado'];
 const campusList=(ctx.campus||[]).filter(c=>c.ler);
 const united={campus_id:'united',nome:'Gênesis United'};const admins=new Set(ctx.ficha?.admin||[]);
 const global=ctx.gestao===true, options=global?[united,...campusList]:campusList;
 let current=options[0]||{campus_id:'proprio',nome:'Minha igreja'}, page=campusList.length?'inicio':'meu',serial=0;
 const menu=[['inicio','Visão geral'],['meu','Meu cadastro'],['cadastro','Novo cadastro'],['solicitacoes','Autocadastros'],['pessoas','Pessoas'],['vida','Vida eclesiástica'],['gcs','Grupos de Crescimento'],['cultos','Cultos e voluntários'],['estrutura','Estrutura institucional'],['ministerios','Ministérios'],['agenda','Agenda e escalas'],['formacao','Formação'],['eventos','Eventos e ações'],['pastoral','Acompanhamento pastoral'],['biblioteca','Biblioteca'],['documentos','Documentos'],['tesouraria','Tesouraria']];
 const nav=el('nav',{class:'gn-nav'}),content=el('div',{class:'gn-content'}),notice=el('div',{class:'gn-notice',role:'status','aria-live':'polite',hidden:''});
 const cp=el('select',{'aria-label':'Selecionar campus'},options.map(c=>el('option',{value:c.campus_id,text:c.nome})));
 if(current)cp.value=current.campus_id;
 const affiliation=el('div',{class:'muted',text:'Consultando vínculo pessoal…'});
 const header=el('div',{class:'gn-head'},[el('div',{},[el('strong',{text:global?'Gênesis United':'Minha igreja'}),affiliation]),el('div',{class:'gn-actions'},[...(admins.size?[button('+ Novo cadastro',()=>{page='cadastro';render()},false)]:[]),...(options.length?[cp]:[])])]);
 const aside=el('aside',{class:'gn-sidebar'},[el('div',{class:'gn-side-title',text:'PLATAFORMA'}),nav]);
 const shell=el('div',{class:'gn-shell'},[aside,el('section',{class:'gn-main'},[header,notice,content])]);
 root.replaceChildren(shell);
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
 const rpc=async(name,args={})=>{const {data,error}=await client.rpc(name,args);if(error)throw Error(error.message||'Operação não concluída');return data};
 const title=(s,desc)=>{content.append(el('h1',{text:s}),el('p',{class:'muted',text:desc}))};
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
 const stamp=(v)=>v?new Date(v).toLocaleString('pt-BR'):'—';
 const extract=(s)=>{const p=el('pre',{class:'gn-extract',text:s});const b=button('Copiar extrato para WhatsApp',async()=>{try{await navigator.clipboard.writeText(s);notify('Extrato copiado.')}catch{notify('Selecione e copie o texto manualmente.')}});return el('div',{class:'gn-extract-box'},[p,b])};
 const afterSave=async(text)=>{await render();if(root.isConnected){content.prepend(panel('Registro concluído',[extract(text)]));notify('Salvo no banco institucional.')}};
 const getPeople=(c)=>rpc('listar_pessoas_campus',{campus_alvo:c});
 const getGcs=(c)=>rpc('listar_gcs',{campus_alvo:c});
 const getTypes=(c)=>rpc('listar_tipos_culto',{campus_alvo:c});
 const getCultos=(c)=>rpc('listar_cultos',{campus_alvo:c});
 const getFaixas=()=>rpc('listar_faixas_culto');
 const op=()=>crypto.randomUUID();
 function navRender(){nav.replaceChildren(...menu.filter(([id])=>id==='meu'||(['cadastro','solicitacoes'].includes(id)?admins.size:campusList.length)).map(([id,label])=>{const b=button(label,()=>{page=id;render()},true);b.className='gn-nav-item'+(id===page?' selected':'');if(id===page)b.setAttribute('aria-current','page');return b}))}
 cp.onchange=()=>{current=options.find(c=>c.campus_id===cp.value);render()};
 async function render(){const token=++serial,c=current?.campus_id,local=current?.nome||'Campus';navRender();notify('');content.replaceChildren(el('p',{text:'Carregando…'}));if(!c){content.replaceChildren(el('p',{text:'Nenhum campus autorizado.'}));return}
 try{
 if(page==='meu'){
 const self=await rpc('meu_cadastro_pessoal');if(token!==serial)return;if(!self)throw Error('Seu vínculo não foi localizado.');
 const d=self.dados||{};content.replaceChildren();title('Meu cadastro','Seu cadastro pessoal · o vínculo e a situação eclesiástica não serão alterados.');
 const civil=[['nao_informado','Não informado'],['solteiro','Solteiro(a)'],['casado','Casado(a)'],['divorciado','Divorciado(a)'],['viuvo','Viúvo(a)'],['outro','Outro']];
 const specs=[['Identificação',[field('Nome completo (alteração administrativa)','nome','text',self.nome,{readonly:''}),field('Data de nascimento','nascimento','date',d.nascimento||'',{required:'',...(d.nascimento?{readonly:''}:{})}),field('Apelido','apelido','text',d.apelido||'',{maxlength:80}),sel('Sexo','sexo',[['nao_informado','Não informado'],['masculino','Masculino'],['feminino','Feminino']],d.sexo||'nao_informado'),field('Naturalidade','naturalidade','text',d.naturalidade||'',{maxlength:120}),sel('Estado civil','estado_civil',civil,d.estado_civil||'nao_informado'),field('Escolaridade','escolaridade','text',d.escolaridade||'',{maxlength:80}),field('Profissão','profissao','text',d.profissao||'',{maxlength:120})]],['Contato',[field('E-mail de contato (não altera o login)','email_contato','email',d.email_contato||'',{maxlength:254}),field('WhatsApp','whatsapp','tel',d.whatsapp||'',{maxlength:40}),field('Instagram','instagram','text',d.instagram||'',{maxlength:120})]],['Endereço',[field('País','pais_residencia','text',d.pais_residencia||'',{maxlength:80}),field('CEP / código postal','cep','text',d.cep||'',{maxlength:20}),field('Logradouro','logradouro','text',d.logradouro||d.endereco||'',{maxlength:160}),field('Número','numero','text',d.numero||'',{maxlength:30}),field('Complemento','complemento','text',d.complemento||'',{maxlength:120}),field('Bairro','bairro','text',d.bairro||'',{maxlength:120}),field('Cidade','cidade','text',d.cidade||'',{maxlength:120}),field('Estado / província','estado','text',d.estado||'',{maxlength:120})]]];
 const submit=el('button',{type:'submit',class:'small',text:'Salvar meus dados'});const fm=el('form',{},[...specs.map(([n,fields])=>panel(n,[el('div',{class:'gn-form'},fields)])),submit]);fm.onsubmit=async e=>{e.preventDefault();if(submit.disabled)return;submit.disabled=true;try{const v=Object.fromEntries(new FormData(fm));delete v.nome;v.telefone_alternativo=d.telefone_alternativo||'';if(d.estado_civil==='uniao_estavel'&&!v.estado_civil)v.estado_civil=d.estado_civil;await rpc('salvar_meu_cadastro',{op:op(),dados:v});notify('Dados pessoais salvos no cadastro existente.');await render();notify('Dados pessoais salvos no cadastro existente.')}catch(e){notify(e.message)}finally{submit.disabled=false}};
 content.append(fm,panel('Próximas etapas',[el('p',{text:'Fotografia, documentos, família, aptidões, batismo, Trilha e aceites ainda não estão habilitados neste formulário.'})]));return;
 }
 if(page==='cadastro'||page==='solicitacoes'){
 const creating=page==='cadastro';
 content.replaceChildren();title(creating?'Novo cadastro de pessoa':'Autocadastros',local);
 const choices=campusList.filter(x=>admins.has(x.campus_id));
 if(!choices.length){content.append(el('p',{text:'Seu perfil não possui acesso administrativo ao cadastro.'}));return;}
 const target=el('select',{'aria-label':'Campus'},choices.map(x=>el('option',{value:x.campus_id,text:x.nome})));
 if(admins.has(c))target.value=c;
 const holder=el('div');
 content.append(panel('Campus',[target]),holder);
 const draw=async()=>{
   const selected=target.value;
   holder.replaceChildren(el('p',{text:'Carregando…'}));
   try{
     if(creating){
       const people=await getPeople(selected);
       if(token!==serial||selected!==target.value)return;
       const campus=choices.find(x=>x.campus_id===selected);
       const country=/paraguai/i.test(campus.nome)?'PY':/argentina|buenos aires/i.test(campus.nome)?'AR':'BR';
       window.GenesisPessoas.wizard(holder,{people,country,submit:async(dados,responsavel,operation)=>{
         await rpc('cadastrar_ficha_pessoa',{op:operation,campus_alvo:selected,dados,responsavel});
         if(token!==serial||selected!==target.value)return;
         holder.replaceChildren(panel('Cadastro concluído',[button('Cadastrar outra pessoa',draw)]));
         notify('Cadastro salvo no Supabase.');
       }});
       return;
     }
     const submissions=await rpc('listar_autocadastros',{campus_alvo:selected});
     if(token!==serial||selected!==target.value)return;
     if(!submissions.length){holder.replaceChildren(el('p',{text:'Nenhuma solicitação pendente.'}));return;}
     holder.replaceChildren(...submissions.map(submission=>{
       const d=submission.dados;
       const details=el('details',{},[
         el('summary',{text:d.nome+' · '+stamp(submission.enviado_em)}),
         table(['Campo','Informação'],entries(d))
       ]);
       const actions=[true,false].map(approve=>{
         const operation=op();
         return button(approve?'Aprovar cadastro':'Recusar solicitação',async()=>{
           if(!approve&&!confirm('Recusar esta solicitação e remover os dados enviados?'))return;
           const controls=[...details.querySelectorAll('button')];
           controls.forEach(control=>control.disabled=true);notify('');
           try{
             await rpc('revisar_autocadastro',{op:operation,solicitacao:submission.solicitacao_id,campus_alvo:selected,aprovar:approve});
             if(token===serial&&selected===target.value){await draw();notify(approve?'Cadastro aprovado.':'Solicitação recusada.');}
           }catch(error){if(details.isConnected)notify(error.message);}
           finally{controls.forEach(control=>control.disabled=false);}
         });
       });
       details.append(el('div',{class:'gn-actions'},actions));
       return details;
     }));
   }catch(error){if(token===serial&&selected===target.value)holder.replaceChildren(el('p',{text:error.message}),button('Tentar novamente',draw));}
 };
 target.onchange=draw;await draw();return;
 }
 if(c==='united'&&page!=='estrutura'){
 if(page==='inicio'||page==='pessoas'||page==='vida'){
 const groups=await Promise.all(campusList.map(async x=>({site:x,p:await getPeople(x.campus_id),g:page==='inicio'?await getGcs(x.campus_id):[],t:page==='inicio'?await getTypes(x.campus_id):[],cu:page==='inicio'?await getCultos(x.campus_id):[]})));if(token!==serial)return;
 const all=groups.flatMap(x=>x.p.map(p=>({...p,site:x.site})));const unique=new Map(all.map(x=>[x.pessoa_id,x]));
 content.replaceChildren();title(page==='inicio'?'Visão geral — United':page==='pessoas'?'Pessoas — United':'Vida eclesiástica — United','Consolidado dos campus autorizados');
 if(page==='inicio'){const stats=[['Pessoas únicas',unique.size],['GCs ativos',groups.reduce((s,x)=>s+x.g.filter(z=>z.ativo).length,0)],['Tipos de culto ativos',groups.reduce((s,x)=>s+x.t.filter(z=>z.ativo).length,0)],['Cultos recentes',groups.reduce((s,x)=>s+x.cu.length,0)]];
 content.append(el('div',{class:'gn-stats'},stats.map(([n,v])=>el('div',{class:'gn-stat'},[el('span',{text:n}),el('strong',{text:v})]))),panel('Resumo por campus',[table(['Campus','Pessoas','GCs','Tipos de culto','Cultos recentes','Ação'],groups.map(x=>[x.site.nome,x.p.length,x.g.filter(z=>z.ativo).length,x.t.filter(z=>z.ativo).length,x.cu.length,button('Abrir campus',()=>{current=x.site;cp.value=x.site.campus_id;render()})]))]),panel('Situação eclesiástica',[table(['Situação','Pessoas únicas'],Object.entries(statusNames).map(([k,v])=>[v,[...unique.values()].filter(x=>x.situacao===k).length]))]));}
 else{const s=el('input',{type:'search',placeholder:'Buscar pessoa','aria-label':'Buscar pessoa'}),grid=el('div');const draw=()=>grid.replaceChildren(table(['Nome','Campus de vínculo','Situação','Ação'],all.filter(x=>x.nome.toLowerCase().includes(s.value.toLowerCase())).map(x=>[x.nome,x.site.nome,statusNames[x.situacao]||'—',button('Abrir campus',()=>{current=x.site;cp.value=x.site.campus_id;render()})])));s.oninput=draw;draw();content.append(panel('Cadastros dos campus',[s,grid]));}
 }else if(page==='gcs'||page==='cultos'){
 const groups=await Promise.all(campusList.map(async x=>({site:x,items:page==='gcs'?await getGcs(x.campus_id):await getTypes(x.campus_id)})));if(token!==serial)return;content.replaceChildren();title(page==='gcs'?'Grupos de Crescimento — United':'Cultos e voluntários — United','Consulta global. Selecione o campus para administrar os registros.');
 content.append(panel('Campus',[table(['Campus',page==='gcs'?'GCs ativos':'Tipos ativos','Ações'],groups.map(x=>[x.site.nome,x.items.filter(z=>z.ativo).length,button('Administrar',()=>{current=x.site;cp.value=x.site.campus_id;render()})]))]));
 }else{content.replaceChildren();title(menu.find(x=>x[0]===page)?.[1]||'Módulo','Gênesis United');content.append(panel('Ainda não operacional',[el('p',{text:'Módulo previsto. A implementação funcional permanece pendente.'})]));}
 return;
 }
 if(page==='inicio'){
 const [p,g,t,cu]=await Promise.all([getPeople(c),getGcs(c),getTypes(c),getCultos(c)]);if(token!==serial)return;
 content.replaceChildren();title('Visão geral',local+' · dados reais registrados');
 const stats=[['Pessoas vinculadas',p.length],['GCs ativos',g.filter(x=>x.ativo).length],['Tipos de culto ativos',t.filter(x=>x.ativo).length],['Cultos registrados (até 500 recentes)',cu.length]];
 content.append(el('div',{class:'gn-stats'},stats.map(([n,v])=>el('div',{class:'gn-stat'},[el('span',{text:n}),el('strong',{text:v})]))),panel('Situação eclesiástica',[table(['Situação','Pessoas'],Object.entries(statusNames).map(([k,v])=>[v,p.filter(x=>x.situacao===k).length]))]),panel('Últimos cultos',[table(['Culto','Data','Pessoas','Visitantes','Crianças'],cu.slice(0,5).map(x=>[x.tipo_nome,dateLabel(x.data_culto),x.total_pessoas,x.visitantes,x.total_criancas]))]));
 }else if(page==='pessoas'||page==='vida'){
 const p=await getPeople(c);if(token!==serial)return;content.replaceChildren();title(page==='pessoas'?'Pessoas':'Vida eclesiástica',local+' · cadastro e histórico real');
 if(page==='pessoas'&&admins.has(c))content.append(panel('Cadastro',[button('+ Novo cadastro',()=>{page='cadastro';render()},false)]));
 const search=el('input',{type:'search',placeholder:'Buscar por nome','aria-label':'Buscar pessoa'});const grid=el('div');const details=el('div');
 const draw=()=>grid.replaceChildren(table(['Nome','Situação','Ações'],p.filter(x=>x.nome.toLowerCase().includes(search.value.toLowerCase())).map(x=>[x.nome,statusNames[x.situacao]||'Sem registro',button('Detalhar',async()=>{try{const d=await rpc('detalhar_pessoa',{alvo:x.pessoa_id});if(!d)throw Error('Pessoa indisponível.');const cadastro=admins.has(c)?await rpc('ficha_pessoa',{alvo:x.pessoa_id,campus_alvo:c}):null;details.replaceChildren(personDetail(d,c,local,cadastro));details.scrollIntoView({behavior:'smooth',block:'start'})}catch(e){notify(e.message)}})])));
 search.oninput=draw;draw();content.append(panel('Pessoas do campus',[search,grid]),details);
 if(page==='vida')content.append(panel('Fluxos pendentes',[el('p',{text:'Batismo, aprovação da Trilha, consentimento LGPD e exceções eclesiásticas dependem de implementação e homologação. A alteração direta de situação não está liberada nesta interface.'})]));
 }else if(page==='gcs'){
 const [g,p]=await Promise.all([getGcs(c),getPeople(c)]);if(token!==serial)return;content.replaceChildren();title('Grupos de Crescimento',local+' · cadastro, liderança, dia, horário e localização');
 const edit=el('div');
 const gcForm=(x={})=>formBox(x.gc_id?'Editar GC':'Novo GC',[field('Nome do GC','nome','text',x.nome||'',{required:'',maxlength:120}),field('Bairro / área','bairro','text',x.bairro||'',{required:'',maxlength:160}),field('Endereço (acesso restrito)','endereco','text',x.endereco||'',{maxlength:400}),field('Latitude (opcional)','lat','number',x.latitude??'',{step:'any',min:-90,max:90}),field('Longitude (opcional)','lon','number',x.longitude??'',{step:'any',min:-180,max:180}),dayField(x.dia_semana??2),field('Horário','hora','time',timeLabel(x.horario)==='A definir'?'':timeLabel(x.horario),{required:''}),sel('Líder cadastrado','lider',[['','A definir'],...p.map(z=>[z.pessoa_id,z.nome])],x.lider_pessoa_id||''),activeField(x.ativo??true)],async v=>{
 if((v.lat==='')!==(v.lon===''))throw Error('Informe as duas coordenadas ou deixe ambas em branco.');
 await rpc('salvar_gc',{op:op(),campus_alvo:c,alvo:x.gc_id||null,versao_esperada:x.versao||null,nome_gc:v.nome,bairro_gc:v.bairro,endereco_gc:v.endereco||null,lat:v.lat===''?null:Number(v.lat),lon:v.lon===''?null:Number(v.lon),dia:Number(v.dia),hora:v.hora,lider:v.lider||null,esta_ativo:v.ativo==='true'});
 await afterSave('*'+local+'*\n*GC — '+v.nome+'*\nBairro: '+v.bairro+'\nDia: '+days[Number(v.dia)]+'\nHorário: '+v.hora+'\nSituação: '+(v.ativo==='true'?'Ativo':'Inativo')+'\nConsulte a plataforma para detalhes.');});
 content.append(edit);edit.replaceChildren(gcForm());content.append(panel('GCs cadastrados',[table(['GC','Bairro','Dia / horário','Líder','Situação','Ações'],g.map(x=>[x.nome,x.bairro,days[x.dia_semana]+' · '+timeLabel(x.horario),x.lider_nome,x.ativo?'Ativo':'Inativo',el('div',{class:'gn-actions'},[button('Editar',()=>{edit.replaceChildren(gcForm(x));edit.scrollIntoView({behavior:'smooth'})}),button('Extrato',()=>{content.prepend(panel('Extrato',[extract('*'+local+'*\n*GC — '+x.nome+'*\nBairro: '+x.bairro+'\nDia: '+days[x.dia_semana]+'\nHorário: '+timeLabel(x.horario))]))})])]))]),panel('Próximas integrações',[el('p',{text:'Mapa prata, pontos precisos para usuários autorizados, QR Code, crianças, visitantes, notificações e frequência ainda não estão operacionais. Coordenadas são armazenadas com acesso administrativo restrito.'})]));
 }else if(page==='cultos'){
 const [types,faixas,cu]=await Promise.all([getTypes(c),getFaixas(),getCultos(c)]);if(token!==serial)return;content.replaceChildren();title('Cultos e voluntários',local+' · tipos de culto e contagem de participação');
 const editT=el('div'),editC=el('div');const typeForm=(x={})=>formBox(x.tipo_id?'Editar tipo de culto':'Novo tipo de culto',[field('Identificação do culto','nome','text',x.nome||'',{required:'',maxlength:120}),dayField(x.dia_semana??'',true),field('Horário habitual (opcional)','hora','time',x.horario?timeLabel(x.horario):''),activeField(x.ativo??true)],async v=>{await rpc('salvar_tipo_culto',{op:op(),campus_alvo:c,alvo:x.tipo_id||null,versao_esperada:x.versao||null,nome_tipo:v.nome,dia:v.dia===''?null:Number(v.dia),hora:v.hora||null,esta_ativo:v.ativo==='true'});await afterSave('*'+local+'*\n*TIPO DE CULTO*\n'+v.nome+'\n'+(v.dia===''?'Dia a definir':days[Number(v.dia)])+'\nHorário: '+(v.hora||'A definir')+'\nSituação: '+(v.ativo==='true'?'Ativo':'Inativo'));});
 const cultExtract=x=>'*'+local+'*\n*RELATÓRIO DE CULTO*\nCulto: '+x.tipo_nome+'\nData: '+dateLabel(x.data_culto)+'\nHorário: '+timeLabel(x.horario)+'\n\nTotal de pessoas: '+x.total_pessoas+'\nVisitantes: '+x.visitantes+'\nCrianças: '+x.total_criancas+'\n'+faixas.map(f=>'• '+f.nome+': '+(x.criancas?.[f.faixa_id]??0)).join('\n')+'\n\nVisitantes e crianças estão incluídos no total geral.';
 const cultForm=(x={})=>{const available=types.filter(t=>t.ativo||t.tipo_id===x.tipo_id);if(!faixas.length||!available.length)return panel('Lançar culto',[el('p',{text:'Cadastre pelo menos um tipo de culto ativo e configure as faixas etárias da United antes de lançar.'})]);return formBox(x.culto_id?'Corrigir lançamento':'Lançar culto realizado',[sel('Culto','tipo',available.map(t=>[t.tipo_id,t.nome]),x.tipo_id||available[0].tipo_id),field('Data','data','date',x.data_culto||'',{required:''}),field('Horário','hora','time',x.horario?timeLabel(x.horario):'',{required:''}),field('Total de pessoas (inclui visitantes e crianças)','total','number',x.total_pessoas??'',{required:'',min:0,step:1}),field('Visitantes','visitantes','number',x.visitantes??0,{required:'',min:0,step:1}),...faixas.map(f=>field('Crianças — '+f.nome,'f_'+f.faixa_id,'number',x.criancas?.[f.faixa_id]??0,{required:'',min:0,step:1}))],async v=>{
 const counts=Object.fromEntries(faixas.map(f=>[f.faixa_id,Number(v['f_'+f.faixa_id])]));const total=Number(v.total),vis=Number(v.visitantes),n=Object.values(counts).reduce((a,b)=>a+b,0);if(n>total||vis>total)throw Error('Visitantes e crianças não podem superar o total geral.');
 await rpc('registrar_culto',{op:op(),campus_alvo:c,alvo:x.culto_id||null,versao_esperada:x.versao||null,tipo:v.tipo,data_real:v.data,hora:v.hora,total,visitas:vis,contagens:counts});
 await afterSave(cultExtract({tipo_nome:available.find(t=>t.tipo_id===v.tipo).nome,data_culto:v.data,horario:v.hora,total_pessoas:total,visitantes:vis,total_criancas:n,criancas:counts}));});};
 content.append(editC);editC.replaceChildren(cultForm());content.append(panel('Cultos realizados (até 500 recentes)',[table(['Culto','Data / hora','Total','Visitantes','Crianças','Ações'],cu.map(x=>[x.tipo_nome,dateLabel(x.data_culto)+' · '+timeLabel(x.horario),x.total_pessoas,x.visitantes,x.total_criancas,el('div',{class:'gn-actions'},[button('Corrigir',()=>{editC.replaceChildren(cultForm(x));editC.scrollIntoView({behavior:'smooth'})}),button('Extrato',()=>content.prepend(panel('Extrato',[extract(cultExtract(x))])))])]))]));
 content.append(editT);editT.replaceChildren(typeForm());content.append(panel('Catálogo de cultos do campus',[table(['Culto','Dia','Horário','Situação','Ação'],types.map(t=>[t.nome,t.dia_semana===null?'A definir':days[t.dia_semana],timeLabel(t.horario),t.ativo?'Ativo':'Inativo',button('Editar',()=>{editT.replaceChildren(typeForm(t));editT.scrollIntoView({behavior:'smooth'})})]))]));
 content.append(panel('Faixas etárias · padrão United',[el('p',{text:'Defina as faixas oficiais antes do primeiro lançamento. Não há faixas inventadas. Depois do primeiro registro, mudanças exigirão versionamento.'}),table(['Faixa','Idade inicial','Idade final'],faixas.map(f=>[f.nome,f.idade_min,f.idade_max])),form([field('Nome da faixa','nome','text','',{required:'',maxlength:80}),field('Idade inicial','min','number','',{required:'',min:0,max:17,step:1}),field('Idade final','max','number','',{required:'',min:0,max:17,step:1})],'Cadastrar faixa',async v=>{await rpc('criar_faixa_culto',{op:op(),idade_de:Number(v.min),idade_ate:Number(v.max),nome_faixa:v.nome});await afterSave('*GÊNESIS UNITED*\nFaixa etária cadastrada: '+v.nome+'\nIdades: '+v.min+' a '+v.max+' anos.');})]),panel('Permissões',[el('p',{text:'Nesta versão os registros são administrativos. Perfis específicos de voluntários e a delegação por campus ainda não estão liberados.'})]));
 }else if(page==='estrutura'){
 const [e,m]=await Promise.all([client.from('eixos').select('eixo_id,nome,ordem').order('ordem'),client.from('componentes_institucionais').select('eixo_id,nome,tipo').order('nome')]);if(e.error||m.error)throw Error('Não foi possível consultar a estrutura.');if(token!==serial)return;content.replaceChildren();title('Estrutura institucional','Catálogo oficial existente no Supabase');for(const x of e.data||[])content.append(panel(x.nome,[table(['Componente','Tipo'],(m.data||[]).filter(z=>z.eixo_id===x.eixo_id).map(z=>[z.nome,z.tipo]))]));
 }else{
 if(token!==serial)return;content.replaceChildren();title(menu.find(x=>x[0]===page)?.[1]||'Módulo',local);content.append(panel('Ainda não operacional',[el('p',{text:'Este módulo está previsto no planejamento aprovado, mas ainda não possui fluxo funcional homologado. Não há dados fictícios nem formulários que simulem gravações.'})]));
 }
 }catch(e){if(token===serial){content.replaceChildren(el('h1',{text:'Não foi possível carregar'}),el('p',{text:e.message||'Erro de acesso.'}),button('Tentar novamente',render))}}
 }
 function personDetail(d,c,local,cadastro){const children=[el('p',{text:'Cadastro: '+d.nome}),...(cadastro?[table(['Campo','Informação'],entries(cadastro))]:[el('p',{text:'Cadastro anterior sem dados complementares. Atualização complementar ainda pendente.'})]),table(['Campus','Início','Fim'],(d.vinculos||[]).map(v=>[v.nome,stamp(v.inicio_em),stamp(v.fim_em)])),table(['Situação','Registro'],(d.historico||[]).map(v=>[statusNames[v.situacao_codigo]||v.situacao_codigo,stamp(v.registrada_em)])),form([field('Corrigir nome','nome','text',d.nome,{required:'',maxlength:160})],'Salvar correção',async v=>{await rpc('corrigir_cadastro_minimo',{op:op(),alvo:d.pessoa_id,nome_pessoa:v.nome,versao_esperada:d.versao,campus_alvo:c});await afterSave('*'+local+'*\nCorreção cadastral concluída.\nConsulte o registro autorizado na plataforma.');})];
 const origin=(d.vinculos||[]).find(v=>!v.fim_em&&v.campus_id===c);const dest=campusList.filter(z=>z.campus_id!==c);if(origin&&dest.length)children.push(form([sel('Transferir para','destino',dest.map(z=>[z.campus_id,z.nome]),dest[0].campus_id)],'Transferir vínculo',async v=>{if(!confirm('Confirmar transferência? O histórico será preservado.'))return;await rpc('transferir_vinculo',{op:op(),alvo:d.pessoa_id,origem:c,destino:v.destino,versao_esperada:d.versao});await afterSave('*GÊNESIS UNITED*\nTransferência de vínculo concluída.\nOrigem: '+local+'\nDestino: '+dest.find(z=>z.campus_id===v.destino).nome+'\nConsulte o registro autorizado na plataforma.');}));if(cadastro?.nascimento&&admins.has(c))children.push(formBox('Corrigir nascimento',[
   field('Data de nascimento','nascimento','date',cadastro.nascimento,{required:''}),
   field('Motivo da correção','motivo','text','',{required:'',minlength:5,maxlength:250})
 ],async value=>{
   await rpc('corrigir_nascimento_pessoa',{op:op(),alvo:d.pessoa_id,campus_alvo:c,versao_esperada:d.versao,nascimento_novo:value.nascimento,motivo:value.motivo});
   await render();notify('Nascimento corrigido. Reabra a ficha para conferir.');
 }));return panel('Detalhes da pessoa',children)}
 rpc('meu_contexto').then(p=>{affiliation.textContent=p?.nome? p.nome+' · Vínculo: '+(p.campus||[]).join(', ')+' · '+(statusNames[p.situacao]||'Situação não informada'):'Vínculo pessoal não localizado.'}).catch(()=>{affiliation.textContent='Não foi possível consultar o vínculo pessoal.'});
 render();
};