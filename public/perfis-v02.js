'use strict';
// Componente de apresentação isolado. Não carrega dados, não autoriza operações,
// não grava e não integra login/2FA. O futuro adaptador deverá obter todos os
// estados, opções autorizadas e prévias do servidor. IDs são opacos.
window.mountPerfisPermissoes = function(root, view, integration=null) {
  const el=(tag,attrs={},children=[])=>{
    const node=document.createElement(tag);
    for(const [k,v] of Object.entries(attrs)){
      if(k==='text')node.textContent=v;
      else if(k.startsWith('on'))node.addEventListener(k.slice(2),v);
      else if(v!==null&&v!==undefined)node.setAttribute(k,String(v));
    }
    for(const child of children)if(child!==null&&child!==undefined)node.append(child instanceof Node?child:document.createTextNode(String(child)));
    return node;
  };
  const button=(label,fn,disabled=false)=>el('button',{type:'button',class:'secondary',text:label,onclick:fn,disabled:disabled?'':null});
  const p=(text,cls='muted')=>el('p',{class:cls,text});
  const title=(text)=>el('h2',{text});
  const badge=text=>el('span',{class:'pa-chip',text});
  const normalize=s=>String(s??'').normalize('NFD').replace(/\p{Diacritic}/gu,'').toLocaleLowerCase('pt-BR');
  const profiles=view.profiles||[], groups=view.groups||[], people=view.people||[];
  const profile=id=>profiles.find(x=>x.id===id);
  const caption=a=>[profile(a.profileId)?.label||a.profileId,a.scopeLabel].join(' · ');
  let tab='permissions',selectedId=profiles[0]?.id,modelDraft=null,personId=null,changes=new Map(),query='';
  root.replaceChildren();root.classList.add('pa-root');
  const message=el('p',{role:'status','aria-live':'polite',class:'pa-status'});
  const status=t=>{message.textContent=t};
  const tabs=el('nav',{class:'pa-tabs',role:'tablist','aria-label':'Perfis e permissões'});
  const panel=el('section',{role:'tabpanel',id:'pa-panel'});
  root.append(el('h1',{text:'Perfis e permissões'}),p('Preparação isolada · dados fictícios · sem gravação ou avaliação real de acesso'),tabs,message,panel);
  const dirty=()=>modelDraft!==null||changes.size>0;
  const canLeave=()=>{if(!dirty())return true;status('Cancele o rascunho antes de trocar de contexto.');return false};
  const reset=()=>{integration?.cancel();modelDraft=null;changes.clear();status('Rascunho descartado.');render()};
  // O componente não decide autoridade. O adaptador é injetado exclusivamente na candidata isolada.
  function serverReview(container, commands) {
    if(!integration)return false;
    integration.cancel();
    if(!commands.length)return true;
    const reason=el('textarea',{'aria-label':'Justificativa',placeholder:'Justificativa obrigatória'});
    const output=el('div',{role:'status'});
    const start=button('Solicitar prévia do servidor',async()=>{
      start.disabled=true;output.replaceChildren(p('Consultando prévia…'));
      try {
        const result=await integration.preview(commands,reason.value);
        if(!container.isConnected)return;
        output.replaceChildren(p('Impacto informado pelo servidor: '+String(result.affected_count??'não informado')+' ficha(s).'),p('Direitos efetivamente alterados: '+String(result.changed_count??'não informado')));
        const confirm=button('Confirmar prévia',async()=>{
          confirm.disabled=true;
          try {await integration.commit();root.replaceChildren(p('Alteração confirmada pelo servidor. Reabra a página para atualizar o contexto.'));}
          catch(e){root.replaceChildren(p('Confirmação não comprovada. Reabra a página para consultar o estado atual.'));}
        });output.append(confirm);
      } catch(e){if(container.isConnected)output.replaceChildren(p('Prévia indisponível. Nenhuma confirmação efetuada.'));}
      finally{start.disabled=false;}
    });
    reason.addEventListener('input',()=>{integration.cancel();output.replaceChildren();});
    container.append(reason,start,output);return true;
  }
  function renderTabs(){
    tabs.replaceChildren();
    for(const [id,label,descr] of [['permissions','Permissões','O que cada perfil permite'],['users','Usuários','Pessoas e seus acessos']]){
      const b=button(label,()=>{if(tab===id||!canLeave())return;tab=id;personId=null;status('');render()});
      b.id='pa-tab-'+id;b.setAttribute('role','tab');b.setAttribute('aria-controls','pa-panel');b.setAttribute('aria-selected',String(tab===id));b.append(el('small',{text:descr}));
      tabs.append(b);
    }
    panel.setAttribute('aria-labelledby','pa-tab-'+tab);
  }
  function renderMatrix(){
    const detail=el('div',{class:'pa-card'});
    const wrap=el('div',{class:'pa-matrix',tabindex:'0',role:'region','aria-label':'Matriz comparativa rolável'});
    const head=el('tr',{},[el('th',{scope:'col',class:'pa-fixed',text:'Ação / módulo'})]);
    for(const m of profiles)head.append(el('th',{scope:'col'},[button(m.label,()=>{if(!canLeave())return;selectedId=m.id;renderDetail()}),p(m.kindLabel)]));
    const body=el('tbody');
    for(const g of groups){
      body.append(el('tr',{class:'pa-group'},[el('th',{scope:'row',class:'pa-fixed',text:g.label}),...profiles.map(()=>el('td'))]));
      for(const a of g.actions){
        body.append(el('tr',{},[el('th',{scope:'row',class:'pa-fixed',text:a.label}),...profiles.map(m=>{
          const cell=m.cells?.[a.id];
          const labels={allow:'Permitido no escopo',deny:'Não concedido',conditional:'Conforme regra vigente',unknown:'Não confirmado'};
          const symbols={allow:'✓',deny:'—',conditional:'◇',unknown:'?'};
          return el('td',{'aria-label':labels[cell]||labels.unknown,class:'pa-'+(symbols[cell]?cell:'unknown'),text:symbols[cell]||'?'});
        })]));
      }
    }
    wrap.append(el('table',{},[el('thead',{},[head]),body]));
    panel.append(el('div',{class:'pa-card'},[title('Matriz de permissões'),p('Ações por módulo nas linhas; perfis nas colunas. A coluna Ação permanece fixa.'),el('div',{class:'pa-tools'},[button('‹',()=>wrap.scrollLeft-=145),button('›',()=>wrap.scrollLeft+=145),p('Deslize para comparar os perfis.')]),p('✓ Permitido no escopo · — Não concedido · ◇ Condicional · ? Não confirmado'),wrap]),detail);
    function renderDetail(){
      const m=profile(selectedId);
      detail.replaceChildren(title(m?.label||'Nenhum perfil disponível'));
      if(!m)return;
      detail.append(badge(m.kindLabel),p(m.description||''),p('A edição depende da competência e da prévia validadas no servidor.'));
      if(m.kind!=='delegated'||m.canEdit!==true){detail.append(p('Modelo não editável neste contexto.'));return}
      if(modelDraft===null){detail.append(button('Editar modelo',()=>{modelDraft=new Map();renderDetail()}));return}
      for(const g of groups){
        detail.append(el('h3',{text:g.label}));
        for(const a of g.actions){
          const allowed=m.editableActionIds?.includes(a.id)===true;
          const original=m.cells?.[a.id]==='allow';
          const checked=modelDraft.has(a.id)?modelDraft.get(a.id):original;
          const input=el('input',{type:'checkbox',disabled:allowed?null:'',checked:checked?'':null,onchange:()=>{
            if(input.checked===original)modelDraft.delete(a.id);else modelDraft.set(a.id,input.checked);
            renderReview();
          }});
          detail.append(el('label',{class:'pa-check'},[input,a.label]));
        }
      }
      const review=el('div',{class:'pa-review'});
      detail.append(review,button('Cancelar',reset));
      function renderReview(){
        review.replaceChildren(title('Revisão do rascunho'));
        for(const [id,enabled] of modelDraft){
          const a=groups.flatMap(g=>g.actions).find(x=>x.id===id);
          review.append(p((enabled?'+ ':'− ')+(a?.label||id)));
        }
        const complete=Array.isArray(m.actionIds)&&Number.isSafeInteger(m.version);
        const acts=new Set(complete?m.actionIds:[]);
        for(const [id,enabled] of modelDraft)enabled?acts.add(id):acts.delete(id);
        if(integration&&!complete){review.append(p('Modelo sem versão ou conjunto completo de ações confirmado pelo servidor.'));return;}
        if(!serverReview(review,modelDraft.size?[{verb:'model',profile:m.id,version:m.version,actions:[...acts]}]:[]))review.append(p('Impacto efetivo, pessoas afetadas e confirmação dependem do servidor.'),button('Salvar modelo — indisponível',()=>{},true));
      }
      renderReview();
    }
    renderDetail();
  }
  function renderUsers(){
    const card=el('div',{class:'pa-card'});
    const search=el('input',{type:'search',id:'pa-search',placeholder:'Buscar nome ou identificador da ficha',autocomplete:'off'});
    search.value=query;search.addEventListener('input',()=>{query=search.value;renderRows()});
    const results=el('div');
    card.append(title('Usuários'),el('label',{for:'pa-search',text:'Buscar nome ou identificador da ficha'}),search,p('Seleção múltipla por atribuição e escopo; nenhuma nova ficha ou conta.'),results);
    panel.append(card);renderRows();
    function renderRows(){
      const found=people.filter(person=>person.id===personId||normalize(person.name+' '+person.id).includes(normalize(query)));
      results.replaceChildren();
      if(!found.length){results.append(p('Nenhuma ficha encontrada.'));return}
      const tbody=el('tbody');
      for(const person of found){
        const cell=el('td',{},[el('div',{class:'pa-chips'},person.assignments.map(a=>badge(caption(a))))]);
        cell.append(button(personId===person.id?'Fechar seleção':'Editar perfis ▾',()=>{
          if(!canLeave())return;personId=personId===person.id?null:person.id;renderRows()
        },person.canEdit!==true));
        if(personId===person.id)cell.append(selection(person));
        tbody.append(el('tr',{},[el('td',{},[el('strong',{text:person.name})]),el('td',{text:person.id+' · '+person.campusLabel}),cell]));
      }
      results.append(el('table',{class:'pa-users'},[el('thead',{},[el('tr',{},['Nome','Ficha / campus','Perfis e atribuições'].map(text=>el('th',{scope:'col',text})))]),tbody]));
    }
    function selection(person){
      const box=el('div',{class:'pa-selection'},[title('Editar perfis · '+person.name),p('Vínculos atuais')]);
      const check=(key,a,kind,enabled)=>{
        const input=el('input',{type:'checkbox',checked:(kind==='remove'?!changes.has(key):changes.has(key))?'':null,disabled:enabled?null:'',onchange:()=>{
          const modified=kind==='remove'?!input.checked:input.checked;
          if(modified)changes.set(key,{kind,a});else changes.delete(key);
          updateReview();
        }});
        return el('label',{class:'pa-check'},[input,el('span',{},[caption(a),el('small',{text:a.originLabel||''})])]);
      };
      for(const a of person.assignments)box.append(check('remove:'+a.id,a,'remove',person.canEdit===true&&a.canRevoke===true));
      const options=el('details',{open:''},[el('summary',{text:'+ Adicionar perfis'}),p('Opções fornecidas pelo contexto; sem inferir novas competências.')]);
      for(const a of person.options||[])if(!person.assignments.some(x=>x.profileId===a.profileId&&x.scopeId===a.scopeId))
        options.append(check('add:'+a.id,a,'add',person.canEdit===true&&a.canAdd===true));
      box.append(options);
      const review=el('div',{class:'pa-review'});box.append(review);
      const hist=el('details',{},[el('summary',{text:'Histórico de alterações'}),...(person.history||[]).map(h=>p(h.label))]);
      if(!person.history?.length)hist.append(p('Nenhum histórico apresentado neste contexto.'));
      box.append(hist);updateReview();
      function updateReview(){
        review.replaceChildren(title('Revisão única · '+changes.size+' alteração(ões)'));
        for(const {kind,a} of changes.values())review.append(p((kind==='add'?'+ Adicionar':'− Revogar')+' · '+caption(a)));
        const remaining=person.assignments.filter(a=>!changes.has('remove:'+a.id));
        const added=[...changes.values()].filter(c=>c.kind==='add').map(c=>c.a);
        review.append(el('h3',{text:'Vínculos no rascunho'}),...remaining.concat(added).map(a=>p(caption(a))),p('Acessos resultantes e verificações críticas exigem prévia real do servidor.'));
        if(integration){const cmds=[...changes.values()].map(({kind,a})=>kind==='remove'?{verb:'revoke',id:a.id}:{verb:'add',id:crypto.randomUUID(),person:person.id,profile:a.profileId,scope:a.scopeId});serverReview(review,cmds);}
        else review.append(p('Nenhum acesso foi alterado.'),button('Confirmar — indisponível',()=>{},true));
        review.append(button('Cancelar',reset));
      }
      return box;
    }
  }
  function render(){renderTabs();panel.replaceChildren();tab==='permissions'?renderMatrix():renderUsers()}
  render();
};
