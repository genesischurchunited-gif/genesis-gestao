'use strict';
// Worship B1 · Equipes ministeriais: vínculo e funções atribuídas (A05 §§21–24, A01 §15; A10 Complemento Worship integrado v1.0,
// deliberação 6; W03). Genérico por ministério ativo. O servidor decide quem consulta e quem gere (ministerio_equipe,
// ministerio_vinculo_definir, ministerio_funcao_atribuir); a tela só reflete o que ele devolve. Sem candidatura nem vínculo automático.
(()=>{
// Conjunto de IDs fictícios do campus; falha da consulta não impede a tela (apenas omite o selo).
window.genesisFicticias=window.genesisFicticias||(async(rpc,campus)=>{try{const ids=await rpc('pessoas_ficticias',{campus});return new Set(Array.isArray(ids)?ids:[]);}catch(e){return new Set();}});
const data=v=>v?new Date(v).toLocaleDateString('pt-BR-u-ca-gregory-nu-latn'):'—';
window.genesisEquipes=async function({target,campus,local,ui,service,isCurrent,state}){
  const {el,button,panel,field,sel,form,moduleTabs}=ui;
  const {rpc,notify,op,reload}=service;
  const ctx=await rpc('ministerio_equipes_contexto',{campus});
  if(!isCurrent())return;
  const raiz=el('div',{class:'gn-equipe'});
  target.replaceChildren(el('div',{class:'gn-connect-title'},[el('h1',{text:'Equipes ministeriais'}),el('p',{class:'muted',text:local})]),raiz);
  if(!ctx?.length){raiz.append(panel('Equipes ministeriais',[el('p',{class:'muted',text:'Nenhuma liderança ministerial vigente para você neste campus.'})]));return;}
  const ativo=ctx.some(m=>m.componente_id===state.componente)?state.componente:ctx[0].componente_id;
  if(ctx.length>1)raiz.append(moduleTabs('Ministérios',ativo,ctx.map(m=>[m.componente_id,m.nome,'pessoas']),id=>{state.componente=id;reload();}));
  // Marca TESTE/FICTÍCIO (DIR-PILOTO-WORSHIP-DADOS-TESTE-E-MIGRACAO): IDs vindos do registro estruturado no servidor, não do nome.
  const [eq,fict]=await Promise.all([rpc('ministerio_equipe',{campus,componente:ativo}),window.genesisFicticias(rpc,campus)]);
  if(!isCurrent())return;
  const selo=id=>fict.has(id)?el('span',{class:'gn-selo-ficticio',title:'Registro sintético de homologação',text:'TESTE · FICTÍCIO'}):null;
  const rot=(id,nome)=>fict.has(id)?nome+' · TESTE/FICTÍCIO':nome;
  const comp=ativo;
  const gere=eq.pode_gerir===true;
  async function mudar(nome,args,mensagem){
    await rpc(nome,{op:op(),campus,componente:comp,...args});
    if(!isCurrent())return;
    await reload();
    notify(mensagem);
  }
  const acao=(texto,fn)=>button(texto,async()=>{try{await fn();}catch(error){if(isCurrent())notify(error.message);}},true);
  const integrantes=eq.integrantes||[];
  const lista=el('div',{class:'gn-equipe-lista'});
  for(const p of integrantes){
    const slot=el('div',{class:'gn-equipe-slot'});
    const livres=(eq.funcoes||[]).filter(f=>!p.funcoes.some(x=>x.funcao_id===f.funcao_id));
    const acoes=gere?[
      livres.length?acao('Atribuir função',async()=>slot.replaceChildren(form([
        sel('Função do catálogo','funcao',[['','Selecione'],...livres.map(f=>[f.funcao_id,f.nome])])
      ],'Salvar função',({funcao})=>{if(!funcao)throw Error('Selecione a função.');return mudar('ministerio_funcao_atribuir',{pessoa:p.pessoa_id,funcao,ativo:true},'Função atribuída.');}))):null,
      acao('Ver requisitos',async()=>{
        const r=await rpc('servir_requisitos',{campus,pessoa:p.pessoa_id,componente:comp});
        if(!isCurrent())return;
        slot.replaceChildren(el('ul',{class:'gn-equipe-req'},(r.requisitos||[]).map(x=>el('li',{'data-estado':x.estado},
          [el('strong',{text:x.rotulo+': '}),el('span',{text:({atendido:'atendido',pendente:'pendente',dispensado:'excepcionalidade vigente',nao_aplicavel:'não se aplica',alerta:'alerta (não impede)'})[x.estado]||x.estado})]))),
          el('p',{class:'muted',text:'Requisitos de serviço (A05 §20). Vínculo e função não substituem os demais requisitos.'}));
      }),
      acao('Encerrar vínculo',async()=>slot.replaceChildren(form([
        field('Motivo do encerramento','motivo','text','',{required:'',minlength:3,maxlength:500})
      ],'Confirmar encerramento',({motivo})=>mudar('ministerio_vinculo_definir',{pessoa:p.pessoa_id,ativo:false,motivo},'Vínculo encerrado. O histórico foi preservado.'))))
    ]:[];
    lista.append(el('div',{class:'gn-equipe-item',...(fict.has(p.pessoa_id)?{'data-ficticio':'1'}:{})},[
      el('div',{class:'gn-connect-grow'},[el('strong',{text:p.nome}),selo(p.pessoa_id),el('p',{class:'muted',text:'No ministério desde '+data(p.desde)}),
        p.funcoes.length?el('ul',{class:'gn-equipe-funcoes','aria-label':'Funções atribuídas'},p.funcoes.map(f=>el('li',{},[
          el('span',{text:f.nome}),gere?button('Retirar',async()=>{try{await mudar('ministerio_funcao_atribuir',{pessoa:p.pessoa_id,funcao:f.funcao_id,ativo:false},'Função retirada.');}catch(e){if(isCurrent())notify(e.message);}},true):null]))):
          el('p',{class:'gn-equipe-sem',text:'Sem função atribuída: ainda não pode ser escalado.'})]),
      el('div',{class:'gn-actions'},acoes.filter(Boolean)),slot]));
  }
  // DIR-ARQ-NAVEGACAO-EQUIPES §1: atalho visível para o mesmo fluxo de vínculo (sem cadastro paralelo nem nomeação de liderança).
  if(gere)raiz.append(el('div',{class:'gn-actions'},[button('Adicionar integrante',()=>{const alvo=raiz.querySelector('.gn-equipe-adicionar');
    if(!alvo)return;alvo.scrollIntoView({block:'start'});alvo.querySelector('select,input')?.focus();},false)]));
  raiz.append(panel(eq.componente?.nome+' · equipe',[
    el('p',{class:'muted',text:integrantes.length+(integrantes.length===1?' integrante com vínculo ativo.':' integrantes com vínculo ativo.')+' Escala formal exige vínculo e função atribuída; habilidade declarada não basta.'}),
    integrantes.length?lista:el('p',{class:'muted',text:'Nenhum integrante com vínculo ativo.'}),
    (eq.funcoes||[]).length?null:el('p',{class:'gn-equipe-sem',text:'Este ministério ainda não tem funções no catálogo. A United cadastra em Funções ministeriais.'})
  ].filter(Boolean)));
  if(gere){
    const batizados=(eq.candidatos||[]).filter(c=>c.batismo);
    const sem=(eq.candidatos||[]).length-batizados.length;
    const box=panel('Adicionar integrante',[
      el('p',{class:'muted',text:'Vinculação pela liderança competente, após alinhamento pastoral e registro da concordância do Genesiano (A01 §15). Não há candidatura nem vínculo automático.'}),
      batizados.length?form([
        sel('Genesiano','pessoa',[['','Selecione'],...batizados.map(c=>[c.pessoa_id,rot(c.pessoa_id,c.nome)])]),
        el('label',{class:'gn-equipe-check'},[el('input',{type:'checkbox',name:'alinhamento',value:'1'}),el('span',{text:'Alinhamento pastoral realizado'})]),
        el('label',{class:'gn-equipe-check'},[el('input',{type:'checkbox',name:'concordancia',value:'1'}),el('span',{text:'Concordância do Genesiano registrada'})])
      ],'Adicionar integrante',({pessoa,alinhamento,concordancia})=>{
        if(!pessoa)throw Error('Selecione o Genesiano.');
        if(!alinhamento||!concordancia)throw Error('Confirme o alinhamento pastoral e a concordância do Genesiano.');
        return mudar('ministerio_vinculo_definir',{pessoa,ativo:true,concordancia:true,alinhamento:true},'Integrante vinculado. Atribua as funções.');
      }):el('p',{class:'muted',text:'Nenhum Genesiano disponível para vínculo neste campus.'}),
      sem?el('p',{class:'gn-equipe-sem',text:sem+(sem===1?' Genesiano sem batismo reconhecido não pode':' Genesianos sem batismo reconhecido não podem')+' receber vínculo ministerial (A05 §24). Serviço pontual não usa esta tela.'}):null
    ].filter(Boolean));
    box.classList.add('gn-equipe-adicionar');
    raiz.append(box);
    if((eq.historico||[]).length)raiz.append(panel('Histórico de vínculos encerrados',[el('ul',{class:'gn-equipe-hist'},
      eq.historico.map(h=>el('li',{text:h.nome+' · '+data(h.inicio)+' a '+data(h.fim)+(h.motivo?' · '+h.motivo:'')})))]));
  }else raiz.append(el('p',{class:'muted',text:'Consulta da equipe. Vínculos e funções são definidos pelo líder principal ou pela liderança competente do eixo.'}));
};
})();
