'use strict';
// Teatro V01 (ARQ-TEATRO-INTERCESSAO-PACOTES-V01-20261209; protótipo aprovado DIR-ACEITE-VISUAL-TEATRO-INTERCESSAO-V01-20261209).
// Apresentação pontual, elenco por apresentação, ensaios com reserva ou local externo e agenda. O servidor decide tudo:
// teatro_painel, apresentacao_salvar, apresentacao_cancelar, apresentacao_elenco_definir, ensaio_salvar, ensaio_cancelar,
// ensaios_painel. A tela só reflete o que ele devolve. Sem escala recorrente e sem audição.
(()=>{
const lista=v=>Array.isArray(v)?v:[];
const fmtDia=d=>new Intl.DateTimeFormat('pt-BR-u-ca-gregory-nu-latn',{timeZone:'UTC',weekday:'short',day:'2-digit',month:'2-digit',year:'numeric'}).format(new Date(String(d).slice(0,10)+'T12:00:00Z'));
const hora=t=>t?String(t).slice(11,16):'';
const quando=(ini,fim)=>fmtDia(ini)+' · '+hora(ini)+(fim?'–'+hora(fim):'');
const hojeLocal=()=>new Date(Date.now()-new Date().getTimezoneOffset()*60000).toISOString().slice(0,10);
const ACOES={apresentacao_salvar:'Apresentação registrada ou atualizada',apresentacao_cancelar:'Apresentação cancelada',apresentacao_elenco_definir:'Elenco atualizado',
  ensaio_salvar:'Ensaio registrado e convocação feita',ensaio_cancelar:'Ensaio cancelado',ensaio_presenca:'Presença registrada',ensaio_justificar:'Justificativa de ausência'};
const horario=(v,rotulo)=>{if(!v.data||!v.inicio||!v.fim)throw Error('Informe a data e os horários '+rotulo+'.');
  if(v.fim<=v.inicio)throw Error('O término deve ser depois do início.');return {inicio:v.data+'T'+v.inicio,fim:v.data+'T'+v.fim};};

window.genesisTeatro=async function({target,campus,local,ui,service,isCurrent,state}){
  const {el,button,panel,field,sel,form,moduleTabs,metrics}=ui;
  const {rpc,notify,op,reload}=service;
  const titulo=el('div',{class:'gn-connect-title'},[el('h1',{text:'Teatro'}),el('p',{class:'muted',text:local})]);
  let p;
  try{p=await rpc('teatro_painel',{campus});}
  catch(error){if(isCurrent())target.replaceChildren(titulo,panel('Teatro',[el('p',{class:'muted',text:'O Teatro é gerido pela liderança vigente do ministério neste campus. Quem está no elenco ou convocado vê apresentações e ensaios em Minha escala.'})]));return;}
  const hoje=hojeLocal();
  const ate=new Date(Date.parse(hoje+'T12:00:00Z')+120*864e5).toISOString().slice(0,10);
  const [ep,agenda]=await Promise.all([rpc('ensaios_painel',{campus}).catch(()=>null),rpc('agenda_consultar',{campus_alvo:campus,de:hoje,ate}).catch(()=>null)]);
  if(!isCurrent())return;
  const apresentacoes=lista(p.apresentacoes);
  const previstas=apresentacoes.filter(a=>a.estado==='prevista'&&String(a.inicio_local).slice(0,10)>=hoje);
  const integrantes=lista(p.integrantes);
  const ensaios=lista(ep?.ensaios).filter(e=>lista(e.codigos).includes('teatro'));
  const ativos=ensaios.filter(e=>e.estado==='homologado'&&String(e.limite_dia||e.inicio_local).slice(0,10)>=hoje);
  const espacos=lista(ep?.espacos);
  const tab=['painel','apresentacoes','elenco','ensaios','agenda','historico'].includes(state.tab)?state.tab:'painel';
  const raiz=el('div');
  // As abas ficam dentro de .gn-equipe para herdar o alvo mínimo de 44 px.
  target.replaceChildren(el('div',{class:'gn-equipe gn-escala gn-teatro'},[titulo,moduleTabs('Teatro',tab,[['painel','Painel','inicio'],['apresentacoes','Apresentações','culto'],['elenco','Elenco','pessoas'],
    ['ensaios','Ensaios','musica'],['agenda','Agenda','agenda'],['historico','Histórico','geral']],id=>{state.tab=id;reload();}),raiz]));
  const agir=async(fn,mensagem)=>{await fn();if(!isCurrent())return;await reload();notify(mensagem);};
  const motivo=(slot,rotulo,fn,mensagem)=>()=>slot.replaceChildren(form([field('Motivo','motivo','text','',{required:'',minlength:3,maxlength:500})],rotulo,
    ({motivo})=>agir(()=>fn(motivo),mensagem)));
  const vinculoTexto=a=>a.vinculo?'Vinculada a: '+a.vinculo.titulo:'Atividade própria (ocorrência única interna na Agenda)';

  if(tab==='painel'){
    const prox=previstas[0];
    raiz.append(metrics([['Apresentações previstas',previstas.length],['Elenco da próxima apresentação',prox?lista(prox.elenco).length:0],['Ensaios agendados',ativos.length]]),
      panel('Próxima apresentação',[prox?el('div',{class:'gn-equipe-item'},[el('div',{class:'gn-connect-grow'},[el('strong',{text:prox.titulo}),
        el('p',{text:quando(prox.inicio_local,prox.fim_local)}),el('p',{class:'muted',text:vinculoTexto(prox)})])]):el('p',{class:'muted',text:'Nenhuma apresentação prevista.'}),
        el('div',{class:'gn-actions'},[button('Nova apresentação',()=>{state.tab='apresentacoes';reload();},false)])]),
      panel('Liderança',[lista(p.lideranca).length?el('ul',{class:'gn-equipe-hist'},lista(p.lideranca).map(l=>el('li',{text:(l.classe==='principal'?'Liderança principal: ':'Liderança compartilhada: ')+l.nome}))):
        el('p',{class:'muted',text:'Sem liderança vigente registrada.'}),el('p',{class:'muted',text:'Designação institucional vigente · mesma ficha e campus. Integrantes e funções em Equipes ministeriais.'})]));
    return;
  }

  if(tab==='apresentacoes'){
    const ocorrencias=lista(agenda?.ocorrencias).filter(o=>!['cancelada','realizada'].includes(o.estado)&&!/^(Ensaio|Apresentação) · /.test(String(o.titulo||''))&&Date.parse(o.inicio_utc||o.inicio_local)>Date.now());
    raiz.append(panel('Nova apresentação',[form([
      field('Título','titulo','text','',{required:'',minlength:3,maxlength:120}),
      sel('Vincular atividade existente (quando houver)','vinculo',[['','Sem vínculo · atividade própria'],...ocorrencias.map(o=>[o.id+'|'+String(o.inicio_local).slice(0,10),quando(o.inicio_local,o.fim_local)+' · '+o.titulo])]),
      field('Data (atividade própria)','data','date','',{min:hoje}),field('Início','inicio','time',''),field('Término','fim','time',''),
      field('Observações (opcional)','observacoes','text','',{maxlength:1000})
    ],'Registrar apresentação',async v=>{
      const [oc,dia]=(v.vinculo||'').split('|');
      const dados={titulo:v.titulo,observacoes:v.observacoes||null};
      if(oc)Object.assign(dados,{ocorrencia_id:oc,ocorrencia_dia:dia});else Object.assign(dados,horario(v,'da apresentação'));
      await agir(()=>rpc('apresentacao_salvar',{op:op(),campus,dados}),'Apresentação registrada. Monte o elenco na aba Elenco.');
    }),el('p',{class:'muted',text:'Apresentação pontual: sem escala recorrente. Vinculada a culto ou evento, usa a atividade que já existe na Agenda.'})]));
    raiz.append(panel('Apresentações',[apresentacoes.length?el('div',{class:'gn-equipe-lista'},apresentacoes.map(a=>{
      const slot=el('div',{class:'gn-equipe-slot'});
      const editar=()=>slot.replaceChildren(form([field('Título','titulo','text',a.titulo,{required:'',minlength:3,maxlength:120}),
        ...(a.propria?[field('Data','data','date',String(a.inicio_local).slice(0,10),{required:'',min:hoje}),field('Início','inicio','time',hora(a.inicio_local),{required:''}),field('Término','fim','time',hora(a.fim_local),{required:''})]:[]),
        field('Observações (opcional)','observacoes','text',a.observacoes||'',{maxlength:1000})],'Salvar alterações',v=>agir(()=>rpc('apresentacao_salvar',{op:op(),campus,
        dados:{apresentacao_id:a.apresentacao_id,versao:a.versao,titulo:v.titulo,observacoes:v.observacoes||null,...(a.propria?horario(v,'da apresentação'):{})}}),'Apresentação atualizada.')));
      return el('div',{class:'gn-equipe-item','data-estado':a.estado},[el('div',{class:'gn-connect-grow'},[el('strong',{text:a.titulo}),
        el('p',{class:'gn-escala-estado','data-estado':a.estado==='prevista'?'publicada':'recusada',text:a.estado==='prevista'?'Prevista':'Cancelada'}),
        el('p',{text:quando(a.inicio_local,a.fim_local)}),el('p',{class:'muted',text:vinculoTexto(a)+' · Elenco: '+lista(a.elenco).length}),
        a.observacoes?el('p',{class:'muted',text:a.observacoes}):null,a.motivo?el('p',{class:'muted',text:'Motivo: '+a.motivo}):null]),
        el('div',{class:'gn-actions'},a.estado==='prevista'?[button('Editar',editar),button('Cancelar apresentação',motivo(slot,'Confirmar cancelamento',
          m=>rpc('apresentacao_cancelar',{op:op(),apresentacao:a.apresentacao_id,motivo:m}),'Apresentação cancelada. O histórico foi preservado.'))]:[]),slot]);
    })):el('p',{class:'muted',text:'Nenhuma apresentação registrada.'})]));
    return;
  }

  if(tab==='elenco'){
    if(!previstas.length){raiz.append(panel('Elenco por apresentação',[el('p',{class:'muted',text:'Registre uma apresentação antes de montar o elenco.'})]));return;}
    const atual=previstas.find(a=>a.apresentacao_id===state.apresentacao)||previstas[0];
    const escolha=sel('Apresentação','apresentacao',previstas.map(a=>[a.apresentacao_id,a.titulo+' · '+quando(a.inicio_local,a.fim_local)]),atual.apresentacao_id);
    escolha.querySelector('select').addEventListener('change',e=>{state.apresentacao=e.target.value;reload();});
    const noElenco=new Set(lista(atual.elenco).map(x=>x.pessoa_id));
    const caixas=integrantes.map(i=>{const pend=lista(i.pendencias);const c=el('input',{type:'checkbox',name:'p_'+i.pessoa_id});
      c.checked=noElenco.has(i.pessoa_id);if(pend.length&&!c.checked)c.disabled=true;
      return el('label',{class:'gn-repertorio-caixa','data-elegivel':pend.length?'0':'1'},[c,el('span',{text:i.nome+(pend.length?' · Pendente: '+pend.join(', '):'')})]);});
    raiz.append(panel('Elenco por apresentação',[escolha,
      integrantes.length?form([el('fieldset',{class:'gn-ensaio-ministerios'},[el('legend',{text:'Integrantes do ministério'}),...caixas])],'Salvar elenco',async v=>{
        const pessoas=integrantes.filter(i=>v['p_'+i.pessoa_id]==='on').map(i=>i.pessoa_id);
        await agir(()=>rpc('apresentacao_elenco_definir',{op:op(),apresentacao:atual.apresentacao_id,pessoas,versao:atual.versao}),'Elenco salvo. Quem saiu continua no histórico.');
      }):el('p',{class:'muted',text:'Nenhum integrante com vínculo ativo. A liderança vincula em Equipes ministeriais.'}),
      el('p',{class:'muted',text:'Pessoas elegíveis do ministério; menor exige autorização do responsável e os demais requisitos. Não é escala recorrente.'})]));
    return;
  }

  if(tab==='ensaios'){
    const localSel=sel('Local','local',[['','Sem local definido'],...espacos.map(s=>[s.id,s.nome+' · reserva do espaço']),['externo','Local externo']]);
    const externo=field('Endereço externo','local_externo','text','',{maxlength:200});externo.hidden=true;
    localSel.querySelector('select').addEventListener('change',e=>{externo.hidden=e.target.value!=='externo';});
    const caixas=integrantes.map(i=>el('label',{class:'gn-repertorio-caixa'},[el('input',{type:'checkbox',name:'c_'+i.pessoa_id}),el('span',{text:i.nome})]));
    raiz.append(panel('Novo ensaio',[form([
      sel('Apresentação (opcional)','apresentacao',[['','Sem vínculo'],...previstas.map(a=>[a.apresentacao_id,a.titulo])]),
      field('Título (opcional)','titulo','text','',{maxlength:120}),
      field('Data','data','date','',{required:'',min:hoje}),field('Início','inicio','time','',{required:''}),field('Término','fim','time','',{required:''}),
      localSel,externo,
      el('fieldset',{class:'gn-ensaio-ministerios'},[el('legend',{text:'Convocados'}),...caixas,el('p',{class:'muted',text:'Sem marcação e com apresentação escolhida, o elenco é convocado.'})]),
      field('Observações (opcional)','observacoes','text','',{maxlength:1000})
    ],'Registrar ensaio e convocar',async v=>{
      const convocados=integrantes.filter(i=>v['c_'+i.pessoa_id]==='on').map(i=>i.pessoa_id);
      if(!convocados.length&&!v.apresentacao)throw Error('Selecione os convocados.');
      if(v.local==='externo'&&!String(v.local_externo||'').trim())throw Error('Informe o local externo.');
      const dados={componentes:['teatro'],...horario(v,'do ensaio'),titulo:v.titulo||null,observacoes:v.observacoes||null,apresentacao_id:v.apresentacao||null,
        espaco_id:v.local&&v.local!=='externo'?v.local:null,local_externo:v.local==='externo'?String(v.local_externo).trim():null,frequencia:'unica'};
      if(convocados.length)dados.convocados=convocados;
      await agir(()=>rpc('ensaio_salvar',{op:op(),campus,dados}),'Ensaio registrado. Ele entrou na Agenda e os convocados o veem em Minha escala.');
    }),el('p',{class:'muted',text:'Espaço interno ocupado no mesmo horário impede o registro e a convocação. Local externo não reserva espaço da igreja.'})]));
    raiz.append(panel('Ensaios',[ensaios.length?el('div',{class:'gn-equipe-lista'},ensaios.map(e=>{
      const slot=el('div',{class:'gn-equipe-slot'});
      return el('div',{class:'gn-equipe-item','data-estado':e.estado},[el('div',{class:'gn-connect-grow'},[el('strong',{text:e.titulo}),
        el('p',{class:'gn-escala-estado','data-estado':e.estado==='homologado'?'publicada':'recusada',text:e.estado==='homologado'?'Agendado':'Cancelado'}),
        el('p',{text:quando(e.inicio_local,e.fim_local)}),
        el('p',{class:'muted',text:[e.local?(e.local_externo?'Local externo: ':'Local: ')+e.local:'Sem local definido',e.apresentacao?'Apresentação: '+e.apresentacao.titulo:null,e.convocados+' convocado(s)'].filter(Boolean).join(' · ')}),
        e.motivo?el('p',{class:'muted',text:'Motivo: '+e.motivo}):null]),
        el('div',{class:'gn-actions'},e.pode_cancelar?[button('Cancelar ensaio',motivo(slot,'Confirmar cancelamento',m=>rpc('ensaio_cancelar',{op:op(),ensaio:e.ensaio_id,motivo:m}),'Ensaio cancelado. A Agenda e o espaço foram liberados.'))]:[]),slot]);
    })):el('p',{class:'muted',text:'Nenhum ensaio previsto.'}),el('p',{class:'muted',text:'Presença e justificativas: Ensaios, no menu de Equipes.'})]));
    return;
  }

  if(tab==='agenda'){
    const itens=[...previstas.map(a=>({ini:a.inicio_local,fim:a.fim_local,t:'Apresentação · '+a.titulo,d:(a.vinculo?a.vinculo.titulo:'Atividade própria')+' · elenco: '+lista(a.elenco).length})),
      ...ativos.map(e=>({ini:e.inicio_local,fim:e.fim_local,t:'Ensaio · '+e.titulo,d:(e.local?(e.local_externo?'Local externo: ':'Reserva: ')+e.local:'Sem local')+' · '+e.convocados+' convocado(s)'}))]
      .sort((x,y)=>String(x.ini).localeCompare(String(y.ini)));
    raiz.append(panel('Agenda e reservas',[itens.length?el('ul',{class:'gn-equipe-hist gn-teatro-agenda'},itens.map(i=>el('li',{},[el('strong',{text:quando(i.ini,i.fim)}),el('span',{text:' · '+i.t}),el('p',{class:'muted',text:i.d})]))):
      el('p',{class:'muted',text:'Nada previsto.'}),el('p',{class:'muted',text:'Uma ocorrência na Agenda institucional, a mesma reserva e a agenda dos convocados (Minha escala).'})]));
    return;
  }

  const hist=lista(p.historico);
  raiz.append(panel('Histórico',[hist.length?el('ul',{class:'gn-equipe-hist'},hist.map(h=>el('li',{text:new Date(h.quando).toLocaleString('pt-BR-u-ca-gregory-nu-latn',{dateStyle:'short',timeStyle:'short'})+
    ' · '+(ACOES[h.acao]||h.acao)+(h.registro?' · '+h.registro:'')+(h.ator?' · '+h.ator:'')}))):el('p',{class:'muted',text:'Sem registros.'})]));
};
})();
