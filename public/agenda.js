'use strict';

window.genesisAgenda = function ({target, campuses, campus, el, panel, button, rpc, notify, isCurrent, state, personalOnly=false}) {
  const visuals={mensal:'Mês',semanal:'Semana',diaria:'Dia',lista:'Lista'};
  const states={rascunho:'Rascunho',planejada:'Planejada',confirmada:'Confirmada',realizada:'Realizada',cancelada:'Cancelada'};
  const modes={presencial:'Presencial',online:'Online',hibrida:'Híbrida'};
  const frequencies={unica:'Única',diaria:'Diária',semanal:'Semanal',quinzenal:'Quinzenal',mensal:'Mensal',anual:'Anual',personalizada:'Personalizada (intervalo em dias)'};
  const days=['Seg','Ter','Qua','Qui','Sex','Sáb','Dom'];
  const localDate=()=>{
    const parts=new Intl.DateTimeFormat('en-CA-u-ca-gregory-nu-latn',{timeZone:campus.fuso_iana||'America/Bahia',year:'numeric',month:'2-digit',day:'2-digit'}).formatToParts();
    const get=(type)=>parts.find(part=>part.type===type).value;
    return get('year')+'-'+get('month')+'-'+get('day');
  };
  function move(iso, days){
    const date=new Date(iso+'T12:00:00Z');
    date.setUTCDate(date.getUTCDate()+days);
    return date.toISOString().slice(0,10);
  }
  function month(iso, shift=0){
    const date=new Date(iso.slice(0,7)+'-01T12:00:00Z');
    date.setUTCMonth(date.getUTCMonth()+shift);
    return date.toISOString().slice(0,10);
  }
  function fmt(iso, options){
    return new Intl.DateTimeFormat('pt-BR-u-ca-gregory-nu-latn',{timeZone:'UTC',...options}).format(new Date(iso.slice(0,10)+'T12:00:00Z'));
  }
  function period(){
    const {date,view}=state;
    if(view==='diaria')return [date,date];
    if(view==='semanal'){
      const weekday=(new Date(date+'T12:00:00Z').getUTCDay()+6)%7;
      const first=move(date,-weekday);
      return [first,move(first,6)];
    }
    return [month(date),move(month(date,1),-1)];
  }
  function shift(delta){
    state.date=state.view==='diaria'?move(state.date,delta):
      state.view==='semanal'?move(state.date,delta*7):month(state.date,delta);
    void load();
  }
  const shell=el('div',{class:'gn-agenda'});
  const controls=el('div',{class:'gn-agenda-controls'});
  const status=el('p',{role:'status',class:'muted'});
  const display=el('div',{class:'gn-agenda-display'});
  const dayDetails=el('section',{class:'gn-panel gn-agenda-day-details'});
  const calendarPanel=el('section',{class:'gn-panel gn-agenda-calendar'},[controls,display,status]);
  const actions=el('div',{class:'gn-agenda-actions gn-agenda-tools'});
  // CO-0007 V04: ferramentas com ícones vetoriais padronizados e rótulos claros (mesmas ações e permissões).
  const toolIcons={
    espacos:'M3 21h18M6 21V4l12-2v19M14 12h.01',
    tipos:'M3 7h11l4 5-4 5H3zM7 12h.01',
    modelos:'M5 3h14v18H5zM9 7h6M9 11h6M9 15h4',
    exportar:'M12 3v12m-5-5 5 5 5-5M5 21h14',
    imprimir:'M7 8V3h10v5M7 17H4V9h16v8h-3M7 14h10v7H7z'
  };
  const tool=(label,kind,action)=>{
    const node=button(label,action);
    node.classList.add('gn-agenda-tool');
    const svg=document.createElementNS('http://www.w3.org/2000/svg','svg');
    svg.setAttribute('viewBox','0 0 24 24');svg.setAttribute('aria-hidden','true');
    const path=document.createElementNS('http://www.w3.org/2000/svg','path');
    path.setAttribute('d',toolIcons[kind]);svg.append(path);node.prepend(svg);
    return node;
  };
  const editor=el('div');
  const printList=el('div',{class:'gn-agenda-print'});
  const fieldDate=el('input',{type:'date','aria-label':'Data da Agenda'});
  const query=el('input',{type:'search','aria-label':'Buscar atividades',placeholder:'Buscar atividades'});
  const shortcuts=el('div',{class:'gn-a14-toolbar'},[query,actions]);
  const create=el('div',{class:'gn-agenda-actions gn-agenda-create'});
  shell.append(create,shortcuts,editor,el('div',{class:'gn-agenda-layout'},[calendarPanel,dayDetails]),printList);
  target.append(shell);
  state.view??='mensal';
  state.date??=localDate();
  query.value=state.query||'';
  let request=0, rows=[], hoje, espacos, modelos=[], compromissos=new Set();

  function select(label,name,choices,value){
    const control=el('select',{name},choices.map(([id,text])=>el('option',{value:id,text})));
    if(value!=null)control.value=value;
    return el('label',{class:'gn-field'},[el('span',{text:label}),control]);
  }
  function field(label,name,type,attrs={}){
    return el('label',{class:'gn-field'},[el('span',{text:label}),el('input',{name,type,...attrs})]);
  }
  function form(fields,text,submit){
    const save=el('button',{class:'small',type:'submit',text});
    const result=el('form',{class:'gn-form'},[...fields,save]);
    let retryPayload,retryId;
    result.onsubmit=async event=>{
      event.preventDefault();
      if(save.disabled)return;
      save.disabled=true;
      try{
        const data=new FormData(result);
        const values=Object.fromEntries(data);
        const key=JSON.stringify([...data]);
        if(key!==retryPayload){retryPayload=key;retryId=crypto.randomUUID();}
        await submit(values,retryId);
        if(isCurrent()){editor.replaceChildren();await load();notify('Alteração salva na Agenda.');}
      }catch(error){if(isCurrent())notify(error.message);}
      finally{save.disabled=false;}
    };
    return result;
  }
  function showActivity(data){
    const fields=[
      modelos.some(m=>m.ativo)?select('Usar modelo de celebração','modelo',[['','Escolher modelo'],
        ...modelos.filter(m=>m.ativo).map(m=>[m.id,m.nome])]):null,
      field('Título','titulo','text',{required:'',maxlength:140}),
      select('Tipo','tipo_id',data.tipos.filter(tipo=>tipo.disponivel).map(tipo=>[tipo.id,tipo.nome])),
      field('Início no fuso do campus','inicio','datetime-local',{required:'',value:state.date+'T09:00'}),
      field('Fim no fuso do campus','fim','datetime-local',{required:'',value:state.date+'T10:00'}),
      select('Modalidade','modalidade',Object.entries(modes)),
      select('Situação','estado',Object.entries(states).slice(0,3),'planejada'),
      select('Quem poderá visualizar?','visibilidade',data.visibilidades||[['gestao','Somente gestão do campus'],['campus','Todos os genesianos do campus']],'gestao'),
      select('Recorrência','frequencia',Object.entries(frequencies)),
      field('Intervalo em dias','intervalo','number',{min:1,max:366,value:1}),
      field('Data final','limite_dia','date'),
      field('Quantidade de ocorrências','limite_quantidade','number',{min:1,max:1000}),
      field('Descrição','descricao','text',{maxlength:1500})
    ];
    const entry=form(fields,'Salvar atividade',({modelo,...dados},op)=>rpc('agenda_criar_atividade',{op,campus_alvo:campus.campus_id,dados}));
    function preencher(){
      const modelo=modelos.find(m=>m.id===entry.elements.modelo?.value);
      const inicio=entry.elements.inicio.value;
      if(!modelo||!inicio)return;
      entry.elements.titulo.value=modelo.nome;
      const celebracao=data.tipos.find(t=>t.celebracao&&t.disponivel);
      if(celebracao)entry.elements.tipo_id.value=celebracao.id;
      const fim=new Date(Date.parse(inicio+'Z')+modelo.duracao*60000);
      entry.elements.fim.value=fim.toISOString().slice(0,16);
    }
    if(entry.elements.modelo)entry.elements.modelo.onchange=preencher;
    const privacy=el('p',{class:'muted',text:'Quando confirmada, uma atividade pública aparece na Agenda pública com seu título, descrição e horário.',hidden:''});
    const visibility=entry.elements.visibilidade;
    visibility.parentElement.after(privacy);
    const describeVisibility=()=>{privacy.hidden=visibility.value!=='publica';};
    visibility.addEventListener('change',describeVisibility);
    describeVisibility();
    const frequency=entry.elements.frequencia;
    const setRecurringFields=()=>{
      entry.elements.intervalo.parentElement.hidden=frequency.value!=='personalizada';
      const until=entry.elements.limite_dia, count=entry.elements.limite_quantidade;
      until.parentElement.hidden=count.parentElement.hidden=frequency.value==='unica';
      if(frequency.value==='unica'){until.value='';count.value='';}
      until.disabled=Boolean(count.value);
      count.disabled=Boolean(until.value);
    };
    frequency.onchange=setRecurringFields;
    entry.elements.limite_dia.onchange=entry.elements.limite_quantidade.onchange=setRecurringFields;
    setRecurringFields();
    editor.replaceChildren(panel('Nova atividade · '+data.fuso,[entry,button('Fechar formulário',()=>editor.replaceChildren())]));
    editor.querySelector('input').focus();
  }
  function showTypes(data){
    const scope=el('div');
    function edit(record){
      scope.replaceChildren(form([
        field('Nome do tipo','nome','text',{required:'',maxlength:100,value:record?.nome||''}),
        select('Situação','ativo',[['true','Ativo'],['false','Inativo']],String(record?.ativo??true))
      ],'Salvar tipo',(v,op)=>rpc('agenda_salvar_tipo',{
        op,campus_alvo:campus.campus_id,alvo:record?.id||null,nome:v.nome,ativo:v.ativo==='true'
      })));
    }
    editor.replaceChildren(panel('Tipos de atividade',[
      button('Novo tipo',()=>edit(null)),el('ul',{},data.tipos.map(record=>el('li',{},[
        button(record.nome+(record.ativo?'':' · inativo'),()=>edit(record))
      ]))),scope,button('Fechar tipos',()=>editor.replaceChildren())
    ]));
  }
  function review(row,cancelar){
    const info=row.edicao;
    const fields=cancelar?[]:[
      field('Novo início','inicio','datetime-local',{required:'',value:row.inicio_local.slice(0,16)}),
      field('Novo fim','fim','datetime-local',{required:'',value:row.fim_local.slice(0,16)})
    ];
    fields.push(field('Motivo da alteração','motivo','text',{required:'',maxlength:300}));
    editor.replaceChildren(panel(cancelar?'Cancelar somente esta ocorrência':'Reagendar somente esta ocorrência',[
      el('p',{text:row.titulo+' · '+row.inicio_local.replace('T',' ').slice(0,16)}),
      form(fields,cancelar?'Confirmar cancelamento':'Salvar novo horário',(dados,op)=>
        rpc('agenda_revisar_ocorrencia',{op,campus_alvo:campus.campus_id,alvo:info.atividade,data_original:info.data_original,
          versao:info.versao,dados:{...dados,cancelar}})),
      button('Fechar formulário',()=>editor.replaceChildren())
    ]));
    editor.scrollIntoView({block:'nearest'});
    editor.querySelector('input').focus();
  }
  function reservar(row){
    const selection=el('fieldset',{},[el('legend',{text:'Ambientes da ocorrência'})]);
    for(const space of espacos.espacos.filter(e=>e.ativo)){
      const checkbox=el('input',{type:'checkbox',name:'espaco',value:space.id});
      selection.append(el('label',{class:'gn-agenda-checkbox'},[checkbox,space.nome+(space.compartilhavel?' · compartilhável':'')+(space.suspenso?' · suspenso pela Zeladoria agora':'')]));
    }
    const entry=form([selection,
      !row.fim_utc?field('Duração da celebração em minutos','duracao','number',{min:1,max:1440,required:''}):null,
      field('Montagem e preparação (minutos)','montagem','number',{min:0,max:1440,required:'',value:0}),
      field('Desmontagem e liberação (minutos)','desmontagem','number',{min:0,max:1440,required:'',value:0}),
      espacos.excepcao?field('Justificativa de exceção em caso de conflito','justificativa','text',{maxlength:500}):null
    ],'Reservar ambientes',(v,op)=>{
      const spaces=new FormData(entry).getAll('espaco');
      if(!spaces.length)throw Error('Selecione ao menos um ambiente.');
      return rpc('agenda_reservar',{op,campus_alvo:campus.campus_id,ocorrencia:row.id,dia:row.inicio_local.slice(0,10),
        espacos:spaces,montagem:Number(v.montagem),desmontagem:Number(v.desmontagem),
        duracao:v.duracao?Number(v.duracao):null,justificativa:v.justificativa||null});
    });
    editor.replaceChildren(panel('Reservar espaços · '+row.titulo,[entry,button('Fechar formulário',()=>editor.replaceChildren())]));
    editor.scrollIntoView({block:'nearest'});
  }
  function ocupacao(){
    const area=el('div');
    function liberar(row){
      area.replaceChildren(form([field('Motivo da liberação','motivo','text',{required:'',maxlength:300})],
        'Liberar espaço',(v,op)=>rpc('agenda_liberar_reserva',{op,campus_alvo:campus.campus_id,alvo:row.reserva,motivo:v.motivo})));
    }
    editor.replaceChildren(panel('Ocupação dos espaços no período',[
      !espacos.espacos.length?el('p',{text:'Nenhum espaço cadastrado para este campus.'}):null,
      espacos.espacos.length&&!espacos.ocupacao.length?el('p',{text:'Nenhuma ocupação registrada no período.'}):null,
      // A16-14: suspensões da Zeladoria no período. Novas reservas do ambiente são recusadas; as existentes aguardam remanejamento.
      ...(espacos.suspensoes||[]).map(s=>el('p',{role:'status'},[el('strong',{text:'Ambiente suspenso pela Zeladoria · '+s.espaco+' · '+
        String(s.inicio).replace('T',' ').slice(0,16)+(s.fim?' a '+String(s.fim).replace('T',' ').slice(0,16):' sem data de término')})])),
      ...espacos.ocupacao.map(row=>el('div',{class:'gn-agenda-event'},[
        el('p',{text:row.espaco+' · '+row.inicio.replace('T',' ').slice(0,16)+' a '+row.fim.replace('T',' ').slice(0,16)}),
        row.excecao?el('p',{class:'muted',text:'Exceção autorizada · '+row.conflitos+' conflito(s) registrado(s)'}):null,
        row.suspensa?el('p',{},[el('strong',{text:'Remanejamento pendente · ambiente suspenso pela Zeladoria'})]):null,
        row.reserva?button('Liberar reserva',()=>liberar(row)):null
      ])),area,button('Fechar ocupação',()=>editor.replaceChildren())
    ]));
    editor.scrollIntoView({block:'nearest'});
  }
  function editarModelos(){
    const area=el('div');
    function edit(modelo){
      area.replaceChildren(form([
        field('Nome do modelo','nome','text',{required:'',value:modelo?.nome||'',maxlength:120}),
        field('Duração em minutos','duracao','number',{required:'',value:modelo?.duracao||60,min:1,max:1440}),
        select('Situação','ativo',[['true','Ativo'],['false','Inativo']],String(modelo?.ativo??true))
      ],'Salvar modelo',(v,op)=>rpc('agenda_salvar_modelo',{op,campus_alvo:campus.campus_id,
        alvo:modelo?.id||null,nome:v.nome,duracao:Number(v.duracao),ativo:v.ativo==='true'})));
    }
    editor.replaceChildren(panel('Modelos de celebração',[
      button('Novo modelo',()=>edit(null)),
      ...modelos.map(m=>button(m.nome+(m.ativo?'':' · inativo'),()=>edit(m))),area,
      button('Fechar modelos',()=>editor.replaceChildren())
    ]));
  }
  function prepararDivulgacao(row){
    editor.replaceChildren(panel('Divulgação pública',[
      el('p',{text:'Somente o título e a descrição preenchidos aqui serão exibidos, junto com campus e horário. Confira se o texto pode ser divulgado.'}),
      form([
        select('Ação','publicar',[['true','Publicar'],['false','Retirar da agenda pública']]),
        field('Título público','titulo','text',{value:row.titulo,maxlength:140}),
        field('Descrição pública','descricao','text',{maxlength:600})
      ],'Salvar divulgação',(v,op)=>rpc('agenda_divulgar',{op,campus_alvo:campus.campus_id,ocorrencia:row.id,
        dia:row.inicio_local.slice(0,10),titulo:v.titulo,descricao:v.descricao,publicar:v.publicar==='true'})),
      button('Fechar divulgação',()=>editor.replaceChildren())
    ]));
  }
  function especial(row){
    editor.replaceChildren(panel('Celebração especial',[
      el('p',{text:'Esta substituição vale para a ocorrência selecionada e preserva horário, reservas e identificação.'}),
      form([
        field('Nome da celebração especial','nome','text',{required:'',value:row.titulo,maxlength:140}),
        field('Motivo da substituição','motivo','text',{required:'',maxlength:300})
      ],'Confirmar substituição',(v,op)=>rpc('agenda_celebracao_especial',{op,campus_alvo:campus.campus_id,
        ocorrencia:row.id,dia:row.inicio_local.slice(0,10),nome:v.nome,motivo:v.motivo})),
      button('Fechar formulário',()=>editor.replaceChildren())
    ]));
  }
  async function acompanhar(row,seguir){
    try{
      await rpc('agenda_seguir',{campus_alvo:row.campusId,ocorrencia:row.id,dia:row.inicio_local.slice(0,10),seguir});
      if(isCurrent())void load();
    }catch(error){if(isCurrent())notify(error.message);}
  }
  async function necessidades(row){
    try{
      const params={campus_alvo:campus.campus_id,ocorrencia:row.id,dia:row.inicio_local.slice(0,10)};
      const [plano,ciclo]=await Promise.all([
        rpc('escala_planejamento',params),rpc('escala_ciclo_mensal',{campus_alvo:params.campus_alvo})
      ]);
      if(!isCurrent())return;
      const area=el('div');
      function editar(f){
        const previous=plano.necessidades.find(n=>n.funcao_id===f.id);
        area.replaceChildren(form([
          field('Quantidade de vagas','vagas','number',{required:'',value:previous?.vagas??0,min:0,max:1000}),
          field('Observação operacional','observacao','text',{value:previous?.observacao||'',maxlength:500})
        ],'Salvar necessidade',(v,op)=>rpc('escala_salvar_necessidade',{...params,op,funcao:f.id,
          versao_esperada:previous?.versao??0,vagas:Number(v.vagas),observacao:v.observacao})));
      }
      const dia=data=>new Intl.DateTimeFormat('pt-BR-u-ca-gregory-nu-latn',{timeZone:'UTC'}).format(new Date(data+'T12:00:00Z'));
      editor.replaceChildren(panel('Necessidades de serviço · '+row.titulo,[
        el('dl',{},[
          el('dt',{text:'Abertura da autoescala'}),el('dd',{text:dia(ciclo.abertura)}),
          el('dt',{text:'Ajustes pela liderança'}),el('dd',{text:dia(ciclo.ajustes)}),
          el('dt',{text:'Prazo de publicação'}),el('dd',{text:dia(ciclo.publicar_ate)+' · horário local do campus'})
        ]),
        !plano.funcoes.length?el('p',{text:'A United ainda não cadastrou funções no catálogo institucional.'}):null,
        ...plano.funcoes.map(f=>{
          const previous=plano.necessidades.find(n=>n.funcao_id===f.id);
          const label=f.ministerio+' · '+f.nome+(previous?' · '+previous.vagas+' vagas':'');
          return plano.editavel?button(label,()=>editar(f)):el('p',{text:label});
        }),area
      ]));
      editor.scrollIntoView({block:'nearest'});
    }catch(error){if(isCurrent())notify(error.message);}
  }
  function visibleRows(){
    const key=tx=>tx.toLocaleLowerCase('pt-BR').normalize('NFD').replace(/\p{Diacritic}/gu,'');
    const term=key(query.value.trim());
    return rows.filter(row=>(!personalOnly||compromissos.has(row.id))&&key(row.titulo+' '+row.tipo+' '+row.campus).includes(term));
  }
  function eventTile(row){
    const time=row.inicio_local.slice(11,16)+(row.fim_local?'–'+row.fim_local.slice(11,16):'');
    return el('details',{class:'gn-agenda-event'},[
      el('summary',{},[el('time',{text:time}),el('strong',{text:row.titulo})]),
      el('p',{class:'muted',text:[row.tipo,states[row.estado],modes[row.modalidade],row.campus,
        row.fonte==='igrejas'?'Horário de Igrejas':null].filter(Boolean).join(' · ')||'Sem informações adicionais para este culto'}),
      row.descricao?el('p',{text:row.descricao}):null,
      row.publico?el('p',{text:'Público total: '+row.publico.total+' · Visitantes: '+row.publico.visitantes+' · Crianças: '+row.publico.criancas}):null,
      row.fonte==='agenda'&&(compromissos.has(row.id)||['planejada','confirmada'].includes(row.estado))
        &&row.podeAcompanhar?button(compromissos.has(row.id)?'Parar de acompanhar':'Adicionar à Minha Agenda',()=>
          acompanhar(row,!compromissos.has(row.id))):null,
      !personalOnly&&row.edicao&&row.estado==='confirmada'&&row.visibilidade==='campus'&&espacos?.gerir
        ?button('Divulgação pública',()=>prepararDivulgacao(row)):null,
      !personalOnly&&espacos?.gerir&&['agenda','igrejas'].includes(row.fonte)
        ?button('Necessidades de serviço',()=>necessidades(row)):null,
      !personalOnly&&espacos?.gerir&&row.fonte==='igrejas'&&Date.parse(row.inicio_utc)>Date.now()
        ?button('Substituir por celebração especial',()=>especial(row)):null,
      !personalOnly&&espacos?.gerir&&espacos.espacos.some(e=>e.ativo)&&['agenda','igrejas'].includes(row.fonte)&&row.modalidade!=='online'
        && !['realizada','cancelada'].includes(row.estado)&&Date.parse(row.inicio_utc)>Date.now()
          ?button('Reservar espaços',()=>reservar(row)):null,
      !personalOnly&&campus.campus_id!=='united'&&row.edicao&&!['realizada','cancelada'].includes(row.estado)
        && Date.parse(row.inicio_utc)>Date.now()?el('div',{class:'gn-agenda-actions'},[
          button('Reagendar',()=>review(row,false)),button('Cancelar ocorrência',()=>review(row,true))
        ]):null
    ]);
  }
  function show(){
    const result=visibleRows(), [first,last]=period();
    const byDay=new Map();
    for(const row of result){
      const day=row.inicio_local.slice(0,10);
      if(!byDay.has(day))byDay.set(day,[]);
      byDay.get(day).push(row);
    }
    status.textContent=result.length?result.length+' '+(result.length===1?'ocorrência':'ocorrências'):'Nenhuma atividade no período.';
    printList.replaceChildren(...[...byDay].map(([date,events])=>el('section',{},[
      el('h2',{text:fmt(date,{weekday:'long',day:'numeric',month:'long'})}),
      ...events.map(row=>el('article',{},[
        el('strong',{text:row.inicio_local.slice(11,16)+' · '+row.titulo}),
        el('p',{text:[row.tipo,states[row.estado],row.campus,row.descricao].filter(Boolean).join(' · ')})
      ]))
    ])));
    const calendarMode=state.view==='mensal'||state.view==='semanal';
    dayDetails.hidden=!calendarMode;
    calendarPanel.parentElement.classList.toggle('gn-agenda-single',!calendarMode);
    if(calendarMode){
      const start=state.view==='mensal'?move(first,-((new Date(first+'T12:00:00Z').getUTCDay()+6)%7)):first;
      const end=state.view==='mensal'?move(last,6-((new Date(last+'T12:00:00Z').getUTCDay()+6)%7)):last;
      const calendar=el('div',{class:'gn-calendar-grid','aria-label':'Calendário '+visuals[state.view]});
      for(const day of days)calendar.append(el('p',{class:'gn-calendar-weekday',text:day}));
      const types=new Set(result.map(row=>row.tipo));
      const color=type=>{
        const normalized=(type||'').toLocaleLowerCase('pt-BR');
        if(/culto|celebra/.test(normalized))return 'culto';
        if(/reuni/.test(normalized))return 'reuniao';
        if(/ensaio/.test(normalized))return 'ensaio';
        return 'evento';
      };
      const renderDay=()=>{
        for(const cell of calendar.querySelectorAll('[data-date]'))
          cell.setAttribute('aria-pressed',String(cell.dataset.date===state.date));
        const events=byDay.get(state.date)||[];
        const heading=el('h2',{text:fmt(state.date,{day:'numeric',month:'long'})});
        const add=create.querySelector('button');
        dayDetails.replaceChildren(el('div',{class:'gn-agenda-period'},[heading,
          add?el('button',{type:'button',text:'+',onclick:()=>add.click(),'aria-label':'Adicionar atividade neste dia'}):null]),
          // REQ-AGENDA-CELEBRACAO-SEM-NULL: replaceChildren(null) escreve o texto "null" abaixo do último cartão.
          ...events.map(eventTile),...(events.length?[]:[el('p',{class:'muted',text:'Nenhuma atividade para este dia.'})]));
        fieldDate.value=state.date;
      };
      for(let date=start;date<=end;date=move(date,1)){
        const day=date, events=byDay.get(day)||[];
        const cell=el('button',{type:'button','data-date':day,
          class:'gn-calendar-cell'+(day<first||day>last?' other':'')+(day===(hoje||localDate())?' today':''),
          'aria-label':fmt(day,{day:'numeric',month:'long'})+' · '+events.length+' atividades',
          onclick:()=>{
            state.date=day;
            if(day<first||day>last){void load();return;}
            renderDay();
          }},[el('strong',{text:day.slice(8).replace(/^0/,'')}),
          ...events.slice(0,2).map(row=>el('span',{class:'gn-calendar-pill','data-kind':color(row.tipo),text:row.titulo})),
          events.length>2?el('small',{class:'gn-calendar-extra',text:'+'+(events.length-2)}):null,
          el('span',{class:'gn-calendar-dots','aria-hidden':'true'},[...new Set(events.map(row=>color(row.tipo)))].map(kind=>el('i',{'data-kind':kind})))]);
        calendar.append(cell);
      }
      display.replaceChildren(calendar,types.size?el('div',{class:'gn-calendar-legend'},[...types].map(type=>
        el('span',{'data-kind':color(type),text:'● '+type}))):'');
      renderDay();
      return;
    }
    dayDetails.replaceChildren();
    display.replaceChildren(...[...byDay].map(([day, events])=>panel(
      fmt(day,{weekday:'long',day:'numeric',month:'long'}),events.map(eventTile)
    )));
  }
  function exportCalendar(){
    const esc=value=>String(value||'').replace(/\\/g,'\\\\').replace(/\r\n|\n|\r/g,'\\n').replace(/,/g,'\\,').replace(/;/g,'\\;');
    const stamp=value=>new Date(value).toISOString().slice(0,19).replace(/[-:]/g,'')+'Z';
    const records=['BEGIN:VCALENDAR','VERSION:2.0','PRODID:-//Genesis Gestao//Agenda//PT','CALSCALE:GREGORIAN'];
    for(const row of visibleRows()){
      if(!['campus','publica'].includes(row.visibilidade)||!['planejada','confirmada','realizada'].includes(row.estado))continue;
      records.push('BEGIN:VEVENT','UID:'+row.id+'@genesis-gestao.pages.dev','DTSTAMP:'+stamp(new Date()),
        'DTSTART:'+stamp(row.inicio_utc),...(row.fim_utc?['DTEND:'+stamp(row.fim_utc)]:[]),
        'SUMMARY:'+esc(row.titulo),'END:VEVENT');
    }
    const encoder=new TextEncoder();
    const fold=line=>{
      let text='', bytes=0;
      for(const character of line){
        const size=encoder.encode(character).length;
        if(bytes+size>75){text+='\r\n ';bytes=1;}
        text+=character;
        bytes+=size;
      }
      return text;
    };
    const url=URL.createObjectURL(new Blob([[...records,'END:VCALENDAR',''].map(fold).join('\r\n')],{type:'text/calendar;charset=utf-8'}));
    const download=el('a',{href:url,download:'Genesis_Agenda_'+state.date+'.ics'});
    download.click();
    setTimeout(()=>URL.revokeObjectURL(url),1000);
  }
  function print(){
    const expanded=[...shell.querySelectorAll('details:not([open])')];
    const open=()=>{for(const item of expanded)item.open=true;};
    const close=()=>{for(const item of expanded)item.open=false;document.body.classList.remove('gn-print-agenda');};
    document.body.classList.add('gn-print-agenda');
    window.addEventListener('afterprint',close,{once:true});
    open();
    try{window.print();}catch(error){window.removeEventListener('afterprint',close);close();throw error;}
  }
  async function load(){
    const token=++request, [de,ate]=period();
    rows=[];
    espacos=null;
    editor.replaceChildren();
    fieldDate.value=state.date;
    const label=state.view==='mensal'||state.view==='lista'
      ?fmt(de,{month:'long',year:'numeric'}):state.view==='diaria'
      ?fmt(de,{day:'numeric',month:'long',year:'numeric'}):
      fmt(de,{day:'numeric',month:'short'})+' – '+fmt(ate,{day:'numeric',month:'short',year:'numeric'});
    const nav=el('div',{class:'gn-map-controls'},[
      button('Anterior',()=>shift(-1)),button('Hoje',()=>{state.date=hoje||localDate();void load();}),button('Próximo',()=>shift(1)),fieldDate
    ]);
    const views=el('div',{class:'gn-map-controls',role:'group','aria-label':'Visualização da Agenda'},
      Object.entries(visuals).map(([view,name])=>{
        const control=button(name,()=>{state.view=view;void load();});
        control.setAttribute('aria-pressed',String(view===state.view));
        return control;
      }));
    controls.replaceChildren(el('div',{class:'gn-agenda-period'},[el('h2',{text:label}),nav]),views);
    actions.replaceChildren();
    create.replaceChildren();
    status.textContent='Carregando atividades…';
    display.replaceChildren();
    const sites=campus.campus_id==='united'?campuses:[campus];
    try{
      const [data, ocup, modelosLocais, pessoais, publicos]=await Promise.all([
        Promise.all(sites.map(site=>rpc('agenda_consultar',{campus_alvo:site.campus_id,de,ate}))),
        campus.campus_id==='united'?null:rpc('agenda_espacos',{campus_alvo:campus.campus_id,de,ate}),
        campus.campus_id==='united'||personalOnly?[]:rpc('agenda_modelos',{campus_alvo:campus.campus_id}),
        Promise.all(sites.map(site=>rpc('agenda_minha',{campus_alvo:site.campus_id}))),
        Promise.all(sites.map(site=>rpc('agenda_publico_realizado',{campus_alvo:site.campus_id,de,ate})))
      ]);
      if(!isCurrent()||token!==request)return;
      modelos=modelosLocais;
      compromissos=new Set(pessoais.flatMap(item=>item.compromissos.map(x=>x.id)));
      espacos=ocup;
      if(personalOnly){
        const avisos=pessoais.flatMap(item=>item.avisos);
        if(avisos.length)editor.append(panel('Avisos de alterações',avisos.map(aviso=>el('div',{},[
          el('p',{text:(aviso.cancelada?'Uma ocorrência acompanhada foi cancelada.':'Uma ocorrência acompanhada foi reagendada.')
            +' '+new Date(aviso.data).toLocaleString('pt-BR-u-ca-gregory-nu-latn')}),
          button('Marcar como lido',async()=>{
            try{await rpc('agenda_marcar_aviso',{ocorrencia:aviso.id,revisao_alvo:aviso.revisao});if(isCurrent())void load();}
            catch(error){if(isCurrent())notify(error.message);}
          })
        ]))));
      }
      if(espacos&&!personalOnly)actions.append(tool('Ocupação dos espaços','espacos',ocupacao));
      hoje=data.length===1?data[0].hoje:null;
      if(!state.campusDateReady&&hoje){
        state.campusDateReady=true;
        if(state.date===localDate()&&state.date!==hoje){state.date=hoje;void load();return;}
      }
      rows=data.flatMap((result,i)=>result.ocorrencias.map(row=>({...row,campus:result.campus,campusId:sites[i].campus_id,
        publico:publicos[i][row.id],podeAcompanhar:row.fonte==='agenda'&&['campus','publica'].includes(row.visibilidade)})))
        .sort((a,b)=>a.inicio_local.localeCompare(b.inicio_local));
      if(!personalOnly&&data.length===1&&data[0].gerir){
        if(data[0].tipos.some(tipo=>tipo.disponivel))create.append(button('＋ Nova atividade',()=>showActivity(data[0]),false));
        actions.append(tool('Tipos de atividade','tipos',()=>showTypes(data[0])),tool('Modelos de celebração','modelos',editarModelos));
      }
      if(rows.some(row=>['campus','publica'].includes(row.visibilidade)&&['planejada','confirmada','realizada'].includes(row.estado)))
        actions.append(tool('Exportar calendário','exportar',exportCalendar));
      if(visibleRows().length)actions.append(tool('Imprimir ou salvar em PDF','imprimir',print));
      show();
    }catch(error){
      if(isCurrent()&&token===request)status.textContent=error.message;
    }
  }
  fieldDate.onchange=()=>{
    if(fieldDate.value){state.date=fieldDate.value;void load();}
  };
  query.oninput=()=>{state.query=query.value;show();};
  void load();
};
