'use strict';
window.renderServicoVoluntario = async function({root,campus,rpc,ui,state,isCurrent,refresh,getPeople}) {
  const {el,button,form,field,sel,panel,table,metrics,dateLabel,stamp,moduleTabs,notify,op}=ui;
  const roles=['Recepção','Porta principal/entrada','Estacionamento','Porta interna do templo','Altar','Galeria','Escada','Recepção Kids'];
  const day=new Date();
  const period=state.period??(state.period={de:new Date(Date.UTC(day.getFullYear(),day.getMonth(),1)).toISOString().slice(0,10),
    ate:new Date(Date.UTC(day.getFullYear(),day.getMonth()+1,0)).toISOString().slice(0,10)});
  const data=await rpc('voluntario_painel',{campus,...period});
  if(!isCurrent())return;

  const selectTab=id=>{state.tab=id;refresh();};
  const active=state.tab||'painel';
  const menu=[['painel','Painel','geral'],['escalas','Escalas','agenda'],['contagem','Contagem do culto','culto']];
  root.append(moduleTabs('Serviço Voluntário',active,menu,selectTab));
  root.append(form([field('De','de','date',period.de,{required:''}),field('Até','ate','date',period.ate,{required:''})],
    'Consultar período',values=>{
      if(values.ate<values.de||Date.parse(values.ate)-Date.parse(values.de)>62*86400000)throw Error('Selecione um período de até 63 dias.');
      state.period={de:values.de,ate:values.ate};
      return refresh();
    }));
  const services=data.servicos;
  const counts=services.filter(s=>s.contagem);
  const heading=s=>s.titulo+' · '+ dateLabel(s.dia);
  const commit=async(name,args)=>{
    await rpc(name,{op:op(),campus,...args});
    if(isCurrent()){await refresh();notify('Registro salvo.');}
  };
  if(active==='painel'){
    root.append(metrics([
      ['Escalas publicadas',services.filter(s=>s.publicado).length],
      ['Cultos com contagem',counts.length],
      ['Participações no período',counts.reduce((sum,s)=>sum+s.contagem.total,0)]
    ]));
    return;
  }
  if(active==='escalas'){
    if(data.gerir){
      const [agenda,people]=await Promise.all([rpc('agenda_consultar',{campus_alvo:campus,...period}),getPeople(campus)]);
      if(!isCurrent())return;
      const occurrences=agenda.ocorrencias.filter(o=>['agenda','igrejas'].includes(o.fonte)&&o.visibilidade==='campus'
        &&['presencial','hibrida'].includes(o.modalidade)&&['planejada','confirmada','realizada'].includes(o.estado));
      const selected=sel('Culto ou evento da Agenda','ocorrencia',[['','Selecione'],...occurrences.map(o=>[o.id,o.titulo+' · '+dateLabel(o.inicio_local)])]);
      const employee=sel('Pessoa vinculada ao campus','pessoa',[['','Selecione'],...people.map(p=>[p.pessoa_id,p.nome])]);
      for(const input of [selected,employee])input.querySelector('select').required=true;
      const choose=el('fieldset',{class:'gn-vol-roles'},[el('legend',{text:'Funções'}),...roles.map((r,i)=>
        el('label',{class:'gn-check'},[el('input',{type:'checkbox',name:'role'+i}),r])
      )]);
      const publish=el('label',{class:'gn-check'},[el('input',{type:'checkbox',name:'publicar'}),'Publicar escala deste culto']);
      const edit=form([selected,employee,choose,publish],'Salvar designação',async values=>{
        const event=occurrences.find(o=>o.id===values.ocorrencia);
        const server=services.find(s=>s.ocorrencia===event.id);
        await commit('voluntario_escalar',{ocorrencia:event.id,dia:event.inicio_local.slice(0,10),
          pessoa:values.pessoa,funcoes:roles.filter((_,i)=>values['role'+i]),versao_esperada:server?.versao??null,publicar:!!values.publicar});
      });
      function showAssignment(){
        const record=services.find(s=>s.ocorrencia===edit.elements.ocorrencia.value);
        const assignment=record?.equipe.find(p=>p.pessoa===edit.elements.pessoa.value);
        roles.forEach((r,i)=>{edit.elements['role'+i].checked=assignment?.funcoes.includes(r)||false;});
        edit.elements.publicar.checked=record?.publicado??false;
        edit.elements.publicar.disabled=record?.publicado??false;
      }
      edit.elements.ocorrencia.addEventListener('change',showAssignment);
      edit.elements.pessoa.addEventListener('change',showAssignment);
      root.append(panel('Designar voluntário',[edit]));
    }
    root.append(...services.map(s=>panel(heading(s),[
      el('p',{class:'gn-status',text:s.publicado?'Publicada':'Rascunho'}),
      table(['Integrante','Funções'],s.equipe.map(p=>[p.nome,p.funcoes.join(', ')]))
    ])));
    if(!services.length)root.append(el('p',{text:'Nenhuma escala neste período.'}));
    return;
  }
  const current=services.filter(s=>s.publicado&&(data.gerir||s.escalado));
  const editable=s=>s.escalado&&Date.parse(s.iniciado_em)<=Date.now();
  const items=current.map(s=>{
    const c=s.contagem;
    const fields=[['Pessoas no templo','templo'],['Visitantes no templo','visitantes'],['Seeds','seeds'],['Rise','rise'],['Legacy','legacy']];
    const records=[
      c?metrics([['Templo',c.templo],['Visitantes no templo',c.visitantes],['Total Kids',c.total_kids],['Público total',c.total]]):
        el('p',{class:'muted',text:'Contagem não lançada.'}),
      editable(s)?form([
        ...fields.map(([label,key])=>field(label,key,'number',c?.[key]??'',{required:'',min:0,max:2147483647,step:1})),
        c?field('Motivo da correção','justificativa','text','',{required:'',maxlength:1000}):null
      ],c?'Registrar correção':'Salvar contagem oficial',values=>{
        const counts=Object.fromEntries(fields.map(([,key])=>[key,Number(values[key])]));
        if(counts.visitantes>counts.templo)throw Error('Visitantes devem estar incluídos no total do templo.');
        return commit('voluntario_contar',{ocorrencia:s.ocorrencia,versao_esperada:c?.versao??null,
          ...counts,justificativa:values.justificativa||null});
      }):null,
      data.gerir&&s.historico.length?el('details',{},[
        el('summary',{text:'Histórico de contagem'}),
        table(['Versão','Responsável','Data','Templo','Visitantes','Seeds','Rise','Legacy','Motivo'],
          s.historico.map(h=>[h.versao,h.autor_nome,stamp(h.registrada_em),h.templo,h.visitantes,h.seeds,h.rise,h.legacy,h.justificativa]))
      ]):null
    ];
    return panel(heading(s),records);
  });
  root.append(...items);
  if(!items.length)root.append(el('p',{text:'Nenhuma escala publicada no período para este acesso.'}));
};
