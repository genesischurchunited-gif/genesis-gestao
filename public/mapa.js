'use strict';

window.exibirMapaInstitucional = function ({target, data, campus, el, panel, button, rpc, go, isCurrent, notify, refresh, canOpen, componentPages, icon}) {
  const {eixos, processos, edicao_united} = data;
  const view = el('div',{class:'gn-map-view'});
  const search = el('input',{type:'search','aria-label':'Buscar no Mapa Institucional',
    placeholder:'Buscar eixo ou ministério'});
  const matches = el('div',{class:'gn-map-results','aria-live':'polite'});
  const axes = el('div',{class:'gn-org-branches'});
  const axisDetail = el('div',{class:'gn-org-detail'});
  const campusTitle = (print=false)=>el('div',{class:'gn-org-root'},[
    print?el('img',{src:'/identidade/genesis-church.png',alt:'Gênesis Church',width:64,height:64}):null,
    el('strong',{text:campus}),
    el('small',{text:'Estrutura institucional · '+eixos.length+' eixos · '+eixos.reduce((sum,eixo)=>sum+eixo.componentes.length,0)+' componentes'})
  ]);
  // CO-0006: classe explícita (principal/compartilhada); designação sem classe não é rotulada.
  const liderNome = lider=>lider.classe==='principal'?lider.nome+' · Líder principal':lider.classe==='compartilhada'?lider.nome+' · Liderança compartilhada':lider.nome;
  const connector = ()=>el('div',{class:'gn-org-connector','aria-hidden':'true'});
  const printView = el('section',{class:'gn-org-print'},[campusTitle(true),connector(),
    el('div',{class:'gn-org-branches'},eixos.map(eixo=>el('article',{class:'gn-org-print-branch'},[
      el('h2',{text:eixo.nome}), leaderList(eixo),
      ...eixo.componentes.map(item=>el('div',{class:'gn-org-print-component'},[
        el('strong',{text:item.nome}),
        ...(item.liderancas||[]).map(lider=>el('small',{text:liderNome(lider)}))
      ]))
    ])))
  ]);
  const axisScroll=el('div',{class:'gn-org-axis-scroll',role:'region','aria-label':'Seis eixos institucionais',tabindex:'0'},[axes]);
  const organogram=el('section',{class:'gn-panel gn-org'},[campusTitle(),connector(),axisScroll,axisDetail]);
  const detail = el('div',{class:'gn-map-detail',tabindex:'-1'});
  const processList = el('ul',{class:'gn-map-plain'},processos.map(processo =>
    el('li',{},[button(processo.nome,()=>showProcess(processo))])));
  const journey=processos.find(processo=>processo.codigo==='jornada-acolhimento')||processos[0];
  const processPath=journey?.conteudo.caminhos[0];
  const processPanel=panel('Processos institucionais',[
    processPath?el('p',{class:'muted',text:journey.nome+' · '+processPath.nome}):null,
    processPath?el('div',{class:'gn-org-flow'},processPath.etapas.flatMap((etapa,index)=>[
      index?el('span',{'aria-hidden':'true',text:'→'}):null,
      button(etapa,()=>showProcess(journey))
    ])):null,
    processList.children.length?processList:el('p',{text:'Nenhum processo disponível neste campus.'})
  ]);
  processPanel.tabIndex=-1;
  const lists = el('div',{},[organogram,processPanel]);
  const toolbar=el('div',{class:'gn-a14-toolbar'},[search,
    button('Exportar PDF',printMap),
    button('Processos',()=>{closeDetail(false);search.value='';drawSearch();processPanel.focus();})
  ]);
  view.append(toolbar,matches,lists,detail,printView);
  target.append(view);
  const normalize = text => text.toLocaleLowerCase('pt-BR').normalize('NFD').replace(/\p{Diacritic}/gu,'');
  const axisIcons=['musica','producao','estrutura','pessoas','missao','culto'];
  let selected;
  const axisButtons=eixos.map((eixo,index)=>{
    const node=button('',()=>selectAxis(eixo));
    node.className='gn-org-node';
    node.setAttribute('aria-pressed','false');
    node.append(icon(axisIcons[index]||'estrutura'),el('strong',{text:eixo.nome}),
      el('small',{text:eixo.componentes.length+' componentes'}));
    return node;
  });
  axes.append(...axisButtons);

  function selectAxis(eixo){
    selected=selected===eixo?null:eixo;
    axisButtons.forEach((node,index)=>{
      node.setAttribute('aria-pressed',String(eixos[index]===selected));
      node.classList.toggle('gn-org-dim',Boolean(selected&&eixos[index]!==selected));
    });
    axisDetail.replaceChildren();
    if(!selected)return;
    const items=selected.componentes.map(item=>{
      const node=button('',()=>showComponent(eixo,item));
      node.className='gn-org-node gn-org-ministry';
      node.append(icon('geral'),el('strong',{text:item.nome}));
      return node;
    });
    axisDetail.append(el('h2',{text:eixo.nome}),el('h3',{text:'Pastor responsável'}),leaderList(eixo),
      connector(),el('div',{class:'gn-org-ministries'},items));
  }

  function printMap(){
    document.body.classList.add('gn-print-organogram');
    const restore=()=>document.body.classList.remove('gn-print-organogram');
    window.addEventListener('afterprint',restore,{once:true});
    try{window.print();}
    catch(error){window.removeEventListener('afterprint',restore);restore();throw error;}
  }

  function leaderList(eixo){
    if(!eixo.liderancas.length)return el('p',{class:'muted',text:'Nenhuma liderança de eixo registrada para consulta.'});
    return el('ul',{class:'gn-map-leaders'},eixo.liderancas.map(lider =>
      el('li',{text:lider.nome+' · '+(lider.global?'Liderança United':'Liderança de eixo do campus')})));
  }

  function openDetail(node){
    detail.replaceChildren(button('Voltar ao mapa',closeDetail),node);
    search.hidden=true;
    lists.hidden=true;
    matches.hidden=true;
    detail.focus();
    detail.scrollIntoView({block:'start'});
  }

  function closeDetail(focus=true){
    detail.replaceChildren();
    search.hidden=false;
    if(focus)search.focus();
    drawSearch();
  }

  function showComponent(eixo,item){
    const destination=componentPages.get(item.codigo);
    const related=processos.filter(processo=>processo.eixo_id===eixo.eixo_id);
    openDetail(panel(item.nome,[
      el('p',{class:'muted',text:eixo.nome+' · '+campus}),
      item.tipo?el('p',{text:'Natureza · '+item.tipo.replaceAll('_',' ')}):null,
      item.idade_minima_servico==null?null:el('p',{text:'Idade mínima para servir · '+item.idade_minima_servico+' anos'}),
      el('h3',{text:'Pastor responsável'}),leaderList(eixo),
      el('h3',{text:'Liderança ministerial'}),
      item.liderancas?.length?el('ul',{},item.liderancas.map(lider=>el('li',{text:liderNome(lider)}))):
        el('p',{class:'muted',text:'Nenhuma liderança ministerial disponível para consulta.'}),
      el('h3',{text:'Estrutura interna'}),
      item.estrutura?.length?el('ul',{},item.estrutura.map(registro=>el('li',{text:registro.nome}))):
        el('p',{class:'muted',text:'Nenhuma estrutura interna disponível para consulta.'}),
      el('h3',{text:'Documentos e processos'}),
      related.length?null:el('p',{class:'muted',text:'Nenhum processo disponível para este eixo.'}),
      ...related.map(processo=>button(processo.nome,()=>showProcess(processo))),
      destination&&canOpen(destination[0])?button(destination[1],()=>go(destination[0])):null
    ]));
  }

  function flow(content, expanded=false){
    return el('div',{class:'gn-process-flow'},[
      el('p',{text:content.descricao}),
      ...content.caminhos.map((path,index)=>el('details',{
        class:'gn-process-path',open:expanded||index===0?'':null
      },[
        el('summary',{text:path.nome}),
        el('ol',{},path.etapas.map(step=>el('li',{text:step})))
      ])),
      el('h3',{text:'Orientações transversais'}),
      el('ul',{},content.orientacoes.map(note=>el('li',{text:note})))
    ]);
  }

  function printProcess(article){
    const paths=[...article.querySelectorAll('details')].filter(item=>!item.open);
    paths.forEach(item=>{item.open=true;});
    article.classList.add('gn-print-target');
    document.body.classList.add('gn-print-process');
    function restore(){
      document.body.classList.remove('gn-print-process');
      article.classList.remove('gn-print-target');
      paths.forEach(item=>{item.open=false;});
    }
    window.addEventListener('afterprint',restore,{once:true});
    try{
      window.print();
    }catch(error){
      window.removeEventListener('afterprint',restore);
      restore();
      throw error;
    }
  }

  function showProcess(record){
    const status=record.estado==='referencia'?'Referência em homologação':'Publicado';
    const article=panel(record.nome,[
      el('p',{class:'muted',text:campus+' · Versão '+record.versao+' · '+status+
        (record.publicado_em?' · '+new Date(record.publicado_em).toLocaleDateString('pt-BR'):'')}),
      record.revisao_pendente?el('p',{class:'gn-notice',text:'Este procedimento tem atualização pendente.'}):null,
      flow(record.conteudo),
      el('div',{class:'gn-map-controls'},[
        button('Imprimir ou salvar em PDF',()=>printProcess(article)),
        edicao_united?button('Abrir editor',async()=>{
          try {
            const draft=await rpc('edicao_processo_institucional',{alvo:record.processo_id});
            if(isCurrent()&&article.isConnected)showEditor(record,draft||record);
          } catch(error) { if(isCurrent())notify(error.message); }
        }):null
      ])
    ]);
    openDetail(article);
  }

  function showEditor(record, source){
    const content=structuredClone(source.conteudo);
    const editor=el('div');
    let edited=false;
    function redraw(structural=false){
      if(structural)edited=true;
      const fields=el('div',{class:'gn-map-editor'});
      const input=(label,value,change)=>{
        const control=el('textarea',{'aria-label':label,rows:2});
        control.value=value;
        control.oninput=()=>change(control.value);
        return el('label',{},[el('span',{text:label}),control]);
      };
      fields.append(input('Descrição do processo',content.descricao,value=>{content.descricao=value;}));
      content.caminhos.forEach((path,index)=>{
        const group=el('fieldset',{},[el('legend',{text:'Caminho '+(index+1)}),
          input('Nome do caminho',path.nome,value=>{path.nome=value;})]);
        path.etapas.forEach((step,position)=>{
          group.append(el('div',{class:'gn-map-step-edit'},[
            input('Etapa '+(position+1),step,value=>{path.etapas[position]=value;}),
            el('div',{class:'gn-map-controls'},[
              position>0?button('Subir etapa '+(position+1),()=>{
                [path.etapas[position-1],path.etapas[position]]=[path.etapas[position],path.etapas[position-1]];
                redraw(true);
              }):null,
              path.etapas.length>1?button('Remover etapa '+(position+1),()=>{path.etapas.splice(position,1);redraw(true);}):null
            ])
          ]));
        });
        group.append(el('div',{class:'gn-map-controls'},[
          path.etapas.length<40?button('Adicionar etapa',()=>{path.etapas.push('');redraw(true);}):null,
          content.caminhos.length>1?button('Remover caminho '+(index+1),()=>{content.caminhos.splice(index,1);redraw(true);}):null
        ]));
        fields.append(group);
      });
      fields.append(input('Orientações transversais, uma por linha',content.orientacoes.join('\n'),
        value=>{content.orientacoes=value.split('\n').filter(line=>line.trim());}));
      const preview=el('div');
      fields.addEventListener('input',()=>{edited=true;});
      function edit(action){
        if(action!=='salvar'&&edited){notify('Salve suas alterações antes de prosseguir.');return;}
        editor.inert=true;
        rpc('salvar_processo_institucional',{
          op:crypto.randomUUID(),alvo:record.processo_id,versao_base:source.versao,edicao_base:source.edicao,
          conteudo_novo:action==='salvar'?content:null,acao:action
        }).then(async()=>{
          if(!isCurrent())return;
          if(action==='publicar'){await refresh();return;}
          const draft=await rpc('edicao_processo_institucional',{alvo:record.processo_id});
          if(isCurrent()&&editor.isConnected)showEditor(record,draft);
        }).catch(error=>{if(isCurrent())notify(error.message);})
          .finally(()=>{editor.inert=false;});
      }
      if (content.caminhos.length<12)fields.append(button('Adicionar caminho',()=>{
        content.caminhos.push({nome:'',etapas:['']});redraw(true);
      }));
      editor.replaceChildren(fields,el('div',{class:'gn-map-controls'},[
        button('Visualizar fluxo',()=>preview.replaceChildren(flow(content,true))),
        button('Salvar minuta',()=>edit('salvar')),
        source.estado==='minuta'?button('Encaminhar minuta salva',()=>edit('encaminhar')):null,
        source.estado==='em_aprovacao'?button(source.tem_responsavel?'Publicar versão encaminhada':'Publicar e assumir a manutenção',()=>edit('publicar')):null
      ]),preview);
    }
    redraw();
    openDetail(panel('Editar '+record.nome,[
      el('p',{class:'muted',text:'Versão '+source.versao+' · '+({
        referencia:'Referência em homologação',publicado:'Publicado',minuta:'Minuta',em_aprovacao:'Em aprovação'
      })[source.estado]}),editor
    ]));
  }

  function drawSearch(){
    const term=normalize(search.value.trim());
    lists.hidden=Boolean(term);
    matches.hidden=!term;
    if(!term){matches.replaceChildren();return;}
    const found=[];
    const has=text=>normalize(text).includes(term);
    for(const eixo of eixos){
      if(has(eixo.nome))found.push(button(eixo.nome,()=>openDetail(panel(eixo.nome,[
        leaderList(eixo),...eixo.componentes.map(item=>button(item.nome,()=>showComponent(eixo,item)))
      ]))));
      for(const item of eixo.componentes)if(has(item.nome))found.push(button(item.nome,()=>showComponent(eixo,item)));
      for(const lead of eixo.liderancas)if(has(lead.nome))found.push(button(lead.nome+' · '+eixo.nome,()=>
        openDetail(panel(eixo.nome,[leaderList(eixo)]))));
    }
    for(const record of processos)if(has(record.nome+' '+record.conteudo.descricao))found.push(button(record.nome,()=>showProcess(record)));
    matches.replaceChildren(el('p',{class:'muted',text:found.length
      ? found.length+' '+(found.length===1?'resultado':'resultados') : 'Nenhum resultado disponível.'}),...found);
  }
  search.oninput=drawSearch;
};
