'use strict';

window.genesisAgenda = function ({target, campuses, campus, el, panel, button, rpc, notify, isCurrent, state}) {
  const visuals={mensal:'Mensal',semanal:'Semanal',diaria:'Diária',lista:'Lista'};
  const states={rascunho:'Rascunho',planejada:'Planejada',confirmada:'Confirmada',realizada:'Realizada',cancelada:'Cancelada'};
  const modes={presencial:'Presencial',online:'Online',hibrida:'Híbrida'};
  const frequencies={unica:'Única',diaria:'Diária',semanal:'Semanal',quinzenal:'Quinzenal',mensal:'Mensal',anual:'Anual',personalizada:'Personalizada (intervalo em dias)'};
  const days=['Seg','Ter','Qua','Qui','Sex','Sáb','Dom'];
  const localDate=()=>{
    const parts=new Intl.DateTimeFormat('en-CA',{timeZone:campus.fuso_iana||'America/Bahia',year:'numeric',month:'2-digit',day:'2-digit'}).formatToParts();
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
    return new Intl.DateTimeFormat('pt-BR',{timeZone:'UTC',...options}).format(new Date(iso.slice(0,10)+'T12:00:00Z'));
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
  const actions=el('div',{class:'gn-agenda-actions'});
  const editor=el('div');
  const fieldDate=el('input',{type:'date','aria-label':'Data da Agenda'});
  const query=el('input',{type:'search','aria-label':'Filtrar atividades',placeholder:'Filtrar por nome ou tipo'});
  shell.append(controls,query,actions,editor,status,display);
  target.append(shell);
  state.view??=matchMedia('(max-width: 620px)').matches?'lista':'mensal';
  state.date??=localDate();
  query.value=state.query||'';
  let request=0, rows=[], hoje;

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
        const values=Object.fromEntries(new FormData(result));
        const key=JSON.stringify(values);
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
      field('Título','titulo','text',{required:'',maxlength:140}),
      select('Tipo','tipo_id',data.tipos.filter(tipo=>tipo.disponivel).map(tipo=>[tipo.id,tipo.nome])),
      field('Início no fuso do campus','inicio','datetime-local',{required:'',value:state.date+'T09:00'}),
      field('Fim no fuso do campus','fim','datetime-local',{required:'',value:state.date+'T10:00'}),
      select('Modalidade','modalidade',Object.entries(modes)),
      select('Situação','estado',Object.entries(states).slice(0,3),'planejada'),
      select('Visibilidade','visibilidade',[['gestao','Gestão do campus'],['campus','Genesianos do campus']]),
      select('Recorrência','frequencia',Object.entries(frequencies)),
      field('Intervalo em dias','intervalo','number',{min:1,max:366,value:1}),
      field('Data final','limite_dia','date'),
      field('Quantidade de ocorrências','limite_quantidade','number',{min:1,max:1000}),
      field('Descrição','descricao','text',{maxlength:1500})
    ];
    const entry=form(fields,'Salvar atividade',(dados,op)=>rpc('agenda_criar_atividade',{op,campus_alvo:campus.campus_id,dados}));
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
  function visibleRows(){
    const key=tx=>tx.toLocaleLowerCase('pt-BR').normalize('NFD').replace(/\p{Diacritic}/gu,'');
    const term=key(query.value.trim());
    return rows.filter(row=>key(row.titulo+' '+row.tipo+' '+row.campus).includes(term));
  }
  function eventTile(row){
    const time=row.inicio_local.slice(11,16)+(row.fim_local?'–'+row.fim_local.slice(11,16):'');
    return el('details',{class:'gn-agenda-event'},[
      el('summary',{},[el('time',{text:time}),el('strong',{text:row.titulo})]),
      el('p',{class:'muted',text:[row.tipo,states[row.estado],modes[row.modalidade],row.campus,
        row.fonte==='igrejas'?'Horário de Igrejas':null].filter(Boolean).join(' · ')}),
      row.descricao?el('p',{text:row.descricao}):null,
      campus.campus_id!=='united'&&row.edicao&&!['realizada','cancelada'].includes(row.estado)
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
    if(state.view==='mensal'||state.view==='semanal'){
      const start=state.view==='mensal'?move(first,-((new Date(first+'T12:00:00Z').getUTCDay()+6)%7)):first;
      const end=state.view==='mensal'?move(last,6-((new Date(last+'T12:00:00Z').getUTCDay()+6)%7)):last;
      const calendar=el('div',{class:'gn-calendar-grid','aria-label':'Calendário '+visuals[state.view]});
      for(const day of days)calendar.append(el('p',{class:'gn-calendar-weekday',text:day}));
      for(let date=start;date<=end;date=move(date,1)){
        calendar.append(el('section',{class:'gn-calendar-day'+(date<first||date>last?' other':'')},[
          el('h2',{text:date.slice(8)}),
          ...(byDay.get(date)||[]).map(row=>eventTile(row))
        ]));
      }
      display.replaceChildren(calendar);
    }else{
      display.replaceChildren(...[...byDay].map(([day, events])=>panel(
        fmt(day,{weekday:'long',day:'numeric',month:'long'}),events.map(row=>eventTile(row))
      )));
    }
  }
  function exportCalendar(){
    const esc=value=>String(value||'').replace(/\\/g,'\\\\').replace(/\r\n|\n|\r/g,'\\n').replace(/,/g,'\\,').replace(/;/g,'\\;');
    const stamp=value=>new Date(value).toISOString().slice(0,19).replace(/[-:]/g,'')+'Z';
    const records=['BEGIN:VCALENDAR','VERSION:2.0','PRODID:-//Genesis Gestao//Agenda//PT','CALSCALE:GREGORIAN'];
    for(const row of visibleRows()){
      if(!['planejada','confirmada','realizada'].includes(row.estado))continue;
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
    const expanded=[...display.querySelectorAll('details:not([open])')];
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
    controls.replaceChildren(el('h2',{text:label}),nav,views);
    actions.replaceChildren();
    status.textContent='Carregando atividades…';
    display.replaceChildren();
    const sites=campus.campus_id==='united'?campuses:[campus];
    try{
      const data=await Promise.all(sites.map(site=>rpc('agenda_consultar',{campus_alvo:site.campus_id,de,ate})));
      if(!isCurrent()||token!==request)return;
      hoje=data.length===1?data[0].hoje:null;
      rows=data.flatMap(result=>result.ocorrencias.map(row=>({...row,campus:result.campus})))
        .sort((a,b)=>a.inicio_local.localeCompare(b.inicio_local));
      if(data.length===1&&data[0].gerir){
        if(data[0].tipos.some(tipo=>tipo.disponivel))actions.append(button('Nova atividade',()=>showActivity(data[0]),false));
        actions.append(button('Tipos de atividade',()=>showTypes(data[0])));
      }
      if(rows.length)actions.append(button('Exportar ICS',exportCalendar),button('Imprimir ou salvar em PDF',print));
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
