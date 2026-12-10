'use strict';
// Worship B5b · ensaios (A10 §§14–15 e 17; Complemento Worship integrado v1.0, deliberação 8; W16–W17).
// O servidor decide quem cadastra, homologa, cancela, justifica e registra presença (ensaio_salvar, ensaio_homologar,
// ensaio_cancelar, ensaio_justificar, ensaio_presenca, ensaios_painel, meus_ensaios). O ensaio homologado entra na Agenda
// como atividade interna, com reserva do local. A ausência no ensaio não altera a escala do culto.
(()=>{
const fmtDia=d=>new Intl.DateTimeFormat('pt-BR-u-ca-gregory-nu-latn',{timeZone:'UTC',weekday:'short',day:'2-digit',month:'2-digit'}).format(new Date(String(d).slice(0,10)+'T12:00:00Z'));
const hora=t=>t?String(t).slice(11,16):'';
const quando=o=>fmtDia(o.dia||o.inicio_local)+' · '+hora(o.inicio_local)+(o.fim_local?'–'+hora(o.fim_local):'');
const ESTADOS={proposto:'Aguardando homologação',homologado:'Homologado',recusado:'Recusado',cancelado:'Cancelado'};
const hojeLocal=()=>new Date(Date.now()-new Date().getTimezoneOffset()*60000).toISOString().slice(0,10);
const lista=v=>Array.isArray(v)?v:[];

// Campos comuns: data, início, término, local e observações. Devolve os valores no formato do servidor.
function camposEnsaio(ui,espacos){
  const {field,sel}=ui;
  return [field('Data','data','date','',{required:'',min:hojeLocal()}),field('Início','inicio','time','',{required:''}),field('Término','fim','time','',{required:''}),
    espacos.length?sel('Local (reserva do espaço)','espaco_id',[['','Sem reserva de espaço'],...espacos.map(s=>[s.id,s.nome])]):null,
    field('Observações (opcional)','observacoes','text','',{maxlength:1000})].filter(Boolean);
}
const horario=v=>{if(!v.data||!v.inicio||!v.fim)throw Error('Informe a data e os horários do ensaio.');return {inicio:v.data+'T'+v.inicio,fim:v.data+'T'+v.fim};};

// Gestão: cadastro (já homologado para a liderança), propostas do Condutor, cancelamento e frequência por data.
window.genesisEnsaios=async function({target,campus,local,ui,service,isCurrent}){
  const {el,button,panel,sel,form,field}=ui;
  const {rpc,notify,op,reload}=service;
  const hoje=hojeLocal();
  const ate=new Date(Date.parse(hoje+'T12:00:00Z')+60*864e5).toISOString().slice(0,10);
  let painel;
  try{painel=await rpc('ensaios_painel',{campus});}
  catch(error){if(isCurrent())target.replaceChildren(el('div',{class:'gn-connect-title'},[el('h1',{text:'Ensaios do Worship'}),el('p',{class:'muted',text:local})]),
    panel('Ensaios do Worship',[el('p',{class:'muted',text:'Os ensaios são geridos pelas lideranças do Worship Vocal e Instrumental, da Dança e do Teatro. Quem está convocado vê os ensaios em Minha escala.'})]));return;}
  const agenda=await rpc('agenda_consultar',{campus_alvo:campus,de:hoje,ate}).catch(()=>null);
  if(!isCurrent())return;
  const raiz=el('div',{class:'gn-equipe gn-escala gn-ensaios'});
  // Teatro V01: ensaios habilitados para Worship Vocal, Instrumental, Dança e Teatro (servidor: ensaio_habilitado).
  const todos=lista(painel.componentes);
  const soWorship=todos.every(c=>String(c.codigo).startsWith('worship_'));
  target.replaceChildren(el('div',{class:'gn-connect-title'},[el('h1',{text:soWorship?'Ensaios do Worship':'Ensaios ministeriais'}),el('p',{class:'muted',text:local})]),raiz);
  const agir=(texto,fn,mensagem,secundario=true)=>button(texto,async()=>{
    try{await fn();if(!isCurrent())return;await reload();notify(mensagem);}catch(error){if(isCurrent())notify(error.message);}
  },secundario);
  const comps=todos.filter(c=>String(c.codigo).startsWith('worship_'));
  if(comps.length){
    const cultos=lista(agenda?.ocorrencias).filter(o=>!['cancelada','realizada'].includes(o.estado)&&!String(o.titulo||'').startsWith('Ensaio · ')&&Date.parse(o.inicio_utc||o.inicio_local)>Date.now());
    const marca=(codigo,nome)=>{const i=el('input',{type:'checkbox',name:'m_'+codigo});i.checked=comps.some(c=>c.codigo===codigo);
      return el('label',{class:'gn-repertorio-caixa'},[i,el('span',{text:nome})]);};
    const f=form([
      el('fieldset',{class:'gn-ensaio-ministerios'},[el('legend',{text:'Ministérios convocados'}),marca('worship_vocal','Worship Vocal'),marca('worship_instrumental','Worship Instrumental'),
        el('p',{class:'muted',text:'Os dois marcados formam um ensaio conjunto: um só evento na Agenda e uma só reserva.'})]),
      sel('Culto vinculado (opcional)','culto',[['','Sem culto vinculado'],...cultos.map(o=>[o.id+'|'+String(o.inicio_local).slice(0,10),quando(o)+' · '+o.titulo])]),
      field('Título (opcional)','titulo','text','',{maxlength:120}),
      ...camposEnsaio(ui,lista(painel.espacos)),
      sel('Recorrência','frequencia',[['unica','Ensaio único'],['semanal','Toda semana, no mesmo dia e horário']]),
      field('Até (recorrência semanal, no máximo 26 semanas)','limite_dia','date','')
    ],'Cadastrar e homologar ensaio',async v=>{
      const componentes=['worship_vocal','worship_instrumental'].filter(c=>v['m_'+c]==='on');
      if(!componentes.length)throw Error('Marque pelo menos um ministério.');
      const [culto,cdia]=(v.culto||'').split('|');
      await rpc('ensaio_salvar',{op:op(),campus,dados:{componentes,...horario(v),culto_ocorrencia:culto||null,culto_dia:cdia||null,titulo:v.titulo||null,
        espaco_id:v.espaco_id||null,observacoes:v.observacoes||null,frequencia:v.frequencia||'unica',limite_dia:v.frequencia==='semanal'?v.limite_dia||null:null}});
      if(!isCurrent())return;await reload();notify('Ensaio homologado. Ele entrou na Agenda como atividade interna e os convocados o veem em Minha escala.');
    });
    raiz.append(panel('Novo ensaio',[f,el('p',{class:'muted',text:'O ensaio é interno: não aparece na agenda pública. Um local ocupado no mesmo horário impede o cadastro.'})]));
  }
  // Dança: convocação nominal entre os integrantes com vínculo ativo (ministerio_equipe); local interno com reserva ou externo.
  for(const m of todos.filter(c=>c.codigo==='danca')){
    const ctx=await rpc('ministerio_equipes_contexto',{campus}).catch(()=>[]);
    const comp=lista(ctx).find(x=>x.nome===m.nome);
    const eq=comp?await rpc('ministerio_equipe',{campus,componente:comp.componente_id}).catch(()=>null):null;
    if(!isCurrent())return;
    const integrantes=lista(eq?.integrantes);
    const espacos=lista(painel.espacos);
    raiz.append(panel('Novo ensaio · '+m.nome,[integrantes.length?form([
      field('Título (opcional)','titulo','text','',{maxlength:120}),
      field('Data','data','date','',{required:'',min:hoje}),field('Início','inicio','time','',{required:''}),field('Término','fim','time','',{required:''}),
      sel('Local','local',[['','Sem local definido'],...espacos.map(s=>[s.id,s.nome+' · reserva do espaço']),['externo','Local externo (informe abaixo)']]),
      field('Endereço externo (se local externo)','local_externo','text','',{maxlength:200}),
      el('fieldset',{class:'gn-ensaio-ministerios'},[el('legend',{text:'Convocados'}),...integrantes.map(i=>el('label',{class:'gn-repertorio-caixa'},[el('input',{type:'checkbox',name:'c_'+i.pessoa_id}),el('span',{text:i.nome})]))]),
      field('Observações (opcional)','observacoes','text','',{maxlength:1000})
    ],'Registrar ensaio e convocar',async v=>{
      const convocados=integrantes.filter(i=>v['c_'+i.pessoa_id]==='on').map(i=>i.pessoa_id);
      if(!convocados.length)throw Error('Selecione os convocados.');
      if(v.local==='externo'&&!String(v.local_externo||'').trim())throw Error('Informe o local externo.');
      await rpc('ensaio_salvar',{op:op(),campus,dados:{componentes:[m.codigo],...horario(v),titulo:v.titulo||null,observacoes:v.observacoes||null,convocados,
        espaco_id:v.local&&v.local!=='externo'?v.local:null,local_externo:v.local==='externo'?String(v.local_externo).trim():null,frequencia:'unica'}});
      if(!isCurrent())return;await reload();notify('Ensaio registrado. Ele entrou na Agenda e os convocados o veem em Minha escala.');
    }):el('p',{class:'muted',text:'Nenhum integrante com vínculo ativo. A liderança vincula em Equipes ministeriais.'})]));
  }
  if(todos.some(c=>c.codigo==='teatro'))raiz.append(panel('Teatro',[el('p',{class:'muted',text:'Ensaios do Teatro, ligados ou não a uma apresentação, são registrados na área do Teatro. Presença e cancelamento também aparecem aqui.'})]));
  const ensaios=lista(painel.ensaios);
  if(!ensaios.length){raiz.append(panel('Ensaios',[el('p',{class:'muted',text:'Nenhum ensaio previsto.'})]));return;}
  raiz.append(panel('Ensaios',[el('div',{class:'gn-equipe-lista'},ensaios.map(e=>{
    const slot=el('div',{class:'gn-equipe-slot'});
    const motivo=(rotulo,acao,mensagem)=>()=>slot.replaceChildren(form([field('Motivo','motivo','text','',{required:'',minlength:3,maxlength:500})],rotulo,async({motivo})=>{
      await acao(motivo);if(!isCurrent())return;await reload();notify(mensagem);}));
    const datas=lista(e.datas).map(d=>el('details',{class:'gn-ensaio-data'},[
      el('summary',{text:fmtDia(d.dia)+' · '+lista(d.pessoas).filter(p=>p.justificativa).length+' justificativa(s) · '+lista(d.pessoas).filter(p=>p.presenca).length+' presença(s) registrada(s)'}),
      el('ul',{class:'gn-ensaio-pessoas'},lista(d.pessoas).map(p=>el('li',{},[
        el('strong',{text:p.nome}),
        p.justificativa?el('p',{class:'muted',text:'Justificativa: '+p.justificativa}):null,
        d.pode_registrar?(()=>{const s=el('select',{'aria-label':'Presença de '+p.nome},[['','Não registrada'],['presente','Presente'],['ausente','Ausente']].map(([v,t])=>el('option',{value:v,text:t})));
          s.value=p.presenca||'';s.addEventListener('change',async()=>{try{await rpc('ensaio_presenca',{op:op(),ensaio:e.ensaio_id,dia:d.dia,pessoa:p.pessoa_id,situacao:s.value||null});
            if(isCurrent())notify('Frequência registrada. A escala do culto não muda.');}catch(error){if(isCurrent())notify(error.message);}});return s;})():
          p.presenca?el('p',{text:p.presenca==='presente'?'Presente':'Ausente'}):null]))),
      d.pode_registrar?null:el('p',{class:'muted',text:'A presença é registrada a partir do dia do ensaio.'})]));
    return el('div',{class:'gn-equipe-item','data-estado':e.estado},[
      el('div',{class:'gn-connect-grow'},[
        el('strong',{text:e.titulo}),
        el('p',{class:'gn-escala-estado','data-estado':e.estado==='homologado'?'publicada':e.estado==='proposto'?'pendente':'recusada',text:ESTADOS[e.estado]||e.estado}),
        el('p',{text:quando(e)+(e.frequencia==='semanal'?' · toda semana até '+fmtDia(e.limite_dia):'')}),
        el('p',{class:'muted',text:[lista(e.ministerios).join(' + '),e.local?(e.local_externo?'Local externo: ':'Local: ')+e.local:'Sem reserva de espaço',e.culto?'Culto: '+e.culto.titulo+' · '+fmtDia(e.culto.dia):null,e.apresentacao?'Apresentação: '+e.apresentacao.titulo:null].filter(Boolean).join(' · ')}),
        e.observacoes?el('p',{class:'muted',text:e.observacoes}):null,
        el('p',{class:'muted',text:'Proposto por '+(e.proposto_por||'—')+(e.homologado_por?' · homologado por '+e.homologado_por:'')+(e.estado==='homologado'?' · '+e.convocados+' convocado(s)':'')}),
        e.motivo?el('p',{class:'muted',text:'Motivo: '+e.motivo}):null,
        ...datas]),
      el('div',{class:'gn-actions'},[
        e.pode_homologar?agir('Homologar ensaio',()=>rpc('ensaio_homologar',{op:op(),ensaio:e.ensaio_id,aprovar:true,motivo:null}),'Ensaio homologado e incluído na Agenda.',false):null,
        e.pode_homologar?button('Recusar proposta',motivo('Confirmar recusa',m=>rpc('ensaio_homologar',{op:op(),ensaio:e.ensaio_id,aprovar:false,motivo:m}),'Proposta recusada. O Condutor vê o motivo.')):null,
        e.pode_cancelar?button('Cancelar ensaio',motivo('Confirmar cancelamento',m=>rpc('ensaio_cancelar',{op:op(),ensaio:e.ensaio_id,motivo:m}),'Ensaio cancelado. A Agenda e o espaço foram liberados.')):null
      ].filter(Boolean)),slot]);
  }))]));
};

// Minha escala: ensaios convocados (com justificativa antecipada) e propostas do Condutor.
window.genesisMeusEnsaios=async function({target,ui,service,isCurrent,abrirRepertorio}){
  const {el,button,panel,form,field}=ui;
  const {rpc,notify,op,reload}=service;
  let itens,apres;
  [itens,apres]=await Promise.all([rpc('meus_ensaios',{}).then(lista).catch(()=>[]),rpc('minhas_apresentacoes',{}).then(lista).catch(()=>[])]);
  if(!isCurrent())return;
  if(!itens.length&&!apres.length){target.replaceChildren();return;}
  // Teatro V01: apresentações em que a pessoa está no elenco (somente consulta).
  const painelApres=apres.length?panel('Minhas apresentações',[el('div',{class:'gn-equipe-lista'},apres.map(a=>el('div',{class:'gn-equipe-item','data-apresentacao':'1'},[
    el('div',{class:'gn-connect-grow'},[el('strong',{text:a.titulo}),el('p',{class:'muted',text:quando({dia:a.inicio_local,inicio_local:a.inicio_local,fim_local:a.fim_local})+' · '+a.campus}),
      el('p',{text:[a.ministerio,a.vinculo?'Em: '+a.vinculo:null].filter(Boolean).join(' · ')}),a.observacoes?el('p',{class:'muted',text:a.observacoes}):null])]))),
    el('p',{class:'muted',text:'Apresentação pontual: não é escala recorrente.'})]):null;
  if(!itens.length){target.replaceChildren(el('div',{class:'gn-equipe gn-escala'},[painelApres]));return;}
  target.replaceChildren(el('div',{class:'gn-equipe gn-escala'},[painelApres,panel('Meus ensaios',[el('div',{class:'gn-equipe-lista'},itens.map(x=>{
    const slot=el('div',{class:'gn-equipe-slot'});
    return el('div',{class:'gn-equipe-item','data-ensaio':x.proposta?'proposta':'convocado'},[
      el('div',{class:'gn-connect-grow'},[el('strong',{text:x.titulo}),
        el('p',{class:'muted',text:quando(x)+' · '+x.campus}),
        el('p',{text:[lista(x.ministerios).join(' + '),x.local?'Local: '+x.local:null,x.apresentacao?'Apresentação: '+x.apresentacao:null].filter(Boolean).join(' · ')}),
        x.observacoes?el('p',{class:'muted',text:x.observacoes}):null,
        x.proposta?el('p',{class:'gn-escala-estado','data-estado':x.estado==='proposto'?'pendente':'recusada',text:(ESTADOS[x.estado]||x.estado)+(x.motivo?' · '+x.motivo:'')}):null,
        x.justificativa?el('p',{class:'gn-escala-estado','data-estado':'pendente',text:'Ausência justificada: '+x.justificativa}):null]),
      el('div',{class:'gn-actions'},[
        !x.proposta&&x.pode_justificar?button(x.justificativa?'Alterar justificativa':'Justificar ausência',()=>slot.replaceChildren(form(
          [field('Justificativa','texto','text',x.justificativa||'',{required:'',minlength:3,maxlength:500})],'Enviar justificativa',async({texto})=>{
            await rpc('ensaio_justificar',{op:op(),ensaio:x.ensaio_id,dia:x.dia,texto});if(!isCurrent())return;await reload();
            notify('Justificativa enviada à liderança. Sua escala no culto não muda.');}))):null,
        !x.proposta&&x.pode_justificar&&x.justificativa?button('Retirar justificativa',async()=>{try{await rpc('ensaio_justificar',{op:op(),ensaio:x.ensaio_id,dia:x.dia,texto:null});
          if(!isCurrent())return;await reload();notify('Justificativa retirada.');}catch(error){if(isCurrent())notify(error.message);}}):null,
        x.proposta&&x.pode_cancelar?button('Cancelar proposta',()=>slot.replaceChildren(form([field('Motivo','motivo','text','',{required:'',minlength:3,maxlength:500})],
          'Confirmar cancelamento',async({motivo})=>{await rpc('ensaio_cancelar',{op:op(),ensaio:x.ensaio_id,motivo});if(!isCurrent())return;await reload();notify('Proposta cancelada.');}))):null,
        x.culto&&x.culto.id&&abrirRepertorio?button('Repertório',()=>abrirRepertorio(x.campus_id,x.culto.id,x.culto.dia)):null
      ].filter(Boolean)),slot]);
  })),el('p',{class:'muted',text:'A ausência no ensaio não retira você da escala do culto.'})])]));
};

// Condutor do Culto: proposta de ensaio do próprio culto, sujeita à homologação da liderança do Worship Vocal.
window.genesisProporEnsaio=async function({target,d,ui,service,isCurrent}){
  const {el,form,field}=ui;
  const {rpc,notify,op,reload}=service;
  const hoje=hojeLocal();
  const esp=await rpc('agenda_espacos',{campus_alvo:d.campus_id,de:hoje,ate:hoje}).catch(()=>null);
  if(!isCurrent())return;
  const conjunto=el('input',{type:'checkbox',name:'conjunto'});
  target.replaceChildren(el('div',{class:'gn-equipe'},[form([el('label',{class:'gn-repertorio-caixa'},[conjunto,el('span',{text:'Ensaio conjunto com o Worship Instrumental'})]),
    ...camposEnsaio(ui,lista(esp?.espacos).filter(s=>s.ativo!==false))],'Enviar proposta de ensaio',async v=>{
    await rpc('ensaio_salvar',{op:op(),campus:d.campus_id,dados:{componentes:v.conjunto==='on'?['worship_vocal','worship_instrumental']:['worship_vocal'],...horario(v),
      culto_ocorrencia:d.ocorrencia_id,culto_dia:d.dia,espaco_id:v.espaco_id||null,observacoes:v.observacoes||null,frequencia:'unica'}});
    if(!isCurrent())return;await reload();notify('Proposta enviada. O ensaio entra na Agenda depois da homologação da liderança do Worship Vocal.');
  }),el('p',{class:'muted',text:'O ensaio precisa acontecer antes do culto.'})]));
};
})();
