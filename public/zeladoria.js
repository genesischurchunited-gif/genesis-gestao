'use strict';
// A16 Z1 · Zeladoria: estoque de consumo (A16-02), conferência mensal (A16-03) e extrato de necessidade de compra (A16-04),
// com designação de integrante para a contagem (A16 §perfis). O servidor decide o perfil (zeladoria_contexto): a liderança
// gere no Modo Gestão; o integrante designado conta na área pessoal; a supervisão só consulta. A tela reflete o que ele devolve.
(()=>{
const qtd=n=>n==null?'—':Number(n).toLocaleString('pt-BR-u-ca-gregory-nu-latn',{maximumFractionDigits:3});
const dataHora=v=>v?new Date(v).toLocaleString('pt-BR-u-ca-gregory-nu-latn',{dateStyle:'short',timeStyle:'short'}):'—';
const mes=d=>d?new Intl.DateTimeFormat('pt-BR-u-ca-gregory-nu-latn',{timeZone:'UTC',month:'long',year:'numeric'}).format(new Date(String(d).slice(0,10)+'T12:00:00Z')):'—';
const tipos={entrada:'Entrada',saida:'Saída',ajuste:'Ajuste',conferencia:'Conferência'};

// Estilos próprios mínimos, sobre os tokens do Design System (sem alterar folhas compartilhadas).
if(!document.getElementById('zeladoria-css'))document.head.append(Object.assign(document.createElement('style'),{id:'zeladoria-css',textContent:
  '.gn-zel-baixo{color:#b4231a;font-weight:700}body.dark .gn-zel-baixo{color:#ff9b8f}'+
  '.gn-zeladoria .gn-alerta{border-left:4px solid var(--genesis-orange);padding:10px 12px;margin:0 0 12px;background:var(--gn-selected)}'+
  '.gn-zel-contagem{width:7.5em;max-width:100%}'}));

window.genesisZeladoria=async function({target,campus,local,ui,service,isCurrent,state}){
  const {el,button,panel,field,sel,form,moduleTabs,metrics,table}=ui;
  const {rpc,notify,op,reload}=service;
  const ctx=await rpc('zeladoria_contexto',{campus});
  if(!isCurrent())return;
  const raiz=el('div',{class:'gn-equipe gn-zeladoria'});
  target.replaceChildren(el('div',{class:'gn-connect-title'},[el('h1',{text:'Zeladoria'}),el('p',{class:'muted',text:local})]),raiz);
  const pf=ctx?.perfil||{};
  if(!pf.gestor&&!pf.contagem&&!pf.supervisor){
    raiz.append(panel('Zeladoria',[el('p',{class:'muted',text:'Você não tem liderança, designação de contagem ou supervisão da Zeladoria neste campus.'})]));
    return;
  }
  const acao=(texto,fn,secundario=true)=>button(texto,async()=>{try{await fn();}catch(error){if(isCurrent())notify(error.message);}},secundario);
  async function mudar(nome,args,mensagem){
    const r=await rpc(nome,{op:op(),campus,...args});
    if(!isCurrent())return r;
    await reload();
    if(mensagem)notify(mensagem);
    return r;
  }
  const materiais=ctx.materiais||[];
  const abaixo=materiais.filter(m=>m.abaixo);
  const conf=ctx.conferencia;
  const abas=[['estoque','Estoque','missao'],['conferencia','Conferência','agenda']];
  if(pf.gestor)abas.push(['equipe','Contagem','pessoas']);
  const aba=abas.some(([id])=>id===state.aba)?state.aba:(pf.gestor||pf.supervisor?'estoque':'conferencia');
  if(abas.length>1)raiz.append(moduleTabs('Zeladoria',aba,abas,id=>{state.aba=id;reload();}));
  raiz.append(metrics([['Materiais',materiais.length],['No mínimo ou abaixo',abaixo.length,abaixo.length?undefined:'success'],
    ['Conferência de '+mes(ctx.competencia),conf?.estado==='concluida'?'Concluída':conf?'Em andamento':ctx.conferencia_pendente?'Pendente':'Não iniciada',
      ctx.conferencia_pendente?undefined:conf?.estado==='concluida'?'success':'neutral']]));
  if(ctx.conferencia_pendente&&pf.gestor)raiz.append(el('p',{class:'gn-alerta',role:'status',
    text:'A conferência mensal está pendente desde o dia '+ctx.dia_efetivo+'. O aviso permanece até a conclusão.'}));

  if(aba==='estoque'){
    if(abaixo.length)raiz.append(panel('Alerta de estoque mínimo',[el('ul',{},abaixo.map(m=>el('li',{text:m.nome+': '+qtd(m.saldo)+' '+m.unidade+' (mínimo '+qtd(m.minimo)+')'})))]));
    const slot=el('div',{});
    const linhas=materiais.map(m=>{
      const acoes=pf.gestor?el('div',{class:'gn-actions'},[
        acao('Movimentar',async()=>{slot.replaceChildren(panel('Movimentar · '+m.nome,[form([
          sel('Tipo','tipo',[['entrada','Entrada'],['saida','Saída'],['ajuste','Ajuste (novo saldo)']]),
          field('Quantidade ('+m.unidade+')','quantidade','number','',{min:'0',step:'any',required:''}),
          field('Motivo (obrigatório no ajuste)','motivo','text','',{maxlength:'300'})
        ],'Registrar',async v=>{await mudar('zeladoria_movimentar',{material:m.id,tipo:v.tipo,quantidade:Number(v.quantidade),motivo:v.motivo||null},'Movimento registrado.');})]));slot.scrollIntoView({block:'nearest'});}),
        acao('Editar',async()=>{slot.replaceChildren(panel('Editar · '+m.nome,[formMaterial(m)]));slot.scrollIntoView({block:'nearest'});}),
        acao('Histórico',async()=>{const h=await rpc('zeladoria_movimentos',{campus,material:m.id});if(!isCurrent())return;
          slot.replaceChildren(panel('Histórico · '+m.nome,[table(['Data','Tipo','Qtd.','Saldo','Motivo','Responsável'],
            h.map(x=>[dataHora(x.em),tipos[x.tipo]||x.tipo,qtd(x.quantidade),qtd(x.saldo_anterior)+' → '+qtd(x.saldo_posterior),x.motivo||'—',x.autor||'—']))]));}),
        Number(m.saldo)===0?acao('Desativar',async()=>{if(!confirm('Desativar '+m.nome+'? O histórico é preservado.'))return;await mudar('zeladoria_material_desativar',{material:m.id},'Material desativado.');}):null
      ].filter(Boolean)):pf.supervisor?acao('Histórico',async()=>{const h=await rpc('zeladoria_movimentos',{campus,material:m.id});if(!isCurrent())return;
          slot.replaceChildren(panel('Histórico · '+m.nome,[table(['Data','Tipo','Qtd.','Saldo','Motivo','Responsável'],
            h.map(x=>[dataHora(x.em),tipos[x.tipo]||x.tipo,qtd(x.quantidade),qtd(x.saldo_anterior)+' → '+qtd(x.saldo_posterior),x.motivo||'—',x.autor||'—']))]));}):'—';
      return [el('span',{},[el('strong',{text:m.nome}),m.descricao?el('small',{class:'muted',text:' · '+m.descricao}):null].filter(Boolean)),
        m.unidade,el('span',{class:m.abaixo?'gn-zel-baixo':'',text:qtd(m.saldo)}),qtd(m.minimo),acoes];
    });
    raiz.append(panel('Materiais de consumo',[table(['Material','Unidade','Saldo','Mínimo','Ações'],linhas),slot]));
    function formMaterial(m){
      return form([field('Material','nome','text',m?.nome||'',{required:'',maxlength:'120'}),field('Descrição','descricao','text',m?.descricao||'',{maxlength:'300'}),
        field('Unidade de medida','unidade','text',m?.unidade||'',{required:'',maxlength:'30',placeholder:'unidade, litro, pacote…'}),
        field('Mínimo','minimo','number',m?.minimo??'',{min:'0',step:'any',required:''})],m?'Salvar':'Cadastrar',
        async v=>{await mudar('zeladoria_material_salvar',{material:m?.id||null,nome:v.nome,descricao:v.descricao,unidade:v.unidade,minimo:Number(v.minimo)},m?'Material atualizado.':'Material cadastrado.');});
    }
    if(pf.gestor)raiz.append(panel('Novo material',[el('p',{class:'muted',text:'O saldo começa em zero; registre a entrada depois do cadastro. Bens patrimoniais não entram aqui.'}),formMaterial(null)]));
    if(!pf.gestor)raiz.append(el('p',{class:'muted',text:'Consulta. Saldo e mínimo são alterados somente pela liderança da Zeladoria.'}));
  }

  if(aba==='conferencia'){
    if(pf.gestor)raiz.append(panel('Dia da conferência mensal',[
      el('p',{class:'muted',text:ctx.dia_conferencia?'Dia '+ctx.dia_conferencia+(ctx.dia_efetivo!==ctx.dia_conferencia?' (neste mês: dia '+ctx.dia_efetivo+', último dia válido)':'')+'.':'Ainda não definido.'}),
      form([field('Dia do mês (1 a 31)','dia','number',ctx.dia_conferencia||'',{min:'1',max:'31',required:''})],'Salvar dia',
        async v=>{await mudar('zeladoria_conferencia_configurar',{dia:Number(v.dia)},'Dia da conferência salvo.');})]));
    if(!conf){
      raiz.append(panel('Conferência de '+mes(ctx.competencia),[el('p',{class:'muted',text:pf.gestor?'Ao iniciar, o saldo atual de cada material fica registrado para comparar com a contagem.':'A liderança ainda não iniciou a conferência deste mês.'}),
        pf.gestor?acao('Iniciar conferência',async()=>{await mudar('zeladoria_conferencia_iniciar',{},'Conferência iniciada.');},false):null].filter(Boolean)));
    }else{
      const aberta=conf.estado==='em_andamento';
      const pode=aberta&&(pf.gestor||pf.contagem);
      const itens=conf.itens||[];
      const linhas=itens.map(i=>{
        const entrada=el('input',{type:'number',min:'0',step:'any',value:i.contagem??'','aria-label':'Contagem de '+i.nome,class:'gn-zel-contagem'});
        const salvar=acao('Salvar',async()=>{if(entrada.value==='')throw new Error('Informe a contagem.');
          await mudar('zeladoria_conferencia_contar',{conferencia:conf.id,material:i.material,contagem:Number(entrada.value)},'Contagem registrada.');});
        return [i.nome+' ('+i.unidade+')',qtd(i.saldo_sistema),pode?el('div',{class:'gn-actions'},[entrada,salvar]):qtd(i.contagem),
          i.contagem==null?'—':el('span',{class:Number(i.divergencia)!==0?'gn-zel-baixo':'',text:(Number(i.divergencia)>0?'+':'')+qtd(i.divergencia)})];
      });
      const faltam=itens.filter(i=>i.contagem==null).length;
      const extrato=el('div',{});
      raiz.append(panel('Conferência de '+mes(ctx.competencia)+(aberta?' · em andamento':' · concluída em '+dataHora(conf.concluida_em)),[
        table(['Material','Saldo no início','Contagem','Divergência'],linhas),
        aberta?el('p',{class:'muted',text:faltam?faltam+' material(is) sem contagem.':'Todos os materiais contados.'}):null,
        aberta&&pf.gestor?acao('Concluir conferência',async()=>{
          if(!confirm('Concluir a conferência? As divergências serão aplicadas ao saldo atual.'))return;
          const r=await rpc('zeladoria_conferencia_concluir',{op:op(),campus,conferencia:conf.id});if(!isCurrent())return;
          await mostrarExtrato(r,extrato);notify('Conferência concluída.');},false):null,
        !aberta&&(pf.gestor||pf.supervisor)?acao('Extrato de necessidade de compra',async()=>{
          // Após a conclusão, o extrato usa o saldo atual (movimentos posteriores incluídos).
          await mostrarExtrato({campus:local,competencia:ctx.competencia,necessidade:abaixo.map(m=>({nome:m.nome,unidade:m.unidade,saldo:m.saldo,minimo:m.minimo,faltam:Math.max(Number(m.minimo)-Number(m.saldo),0)}))},extrato);}):null,
        extrato].filter(Boolean)));
    }
    if(pf.gestor||pf.supervisor){
      const hist=ctx.historico_conferencias||[];
      raiz.append(panel('Conferências anteriores',[table(['Competência','Situação','Concluída em','Divergências'],
        hist.map(h=>[mes(h.competencia),h.estado==='concluida'?'Concluída':'Em andamento',dataHora(h.concluida_em),h.divergencias]))]));
    }
  }

  if(aba==='equipe'&&pf.gestor){
    const pessoas=ctx.integrantes||[];
    raiz.append(panel('Integrantes designados para a contagem',[
      el('p',{class:'muted',text:'A designação permite registrar contagens na área pessoal. Não dá gestão de estoque, mínimo ou conclusão.'}),
      table(['Integrante','Contagem','Ação'],pessoas.map(p=>[p.nome,p.contagem?'Designado':'—',
        acao(p.contagem?'Encerrar designação':'Designar',async()=>{await mudar('zeladoria_designar',{pessoa:p.pessoa,atividade:'contagem',ativo:!p.contagem},p.contagem?'Designação encerrada.':'Integrante designado.');})])),
      pessoas.length?null:el('p',{class:'muted',text:'Nenhum integrante vinculado à Zeladoria neste campus. O vínculo é feito em Equipes ministeriais.'})].filter(Boolean)));
  }

  async function mostrarExtrato(r,slot){
    if(!window.genesisWhatsapp?.necessidade)await import('/whatsapp.js?v=0.5.8-rc.40');
    if(!isCurrent())return;
    const n=r?.necessidade||[];
    slot.replaceChildren(panel('Necessidade de compra',[
      table(['Material','Unidade','Atual','Mínimo','Repor'],n.map(x=>[x.nome,x.unidade,qtd(x.saldo),qtd(x.minimo),qtd(x.faltam)])),
      el('p',{class:'muted',text:'Encaminhe manualmente à Tesouraria. A reposição sugerida não é autorização de despesa.'}),
      window.genesisWhatsapp.necessidade({ui,notify,campus:r?.campus||local,competencia:r?.competencia||ctx.competencia,necessidade:n})]));
    slot.scrollIntoView({block:'nearest'});
  }
};
})();
