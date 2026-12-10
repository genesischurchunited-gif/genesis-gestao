'use strict';
// Worship B2 · escala por ministério (A05 §§13–18, 20, 26, 33, 45–46, 50–57; A10 Complemento Worship integrado v1.0, deliberações 4, 5 e 7;
// W04–W10). O servidor decide quem elabora, publica e lê (escala_culto, escala_designar, escala_publicar, escala_remover,
// escala_responder, minha_escala). A tela só reflete o que ele devolve; pendências aparecem só como rótulos funcionais (A05 §28).
(()=>{
window.genesisFicticias=window.genesisFicticias||(async(rpc,campus)=>{try{const ids=await rpc('pessoas_ficticias',{campus});return new Set(Array.isArray(ids)?ids:[]);}catch(e){return new Set();}});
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
  let fict;
  try{[culto,fict]=await Promise.all([rpc('escala_culto',{campus,ocorrencia:atual.id,dia}),window.genesisFicticias(rpc,campus)]);}
  catch(error){if(isCurrent())raiz.append(panel('Escala do culto',[el('p',{class:'muted',text:error.message})]));return;}
  if(!isCurrent())return;
  // Marca TESTE/FICTÍCIO pelo registro estruturado do servidor (não pelo nome); também no extrato copiado.
  const selo=id=>fict.has(id)?el('span',{class:'gn-selo-ficticio',title:'Registro sintético de homologação',text:'TESTE · FICTÍCIO'}):null;
  const rot=(id,nome)=>fict.has(id)?nome+' · TESTE/FICTÍCIO':nome;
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
    const lista=(m.designacoes||[]).map(d=>el('div',{class:'gn-equipe-item','data-resposta':d.resposta||(d.publicada?'pendente':'rascunho'),...(fict.has(d.pessoa_id)?{'data-ficticio':'1'}:{})},[
      el('div',{class:'gn-connect-grow'},[el('strong',{text:d.nome}),selo(d.pessoa_id),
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
      const opcoes=aptos.flatMap(c=>c.funcoes.map(f=>[c.pessoa_id+'|'+f.funcao_id,rot(c.pessoa_id,c.nome)+' · '+f.nome]));
      corpo.push(opcoes.length?form([sel('Integrante e função','escolha',[['','Selecione'],...opcoes])],'Designar',({escolha})=>{
        if(!escolha)throw Error('Selecione o integrante e a função.');
        const [pessoa,funcao]=escolha.split('|');
        return mudar('escala_designar',{ocorrencia:atual.id,dia,componente:m.componente_id,funcao,pessoa},'Designação incluída no rascunho.');
      }):el('p',{class:'muted',text:'Nenhum integrante elegível com função atribuída. Vínculos e funções ficam em Equipes ministeriais.'}));
      if(pendentes.length)corpo.push(el('details',{class:'gn-escala-pendentes'},[el('summary',{text:pendentes.length+(pendentes.length===1?' integrante temporariamente não elegível':' integrantes temporariamente não elegíveis')}),
        el('ul',{},pendentes.map(c=>el('li',{},[el('strong',{text:rot(c.pessoa_id,c.nome)+': '}),el('span',{text:'Pendente: '+c.pendencias.join(', ')})])))]));
      const rascunhos=(m.designacoes||[]).filter(d=>!d.publicada).length;
      if(rascunhos)corpo.push(el('div',{class:'gn-actions'},[acao('Publicar escala do '+m.nome,()=>mudar('escala_publicar',{ocorrencia:atual.id,dia,componente:m.componente_id},
        'Escala publicada. A equipe confirma em Minha escala.'),false)]));
      // Worship B6: extrato manual para WhatsApp só do próprio ministério (A10 §7; A09 §§19–21). Sem API paga.
      corpo.push(el('div',{class:'gn-actions'},[acao('Compartilhar no WhatsApp',async()=>{
        if(!window.genesisWhatsapp)await import('/whatsapp.js?v=0.5.8-rc.37');if(!isCurrent())return;
        slot.replaceChildren(window.genesisWhatsapp.escala({ui,notify,ministerio:{...m,designacoes:(m.designacoes||[]).map(d=>fict.has(d.pessoa_id)?{...d,nome:d.nome+' [TESTE]'}:d)},culto:culto.ocorrencia,campus:local}));slot.scrollIntoView({block:'nearest'});
      })]));
    }else corpo.push(el('p',{class:'muted',text:'Somente leitura: parte publicada pela liderança deste ministério.'}));
    corpo.push(slot);
    raiz.append(panel(m.nome,corpo.filter(Boolean)));
  }
};

// Minha escala: designações publicadas da própria pessoa; confirmação ou recusa antes do início (A05 §§53–56)
// e permuta entre Genesianos (A09 §14): concordância das duas pessoas, validação e troca no servidor, sem aprovação da liderança.
const PERMUTA={pendente:'Aguardando resposta',efetivada:'Permuta efetivada',recusada:'Recusada',cancelada:'Cancelada',invalidada:'Sem efeito'};
const resumo=x=>x.titulo+' · '+quando(x)+' · '+x.ministerio+' · '+x.funcao;
window.genesisMinhaEscala=async function({target,ui,service,isCurrent}){
  const {el,button,panel,sel,form}=ui;
  const {rpc,notify,op,reload}=service;
  const [itens,permutas]=await Promise.all([rpc('minha_escala',{}),rpc('minhas_permutas',{})]);
  if(!isCurrent())return;
  const raiz=el('div',{class:'gn-equipe gn-escala'});
  target.replaceChildren(el('div',{class:'gn-connect-title'},[el('h1',{text:'Minha escala'}),el('p',{class:'muted',text:'Designações publicadas pela liderança'})]),raiz);
  const agir=(texto,fn,mensagem,secundario=true)=>button(texto,async()=>{
    try{await fn();if(!isCurrent())return;await reload();notify(mensagem);}catch(error){if(isCurrent())notify(error.message);}
  },secundario);
  const recebidas=(permutas||[]).filter(x=>x.estado==='pendente'&&x.recebida);
  if(recebidas.length)raiz.append(panel('Permutas recebidas',[el('div',{class:'gn-equipe-lista'},recebidas.map(x=>el('div',{class:'gn-equipe-item','data-permuta':'recebida'},[
    el('div',{class:'gn-connect-grow'},[el('strong',{text:x.outro+' propõe trocar'}),
      el('p',{text:'Você assume: '+resumo(x.outra)}),el('p',{text:'Você deixa: '+resumo(x.minha)})]),
    el('div',{class:'gn-actions'},[
      agir('Aceitar permuta',()=>rpc('escala_permuta_responder',{op:op(),permuta:x.permuta_id,aceitar:true}),'Permuta efetivada. A escala foi atualizada.',false),
      agir('Recusar permuta',()=>rpc('escala_permuta_responder',{op:op(),permuta:x.permuta_id,aceitar:false}),'Permuta recusada.')])]))),
    el('p',{class:'muted',text:'Ao aceitar, o sistema confere os requisitos e troca as duas designações de uma só vez, sem aprovação adicional da liderança.'})]));
  if(!(itens||[]).length)raiz.append(panel('Minha escala',[el('p',{class:'muted',text:'Nenhuma escala publicada para você.'})]));
  else{
    const responder=(d,resposta)=>agir(resposta==='confirmada'?'Confirmar':'Recusar',()=>rpc('escala_responder',{op:op(),designacao:d.designacao_id,resposta}),
      resposta==='confirmada'?'Presença confirmada.':'Recusa registrada. A liderança vê a recusa na escala.',resposta!=='confirmada');
    const detalhe=el('div',{class:'gn-equipe-slot'});
    raiz.append(panel('Minha escala',[el('div',{class:'gn-equipe-lista'},itens.map(d=>{
      const slot=el('div',{class:'gn-equipe-slot'});
      return el('div',{class:'gn-equipe-item','data-resposta':d.resposta||'pendente'},[
        el('div',{class:'gn-connect-grow'},[el('strong',{text:d.titulo}),
          el('p',{class:'muted',text:quando(d)+' · '+d.campus}),
          el('p',{text:d.ministerio+' · '+d.funcao}),
          el('p',{class:'gn-escala-estado','data-estado':d.resposta||'pendente',text:RESPOSTAS[d.resposta]||('Aguardando sua confirmação até '+prazo(d.prazo))})]),
        el('div',{class:'gn-actions'},[
          !d.iniciada&&d.resposta!=='confirmada'?responder(d,'confirmada'):null,
          !d.iniciada&&d.resposta!=='recusada'?responder(d,'recusada'):null,
          !d.iniciada&&d.resposta!=='recusada'?button('Propor permuta',async()=>{
            try{const opcoes=await rpc('escala_permuta_opcoes',{designacao:d.designacao_id});if(!isCurrent())return;
              slot.replaceChildren(opcoes.length?form([sel('Trocar com','outra',[['','Selecione'],...opcoes.map(o=>[o.designacao_id,o.nome+' · '+resumo(o)])])],
                'Enviar proposta',async({outra})=>{if(!outra)throw Error('Selecione com quem trocar.');
                  await rpc('escala_permuta_solicitar',{op:op(),designacao:d.designacao_id,outra});if(!isCurrent())return;await reload();
                  notify('Proposta enviada. A troca acontece quando a outra pessoa aceitar.');}):
                el('p',{class:'muted',text:'Nenhuma troca possível agora: não há designação compatível com requisitos, funções e horários das duas pessoas.'}));}
            catch(error){if(isCurrent())notify(error.message);}
          }):null,
          button('Ver escala do culto',async()=>{
            try{const c=await rpc('escala_culto',{campus:d.campus_id,ocorrencia:d.ocorrencia_id,dia:d.dia});if(!isCurrent())return;
              detalhe.replaceChildren(panel(c.ocorrencia.titulo+' · '+quando(c.ocorrencia),(c.ministerios||[]).map(m=>el('section',{},[el('h3',{text:m.nome}),
                el('ul',{},(m.designacoes||[]).map(x=>el('li',{text:x.nome+' · '+x.funcao})))]))));
              detalhe.scrollIntoView({block:'nearest'});}
            catch(error){if(isCurrent())notify(error.message);}
          }),
          // Worship B5a: versão homologada para escalados (Worship e Mídia); edição para o Condutor do culto (A10 §§9–12).
          button('Repertório',async()=>{
            try{if(!window.genesisRepertorioCulto)await import('/repertorio.js?v=0.5.8-rc.36');if(!isCurrent())return;
              await window.genesisRepertorioCulto({target:detalhe,campus:d.campus_id,ocorrencia:d.ocorrencia_id,dia:d.dia,ui,service,isCurrent});
              detalhe.scrollIntoView({block:'nearest'});}
            catch(error){if(isCurrent())notify(error.message);}
          }),
          // Worship B5b: o Condutor do Culto propõe o ensaio do próprio culto (A10 §14; deliberação 8). O servidor confere a função.
          !d.iniciada&&d.resposta!=='recusada'&&d.funcao==='Condutor do Culto'?button('Propor ensaio',async()=>{
            try{if(!window.genesisProporEnsaio)await import('/ensaios.js?v=0.5.8-rc.78');if(!isCurrent())return;
              await window.genesisProporEnsaio({target:slot,d,ui,service,isCurrent});}
            catch(error){if(isCurrent())notify(error.message);}
          }):null
        ].filter(Boolean)),slot]);
    })),detalhe,
      el('p',{class:'muted',text:'A recusa não exige justificativa. Depois do início da atividade, fale com a liderança.'})]));
  }
  // Worship B5b: ensaios convocados, justificativa antecipada e propostas do Condutor.
  const ensaiosAlvo=el('div',{class:'gn-ensaios-meus'});raiz.append(ensaiosAlvo);
  const abrirRepertorio=async(campus,ocorrencia,dia)=>{
    try{if(!window.genesisRepertorioCulto)await import('/repertorio.js?v=0.5.8-rc.36');if(!isCurrent())return;
      const alvo=el('div',{});ensaiosAlvo.append(alvo);
      await window.genesisRepertorioCulto({target:alvo,campus,ocorrencia,dia,ui,service,isCurrent});alvo.scrollIntoView({block:'nearest'});}
    catch(error){if(isCurrent())notify(error.message);}
  };
  try{if(!window.genesisMeusEnsaios)await import('/ensaios.js?v=0.5.8-rc.78');if(!isCurrent())return;
    await window.genesisMeusEnsaios({target:ensaiosAlvo,ui:{...ui,field:ui.field||((l,n,t='text',v='',a={})=>el('label',{class:'gn-field'},[el('span',{text:l}),el('input',{name:n,type:t,value:v,...a})]))},service,isCurrent,abrirRepertorio});}
  catch(error){}
  const outras=(permutas||[]).filter(x=>!(x.estado==='pendente'&&x.recebida));
  if(outras.length)raiz.append(panel('Minhas permutas',[el('ul',{class:'gn-escala-permutas'},outras.map(x=>el('li',{'data-estado':x.estado},[
    el('span',{text:(x.recebida?'Proposta de '+x.outro:'Proposta a '+x.outro)+': '+x.minha.titulo+' ('+x.minha.funcao+') por '+x.outra.titulo+' ('+x.outra.funcao+') · '+(PERMUTA[x.estado]||x.estado)+(x.motivo?' · '+x.motivo:'')}),
    x.estado==='pendente'&&!x.recebida?agir('Cancelar proposta',()=>rpc('escala_permuta_cancelar',{op:op(),permuta:x.permuta_id}),'Proposta cancelada.'):null])))]));
};
})();
