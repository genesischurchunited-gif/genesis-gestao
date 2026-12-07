'use strict';
// DIR-NOMEACOES-GESTAO-20261207 · painel "Nomear liderança" na visão do eixo (Modo Gestão). Competência decidida no servidor
// (nomeacoes_contexto, eixo_lideranca_definir, ministerio_lideranca_definir); a tela só reflete o que ele devolve.
window.genesisNomeacoes=function({axis,ctxN,campus,local,ui,service}){
  const {el,button,panel,form,sel}=ui;
  const {rpc,op,notify,reload}=service;
  const classes={principal:'Líder principal',compartilhada:'Liderança compartilhada'};
  const desde=v=>v?'Desde '+new Date(v).toLocaleDateString('pt-BR-u-ca-gregory-nu-latn'):null;
  const data=v=>new Date(v).toLocaleDateString('pt-BR-u-ca-gregory-nu-latn');
  const causas={manual:'Revogada por Master ou Gestor',perda_elegibilidade:'Revogada automaticamente: saiu da Secretaria'};
  const pessoas=[['','Selecione a ficha'],...(ctxN.candidatos||[]).map(p=>[p.pessoa_id,p.nome])];
  const executar=async(texto,nome,args,msg)=>{
    if(!confirm(texto))return;
    await rpc(nome,{op:op(),...args});
    await reload();
    notify(msg);
  };
  const linha=(titulo,detalhe,acao)=>el('div',{class:'gn-nomeacao-linha'},[
    el('div',{},[el('strong',{text:titulo}),...[].concat(detalhe).filter(Boolean).map(t=>el('p',{class:'muted',text:t}))]),acao]);
  const escopo=campus?local:'Gênesis United';
  const pastores=ctxN.pastores||[];
  const blocoEixo=el('div',{class:'gn-nomeacao-bloco'},[
    el('h3',{text:'Pastor(a) de eixo'}),
    ...(pastores.length?pastores.map(p=>linha(p.nome,[p.global?'Gênesis United':local,desde(p.desde)],
      (p.global?(!campus&&ctxN.pode_global):!!campus)?button('Encerrar',()=>executar('Encerrar a nomeação de '+p.nome+' como pastor(a) de eixo? O histórico será preservado.',
        'eixo_lideranca_definir',{eixo:axis.eixo_id,campus:p.global?null:campus,pessoa:p.pessoa_id,ativo:false},'Nomeação encerrada. O histórico foi preservado.')):null))
      :[el('p',{class:'muted',text:'Nenhum(a) pastor(a) de eixo nomeado(a) neste escopo.'})]),
    form([sel('Ficha existente','pessoa',pessoas)],'Nomear pastor(a) de eixo',async({pessoa})=>{
      if(!pessoa)throw Error('Selecione a ficha.');
      const nome=(ctxN.candidatos||[]).find(p=>p.pessoa_id===pessoa)?.nome||'a pessoa';
      await executar('Nomear '+nome+' como pastor(a) do eixo '+axis.nome+' em '+escopo+'?','eixo_lideranca_definir',
        {eixo:axis.eixo_id,campus,pessoa,ativo:true},'Pastor(a) de eixo nomeado(a).');
    })
  ]);
  const comps=ctxN.componentes||[];
  const blocoMin=campus?el('div',{class:'gn-nomeacao-bloco'},[
    el('h3',{text:'Liderança de ministério'}),
    ...comps.flatMap(m=>m.liderancas.length?m.liderancas.map(l=>linha(l.nome,[m.nome+' · '+(classes[l.classe]||'Liderança não classificada'),desde(l.desde)],
      button('Encerrar',()=>executar('Encerrar a liderança de '+l.nome+' em '+m.nome+'? O histórico será preservado.',
        'ministerio_lideranca_definir',{campus,componente:m.componente_id,pessoa:l.pessoa_id,ativo:false},'Liderança encerrada. O histórico foi preservado.')))):
      [linha(m.nome,'Sem liderança vigente',null)]),
    comps.length?form([sel('Ministério','componente',[['','Selecione'],...comps.map(m=>[m.componente_id,m.nome])]),sel('Ficha existente','pessoa',pessoas),
      sel('Classe','classe',[['','Selecione'],['principal',classes.principal],['compartilhada',classes.compartilhada]])],'Nomear liderança',async({componente,pessoa,classe})=>{
      if(!componente)throw Error('Selecione o ministério.');
      if(!pessoa)throw Error('Selecione a ficha.');
      if(!classe)throw Error('Selecione a classe.');
      const nome=(ctxN.candidatos||[]).find(p=>p.pessoa_id===pessoa)?.nome||'a pessoa';
      const min=comps.find(m=>m.componente_id===componente)?.nome||'o ministério';
      await executar('Nomear '+nome+' como '+classes[classe].toLowerCase()+' de '+min+' em '+local+'?','ministerio_lideranca_definir',
        {campus,componente,pessoa,ativo:true,classe},'Liderança nomeada.');
    }):el('p',{class:'muted',text:'Nenhum ministério ativo neste eixo.'})
  ]):el('p',{class:'muted',text:'Para nomear liderança de ministério ou pastor(a) de eixo local, selecione um campus.'});
  // Quarto perfil (decisão do Diretor, 07/12): Secretaria do campus nomeia só com permissão específica, concedida e revogada
  // por Master ou Gestor do campus com o autenticador. O servidor só devolve este bloco a quem pode conceder.
  const sec=ctxN.secretaria;
  const blocoSec=campus&&sec?el('div',{class:'gn-nomeacao-bloco'},[
    el('h3',{text:'Secretaria autorizada a nomear'}),
    el('p',{class:'muted',text:'Quem integra ou lidera a Secretaria deste campus nomeia liderança somente com esta permissão. Ela não concede acesso de Gestor ou Master. Se a pessoa sair da Secretaria, a permissão é revogada automaticamente e o retorno exige nova concessão.'}),
    ...((sec.permitidas||[]).length?sec.permitidas.map(p=>linha(p.nome,[p.na_secretaria?null:'Fora da Secretaria: permissão sem efeito',desde(p.desde)],
      button('Revogar',()=>executar('Revogar a permissão de '+p.nome+' para nomear liderança em '+local+'? O histórico será preservado.',
        'secretaria_nomeacao_definir',{campus,pessoa:p.pessoa_id,ativo:false},'Permissão revogada. O histórico foi preservado.'))))
      :[el('p',{class:'muted',text:'Nenhuma pessoa da Secretaria com permissão neste campus.'})]),
    (sec.elegiveis||[]).length?form([sel('Integrante da Secretaria','pessoa',[['','Selecione a ficha'],...sec.elegiveis.map(p=>[p.pessoa_id,p.nome])])],
      'Conceder permissão',async({pessoa})=>{
        if(!pessoa)throw Error('Selecione a ficha.');
        const nome=sec.elegiveis.find(p=>p.pessoa_id===pessoa)?.nome||'a pessoa';
        await executar('Conceder a '+nome+' permissão para nomear liderança em '+local+'? Será pedido o código do autenticador.',
          'secretaria_nomeacao_definir',{campus,pessoa,ativo:true},'Permissão concedida.');
      }):el('p',{class:'muted',text:'Para conceder, a pessoa precisa integrar ou liderar a Secretaria deste campus (Equipes ministeriais).'}),
    ...((sec.historico||[]).length?[el('h4',{text:'Histórico recente'}),...sec.historico.map(h=>linha(h.nome,
      [causas[h.causa]||'Revogada',[desde(h.desde),h.revogado_em?'até '+data(h.revogado_em):null].filter(Boolean).join(' ')],null))]:[])
  ]):null;
  return panel('Nomear liderança',[
    el('p',{class:'muted',text:'Selecione uma ficha existente. A nomeação é validada no servidor, auditada e não altera permissões administrativas.'}),
    blocoEixo,blocoMin,blocoSec]);
};
