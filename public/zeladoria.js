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
  abas.push(['inventario','Inventário','agenda']);
  if(pf.gestor||pf.supervisor)abas.push(['patrimonio','Patrimônio','estrutura']);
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
          sel('Tipo','tipo',[['entrada','Entrada'],['saida','Saída'],['ajuste','Ajuste (novo saldo)']],'entrada'),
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

  if(aba==='inventario'){
    // A16 Z3 · Inventário semestral (A16-06, A16-07): bem × local com Bom/Regular/Ruim; encerramento sem baixa automática; PDF.
    const inv=await rpc('zeladoria_inventario',{campus,inventario:state.inventario||null});
    if(!isCurrent())return;
    const ip=inv?.perfil||{};
    const atual=inv?.inventario;
    const rotSit={nao_iniciado:'Não iniciado',em_andamento:'Em andamento',encerrado:'Encerrado',atraso:'Em atraso'};
    const soma=q=>q?Number(q.bom)+Number(q.regular)+Number(q.ruim):null;
    const fmtQ=q=>q?q.bom+' / '+q.regular+' / '+q.ruim+' = '+soma(q):'—';
    const real=v=>v==null?'—':Number(v).toLocaleString('pt-BR-u-ca-gregory-nu-latn',{style:'currency',currency:'BRL'});
    const mesInv=d=>d?new Intl.DateTimeFormat('pt-BR-u-ca-gregory-nu-latn',{timeZone:'UTC',month:'2-digit',year:'numeric'}).format(new Date(String(d).slice(0,10)+'T12:00:00Z')):'—';
    raiz.append(metrics([['Competência',mesInv(inv?.competencia)],['Situação',rotSit[inv?.situacao]||'—',inv?.situacao==='atraso'?undefined:inv?.situacao==='encerrado'?'success':'neutral'],
      ['Itens',(atual?.itens||[]).length],['Divergências',(atual?.itens||[]).filter(i=>i.divergente).length,'neutral']]));
    if(state.inventario)raiz.append(acao('Voltar à competência vigente',async()=>{state.inventario=null;await reload();}));
    if(!atual){
      raiz.append(panel('Inventário semestral de '+mesInv(inv?.competencia),[el('p',{class:'muted',text:ip.gestor
        ?'Ao iniciar, as quantidades atuais de cada bem por local ficam registradas para comparar com a contagem. Junho e dezembro, todos os campus.'
        :'A liderança ainda não iniciou o inventário desta competência.'}),
        ip.gestor?acao('Iniciar inventário',async()=>{await mudar('zeladoria_inventario_iniciar',{},'Inventário iniciado.');},false):null].filter(Boolean)));
    }else{
      const aberto=atual.estado==='em_andamento';
      const conta=aberto&&(ip.gestor||ip.contagem);
      const slotI=el('div',{});
      const formContar=(bem,espaco,titulo,q)=>form([
        field('Bom','bom','number',q?.bom??'',{min:'0',step:'1',required:''}),field('Regular','regular','number',q?.regular??'',{min:'0',step:'1',required:''}),
        field('Ruim','ruim','number',q?.ruim??'',{min:'0',step:'1',required:''}),field('Observação (opcional)','observacao','text','',{maxlength:'500'})],
        'Registrar contagem',async v=>{await mudar('zeladoria_inventario_contar',{inventario:atual.id,bem,espaco,bom:Number(v.bom),regular:Number(v.regular),ruim:Number(v.ruim),observacao:v.observacao||null},'Contagem registrada.');});
      const linhas=(atual.itens||[]).map(i=>[i.codigo,i.descricao,i.local,fmtQ(i.anterior),
        el('span',{class:i.divergente?'gn-zel-baixo':'',text:fmtQ(i.contagem)}),fmtQ(i.inventario_anterior),
        conta?acao(i.contagem?'Corrigir':'Contar',async()=>{slotI.replaceChildren(panel(i.codigo+' · '+i.local,[formContar(i.bem,i.espaco,'',i.contagem)]));slotI.scrollIntoView({block:'nearest'});}):(i.observacao||'—')]);
      const pend=(atual.itens||[]).filter(i=>!i.contagem).length;
      raiz.append(panel('Inventário de '+mesInv(atual.competencia)+(aberto?' · em andamento':' · encerrado em '+dataHora(atual.encerrado_em)),[
        el('p',{class:'muted',text:'Quantidades em Bom / Regular / Ruim = total. "Sistema" é o registrado no início; "Inventário anterior" é o último encerrado.'}),
        table(['Código','Descrição','Local','Sistema','Contagem','Inventário anterior',conta?'Ação':'Observação'],linhas),slotI,
        aberto?el('p',{class:'muted',text:pend?pend+' item(ns) sem contagem.':'Todos os itens contados.'}):null,
        conta&&(inv.bens||[]).length?el('details',{},[el('summary',{text:'Bem encontrado em outro local'}),form([
          sel('Bem','bem',(inv.bens||[]).map(b=>[b.id,b.codigo+' · '+b.descricao]),(inv.bens||[])[0]?.id),sel('Local','local',[['','Templo'],...(inv.espacos||[]).map(e=>[e.id,e.nome])],''),
          field('Bom','bom','number','0',{min:'0',step:'1'}),field('Regular','regular','number','0',{min:'0',step:'1'}),field('Ruim','ruim','number','0',{min:'0',step:'1'}),
          field('Observação (opcional)','observacao','text','',{maxlength:'500'})],'Incluir no inventário',async v=>{
          await mudar('zeladoria_inventario_contar',{inventario:atual.id,bem:v.bem,espaco:v.local||null,bom:Number(v.bom||0),regular:Number(v.regular||0),ruim:Number(v.ruim||0),observacao:v.observacao||null},'Item incluído.');})]):null,
        aberto&&ip.gestor?acao('Encerrar inventário',async()=>{
          if(!confirm('Encerrar o inventário? Ele não poderá ser alterado. Nenhum saldo muda: regularize divergências por transferência ou baixa.'))return;
          await mudar('zeladoria_inventario_encerrar',{inventario:atual.id},'Inventário encerrado.');},false):null,
        !aberto?acao('Exportar PDF',async()=>imprimir()):null
      ].filter(Boolean)));
      if(!aberto&&(atual.itens||[]).some(i=>i.divergente)&&ip.gestor)raiz.append(el('p',{class:'gn-alerta',role:'status',
        text:'Há divergências. Nenhuma baixa é automática: use Transferir ou Baixar na aba Patrimônio, com justificativa.'}));
      // Relatório para impressão/PDF (A16-07): campus, competência, código, descrição, local, conservação, total, valor, comparativo.
      const relatorio=el('div',{class:'gn-connect-print gn-zel-relatorio'},[
        el('div',{class:'gn-connect-print-head'},[el('h2',{text:'Zeladoria · Inventário patrimonial'}),
          el('p',{text:(inv.campus||local)+' · competência '+mesInv(atual.competencia)+' · '+(aberto?'em andamento':'encerrado em '+dataHora(atual.encerrado_em)+(atual.encerrado_por?' por '+atual.encerrado_por:''))})]),
        table(['Código','Descrição','Local','Bom','Regular','Ruim','Total','Valor','Sistema','Inv. anterior','Divergência','Observação'],
          (atual.itens||[]).map(i=>[i.codigo,i.descricao,i.local,i.contagem?.bom??'—',i.contagem?.regular??'—',i.contagem?.ruim??'—',soma(i.contagem)??'—',
            real(i.valor_aquisicao),fmtQ(i.anterior),fmtQ(i.inventario_anterior),i.divergente?'Sim':'Não',i.observacao||'—']))]);
      relatorio.hidden=true;
      raiz.append(relatorio);
      function imprimir(){
        const fechar=()=>{document.body.classList.remove('gn-print-indicadores');relatorio.hidden=true;};
        relatorio.hidden=false;document.body.classList.add('gn-print-indicadores');
        window.addEventListener('afterprint',fechar,{once:true});
        try{window.print();}catch(error){window.removeEventListener('afterprint',fechar);fechar();throw error;}
      }
    }
    if(inv?.historico)raiz.append(panel('Inventários anteriores',[table(['Competência','Situação','Encerrado em','Divergências','Abrir'],
      inv.historico.map(h=>[mesInv(h.competencia),h.estado==='encerrado'?'Encerrado':'Em andamento',dataHora(h.encerrado_em),h.divergencias,
        acao('Ver',async()=>{state.inventario=h.id;await reload();})]))]));
  }

  if(aba==='patrimonio'&&(pf.gestor||pf.supervisor)){
    // A16 Z2 · Patrimônio (A16-05, A16-08): bens por tipo e quantidade, por local e conservação; transferência e baixa.
    const pat=await rpc('zeladoria_patrimonio',{campus});
    if(!isCurrent())return;
    const gere=pat?.perfil?.gestor===true;
    const espacos=pat?.espacos||[];
    const locais=[['','Templo'],...espacos.map(e=>[e.id,e.nome])];
    const estados=[['bom','Bom'],['regular','Regular'],['ruim','Ruim']];
    const nomeEstado=v=>(estados.find(x=>x[0]===v)||[,v])[1];
    const bens=pat?.bens||[];
    const real=v=>v==null?'—':Number(v).toLocaleString('pt-BR-u-ca-gregory-nu-latn',{style:'currency',currency:'BRL'});
    const slotP=el('div',{});
    const abrir=(titulo,filhos)=>{slotP.replaceChildren(panel(titulo,filhos));slotP.scrollIntoView({block:'nearest'});};
    const origens=b=>(b.saldos||[]).map(x=>[(x.espaco||'')+'|'+x.estado,x.local+' · '+nomeEstado(x.estado)+' ('+x.quantidade+')']);
    const partir=v=>{const [esp,est]=String(v).split('|');return {espaco:esp||null,estado:est};};
    raiz.append(metrics([['Bens cadastrados',bens.length],['Unidades',bens.reduce((t,b)=>t+Number(b.total||0),0)],['Baixas registradas',(pat?.baixas||[]).length,'neutral']]));
    const linhas=bens.map(b=>[b.codigo,el('span',{},[el('strong',{text:b.descricao}),b.novo?el('small',{class:'muted',text:' · bem novo'}):null].filter(Boolean)),
      el('span',{text:(b.saldos||[]).map(x=>x.local+' · '+nomeEstado(x.estado)+': '+x.quantidade).join('; ')||'—'}),String(b.total),real(b.valor_aquisicao),
      el('div',{class:'gn-actions'},[
        gere&&b.total>0?acao('Transferir',async()=>abrir('Transferir · '+b.codigo,[form([
          sel('Origem (local · conservação)','origem',origens(b),origens(b)[0]?.[0]),field('Quantidade','quantidade','number','',{min:'1',step:'1',required:''}),
          sel('Destino','destino',locais),sel('Conservação no destino','estado',estados,'bom')],'Transferir',async v=>{const o=partir(v.origem);
          await mudar('zeladoria_bem_transferir',{bem:b.id,quantidade:Number(v.quantidade),espaco_origem:o.espaco,estado_origem:o.estado,
            espaco_destino:v.destino||null,estado_destino:v.estado},'Transferência registrada.');}),
          el('p',{class:'muted',text:'Registro informacional: o código do bem não muda e não há aprovação.'})])):null,
        gere&&b.total>0?acao('Baixar',async()=>abrir('Baixa definitiva · '+b.codigo,[form([
          sel('Origem (local · conservação)','origem',origens(b),origens(b)[0]?.[0]),field('Quantidade','quantidade','number','',{min:'1',step:'1',required:''}),
          field('Justificativa (obrigatória)','justificativa','text','',{required:'',minlength:'3',maxlength:'500'})],'Registrar baixa',async v=>{
          if(!confirm('Registrar a baixa definitiva? Pastor responsável, pastor do eixo Administração, Gestor e Master recebem ciência.'))return;const o=partir(v.origem);
          await mudar('zeladoria_bem_baixar',{bem:b.id,quantidade:Number(v.quantidade),espaco:o.espaco,estado:o.estado,justificativa:v.justificativa},'Baixa registrada.');}),
          el('p',{class:'muted',text:'Baixa não é empréstimo. Fica no registro permanente, sem aprovação prévia.'})])):null,
        gere?acao('Editar',async()=>abrir('Editar · '+b.codigo,[form([field('Descrição','descricao','text',b.descricao,{required:'',maxlength:'300'}),
          field('Valor de aquisição (opcional)','valor','number',b.valor_aquisicao??'',{min:'0',step:'0.01'}),
          el('label',{class:'gn-repertorio-caixa'},[el('input',{type:'checkbox',name:'novo',...(b.novo?{checked:''}:{})}),el('span',{text:'Bem novo'})])],'Salvar',
          async v=>{await mudar('zeladoria_bem_salvar',{bem:b.id,descricao:v.descricao,valor:v.valor===''?null:Number(v.valor),novo:v.novo==='on',saldos:null},'Bem atualizado.');})])):null,
        acao('Histórico',async()=>{const h=await rpc('zeladoria_bem_historico',{campus,bem:b.id});if(!isCurrent())return;
          abrir('Histórico · '+b.codigo,[table(['Data','Movimento','Qtd.','Origem','Destino','Justificativa','Responsável'],
            h.map(x=>[dataHora(x.em),{cadastro:'Cadastro',transferencia:'Transferência',baixa:'Baixa'}[x.tipo]||x.tipo,x.quantidade,x.origem||'—',x.destino||'—',x.justificativa||'—',x.autor||'—']))]);})
      ].filter(Boolean))]);
    raiz.append(panel('Bens patrimoniais',[table(['Código','Descrição','Local e conservação','Total','Valor','Ações'],linhas),slotP]));
    if(gere)raiz.append(panel('Cadastrar bem existente',[
      el('p',{class:'muted',text:'Cadastro institucional de bens que já estão no campus. Aquisição e doação ficam para o futuro Setor de Compras. Sem valor fictício: deixe em branco se não souber.'}),
      form([field('Descrição (distinga o modelo)','descricao','text','',{required:'',maxlength:'300'}),
        field('Valor de aquisição (opcional)','valor','number','',{min:'0',step:'0.01'}),
        el('label',{class:'gn-repertorio-caixa'},[el('input',{type:'checkbox',name:'novo'}),el('span',{text:'Bem novo'})]),
        sel('Local','local',locais),field('Quantidade em bom estado','bom','number','0',{min:'0',step:'1'}),
        field('Quantidade regular','regular','number','0',{min:'0',step:'1'}),field('Quantidade ruim','ruim','number','0',{min:'0',step:'1'})],'Cadastrar bem',
        async v=>{const saldos=estados.map(([k])=>({espaco:v.local||'',estado:k,quantidade:Number(v[k]||0)}));
          if(!saldos.some(x=>x.quantidade>0))throw new Error('Informe ao menos uma quantidade.');
          await mudar('zeladoria_bem_salvar',{bem:null,descricao:v.descricao,valor:v.valor===''?null:Number(v.valor),novo:v.novo==='on',saldos},'Bem cadastrado.');}),
      el('p',{class:'muted',text:'Outros locais: cadastre e use Transferir. O código é gerado automaticamente.'})]));
    if(!gere)raiz.append(el('p',{class:'muted',text:'Consulta. Cadastro, transferência e baixa são feitos pela liderança da Zeladoria.'}));
    raiz.append(panel('Baixas registradas',[table(['Data','Código','Descrição','Qtd.','Local · conservação','Justificativa','Responsável'],
      (pat?.baixas||[]).map(x=>[dataHora(x.em),x.codigo,x.descricao,x.quantidade,x.local+' · '+nomeEstado(x.estado),x.justificativa,x.autor||'—']))]));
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
