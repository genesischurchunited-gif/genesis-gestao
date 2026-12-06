'use strict';
// Worship B2 · escala por ministério (A05 §§13–18, 20, 26, 33, 45–46, 50–57; A10 Complemento Worship integrado v1.0, deliberações 4, 5 e 7;
// W04–W10). O servidor decide quem elabora, publica e lê (escala_culto, escala_designar, escala_publicar, escala_remover,
// escala_responder, minha_escala). A tela só reflete o que ele devolve; pendências aparecem só como rótulos funcionais (A05 §28).
(()=>{
const fmtDia=d=>new Intl.DateTimeFormat('pt-BR-u-ca-gregory-nu-latn',{timeZone:'UTC',weekday:'short',day:'2-digit',month:'2-digit'}).format(new Date(String(d).slice(0,10)+'T12:00:00Z'));
const hora=t=>t?String(t).slice(11,16):'';
const quando=o=>fmtDia(o.dia||o.inicio_local)+' · '+hora(o.inicio_local)+(o.fim_local?'–'+hora(o.fim_local):'');
const prazo=v=>v?new Date(v).toLocaleString('pt-BR-u-ca-gregory-nu-latn',{day:'2-digit',month:'2-digit',hour:'2-digit',minute:'2-digit'}):'—';
const ESTADOS={sem_designacoes:'Sem designações',rascunho:'Rascunho',publicada:'Publicada',publicada_com_alteracoes:'Publicada · alterações em rascunho'};
const RESPOSTAS={confirmada:'Confirmada',recusada:'Recusada'};
const situacao=d=>!d.publicada?'Rascunho':RESPOSTAS[d.resposta]||'Aguardando confirmação';

// Gestão: ocorrência da Agenda → ministérios do culto, cada um com estado e publicação próprios.
window.genesisEscala=async function({target,campus,local,ui,service,isCurrent,state}){
  const {el,button,panel,sel,form,field}=ui;
  const {rpc,notify,op,reload}=service;
  const hoje=new Date(Date.now()-new Date().getTimezoneOffset()*60000).toISOString().slice(0,10);
  const ate=new Date(Date.parse(hoje+'T12:00:00Z')+30*864e5).toISOString().slice(0,10);
  const agenda=await rpc('agenda_consultar',{campus_alvo:campus,de:hoje,ate});
  if(!isCurrent())return;
  const ocorrencias=(agenda?.ocorrencias||[]).filter(o=>!['cancelada','realizada'].includes(o.estado)&&Date.parse(o.inicio_utc||o.inicio_local)>Date.now()-3*3600e3);
  const raiz=el('div',{class:'gn-equipe gn-escala'});
  target.replaceChildren(el('div',{class:'gn-connect-title'},[el('h1',{text:'Escala do culto'}),el('p',{class:'muted',text:local})]),raiz);
  if(!ocorrencias.length){raiz.append(panel('Escala do culto',[el('p',{class:'muted',text:'Nenhuma ocorrência na Agenda nos próximos 30 dias.'})]));return;}
  const atual=ocorrencias.find(o=>o.id===state.ocorrencia)||ocorrencias[0];
  const seletor=sel('Ocorrência da Agenda','ocorrencia',ocorrencias.map(o=>[o.id,quando(o)+' · '+o.titulo]),atual.id);
  seletor.querySelector('select').addEventListener('change',e=>{state.ocorrencia=e.target.value;reload();});
  raiz.append(seletor);
  const dia=String(atual.inicio_local).slice(0,10);
  let culto;
  try{culto=await rpc('escala_culto',{campus,ocorrencia:atual.id,dia});}
  catch(error){if(isCurrent())raiz.append(panel('Escala do culto',[el('p',{class:'muted',text:error.message})]));return;}
  if(!isCurrent())return;
  async function mudar(nome,args,mensagem){
    await rpc(nome,{op:op(),campus,...args});
    if(!isCurrent())return;
    await reload();
    notify(mensagem);
  }
  const acao=(texto,fn,secundario=true)=>button(texto,async()=>{try{await fn();}catch(error){if(isCurrent())notify(error.message);}},secundario);
  raiz.append(el('p',{class:'muted',text:'Cada ministério elabora e publica a própria parte. No Worship, Vocal e Instrumental formam uma escala integrada: a parte publicada do outro ministério aparece só para leitura.'}));
  if(!(culto.ministerios||[]).length)raiz.append(panel('Escala do culto',[el('p',{class:'muted',text:'Nenhum ministério seu com escala neste culto.'})]));
  for(const m of culto.ministerios||[]){
    const slot=el('div',{class:'gn-equipe-slot'});
    const lista=(m.designacoes||[]).map(d=>el('div',{class:'gn-equipe-item','data-resposta':d.resposta||(d.publicada?'pendente':'rascunho')},[
      el('div',{class:'gn-connect-grow'},[el('strong',{text:d.nome}),
        el('p',{class:'muted',text:d.funcao+' · '+situacao(d)+(d.publicada&&!d.resposta?' até '+prazo(d.prazo):'')}),
        d.bloqueada?el('p',{class:'gn-equipe-sem',text:'Temporariamente não elegível. Revise antes de publicar.'}):null,
        m.pode_editar&&d.disponibilidade_informada===false?el('p',{class:'muted',text:'Sem disponibilidade informada.'}):null]),
      m.pode_editar?el('div',{class:'gn-actions'},[acao('Retirar',async()=>{
        if(!d.publicada)return mudar('escala_remover',{designacao:d.designacao_id,motivo:null},'Designação retirada do rascunho.');
        slot.replaceChildren(form([field('Motivo da retirada (escala publicada)','motivo','text','',{required:'',minlength:3,maxlength:500})],
          'Confirmar retirada',({motivo})=>mudar('escala_remover',{designacao:d.designacao_id,motivo},'Designação retirada. O histórico foi preservado.')));
      })]):null]));
    const vagas=(m.vagas||[]).map(v=>el('li',{text:v.funcao+': '+v.preenchidas+' de '+v.vagas}));
    const corpo=[
      el('p',{class:'gn-escala-estado','data-estado':m.estado,text:ESTADOS[m.estado]||m.estado}),
      vagas.length?el('ul',{class:'gn-escala-vagas','aria-label':'Vagas por função'},vagas):null,
      lista.length?el('div',{class:'gn-equipe-lista'},lista):el('p',{class:'muted',text:'Nenhuma designação.'})
    ];
    if(m.pode_editar){
      const aptos=(m.candidatos||[]).filter(c=>!(c.pendencias||[]).length&&(c.funcoes||[]).length);
      const pendentes=(m.candidatos||[]).filter(c=>(c.pendencias||[]).length);
      const opcoes=aptos.flatMap(c=>c.funcoes.map(f=>[c.pessoa_id+'|'+f.funcao_id,c.nome+' · '+f.nome]));
      corpo.push(opcoes.length?form([sel('Integrante e função','escolha',[['','Selecione'],...opcoes])],'Designar',({escolha})=>{
        if(!escolha)throw Error('Selecione o integrante e a função.');
        const [pessoa,funcao]=escolha.split('|');
        return mudar('escala_designar',{ocorrencia:atual.id,dia,componente:m.componente_id,funcao,pessoa},'Designação incluída no rascunho.');
      }):el('p',{class:'muted',text:'Nenhum integrante elegível com função atribuída. Vínculos e funções ficam em Equipes ministeriais.'}));
      if(pendentes.length)corpo.push(el('details',{class:'gn-escala-pendentes'},[el('summary',{text:pendentes.length+(pendentes.length===1?' integrante temporariamente não elegível':' integrantes temporariamente não elegíveis')}),
        el('ul',{},pendentes.map(c=>el('li',{},[el('strong',{text:c.nome+': '}),el('span',{text:'Pendente: '+c.pendencias.join(', ')})])))]));
      const rascunhos=(m.designacoes||[]).filter(d=>!d.publicada).length;
      if(rascunhos)corpo.push(el('div',{class:'gn-actions'},[acao('Publicar escala do '+m.nome,()=>mudar('escala_publicar',{ocorrencia:atual.id,dia,componente:m.componente_id},
        'Escala publicada. A equipe confirma em Minha escala.'),false)]));
    }else corpo.push(el('p',{class:'muted',text:'Somente leitura: parte publicada pela liderança deste ministério.'}));
    corpo.push(slot);
    raiz.append(panel(m.nome,corpo.filter(Boolean)));
  }
};

// Minha escala: designações publicadas da própria pessoa; confirmação ou recusa antes do início (A05 §§53–56).
window.genesisMinhaEscala=async function({target,ui,service,isCurrent}){
  const {el,button,panel}=ui;
  const {rpc,notify,op,reload}=service;
  const itens=await rpc('minha_escala',{});
  if(!isCurrent())return;
  const raiz=el('div',{class:'gn-equipe gn-escala'});
  target.replaceChildren(el('div',{class:'gn-connect-title'},[el('h1',{text:'Minha escala'}),el('p',{class:'muted',text:'Designações publicadas pela liderança'})]),raiz);
  if(!(itens||[]).length){raiz.append(panel('Minha escala',[el('p',{class:'muted',text:'Nenhuma escala publicada para você.'})]));return;}
  const responder=(d,resposta)=>button(resposta==='confirmada'?'Confirmar':'Recusar',async()=>{
    try{await rpc('escala_responder',{op:op(),designacao:d.designacao_id,resposta});if(!isCurrent())return;await reload();
      notify(resposta==='confirmada'?'Presença confirmada.':'Recusa registrada. A liderança será informada pela escala.');}
    catch(error){if(isCurrent())notify(error.message);}
  },resposta!=='confirmada');
  const detalhe=el('div',{class:'gn-equipe-slot'});
  raiz.append(panel('Minha escala',[el('div',{class:'gn-equipe-lista'},itens.map(d=>el('div',{class:'gn-equipe-item','data-resposta':d.resposta||'pendente'},[
    el('div',{class:'gn-connect-grow'},[el('strong',{text:d.titulo}),
      el('p',{class:'muted',text:quando(d)+' · '+d.campus}),
      el('p',{text:d.ministerio+' · '+d.funcao}),
      el('p',{class:'gn-escala-estado','data-estado':d.resposta||'pendente',text:RESPOSTAS[d.resposta]||('Aguardando sua confirmação até '+prazo(d.prazo))})]),
    el('div',{class:'gn-actions'},[
      !d.iniciada&&d.resposta!=='confirmada'?responder(d,'confirmada'):null,
      !d.iniciada&&d.resposta!=='recusada'?responder(d,'recusada'):null,
      button('Ver escala do culto',async()=>{
        try{const c=await rpc('escala_culto',{campus:d.campus_id,ocorrencia:d.ocorrencia_id,dia:d.dia});if(!isCurrent())return;
          detalhe.replaceChildren(panel(c.ocorrencia.titulo+' · '+quando(c.ocorrencia),(c.ministerios||[]).map(m=>el('section',{},[el('h3',{text:m.nome}),
            el('ul',{},(m.designacoes||[]).map(x=>el('li',{text:x.nome+' · '+x.funcao})))]))));
          detalhe.scrollIntoView({block:'nearest'});}
        catch(error){if(isCurrent())notify(error.message);}
      })
    ].filter(Boolean))]))),detalhe,
    el('p',{class:'muted',text:'A recusa não exige justificativa. Depois do início da atividade, fale com a liderança.'})]));
};
})();
