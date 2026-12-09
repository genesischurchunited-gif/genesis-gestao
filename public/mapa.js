'use strict';

window.exibirMapaInstitucional = function ({target, data, campus, el, panel, button, rpc, go, isCurrent, notify, refresh, canOpen, componentPages, icon, abrirComponente=null}) {
  const {eixos, processos, edicao_united} = data;
  const view = el('div',{class:'gn-map-view'});
  const search = el('input',{type:'search','aria-label':'Buscar no Mapa Institucional',
    placeholder:'Buscar eixo ou ministério'});
  const matches = el('div',{class:'gn-map-results','aria-live':'polite'});
  const axes = el('div',{class:'gn-org-branches',style:'--n:'+eixos.length});
  const axisDetail = el('div',{class:'gn-org-detail'});
  const campusTitle = (print=false)=>el('div',{class:'gn-org-root'},[
    print?el('img',{src:'/identidade/genesis-church.png',alt:'Gênesis Church',width:64,height:64}):null,
    el('strong',{text:campus}),
    el('small',{text:'Estrutura institucional · '+eixos.length+' eixos · '+eixos.reduce((sum,eixo)=>sum+eixo.componentes.length,0)+' componentes'})
  ]);
  // CO-0006: classe explícita (principal/compartilhada); designação sem classe não é rotulada.
  const liderNome = lider=>lider.classe==='principal'?lider.nome+' · Líder principal':lider.classe==='compartilhada'?lider.nome+' · Liderança compartilhada':lider.nome;
  const connector = ()=>el('div',{class:'gn-org-connector','aria-hidden':'true'});
  // A15-21: tipos dos caminhos da Jornada; o servidor valida os mesmos valores.
  const tipoLabel={principal:'Caminho principal',alternativo:'Entrada alternativa',paralelo:'Ramo em paralelo',
    facultativo:'Facultativo · não é obrigatório',complementar:'Referência complementar · em revisão'};
  const componentIndex=new Map(eixos.flatMap(eixo=>eixo.componentes.map(item=>[item.codigo,{eixo,item}])));
  const printView = el('section',{class:'gn-org-print'},[campusTitle(true),connector(),
    el('div',{class:'gn-org-branches',style:'--n:'+eixos.length},eixos.map(eixo=>el('article',{class:'gn-org-print-branch','data-parent':'raiz'},[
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
    node.dataset.parent='raiz';node.dataset.id=eixo.eixo_id;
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
      node.dataset.parent=selected.eixo_id;node.dataset.id=item.codigo;
      node.append(icon('geral'),el('strong',{text:item.nome}));
      return node;
    });
    const ministries=el('div',{class:'gn-org-ministries',style:'--n:'+items.length,'data-parent':selected.eixo_id},items);
    const scroll=el('div',{class:'gn-org-ministries-scroll',role:'region',tabindex:'0',
      'aria-label':'Componentes de '+selected.nome},[el('div',{class:'gn-org-tree',style:'--n:'+items.length},[connector(),ministries])]);
    axisDetail.append(el('h2',{text:selected.nome}),el('h3',{text:'Pastor responsável'}),leaderList(selected),scroll,el('p',{class:'gn-org-scroll-hint',text:'Deslize para ver todos os componentes do eixo.'}));
    requestAnimationFrame(()=>scroll.classList.toggle('gn-org-overflow',scroll.scrollWidth>scroll.clientWidth+1));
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
      el('p',{text:item.idade_minima_servico==null?'Idade mínima para servir · sem idade mínima específica (a liderança avalia)':'Idade mínima para servir · '+item.idade_minima_servico+' anos'}),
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
      destination&&canOpen(destination[0],item)?button(destination[1],()=>abrirComponente?abrirComponente(item):go(destination[0])):null
    ]));
  }

  // CO-0007 V02: percurso gráfico (ícones vetoriais, setas e linhas contínuas). Os ramos ficam numa única linha
  // ou num trilho vertical, nunca em grade quebrada, para que a linha não sugira subordinação entre ramos.
  const svgNS='http://www.w3.org/2000/svg';
  const jIcons={
    coracao:'M12 20s-7-4.4-9-8.6A4.8 4.8 0 0 1 12 7a4.8 4.8 0 0 1 9 4.4C19 15.6 12 20 12 20Z',
    documento:'M5 2h9l5 5v15H5zM14 2v6h5M8 12h8M8 16h8',
    conversa:'M3 3h18v13H9l-6 5zM7 8h10M7 12h7',
    pessoas:'M9 10a3 3 0 1 0 0-6 3 3 0 0 0 0 6ZM3 20c0-3.3 2.7-6 6-6s6 2.7 6 6M16 4a3 3 0 0 1 0 6M18 14c2 .6 3 2.6 3 6',
    calendario:'M3 5h18v16H3zM8 3v4M16 3v4M3 10h18',
    concluido:'m5 12 4 4L19 6',
    agua:'M12 2C9 7 5 11 5 15a7 7 0 0 0 14 0c0-4-4-8-7-13Z',
    cafe:'M4 8h12v5a5 5 0 0 1-5 5H9a5 5 0 0 1-5-5zM16 10h2a2 2 0 0 1 0 4h-2M8 2v3M12 2v3',
    qr:'M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h3v3h-3zM18 18h3v3h-3z',
    livro:'M4 4h6a3 3 0 0 1 2 1 3 3 0 0 1 2-1h6v15h-6a2 2 0 0 0-2 2 2 2 0 0 0-2-2H4zM12 5v16',
    seta:'M12 3v17m-5-5 5 5 5-5',
    ponto:'M12 8a4 4 0 1 0 0 8 4 4 0 0 0 0-8Z'
  };
  const svgIcon=(name,cls)=>{
    const svg=document.createElementNS(svgNS,'svg');
    svg.setAttribute('viewBox','0 0 24 24');svg.setAttribute('aria-hidden','true');svg.setAttribute('class',cls);
    const path=document.createElementNS(svgNS,'path');path.setAttribute('d',jIcons[name]);svg.append(path);
    return svg;
  };
  // Ícone apenas ilustrativo, escolhido pelo texto da etapa; não altera a regra.
  const stepIcon=text=>[[/QR/i,'qr'],[/\bGC\b/,'pessoas'],[/Decis/i,'coracao'],[/Café/i,'cafe'],[/Celebra|agend/i,'calendario'],
    [/Conclus|Confirma/i,'concluido'],[/Batism|Interesse/i,'agua'],[/aulas/i,'livro'],[/Cadastro|Termo|Registro/i,'documento'],
    [/Pastoral|Gabinete|Acompanhamento|Sala/i,'conversa'],[/GC|Participa|Conex/i,'pessoas']].find(([re])=>re.test(text))?.[1]||'ponto';
  const jArrow=()=>el('div',{class:'gn-jarrow','aria-hidden':'true'},[svgIcon('seta','gn-jarrow-icon')]);

  function jornadaFlow(record){
    const content=record.conteudo, caminhos=content.caminhos.map((path,index)=>({path,index}));
    const of=(...tipos)=>caminhos.filter(({path})=>tipos.includes(path.tipo));
    const step=(index,position,sub)=>{
      const text=content.caminhos[index].etapas[position];
      const node=button('',()=>showStep(record,index,position));
      node.className='gn-jstep';
      node.append(el('span',{class:'gn-jsymbol'},[svgIcon(stepIcon(text),'gn-jicon')]),
        el('span',{class:'gn-jtext'},[el('strong',{text}),sub?el('small',{text:sub}):null]));
      return node;
    };
    // Etapas em sequência, com seta. Etapa terminada em "em paralelo" fica ao lado da anterior, sem seta.
    const sequence=(index,limit)=>{
      const groups=[];
      content.caminhos[index].etapas.slice(0,limit).forEach((text,position)=>{
        if(position&&/,\s*em paralelo$/i.test(text))groups[groups.length-1].push(position);else groups.push([position]);
      });
      return groups.flatMap((group,order)=>[order?jArrow():null,
        group.length>1?el('div',{class:'gn-jtogether'},group.map(position=>step(index,position,'Em paralelo'))):step(index,group[0])]);
    };
    const trunk=of('principal','alternativo');
    const lasts=trunk.map(({path})=>path.etapas.at(-1));
    const merge=trunk.length>1&&lasts.every(text=>text===lasts[0])&&trunk.every(({path})=>path.etapas.length>1);
    const n=trunk.length;
    const junction=()=>{
      const svg=document.createElementNS(svgNS,'svg');
      svg.setAttribute('viewBox','0 0 100 30');svg.setAttribute('preserveAspectRatio','none');
      svg.setAttribute('aria-hidden','true');svg.setAttribute('class','gn-jjunction');
      const centers=trunk.map((_,i)=>(2*i+1)*50/n);
      const line=document.createElementNS(svgNS,'path');
      line.setAttribute('d',centers.map(x=>'M'+x+' 0V12').join('')+'M'+centers[0]+' 12H'+centers.at(-1)+'M50 12V29');
      line.setAttribute('vector-effect','non-scaling-stroke');
      svg.append(line);
      return svg;
    };
    const parallel=of('paralelo'), optional=of('facultativo'), extras=of('complementar');
    const branch=({path,index})=>el('section',{class:'gn-jbranch','data-tipo':path.tipo},[
      el('h4',{text:path.nome}),el('small',{class:'gn-jtype',text:tipoLabel[path.tipo]}),...sequence(index)]);
    return el('div',{class:'gn-process-flow gn-jornada-flow'},[
      el('p',{text:content.descricao}),
      trunk.length?el('div',{class:'gn-jtrunk'},[
        el('div',{class:'gn-jcols',style:'--n:'+n},trunk.map(({path,index})=>el('div',{class:'gn-jcol','data-tipo':path.tipo},[
          el('p',{class:'gn-jlabel'},[el('strong',{text:path.nome}),el('small',{text:tipoLabel[path.tipo]})]),
          ...sequence(index,merge?path.etapas.length-1:undefined)]))),
        merge?junction():null,
        merge?step(trunk[0].index,trunk[0].path.etapas.length-1,'Ponto comum dos caminhos acima'):null
      ]):null,
      optional.length||parallel.length?jArrow():null,
      ...optional.map(({path,index})=>el('div',{class:'gn-joptional','data-tipo':'facultativo'},[
        el('p',{class:'gn-jlabel'},[el('strong',{text:path.nome}),el('small',{text:tipoLabel.facultativo})]),...sequence(index)])),
      parallel.length?el('p',{class:'gn-jornada-legenda',text:'Ramos em paralelo · nenhum ramo precisa aguardar outro'}):null,
      parallel.length?el('div',{class:'gn-jstem','aria-hidden':'true'}):null,
      parallel.length?el('div',{class:'gn-jbranches',style:'--n:'+parallel.length},parallel.map(branch)):null,
      extras.length?el('details',{class:'gn-process-path gn-jextras'},[
        el('summary',{text:'Referências complementares da versão anterior ('+extras.length+')'}),...extras.map(branch)]):null,
      el('h3',{text:'Orientações transversais'}),
      el('ul',{},content.orientacoes.map(note=>el('li',{text:note})))
    ]);
  }

  function showStep(record,index,position){
    const content=record.conteudo, path=content.caminhos[index];
    const owners=(path.componentes||[]).map(code=>componentIndex.get(code)).filter(Boolean);
    const next=path.etapas.slice(position+1);
    const eixoIds=new Set(owners.map(({eixo})=>eixo.eixo_id));
    const related=processos.filter(processo=>processo!==record&&eixoIds.has(processo.eixo_id));
    const trunk=['principal','alternativo'].includes(path.tipo);
    openDetail(panel(path.etapas[position],[
      el('p',{class:'muted',text:record.nome+' · '+path.nome+' · Etapa '+(position+1)+' de '+path.etapas.length}),
      record.revisao_pendente?el('p',{class:'gn-notice',text:'Este procedimento tem atualização pendente de revisão pela Gestão United.'}):null,
      el('h3',{text:'Tipo do caminho'}),
      el('p',{text:tipoLabel[path.tipo]||'Não classificado'}),
      el('h3',{text:'Responsáveis'}),
      owners.length?el('div',{},owners.map(({eixo,item})=>el('div',{},[
        el('strong',{text:item.nome}),
        item.liderancas?.length?el('ul',{},item.liderancas.map(lider=>el('li',{text:liderNome(lider)}))):
          el('p',{class:'muted',text:'Nenhuma liderança ministerial disponível para consulta.'}),
        el('small',{class:'muted',text:'Pastor responsável · '+eixo.nome}),leaderList(eixo)
      ]))):el('p',{class:'muted',text:'Este caminho não está associado a um componente institucional.'}),
      el('h3',{text:'Próximas etapas'}),
      next.length?el('ol',{},next.map(step=>el('li',{text:step}))):
        el('p',{text:trunk?'Última etapa deste caminho. Em seguida, os ramos em paralelo.':'Última etapa deste caminho.'}),
      el('h3',{text:'Orientações'}),
      el('ul',{},content.orientacoes.map(note=>el('li',{text:note}))),
      el('h3',{text:'Processos relacionados'}),
      related.length?el('div',{},related.map(processo=>button(processo.nome,()=>showProcess(processo)))):
        el('p',{class:'muted',text:'Nenhum outro processo relacionado disponível.'}),
      el('div',{class:'gn-map-controls'},[button('Voltar ao fluxo',()=>showProcess(record))])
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
        (record.publicado_em?' · '+new Date(record.publicado_em).toLocaleDateString('pt-BR-u-ca-gregory-nu-latn'):'')}),
      el('img',{class:'gn-print-logo',src:'/identidade/genesis-church.png',alt:'Gênesis Church',width:56,height:56}),
      record.revisao_pendente?el('p',{class:'gn-notice',text:'Este procedimento tem atualização pendente.'}):null,
      record.conteudo.caminhos.some(path=>path.tipo)?jornadaFlow(record):flow(record.conteudo),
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
        const tipo=el('select',{'aria-label':'Tipo do caminho '+(index+1)},[el('option',{value:'',text:'Sem tipo'}),
          ...Object.entries(tipoLabel).map(([value,text])=>el('option',{value,text}))]);
        tipo.value=path.tipo||'';
        tipo.onchange=()=>{if(tipo.value)path.tipo=tipo.value;else delete path.tipo;};
        const chosen=new Set(path.componentes||[]);
        const boxes=[...componentIndex.values()].map(({item})=>{
          const box=el('input',{type:'checkbox',value:item.codigo});
          box.checked=chosen.has(item.codigo);
          box.onchange=()=>{
            if(box.checked&&chosen.size>=6){box.checked=false;notify('Selecione no máximo 6 componentes por caminho.');return;}
            if(box.checked)chosen.add(item.codigo);else chosen.delete(item.codigo);
            if(chosen.size)path.componentes=[...chosen];else delete path.componentes;
          };
          return el('label',{class:'gn-map-check'},[box,el('span',{text:item.nome})]);
        });
        group.append(el('label',{},[el('span',{text:'Tipo do caminho'}),tipo]),
          el('details',{},[el('summary',{text:'Componentes responsáveis ('+chosen.size+')'}),...boxes]));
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
