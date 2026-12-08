'use strict';
// A16 Z1 a Z5, A16-14, A16-15 (e Obreiro) · Zeladoria: estoque de consumo (A16-02), conferência mensal (A16-03) e extrato de necessidade de compra (A16-04),
// com designação de integrante para a contagem (A16 §perfis). O servidor decide o perfil (zeladoria_contexto): a liderança
// gere no Modo Gestão; o integrante designado conta na área pessoal; a supervisão só consulta. A tela reflete o que ele devolve.
(()=>{
const qtd=n=>n==null?'—':Number(n).toLocaleString('pt-BR-u-ca-gregory-nu-latn',{maximumFractionDigits:3});
const dataHora=v=>v?new Date(v).toLocaleString('pt-BR-u-ca-gregory-nu-latn',{dateStyle:'short',timeStyle:'short'}):'—';
const mes=d=>d?new Intl.DateTimeFormat('pt-BR-u-ca-gregory-nu-latn',{timeZone:'UTC',month:'long',year:'numeric'}).format(new Date(String(d).slice(0,10)+'T12:00:00Z')):'—';
const tipos={entrada:'Entrada',saida:'Saída',ajuste:'Ajuste',conferencia:'Conferência'};
const dataCurta=d=>d?String(d).slice(0,10).split('-').reverse().join('/'):'—';

// Estilos próprios mínimos, sobre os tokens do Design System (sem alterar folhas compartilhadas).
if(!document.getElementById('zeladoria-css'))document.head.append(Object.assign(document.createElement('style'),{id:'zeladoria-css',textContent:
  '.gn-zel-baixo{color:#b4231a;font-weight:700}body.dark .gn-zel-baixo{color:#ff9b8f}'+
  '.gn-zeladoria .gn-alerta{border-left:4px solid var(--genesis-orange);padding:10px 12px;margin:0 0 12px;background:var(--gn-selected)}'+
  '.gn-zel-contagem{width:7.5em;max-width:100%}'+
  '.gn-zel-texto{width:100%;box-sizing:border-box;font:inherit}.gn-zel-termo{white-space:pre-wrap;word-break:break-word;font:inherit;margin:0}'+
  '.gn-zel-termo-tela{max-width:760px;margin:0 auto}.gn-zel-termo-tela .gn-zel-termo{max-height:55vh;overflow:auto;padding:12px;border:1px solid var(--gn-border,#ccc);border-radius:8px}'}));

// A16 Z4 · Termo de responsabilidade (A16-10): bloqueia a navegação até o aceite ou a contestação pelo próprio responsável.
// A tela é chamada pelo app.js em toda renderização enquanto houver termo pendente; o servidor só aceita o próprio responsável.
window.genesisZeladoriaTermo=function({target,pendentes,ui,service,concluir,sair}){
  const {el,button,panel,field,form}=ui;const {rpc,notify,op}=service;
  const t=pendentes[0];
  const contestar=el('div',{});
  target.replaceChildren(el('div',{class:'gn-zel-termo-tela'},[
    el('div',{class:'gn-connect-title'},[el('h1',{text:'Termo de responsabilidade'}),el('p',{class:'muted',text:'Empréstimo '+t.codigo+(t.campus?' · '+t.campus:'')+(pendentes.length>1?' · '+pendentes.length+' termos pendentes':'')})]),
    panel('Leia antes de continuar',[
      el('p',{class:'muted',text:'Bens da igreja foram registrados sob sua responsabilidade. Para usar o sistema, aceite o termo ou conteste se a atribuição estiver errada.'}),
      el('pre',{class:'gn-zel-termo',text:t.texto}),
      el('div',{class:'gn-actions'},[
        button('Li e aceito o termo',async()=>{try{await rpc('zeladoria_termo_aceitar',{op:op(),termo:t.termo});notify('Termo aceito.');concluir();}catch(error){notify(error.message);}},false),
        button('Não reconheço este empréstimo',()=>{contestar.replaceChildren(form([field('Explique o motivo (a Zeladoria vai apurar)','motivo','text','',{required:'',minlength:'3',maxlength:'500'})],'Enviar contestação',async v=>{
          await rpc('zeladoria_termo_contestar',{op:op(),termo:t.termo,motivo:v.motivo});notify('Contestação enviada à Zeladoria. Ela não equivale a aceite.');concluir();}));}),
        button('Sair da conta',sair)]),
      contestar,
      el('p',{class:'muted',text:'Somente você pode aceitar. Precisa de ajuda? Procure a liderança da Zeladoria do seu campus.'})])]));
};

window.genesisZeladoria=async function({target,campus,local,ui,service,isCurrent,state}){
  const {el,button,panel,field,sel,form,moduleTabs,metrics,table}=ui;
  const {rpc,notify,op,reload}=service;
  const ctx=await rpc('zeladoria_contexto',{campus});
  if(!isCurrent())return;
  const raiz=el('div',{class:'gn-equipe gn-zeladoria'});
  target.replaceChildren(el('div',{class:'gn-connect-title gn-zel-cabecalho'},[el('h1',{text:'Zeladoria'}),el('p',{class:'muted',text:local})]),raiz);
  const pf=ctx?.perfil||{};
  if(!pf.gestor&&!pf.contagem&&!pf.entrega&&!pf.supervisor&&!pf.solicitante&&!pf.obreiro&&!pf.designa_obreiro){
    raiz.append(panel('Zeladoria',[el('p',{class:'muted',text:'Você não tem liderança, designação ou supervisão da Zeladoria neste campus.'})]));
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
  const estoque=pf.gestor||pf.contagem||pf.supervisor;
  // Obreiro (COMPLEMENTO OBREIRO): consulta operacional do estoque, sem conferência, inventário nem histórico.
  const soObreiro=pf.obreiro&&!estoque;
  const abas=estoque?[['estoque','Estoque','missao'],['conferencia','Conferência','agenda'],['inventario','Inventário','agenda']]:soObreiro?[['estoque','Estoque','missao']]:[];
  if(pf.gestor||pf.supervisor)abas.push(['patrimonio','Patrimônio','estrutura']);
  if(pf.gestor||pf.entrega||pf.supervisor)abas.push(['emprestimos','Empréstimos','pessoas']);
  if(pf.gestor||pf.supervisor||pf.solicitante||pf.obreiro)abas.push(['manutencao','Manutenção','producao']);
  if(pf.gestor||pf.supervisor||pf.obreiro)abas.push(['limpeza','Limpeza','agenda']);
  if(pf.gestor||pf.supervisor||pf.obreiro)abas.push(['ambientes','Ambientes','estrutura']);
  if(pf.gestor||pf.obreiro)abas.push(['mutiroes','Atividades','agenda']);
  if(pf.gestor||pf.obreiro)abas.unshift(['visao','Visão geral','geral']);
  if(pf.gestor)abas.push(['equipe','Designações','pessoas']);
  if(pf.designa_obreiro)abas.push(['obreiros','Obreiros','usuario']);
  const aba=abas.some(([id])=>id===state.aba)?state.aba:(pf.gestor||pf.obreiro?'visao':pf.supervisor?'estoque':pf.contagem?'conferencia':pf.entrega?'emprestimos':pf.solicitante?'manutencao':abas[0]?.[0]);
  const outraArea=['visao','emprestimos','manutencao','limpeza','mutiroes','ambientes','obreiros'].includes(aba);
  if(abas.length>1)raiz.append(moduleTabs('Zeladoria',aba,abas,id=>{state.aba=id;reload();}));
  if(soObreiro&&!outraArea)raiz.append(metrics([['Materiais',materiais.length],['No mínimo ou abaixo',abaixo.length,abaixo.length?undefined:'success']]));
  if(estoque&&!outraArea)raiz.append(metrics([['Materiais',materiais.length],['No mínimo ou abaixo',abaixo.length,abaixo.length?undefined:'success'],
    ['Conferência de '+mes(ctx.competencia),conf?.estado==='concluida'?'Concluída':conf?'Em andamento':ctx.conferencia_pendente?'Pendente':'Não iniciada',
      ctx.conferencia_pendente?undefined:conf?.estado==='concluida'?'success':'neutral']]));
  if(ctx.conferencia_pendente&&pf.gestor&&!outraArea)raiz.append(el('p',{class:'gn-alerta',role:'status',
    text:'A conferência mensal está pendente desde o dia '+ctx.dia_efetivo+'. O aviso permanece até a conclusão.'}));

  // A Agenda já determina quais ocorrências o perfil pode consultar no campus.
  async function consultarMutiroes(){
    const data=ctx.hoje;
    if(!data)return null;
    const ate=new Date(data+'T00:00:00Z');
    ate.setUTCDate(ate.getUTCDate()+41);
    const agenda=await rpc('agenda_consultar',{campus_alvo:campus,de:data,ate:ate.toISOString().slice(0,10)});
    const agora=new Date();
    return agenda.ocorrencias.filter(o=>o.fonte==='agenda'&&o.tipo==='Mutirão da Zeladoria'
      &&o.estado==='confirmada'&&new Date(o.inicio_utc)>=agora);
  }

  if(aba==='visao'){
    const painel = el('div',{role:'status','aria-busy':'true'});
    painel.textContent='Carregando indicadores…';
    raiz.append(painel);

    const consultas = [
      rpc('zeladoria_manutencoes',{campus}),
      rpc('zeladoria_ambientes',{campus}),
      rpc('zeladoria_limpeza',{campus}),
      consultarMutiroes()
    ];
    if(pf.gestor){
      consultas.push(rpc('zeladoria_emprestimos',{campus}),rpc('zeladoria_inventario',{campus,inventario:null}));
    }
    const resultados=await Promise.allSettled(consultas);
    if(!isCurrent())return;
    const [man,amb,limpeza,mutiroes,emp,inv]=resultados.map(r=>r.status==='fulfilled'?r.value:null);
    const manutencoes=man?.total_pendentes;
    const suspensos=amb?.espacos?.filter(e=>e.suspenso).length;
    const abertas=emp?.emprestimos?.filter(e=>e.estado!=='encerrado'&&e.itens?.some(i=>Number(i.pendente)>0)).length;
    const ordinarias=limpeza?.ocorrencias?.filter(o=>!o.cancelada&&o.inicio>=limpeza.agora).length;
    const inventario=({nao_iniciado:'Não iniciado',em_andamento:'Em andamento',encerrado:'Encerrado',atraso:'Em atraso'})[inv?.situacao];
    const acesso=(id)=>{state.aba=id;if(id==='inventario')state.inventario=null;return reload();};
    const cards=[
      ['Materiais no mínimo ou abaixo',abaixo.length,'Estoque','estoque'],
      ['Manutenções pendentes',manutencoes,'Manutenção','manutencao'],
      ['Ambientes suspensos',suspensos,'Ambientes','ambientes'],
      ...(pf.gestor?[
        ['Empréstimos com saldo aberto',abertas,'Empréstimos','emprestimos'],
        ['Inventário semestral',inventario,'Inventário','inventario']
      ]:[]),
      ['Próximas atividades de limpeza',ordinarias==null||mutiroes==null?null:ordinarias+mutiroes.length,'Limpeza','limpeza']
    ];
    const indicadores=el('div',{class:'gn-stats gn-zel-indicadores'},cards.map(([rotulo,valor,atalho,id])=>
      el('div',{class:'gn-stat','data-tone':valor==null?'neutral':id==='limpeza'||id==='inventario'?'neutral':valor?'orange':'success'},[
        el('span',{text:rotulo}),el('strong',{text:valor==null?'Indisponível':String(valor)}),
        acao('Abrir '+atalho,()=>acesso(id)),
        id==='limpeza'?acao('Abrir Atividades',()=>acesso('mutiroes')):null
      ])));
    const avisos=[
      abaixo.length?'Há materiais no mínimo ou abaixo.':null,
      suspensos?'Há ambientes suspensos. Consulte a situação antes de usá-los.':null,
      pf.gestor&&ctx.conferencia_pendente?'A conferência mensal de estoque está pendente.':null,
      pf.gestor&&inv?.situacao==='atraso'?'O inventário semestral está em atraso.':null
    ].filter(Boolean);
    painel.removeAttribute('aria-busy');
    painel.removeAttribute('role');
    painel.replaceChildren(panel(pf.gestor?'Visão geral da Zeladoria':'Painel operacional do Obreiro',[
      indicadores,el('p',{class:'muted',text:'Próximas atividades nos próximos 42 dias, incluindo hoje.'}),
      resultados.some(r=>r.status==='rejected')?el('p',{class:'gn-alerta',role:'status',text:'Alguns indicadores não puderam ser consultados.'}):null
    ]));
    if(avisos.length)raiz.append(panel('Atenção', [el('ul',{},avisos.map(text=>el('li',{text})))]));
  }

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
    raiz.append(panel('Materiais de consumo',[table(['Material','Unidade','Saldo','Mínimo','Ações'],linhas),slot,
      soObreiro?el('p',{class:'muted',text:'Consulta de Obreiro. Movimentações e conferências são feitas pela liderança da Zeladoria.'}):null].filter(Boolean)));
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

  if(aba==='emprestimos'&&(pf.gestor||pf.entrega||pf.supervisor)){
    // A16 Z4 · Empréstimos (A16-09 a A16-11): registro com responsável Genesiano, termo, devoluções e lembrete cordial.
    const emp=await rpc('zeladoria_emprestimos',{campus});
    if(!isCurrent())return;
    const ep=emp?.perfil||{};
    const opera=ep.gestor||ep.entrega;
    const lista=emp?.emprestimos||[];
    const estados=[['bom','Bom'],['regular','Regular'],['ruim','Ruim']];
    const nomeEstado=v=>(estados.find(x=>x[0]===v)||[,v])[1];
    const situacao={aguardando_aceite:'Aguardando aceite',ativo:'Ativo',contestado:'Contestado',encerrado:'Encerrado'};
    const slotE=el('div',{});
    const abrir=(titulo,filhos)=>{slotE.replaceChildren(panel(titulo,filhos));slotE.scrollIntoView({block:'nearest'});};
    const ativos=lista.filter(e=>e.estado!=='encerrado');
    raiz.append(metrics([['Empréstimos em aberto',ativos.length],['Aguardando aceite',ativos.filter(e=>e.estado==='aguardando_aceite').length,'neutral'],
      ['Contestados',ativos.filter(e=>e.estado==='contestado').length,ativos.some(e=>e.estado==='contestado')?undefined:'success'],
      ['Com devolução vencida',ativos.filter(e=>e.atrasado).length,ativos.some(e=>e.atrasado)?undefined:'success']]));
    const lembrete=e=>{
      const bens=(e.itens||[]).filter(i=>i.pendente>0).map(i=>i.descricao+': '+i.pendente).join('; ');
      return 'Olá, '+String(e.responsavel?.nome||'').split(' ')[0]+'! A paz! Tudo bem? Passando apenas para lembrar, com carinho, dos materiais da nossa igreja que estão sob sua responsabilidade ('+bens+'). A previsão de devolução era '+dataCurta(e.previsao)+'. Quando puder, nos informe se precisa de mais algum tempo ou se podemos combinar a devolução. Muito obrigado pelo cuidado e por servir conosco! Zeladoria | Gênesis Church.';
    };
    const linhas=lista.map(e=>[e.codigo,el('span',{},[el('strong',{text:e.responsavel?.nome||'—'}),el('small',{class:'muted',text:' · '+e.destino})]),
      e.finalidade,dataCurta(e.data),e.previsao?dataCurta(e.previsao):'Indeterminado',
      el('span',{class:e.atrasado||e.estado==='contestado'?'gn-zel-baixo':'',text:(situacao[e.estado]||e.estado)+(e.atrasado?' · vencido':'')}),
      el('div',{class:'gn-actions'},[
        acao('Detalhes',async()=>abrir('Empréstimo '+e.codigo,detalhe(e))),
        e.atrasado?acao('Lembrete',async()=>abrir('Lembrete · '+e.codigo,copiavel(lembrete(e),'Copie e envie manualmente ao responsável. Nada é enviado automaticamente.'))):null
      ].filter(Boolean))]);
    function copiavel(texto,ajuda){
      const area=el('textarea',{class:'gn-zel-texto',readonly:'',rows:'7'});area.value=texto;
      return [area,el('div',{class:'gn-actions'},[button('Copiar texto',async()=>{try{await navigator.clipboard.writeText(texto);notify('Texto copiado.');}catch{area.select();notify('Selecione e copie o texto.');}})]),el('p',{class:'muted',text:ajuda})];
    }
    function detalhe(e){
      const termoAtual=(e.termos||[]).filter(t=>!t.substituido_em).slice(-1)[0];
      const blocos=[
        el('p',{},[el('strong',{text:'Destino: '}),e.destino,el('br'),el('strong',{text:'Entrega: '}),(e.entregue_por||'—')+' · '+dataCurta(e.data),el('br'),
          el('strong',{text:'Previsão: '}),e.previsao?dataCurta(e.previsao):'prazo indeterminado']),
        table(['Código','Bem','Local','Conservação','Qtd.','Devolvido','Pendente','Observações','Ação'],(e.itens||[]).map(i=>[i.codigo,i.descricao,i.local,nomeEstado(i.estado),i.quantidade,i.devolvido,i.pendente,i.observacao||'—',
          opera&&i.pendente>0&&e.estado!=='encerrado'?acao('Registrar devolução',async()=>abrir('Devolução · '+e.codigo+' · '+i.codigo,[form([
            field('Quantidade devolvida','quantidade','number',String(i.pendente),{min:'1',max:String(i.pendente),step:'1',required:''}),
            sel('Conservação na devolução','estado',estados,i.estado),field('Novos danos ou observações (opcional)','observacao','text','',{maxlength:'300'})],'Registrar devolução',
            async v=>{await mudar('zeladoria_emprestimo_devolver',{item:i.id,quantidade:Number(v.quantidade),estado:v.estado,observacao:v.observacao||null},'Devolução registrada.');}),
            el('p',{class:'muted',text:'Pendente: '+i.pendente+'. Dano ou extravio não gera baixa automática; trate pelo Patrimônio.'})])):'—']))
      ];
      const devol=(e.itens||[]).flatMap(i=>(i.devolucoes||[]).map(d=>[dataHora(d.em),i.codigo,d.quantidade,nomeEstado(d.estado),d.observacao||'—',d.conferente||'—']));
      if(devol.length)blocos.push(el('h3',{text:'Devoluções'}),table(['Data','Código','Qtd.','Conservação','Observações','Conferente'],devol));
      blocos.push(el('h3',{text:'Termos'}),table(['Versão','Responsável','Gerado','Situação'],(e.termos||[]).map(t=>['v'+t.versao,t.responsavel,dataHora(t.gerado_em),
        t.aceite_em?'Aceito em '+dataHora(t.aceite_em):t.contestado_em?'Contestado: '+t.contestacao:t.substituido_em?'Substituído: '+t.substituicao_motivo:'Aguardando aceite'])));
      if(termoAtual)blocos.push(el('details',{},[el('summary',{text:'Texto do termo v'+termoAtual.versao}),el('pre',{class:'gn-zel-termo',text:termoAtual.texto})]));
      if(ep.gestor&&e.estado!=='encerrado'&&termoAtual&&!termoAtual.aceite_em)blocos.push(el('h3',{text:'Corrigir responsável'}),
        el('p',{class:'muted',text:'Use quando a atribuição estiver errada (por exemplo, após contestação). Gera novo termo; o anterior fica no histórico.'}),
        buscaPessoa('corrigir',async p=>{const motivo=prompt('Motivo da correção:');if(!motivo)return;
          await mudar('zeladoria_emprestimo_corrigir',{emprestimo:e.id,responsavel:p.id,motivo},'Responsável corrigido. Novo termo enviado.');}));
      return blocos;
    }
    function buscaPessoa(chave,escolher){
      const resultado=el('div',{});
      return el('div',{},[form([field('Nome do Genesiano','busca','search',state['busca_'+chave]||'',{required:'',minlength:'2'})],'Buscar',async v=>{
        state['busca_'+chave]=v.busca;
        const r=await rpc('zeladoria_emp_pessoas',{campus,busca:v.busca});if(!isCurrent())return;
        resultado.replaceChildren(r.length?table(['Genesiano',''],r.map(p=>[p.nome,acao('Selecionar',async()=>escolher(p),false)])):el('p',{class:'muted',text:'Nenhum Genesiano do campus encontrado.'}));
      }),resultado]);
    }
    raiz.append(panel('Empréstimos',[table(['Código','Responsável · destino','Finalidade','Data','Previsão','Situação','Ações'],linhas),slotE,
      lista.length?null:el('p',{class:'muted',text:'Nenhum empréstimo registrado neste campus.'})].filter(Boolean)));
    if(opera){
      const novo=state.novoEmprestimo||(state.novoEmprestimo={responsavel:null,destino:'ministerio',itens:[]});
      const disp=emp?.disponiveis||[];
      const chave=d=>d.bem+'|'+(d.espaco||'')+'|'+d.estado;
      const reservado=k=>novo.itens.filter(i=>i.chave===k).reduce((t,i)=>t+i.quantidade,0);
      const opcoes=disp.map(d=>[chave(d),d.codigo+' · '+d.descricao+' · '+d.local+' · '+nomeEstado(d.estado)+' (disponível '+(d.disponivel-reservado(chave(d)))+')']);
      const passos=[el('h3',{text:'1. Responsável'}),
        novo.responsavel?el('p',{},[el('strong',{text:novo.responsavel.nome}),' ',acao('Trocar',async()=>{novo.responsavel=null;await reload();})])
          :buscaPessoa('novo',async p=>{novo.responsavel=p;await reload();}),
        el('h3',{text:'2. Bens'}),
        novo.itens.length?table(['Bem','Qtd.','Observações',''],novo.itens.map((i,n)=>[i.rotulo,i.quantidade,i.observacao||'—',
          acao('Remover',async()=>{novo.itens.splice(n,1);await reload();})])):el('p',{class:'muted',text:'Nenhum bem incluído.'}),
        opcoes.length?form([sel('Bem (local · conservação)','linha',opcoes,opcoes[0][0]),field('Quantidade','quantidade','number','1',{min:'1',step:'1',required:''}),
          field('Danos ou desgastes existentes (opcional)','observacao','text','',{maxlength:'300',placeholder:'Ex.: riscada no encosto'})],'Incluir bem',async v=>{
            const d=disp.find(x=>chave(x)===v.linha);const q=Number(v.quantidade);
            if(!d||q<1||q>d.disponivel-reservado(v.linha))throw new Error('Quantidade maior que a disponível.');
            novo.itens.push({chave:v.linha,bem:d.bem,espaco:d.espaco||'',estado:d.estado,quantidade:q,observacao:v.observacao||null,rotulo:d.codigo+' · '+d.descricao+' · '+nomeEstado(d.estado)});
            await reload();}):el('p',{class:'muted',text:'Nenhum bem disponível para empréstimo. Cadastre bens no Patrimônio.'}),
        el('p',{class:'muted',text:'Para grupos com condições diferentes (ex.: 8 bons e 2 riscados), inclua cada grupo separadamente.'}),
        el('h3',{text:'3. Destino e prazo'}),
        el('div',{class:'gn-actions'},[['ministerio','Ministério'],['gc','GC'],['externo','Externo']].map(([k,t])=>
          button(t,async()=>{novo.destino=k;await reload();},novo.destino!==k))),
        form([
          novo.destino==='ministerio'?sel('Ministério','componente',(emp.ministerios||[]).map(m=>[m.id,m.nome]),emp.ministerios?.[0]?.id):null,
          novo.destino==='gc'?((emp.gcs||[]).length?sel('GC','gc',emp.gcs.map(g=>[g.id,g.nome]),emp.gcs[0].id):el('p',{class:'muted',text:'Nenhum GC ativo neste campus.'})):null,
          novo.destino==='externo'?field('Destinatário externo (ex.: igreja receptora)','destinatario','text','',{required:'',minlength:'3',maxlength:'200'}):null,
          field('Finalidade','finalidade','text','',{required:'',minlength:'3',maxlength:'500'}),
          field('Data do empréstimo','data','date',emp.hoje||'',{required:''}),
          field('Previsão de devolução (vazio = prazo indeterminado)','previsao','date','',{})].filter(Boolean),'Registrar empréstimo e gerar termo',async v=>{
            if(!novo.responsavel)throw new Error('Selecione o Genesiano responsável.');
            if(!novo.itens.length)throw new Error('Inclua ao menos um bem.');
            await mudar('zeladoria_emprestimo_registrar',{responsavel:novo.responsavel.id,destino_tipo:novo.destino,componente:v.componente||null,gc:v.gc||null,
              destinatario:v.destinatario||null,finalidade:v.finalidade,data_emprestimo:v.data||null,previsao:v.previsao||null,
              itens:novo.itens.map(i=>({bem:i.bem,espaco:i.espaco,estado:i.estado,quantidade:i.quantidade,observacao:i.observacao}))},
              'Empréstimo registrado. O responsável precisa aceitar o termo no próximo acesso.');
            state.novoEmprestimo=null;await reload();}),
        el('p',{class:'muted',text:'O responsável assume o termo; quem registra é o responsável pela entrega. O termo só pode ser aceito pelo próprio responsável.'})];
      raiz.append(panel('Novo empréstimo',passos));
    } else raiz.append(el('p',{class:'muted',text:'Consulta. Empréstimos e devoluções são registrados pela liderança da Zeladoria ou por integrante designado.'}));
  }

  if(aba==='manutencao'&&(pf.gestor||pf.supervisor||pf.solicitante||pf.obreiro)){
    // A16 Z5 · Inspeções, solicitações e manutenção preventiva (A16-12, A16-13). Triagem e fluxo só pela liderança ou Master;
    // lideranças dos demais ministérios registram e acompanham as próprias solicitações (A10 §20); a supervisão consulta.
    const man=await rpc('zeladoria_manutencoes',{campus});
    if(!isCurrent())return;
    const mp=man?.perfil||{};
    const lista=man?.manutencoes||[];
    const prioridades=[['normal','Normal'],['urgente','Urgente'],['critica','Crítica']];
    const situacoes=[['pendente','Pendente'],['encaminhada','Encaminhada'],['em_execucao','Em execução'],['concluida','Concluída'],['cancelada','Cancelada']];
    const recorrencias=[['mensal','Mensal'],['trimestral','Trimestral'],['semestral','Semestral'],['anual','Anual']];
    const nome=(l,v)=>(l.find(x=>x[0]===v)||[,v||'—'])[1];
    const origens={inspecao:'Inspeção',solicitacao:'Solicitação',preventiva:'Preventiva'};
    const locais=[['','Templo'],...(man?.espacos||[]).map(e=>[e.id,e.nome])];
    const abertas=lista.filter(m=>!['concluida','cancelada'].includes(m.estado));
    const amplo=mp.gestor||mp.supervisor||mp.obreiro;
    const inspeciona=mp.gestor||mp.obreiro;
    const registra=inspeciona||mp.solicitante;
    const slotM=el('div',{});
    const abrirM=(titulo,filhos)=>{slotM.replaceChildren(panel(titulo,filhos));slotM.scrollIntoView({block:'nearest'});};
    raiz.append(metrics([['Manutenções pendentes',abertas.length,abertas.length?undefined:'success'],
      ['Críticas',abertas.filter(m=>m.prioridade==='critica').length,abertas.some(m=>m.prioridade==='critica')?undefined:'success'],
      ['Urgentes',abertas.filter(m=>m.prioridade==='urgente').length,'neutral'],
      ['Encaminhadas ou em execução',abertas.filter(m=>['encaminhada','em_execucao'].includes(m.estado)).length,'neutral']]));
    function historico(m){
      return table(['Data','Situação','Prioridade','Responsável','Descrição','Por'],(m.eventos||[]).map(v=>[dataHora(v.em),
        (v.estado_anterior&&v.estado_anterior!==v.estado?nome(situacoes,v.estado_anterior)+' → ':'')+nome(situacoes,v.estado),
        (v.prioridade_anterior&&v.prioridade_anterior!==v.prioridade?nome(prioridades,v.prioridade_anterior)+' → ':'')+nome(prioridades,v.prioridade),
        v.responsavel||'—',v.observacao||'—',v.autor||'—']));
    }
    function detalheM(m){
      const blocos=[el('p',{},[el('strong',{text:origens[m.origem]||m.origem}),' · '+m.local+(m.equipamento?' · '+m.equipamento:'')+(m.solicitante?' · por '+m.solicitante:''),el('br'),m.descricao]),
        m.anterior?el('p',{class:'muted',text:'Reincidência de '+m.anterior+'.'}):null,
        m.resolucao?el('p',{},[el('strong',{text:(m.estado==='cancelada'?'Motivo do cancelamento: ':'Resolução: ')}),m.resolucao]):null,
        el('h3',{text:'Histórico'}),historico(m)];
      if(mp.gestor&&!['concluida','cancelada'].includes(m.estado))blocos.push(el('h3',{text:'Atualizar'}),form([
        sel('Situação','estado',situacoes,m.estado),sel('Prioridade','prioridade',prioridades,m.prioridade),
        field('Responsável pelo encaminhamento','responsavel','text',m.responsavel||'',{maxlength:'160',placeholder:'Ex.: equipe técnica, eletricista'}),
        field('Descrição da atualização (obrigatória para concluir ou cancelar)','observacao','text','',{maxlength:'500'})],'Salvar atualização',async v=>{
          await mudar('zeladoria_manutencao_atualizar',{manutencao:m.id,estado:v.estado,prioridade:v.prioridade,responsavel:v.responsavel||null,observacao:v.observacao||null},
            ['concluida','cancelada'].includes(v.estado)?'Manutenção encerrada. O solicitante foi avisado.':'Manutenção atualizada.');}),
        el('p',{class:'muted',text:'Concluída e Cancelada encerram a manutenção; o histórico não é reaberto. Registro não equivale a aprovação financeira.'}));
      // Reincidência: novo registro com referência à manutenção encerrada; o histórico anterior não é alterado.
      if(registra&&['concluida','cancelada'].includes(m.estado))blocos.push(el('h3',{text:'O problema voltou?'}),
        formRegistro(m,'Registrar reincidência'),
        el('p',{class:'muted',text:'Gera um novo registro ligado a '+m.codigo+'. A manutenção encerrada permanece como está.'}));
      return blocos.filter(Boolean);
    }
    const linhas=lista.map(m=>[m.codigo,el('span',{},[el('strong',{text:m.titulo}),el('small',{class:'muted',text:' · '+m.local+(m.equipamento?' · '+m.equipamento:'')})]),
      origens[m.origem]||m.origem,
      el('span',{class:m.prioridade==='critica'&&!['concluida','cancelada'].includes(m.estado)?'gn-zel-baixo':'',text:nome(prioridades,m.prioridade)}),
      nome(situacoes,m.estado)+(m.responsavel?' · '+m.responsavel:''),dataCurta(m.criado_em),
      acao('Detalhes',async()=>abrirM('Manutenção '+m.codigo,detalheM(m)))]);
    raiz.append(panel(amplo?'Inspeções e manutenção':'Minhas solicitações de manutenção',[
      table(['Código','Problema · local','Origem','Prioridade','Situação','Registro','Ações'],linhas),slotM,
      lista.length?null:el('p',{class:'muted',text:amplo?'Nenhuma manutenção registrada neste campus.':'Você ainda não registrou solicitações neste campus.'})].filter(Boolean)));
    function formRegistro(anterior,rotulo){
      return form([
        field('Problema identificado','titulo','text',anterior?anterior.titulo:'',{required:'',minlength:'3',maxlength:'160',placeholder:'Ex.: ar-condicionado não refrigera'}),
        sel('Ambiente','espaco',locais,anterior?.espaco||''),
        field('Equipamento (opcional)','equipamento','text',anterior?.equipamento||'',{maxlength:'160'}),
        sel('Prioridade','prioridade',prioridades,anterior?.prioridade||'normal'),
        field('Descrição objetiva','descricao','text','',{required:'',minlength:'3',maxlength:'2000'})],rotulo,async v=>{
          await mudar('zeladoria_manutencao_registrar',{espaco:v.espaco||null,equipamento:v.equipamento||null,titulo:v.titulo,descricao:v.descricao,prioridade:v.prioridade,
            anterior:anterior?.id||null},anterior?'Reincidência registrada.':inspeciona?'Inspeção registrada.':'Solicitação enviada à Zeladoria.');});
    }
    if(registra)raiz.append(panel(inspeciona?'Registrar inspeção':'Solicitar manutenção à Zeladoria',[formRegistro(null,inspeciona?'Registrar inspeção':'Enviar solicitação'),
      el('p',{class:'muted',text:'Sem fotos nesta etapa. A Zeladoria faz a triagem, pode reclassificar a prioridade e avisa quando resolver.'})]));
    if(amplo){
      const prev=man?.preventivas||[];
      const slotP=el('div',{});
      const formPrev=(p)=>form([field('Serviço','servico','text',p?.servico||'',{required:'',minlength:'3',maxlength:'160',placeholder:'Ex.: revisão do ar-condicionado'}),
        sel('Ambiente','espaco',locais,p?.espaco||''),sel('Recorrência','recorrencia',recorrencias,p?.recorrencia||'mensal'),
        field('Data da primeira execução','inicio','date',p?.inicio||man?.hoje||'',{required:''})],p?'Salvar recorrência':'Programar recorrência',async v=>{
          await mudar('zeladoria_preventiva_salvar',{preventiva:p?.id||null,servico:v.servico,espaco:v.espaco||null,recorrencia:v.recorrencia,inicio:v.inicio},
            p?'Recorrência atualizada.':'Recorrência programada.');});
      raiz.append(panel('Manutenção preventiva',[
        table(['Serviço','Ambiente','Recorrência','Próxima data',mp.gestor?'Ações':''],prev.map(p=>[p.servico,p.local,nome(recorrencias,p.recorrencia),dataCurta(p.proxima_data),
          mp.gestor?el('div',{class:'gn-actions'},[acao('Editar',async()=>{slotP.replaceChildren(formPrev(p));}),
            acao('Encerrar',async()=>{if(!confirm('Encerrar a recorrência "'+p.servico+'"? O histórico das manutenções geradas permanece.'))return;
              await mudar('zeladoria_preventiva_encerrar',{preventiva:p.id},'Recorrência encerrada.');})]):''])),
        prev.length?null:el('p',{class:'muted',text:'Nenhuma recorrência programada.'}),slotP,
        mp.gestor?formPrev(null):null,
        el('p',{class:'muted',text:'Na data, o sistema cria uma manutenção pendente e avisa a liderança, uma única vez. Suspensões de ambiente ficam na aba Ambientes.'})].filter(Boolean)));
    }
    if(!mp.gestor)raiz.append(el('p',{class:'muted',text:mp.obreiro?'Obreiro: registra inspeções e acompanha. A triagem e o encaminhamento são feitos pela liderança da Zeladoria.'
      :mp.supervisor?'Consulta. A triagem e o encaminhamento são feitos pela liderança da Zeladoria.':'A Zeladoria conduz a resolução; acompanhe a situação aqui.'}));
  }

  if(aba==='mutiroes'&&pf.obreiro&&!pf.gestor){
    const atividades=await consultarMutiroes();
    if(!isCurrent())return;
    raiz.append(panel('Próximos mutirões',[
      ...(atividades?.length?atividades.map(o=>el('div',{},[
        el('strong',{text:o.titulo}),
        el('p',{text:String(o.inicio_local).slice(0,16).replace('T',' · ')+' · '+o.descricao})
      ])):[el('p',{class:'muted',text:atividades?'Nenhum mutirão no período.':'Consulta indisponível.'})])
    ]));
  }

  if(aba==='mutiroes'&&pf.gestor){
    const dados=await rpc('zeladoria_mutirao_gestao',{campus});
    if(!isCurrent())return;
    const detalhe=el('div',{});
    const hoje=v=>String(v||'').slice(0,16);
    function editar(m){
      const escolhidos=new Set(m?.espacos||[]);
      const locais=el('fieldset',{},[el('legend',{text:'Locais'}),
        ...dados.espacos.map(e=>el('label',{},[
          el('input',{type:'checkbox',checked:escolhidos.has(e.id)?'':null,onchange:ev=>{
            if(ev.target.checked)escolhidos.add(e.id);else escolhidos.delete(e.id);
          }}),e.nome
        ]))]);
      detalhe.replaceChildren(panel(m?'Editar mutirão':'Novo mutirão',[
        form([field('Nome','nome','text',m?.nome||'',{required:'',minlength:'3',maxlength:'140'}),
          field('Início no horário do campus','inicio','datetime-local',hoje(m?.inicio),{required:''}),
          field('Fim no horário do campus','fim','datetime-local',hoje(m?.fim),{required:''}),locais],
        'Salvar mutirão',v=>mudar('zeladoria_mutirao_salvar',
          {alvo:m?.id||null,nome:v.nome,inicio:v.inicio,fim:v.fim,locais:[...escolhidos]},'Mutirão salvo.'))
      ]));
      detalhe.scrollIntoView({block:'nearest'});
    }
    function inscritos(m){
      detalhe.replaceChildren(panel('Inscrições · '+m.nome,[
        ...(m.inscritos.length?m.inscritos.map(i=>el('p',{},[
          el('strong',{text:i.nome}),i.presente?' · Presença registrada':' · Inscrito',
          m.futuro||m.cancelado?null:acao(i.presente?'Retirar presença':'Registrar presença',async()=>{
            await mudar('zeladoria_mutirao_presenca',{alvo:m.id,pessoa:i.id,presente:!i.presente},'Frequência atualizada.');
          })
        ])):[el('p',{class:'muted',text:'Ainda sem inscrições.'})])
      ]));
      detalhe.scrollIntoView({block:'nearest'});
    }
    function convite(m){
      const url=new URL('/',location.origin);
      url.searchParams.set('mutirao',m.id);
      const texto=[m.nome,m.campus+' · '+m.locais,
        'Data: '+m.inicio.slice(0,10).split('-').reverse().join('/'),
        'Horário do campus: '+m.inicio.slice(11,16)+' até '+m.fim.slice(11,16)
          +(m.fim.slice(0,10)!==m.inicio.slice(0,10)?' de '+m.fim.slice(0,10).split('-').reverse().join('/'):''),
        'Inscrição no Modo Genesiano: '+url.href].join('\n');
      detalhe.replaceChildren(panel('Convite para WhatsApp',[
        el('pre',{class:'gn-extract',text:texto}),
        acao('Copiar convite',async()=>{await navigator.clipboard.writeText(texto);notify('Convite para WhatsApp copiado.');}),
        el('a',{href:'https://wa.me/?text='+encodeURIComponent(texto),target:'_blank',rel:'noopener noreferrer',text:'Abrir no WhatsApp'})
      ]));
      detalhe.scrollIntoView({block:'nearest'});
    }
    raiz.append(panel('Mutirões',[acao('Novo mutirão',()=>editar(null),false),
      ...(dados.mutiroes.length?dados.mutiroes.map(m=>panel(m.nome,[
        el('p',{text:hoje(m.inicio).replace('T',' · ')+'–'+hoje(m.fim).replace('T',' · ')+' · '+m.locais}),
        el('p',{class:'muted',text:m.cancelado?'Cancelado':m.inscritos.length+' inscrição(ões)'}),
        el('div',{class:'gn-actions'},[acao('Ver inscrições',()=>inscritos(m)),
          m.futuro&&!m.cancelado?acao('Editar',()=>editar(m)):null,
          m.futuro&&!m.cancelado?acao('Convite para WhatsApp',()=>convite(m)):null,
          m.futuro&&!m.cancelado?acao('Cancelar mutirão',async()=>{
            if(confirm('Cancelar '+m.nome+'? As inscrições ficam no histórico.'))
              await mudar('zeladoria_mutirao_salvar',{alvo:m.id,nome:null,inicio:null,fim:null,locais:null,cancelar:true},'Mutirão cancelado.');
          }):null])
      ])):[el('p',{class:'muted',text:'Nenhum mutirão cadastrado.'})]),detalhe]));
  }

  if(aba==='limpeza'&&(pf.gestor||pf.supervisor||pf.obreiro)){
    // A16-15 · Limpeza ordinária. Equipes recorrentes com composição editável, líder funcional e ambientes; datas na Agenda
    // institucional (série + revisão por ocorrência, sem reescrever o passado). Sem escala de serviço nem vínculo ministerial.
    const lp=await rpc('zeladoria_limpeza',{campus});
    if(!isCurrent())return;
    const g=lp?.perfil?.gestor;
    const equipes=lp?.equipes||[];
    const ocs=lp?.ocorrencias||[];
    const quando=v=>v?String(v).slice(0,10).split('-').reverse().join('/'):'—';
    const hora=v=>v?String(v).slice(11,16):'';
    const freq=[['semanal','Semanal'],['quinzenal','Quinzenal'],['mensal','Mensal (mesmo dia do mês)'],['diaria','Diária'],['personalizada','A cada N dias'],['unica','Única']];
    const freqNome=(f,n)=>f==='personalizada'?'A cada '+n+' dias':(freq.find(x=>x[0]===f)||[,f])[1];
    const slotL=el('div',{});
    const abrirL=(titulo,filhos)=>{slotL.replaceChildren(panel(titulo,filhos));slotL.scrollIntoView({block:'nearest'});};
    raiz.append(metrics([['Equipes de limpeza',equipes.length],['Próximas limpezas',ocs.filter(o=>!o.cancelada).length,'neutral'],
      ['Equipes sem líder',equipes.filter(e=>!e.integrantes.some(i=>i.lider)).length,equipes.some(e=>!e.integrantes.some(i=>i.lider))?undefined:'success']]));
    function alterar(o){
      abrirL('Alterar ocorrência · '+o.nome+' · '+quando(o.inicio),[
        form([field('Novo início','inicio','datetime-local',o.inicio,{required:''}),field('Novo fim','fim','datetime-local',o.fim,{required:''}),
          field('Motivo','motivo','text','',{required:'',minlength:'3',maxlength:'300'})],'Salvar novo horário',async v=>{
          await mudar('zeladoria_limpeza_ocorrencia',{equipe:o.equipe,atividade:o.atividade,data_original:o.data_original,inicio:v.inicio,fim:v.fim,cancelar:false,motivo:v.motivo},'Horário alterado só nesta ocorrência.');}),
        form([field('Motivo do cancelamento','motivo','text','',{required:'',minlength:'3',maxlength:'300'})],'Cancelar esta ocorrência',async v=>{
          if(!confirm('Cancelar somente esta ocorrência? As demais seguem a programação.'))return;
          await mudar('zeladoria_limpeza_ocorrencia',{equipe:o.equipe,atividade:o.atividade,data_original:o.data_original,inicio:null,fim:null,cancelar:true,motivo:v.motivo},'Ocorrência cancelada.');}),
        el('p',{class:'muted',text:'A alteração vale só para esta data; as ocorrências passadas não mudam.'})]);
    }
    // A16-17 · Líder funcional e frequência: líder por data (liderança), frequência registrada pelo líder da data
    // (presença, ausência justificada, ausência não justificada) e supervisão. Sem punição automática.
    const situacoes=[['','Sem registro'],['presente','Presente'],['ausencia_justificada','Ausência justificada'],['ausencia_nao_justificada','Ausência não justificada']];
    const situacaoNome=v=>(situacoes.find(x=>x[0]===v)||[,'Sem registro'])[1];
    async function abrirFrequencia(o){
      const f=await rpc('zeladoria_limpeza_frequencia',{campus,equipe:o.equipe,atividade:o.atividade,data_original:o.data_original});
      if(!isCurrent())return;
      const integ=f.integrantes||[];
      const filhos=[el('p',{text:quando(f.inicio)+' · '+hora(f.inicio)+'–'+hora(f.fim)+' · líder desta data: '+(f.lider||'não definido')
        +(f.lider_ocorrencia?' (designado para esta data)':'')+(f.cancelada?' · cancelada':'')})];
      if(f.pode_designar)filhos.push(el('h3',{text:'Líder desta data'}),
        form([sel('Líder','pessoa',[['','Líder da equipe (padrão)'],...integ.map(i=>[i.pessoa,i.nome])],f.lider_ocorrencia?f.lider_pessoa:'')],'Definir líder desta data',async v=>{
          await mudar('zeladoria_limpeza_lider_ocorrencia',{equipe:f.equipe_id,atividade:f.atividade,data_original:f.data_original,pessoa:v.pessoa||null},
            v.pessoa?'Líder definido somente para esta data.':'Esta data volta ao líder da equipe.');}),
        el('p',{class:'muted',text:'Vale só para esta data. Qualquer integrante pode ser o líder, sem vínculo com a Zeladoria.'}));
      filhos.push(el('h3',{text:'Frequência'}));
      if(f.pode_registrar)filhos.push(form(integ.flatMap(i=>[sel(i.nome+(i.lider?' · líder':''),'s_'+i.pessoa,situacoes,i.situacao||''),
          field('Justificativa (opcional)','j_'+i.pessoa,'text',i.justificativa||'',{maxlength:'300'})]),'Salvar frequência',async v=>{
        const registros=integ.filter(i=>v['s_'+i.pessoa]).map(i=>({pessoa:i.pessoa,situacao:v['s_'+i.pessoa],justificativa:v['j_'+i.pessoa]||null}));
        if(!registros.length)throw new Error('Marque a situação de pelo menos um integrante.');
        await mudar('zeladoria_limpeza_frequencia_registrar',{equipe:f.equipe_id,atividade:f.atividade,data_original:f.data_original,registros},'Frequência registrada.');}),
        el('p',{class:'muted',text:'Ocorrência sem registro não conta como falta. Duas ausências não justificadas seguidas alertam a liderança da Zeladoria e o pastor do eixo; não há punição automática.'}));
      else filhos.push(integ.length?table(['Integrante','Situação','Justificativa','Registrado por'],integ.map(i=>[i.nome+(i.lider?' · líder':''),situacaoNome(i.situacao),i.justificativa||'—',i.por?i.por+' · '+dataHora(i.em):'—']))
        :el('p',{class:'muted',text:'Sem integrantes nesta data.'}),
        el('p',{class:'muted',text:f.realizada?'Consulta. O registro é do líder desta data.':'A frequência é registrada depois do início da limpeza.'}));
      const hist=(f.historico||[]).filter(h=>h.substituido_em);
      if(hist.length)filhos.push(el('h3',{text:'Correções anteriores'}),table(['Integrante','Situação','Por','Em','Substituído em'],hist.map(h=>[h.nome,situacaoNome(h.situacao),h.por||'—',dataHora(h.em),dataHora(h.substituido_em)])));
      abrirL('Limpeza · '+f.equipe+' · '+quando(f.inicio),filhos);
    }
    const extrato=el('div',{});
    raiz.append(panel('Próximas limpezas',[ocs.length?table(['Data','Horário','Equipe','Ambientes','Líder','Participantes','Situação',g?'Ações':''],ocs.map(o=>[
      quando(o.inicio),hora(o.inicio)+'–'+hora(o.fim),o.nome,o.ambientes||'—',o.lider?o.lider+(o.lider_ocorrencia?' (nesta data)':''):'—',(o.participantes||[]).join(', ')||'—',
      el('span',{class:o.cancelada?'gn-zel-baixo':'',text:o.cancelada?'Cancelada':o.alterada?'Horário alterado':'Programada'}),
      g&&!o.cancelada?el('div',{class:'gn-actions'},[acao('Alterar',async()=>alterar(o)),acao('Líder da data',async()=>abrirFrequencia(o))]):'']))
      :el('p',{class:'muted',text:'Nenhuma limpeza programada nas próximas seis semanas.'}),slotL,
      acao('Extrato para WhatsApp',async()=>{if(!window.genesisWhatsapp?.limpeza)await import('/whatsapp.js?v=0.5.8-rc.52');if(!isCurrent())return;
        extrato.replaceChildren(window.genesisWhatsapp.limpeza({ui,notify,campus:lp.campus||local,ocorrencias:ocs}));extrato.scrollIntoView({block:'nearest'});}),extrato]));
    if(g||lp?.perfil?.supervisor){
      const re=await rpc('zeladoria_limpeza_realizadas',{campus});
      if(!isCurrent())return;
      const rs=re?.ocorrencias||[];const sq=re?.sequencias||[];
      raiz.append(panel('Frequência · últimos 60 dias',[
        rs.length?table(['Data','Equipe','Líder','Registrados','Presentes','Ausências não justificadas',''],rs.map(o=>[quando(o.inicio)+' · '+hora(o.inicio),o.nome,o.lider||'—',
          o.registrados+' de '+o.total,String(o.presentes),String(o.nao_justificadas),acao('Frequência',async()=>abrirFrequencia(o))]))
          :el('p',{class:'muted',text:'Nenhuma limpeza realizada nos últimos 60 dias.'}),
        el('h3',{text:'Ausências não justificadas seguidas'}),
        sq.length?table(['Integrante','Equipe','Seguidas','Desde'],sq.map(x=>[x.nome,x.equipe,String(x.quantidade),quando(x.desde)]))
          :el('p',{class:'muted',text:'Nenhuma sequência de duas ou mais ausências não justificadas.'}),
        el('p',{class:'muted',text:'Contam só as limpezas realizadas com frequência registrada para a pessoa. Presença ou justificativa interrompe a sequência.'})]));
    }
    function formEquipe(e){
      const caixas=el('fieldset',{},[el('legend',{text:'Ambientes'}),...(lp.espacos||[]).map(s=>el('label',{class:'gn-agenda-checkbox'},[
        el('input',{type:'checkbox',name:'espaco',value:s.id,...((e?.ambientes||[]).some(a=>a.id===s.id)?{checked:''}:{})}),s.nome]))]);
      const f=form([field('Nome da equipe','nome','text',e?.nome||'',{required:'',minlength:'2',maxlength:'80',placeholder:'Ex.: Equipe de sábado'}),caixas],e?'Salvar equipe':'Criar equipe',async v=>{
        const espacos=[...f.querySelectorAll('input[name=espaco]:checked')].map(i=>i.value);
        await mudar('zeladoria_limpeza_equipe_salvar',{equipe:e?.id||null,nome:v.nome,espacos},e?'Equipe atualizada.':'Equipe criada. Programe as datas e adicione integrantes.');});
      return f;
    }
    function gerenciar(e){
      const busca=el('div',{});
      const pr=e.programacao;
      abrirL('Equipe · '+e.nome,[
        el('h3',{text:'Integrantes'}),
        e.integrantes.length?table(['Integrante','Desde','Ações'],e.integrantes.map(i=>[
          el('span',{},[el('strong',{text:i.nome}),i.lider?el('small',{class:'muted',text:' · líder da equipe'}):null,i.vinculo?null:el('small',{class:'gn-zel-baixo',text:' · sem vínculo ativo no campus'})].filter(Boolean)),
          dataHora(i.desde),el('div',{class:'gn-actions'},[
            i.lider?acao('Retirar liderança',async()=>{await mudar('zeladoria_limpeza_lider',{equipe:e.id,pessoa:null},'Líder da equipe retirado.');})
              :acao('Tornar líder',async()=>{await mudar('zeladoria_limpeza_lider',{equipe:e.id,pessoa:i.pessoa},'Líder da equipe definido.');}),
            acao('Remover',async()=>{if(!confirm('Remover '+i.nome+' da equipe? As limpezas passadas permanecem no histórico.'))return;
              await mudar('zeladoria_limpeza_participante',{equipe:e.id,pessoa:i.pessoa,ativo:false},'Integrante removido.');})])]))
          :el('p',{class:'muted',text:'Nenhum integrante.'}),
        form([field('Buscar Genesiano do campus','busca','search','',{required:'',minlength:'2'})],'Buscar',async v=>{
          const r=await rpc('zeladoria_limpeza_pessoas',{campus,busca:v.busca});if(!isCurrent())return;
          const ja=new Set(e.integrantes.map(i=>i.pessoa));
          busca.replaceChildren(r.length?table(['Genesiano',''],r.map(x=>[x.nome,ja.has(x.id)?el('span',{class:'muted',text:'Já integra'}):
            x.menor?el('span',{class:'muted',text:'Menor de 18 anos · não incluído nesta etapa'}):
            acao('Adicionar',async()=>{await mudar('zeladoria_limpeza_participante',{equipe:e.id,pessoa:x.id,ativo:true},'Integrante adicionado.');},false)]))
            :el('p',{class:'muted',text:'Nenhum Genesiano com vínculo ativo neste campus encontrado.'}));
        }),busca,
        el('p',{class:'muted',text:'Qualquer Genesiano do campus pode participar, inclusive sem batismo ou Trilha. Participar não cria vínculo ministerial.'}),
        el('h3',{text:'Programação'}),
        el('p',{text:pr?freqNome(pr.frequencia,pr.intervalo)+' · desde '+quando(pr.inicio)+' · '+hora(pr.inicio)+'–'+hora(pr.fim)+(pr.limite?' · até '+quando(pr.limite):''):'Sem programação.'}),
        form([field('Início da primeira limpeza','inicio','datetime-local','',{required:''}),field('Fim da primeira limpeza','fim','datetime-local','',{required:''}),
          sel('Recorrência','frequencia',freq,pr?.frequencia||'semanal'),field('Intervalo em dias (só para "A cada N dias")','intervalo','number',pr?.intervalo||'',{min:'1',max:'366'}),
          field('Última data (opcional)','limite','date','',{})],pr?'Reprogramar a partir desta data':'Programar',async v=>{
          await mudar('zeladoria_limpeza_programar',{equipe:e.id,inicio:v.inicio,fim:v.fim,frequencia:v.frequencia,intervalo:v.intervalo?Number(v.intervalo):null,limite:v.limite||null},
            'Programação salva na Agenda.');}),
        el('p',{class:'muted',text:'Reprogramar encerra a programação anterior na véspera da nova data; as limpezas passadas não mudam. Sem autoescala.'}),
        el('h3',{text:'Equipe e ambientes'}),formEquipe(e),
        el('h3',{text:'Encerrar equipe'}),
        form([field('Motivo do encerramento','motivo','text','',{required:'',minlength:'3',maxlength:'500'})],'Encerrar equipe',async v=>{
          if(!confirm('Encerrar a equipe '+e.nome+'? As próximas limpezas dela deixam a Agenda; o histórico permanece.'))return;
          await mudar('zeladoria_limpeza_encerrar',{equipe:e.id,motivo:v.motivo},'Equipe encerrada.');})]);
    }
    raiz.append(panel('Equipes de limpeza',[equipes.length?table(['Equipe','Ambientes','Programação','Líder','Integrantes',g?'Ações':''],equipes.map(e=>[
      e.nome,(e.ambientes||[]).map(a=>a.nome).join(', ')||'—',
      e.programacao?freqNome(e.programacao.frequencia,e.programacao.intervalo)+' · '+hora(e.programacao.inicio)+'–'+hora(e.programacao.fim):'Sem programação',
      (e.integrantes.find(i=>i.lider)||{}).nome||'—',String(e.integrantes.length),g?acao('Gerenciar',async()=>gerenciar(e)):'']))
      :el('p',{class:'muted',text:'Nenhuma equipe de limpeza neste campus.'})]));
    if(g)raiz.append(panel('Nova equipe de limpeza',[formEquipe(null),el('p',{class:'muted',text:'Sem quantitativo mínimo ou periodicidade obrigatória. A liderança define a composição e as datas.'})]));
    const enc=lp?.encerradas;
    if(enc&&enc.length)raiz.append(panel('Equipes encerradas',[table(['Equipe','Encerrada em','Motivo','Por'],enc.map(e=>[e.nome,dataHora(e.encerrada_em),e.motivo,e.por||'—']))]));
    if(!g)raiz.append(el('p',{class:'muted',text:lp?.perfil?.obreiro?'Obreiro: consulta a escala de limpeza. A organização é da liderança da Zeladoria.':'Consulta. A organização é da liderança da Zeladoria.'}));
  }

  if(aba==='ambientes'&&(pf.gestor||pf.supervisor||pf.obreiro)){
    // A16-14 · Espaços, suspensões e reservas. A liderança da Zeladoria e o Master suspendem e liberam ambiente com justificativa;
    // o Obreiro solicita e não determina; a supervisão consulta. Durante a suspensão o servidor recusa novas reservas do ambiente;
    // as reservas existentes aparecem como remanejamento pendente e não são canceladas.
    const amb=await rpc('zeladoria_ambientes',{campus});
    if(!isCurrent())return;
    const ap=amb?.perfil||{};
    const quando=v=>v?String(v).slice(0,10).split('-').reverse().join('/')+' '+String(v).slice(11,16):'sem término';
    const faixa=(i,f)=>quando(i)+' a '+(f?quando(f):'sem data de término');
    const susp=amb?.suspensoes||[];
    const pedidos=amb?.pedidos||[];
    const pendentes=pedidos.filter(p=>p.estado==='pendente');
    const espacosAmb=amb?.espacos||[];
    const slotA=el('div',{});
    const abrirA=(titulo,filhos)=>{slotA.replaceChildren(panel(titulo,filhos));slotA.scrollIntoView({block:'nearest'});};
    raiz.append(metrics([['Ambientes',espacosAmb.length],['Suspensos agora',espacosAmb.filter(e=>e.suspenso).length,espacosAmb.some(e=>e.suspenso)?undefined:'success'],
      ['Remanejamentos pendentes',susp.reduce((n,s)=>n+Number(s.n_afetadas||0),0),susp.some(s=>Number(s.n_afetadas))?undefined:'success'],
      ['Pedidos pendentes',pendentes.length,'neutral']]));
    raiz.append(panel('Ambientes do campus',[espacosAmb.length?table(['Ambiente','Situação'],espacosAmb.map(e=>[e.nome+(e.compartilhavel?' · compartilhável':''),
      el('span',{class:e.suspenso?'gn-zel-baixo':'',text:e.suspenso?'Suspenso pela Zeladoria':e.programada?'Disponível · suspensão programada':'Disponível'})]))
      :el('p',{class:'muted',text:'Nenhum ambiente ativo cadastrado. O cadastro de ambientes é feito pela Secretaria em Igrejas.'})]));
    function detalheS(s){
      const blocos=[el('p',{},[el('strong',{text:s.nome}),' · '+faixa(s.inicio,s.fim),el('br'),'Justificativa: '+s.motivo,el('br'),
        el('small',{class:'muted',text:'Registrada por '+(s.autor||'—')+' em '+dataHora(s.criado_em)})])];
      if(s.afetadas)blocos.push(el('h3',{text:'Reservas a remanejar'}),s.afetadas.length?table(['Atividade','Período'],s.afetadas.map(a=>[a.titulo,faixa(a.inicio,a.fim)]))
        :el('p',{class:'muted',text:'Nenhuma reserva ativa no período.'}),
        el('p',{class:'muted',text:'As reservas não foram canceladas. Os responsáveis e a Secretaria foram avisados para remanejar na Agenda.'}));
      if(ap.gestor)blocos.push(el('h3',{text:'Liberar ambiente'}),form([field('Motivo da liberação','motivo','text','',{required:'',minlength:'3',maxlength:'500'})],'Liberar ambiente',async v=>{
        await mudar('zeladoria_espaco_liberar',{suspensao:s.id,motivo:v.motivo},'Ambiente liberado. O histórico foi mantido.');}));
      return blocos;
    }
    raiz.append(panel('Suspensões vigentes e programadas',[susp.length?table(['Ambiente','Período','Justificativa','Remanejar','Ações'],susp.map(s=>[
      el('span',{},[el('strong',{text:s.nome}),el('small',{class:s.vigente?'gn-zel-baixo':'muted',text:s.vigente?' · vigente':' · programada'})]),
      faixa(s.inicio,s.fim),s.motivo,el('span',{class:Number(s.n_afetadas)?'gn-zel-baixo':'',text:String(s.n_afetadas||0)}),
      acao('Detalhes',async()=>abrirA('Suspensão · '+s.nome,detalheS(s)))]))
      :el('p',{class:'muted',text:'Nenhum ambiente suspenso.'}),slotA]));
    const opcoes=espacosAmb.map(e=>[e.id,e.nome]);
    const camposPeriodo=()=>[sel('Ambiente','espaco',opcoes,opcoes[0]?.[0]||''),
      field('Início','inicio','datetime-local',amb?.agora||'',{required:''}),
      field('Fim (deixe vazio se ainda não houver previsão)','fim','datetime-local','',{}),
      field('Justificativa','motivo','text','',{required:'',minlength:'3',maxlength:'500',placeholder:'Ex.: reforma elétrica, infiltração, dedetização'})];
    if(ap.gestor&&opcoes.length)raiz.append(panel('Suspender ambiente',[form(camposPeriodo(),'Suspender ambiente',async v=>{
        if(!confirm('Suspender o ambiente? Novas reservas no período serão recusadas e os responsáveis das reservas existentes serão avisados.'))return;
        await mudar('zeladoria_espaco_suspender',{espaco:v.espaco,inicio:v.inicio,fim:v.fim||null,motivo:v.motivo},'Ambiente suspenso. Avisos enviados.');}),
      el('p',{class:'muted',text:'Não cancela reservas existentes. A Secretaria, as lideranças pastorais e os responsáveis das atividades afetadas recebem aviso interno.'})]));
    if(ap.obreiro&&!ap.gestor&&opcoes.length)raiz.append(panel('Solicitar suspensão à liderança da Zeladoria',[form(camposPeriodo(),'Enviar solicitação',async v=>{
        await mudar('zeladoria_suspensao_solicitar',{espaco:v.espaco,inicio:v.inicio,fim:v.fim||null,motivo:v.motivo},'Solicitação enviada à liderança da Zeladoria.');}),
      el('p',{class:'muted',text:'O Obreiro solicita; a decisão é da liderança da Zeladoria.'})]));
    const estados={pendente:'Pendente',atendido:'Atendido',recusado:'Recusado'};
    const slotP=el('div',{});
    function decidir(p){
      slotP.replaceChildren(panel('Pedido · '+p.nome,[el('p',{text:faixa(p.inicio,p.fim)+' · '+p.motivo+(p.solicitante?' · por '+p.solicitante:'')}),
        acao('Atender e suspender',async()=>{await mudar('zeladoria_suspensao_decidir',{pedido:p.id,aprovar:true,resposta:null},'Pedido atendido. Ambiente suspenso.');},false),
        form([field('Motivo da recusa','resposta','text','',{required:'',minlength:'3',maxlength:'500'})],'Recusar pedido',async v=>{
          await mudar('zeladoria_suspensao_decidir',{pedido:p.id,aprovar:false,resposta:v.resposta},'Pedido recusado. O solicitante foi avisado.');})]));
      slotP.scrollIntoView({block:'nearest'});
    }
    if(pedidos.length||ap.obreiro)raiz.append(panel(ap.gestor||ap.supervisor?'Pedidos de suspensão':'Meus pedidos de suspensão',[pedidos.length?table(['Ambiente','Período','Motivo','Situação',ap.gestor?'Ações':''],
      pedidos.map(p=>[p.nome+(p.solicitante&&(ap.gestor||ap.supervisor)?' · '+p.solicitante:''),faixa(p.inicio,p.fim),p.motivo,
        estados[p.estado]+(p.resposta?' · '+p.resposta:''),ap.gestor&&p.estado==='pendente'?acao('Decidir',async()=>decidir(p)):'']))
      :el('p',{class:'muted',text:'Nenhum pedido.'}),slotP]));
    const hist=amb?.historico;
    if(hist)raiz.append(panel('Histórico de suspensões',[hist.length?table(['Ambiente','Período','Justificativa','Encerramento'],hist.map(h=>[h.nome,faixa(h.inicio,h.fim),
      h.motivo+(h.autor?' · '+h.autor:''),h.liberado_em?'Liberado em '+dataHora(h.liberado_em)+(h.liberado_por?' por '+h.liberado_por:'')+(h.liberacao_motivo?' · '+h.liberacao_motivo:''):'Encerrado no fim do período']))
      :el('p',{class:'muted',text:'Nenhuma suspensão encerrada.'})]));
    if(!ap.gestor)raiz.append(el('p',{class:'muted',text:ap.obreiro?'Obreiro: consulta e solicita. Suspender e liberar são decisões da liderança da Zeladoria.':'Consulta. Suspender e liberar são decisões da liderança da Zeladoria.'}));
  }

  if(aba==='equipe'&&pf.gestor){
    const pessoas=ctx.integrantes||[];
    raiz.append(panel('Integrantes designados',[
      el('p',{class:'muted',text:'Contagem: registrar contagens na área pessoal. Entrega: registrar empréstimos e conferir devoluções. Nenhuma das duas dá gestão integral.'}),
      table(['Integrante','Contagem','Entrega de empréstimos'],pessoas.map(p=>[p.nome,
        acao(p.contagem?'Encerrar contagem':'Designar contagem',async()=>{await mudar('zeladoria_designar',{pessoa:p.pessoa,atividade:'contagem',ativo:!p.contagem},p.contagem?'Designação encerrada.':'Integrante designado.');}),
        acao(p.entrega?'Encerrar entrega':'Designar entrega',async()=>{await mudar('zeladoria_designar',{pessoa:p.pessoa,atividade:'entrega',ativo:!p.entrega},p.entrega?'Designação encerrada.':'Integrante designado.');})])),
      pessoas.length?null:el('p',{class:'muted',text:'Nenhum integrante vinculado à Zeladoria neste campus. O vínculo é feito em Equipes ministeriais.'})].filter(Boolean)));
  }

  if(aba==='obreiros'&&pf.designa_obreiro){
    // COMPLEMENTO OBREIRO: atribuição institucional por campus. Designam o pastor responsável local, o Gestor e o Master;
    // ninguém designa a si mesmo; exige 2FA recente. A destituição revoga o acesso na hora; o histórico permanece.
    const ob=await rpc('zeladoria_obreiros',{campus});
    if(!isCurrent())return;
    const vigentes=ob?.obreiros||[];
    const resultado=el('div',{});
    raiz.append(panel('Obreiros do campus',[
      el('p',{class:'muted',text:'O Obreiro consulta o estoque, recebe os alertas de estoque mínimo e de manutenção, vê a manutenção do campus e registra inspeções. Não recebe Modo Gestão nem perfil administrativo.'}),
      vigentes.length?table(['Obreiro','Desde','Designado por','Ações'],vigentes.map(o=>[
        el('span',{},[el('strong',{text:o.nome}),o.vinculo?null:el('small',{class:'gn-zel-baixo',text:' · sem vínculo Genesiano ativo (acesso suspenso)'})].filter(Boolean)),
        dataHora(o.inicio),o.autor||'—',
        acao('Destituir',async()=>{if(!confirm('Destituir '+o.nome+' da função de Obreiro? O acesso é revogado agora; o histórico permanece.'))return;
          await mudar('zeladoria_obreiro_definir',{pessoa:o.pessoa,ativo:false},'Obreiro destituído.');})]))
        :el('p',{class:'muted',text:'Nenhum Obreiro designado neste campus.'})]));
    raiz.append(panel('Designar Obreiro',[form([field('Nome do Genesiano','busca','search',state.buscaObreiro||'',{required:'',minlength:'2'})],'Buscar',async v=>{
        state.buscaObreiro=v.busca;
        const r=await rpc('zeladoria_obreiro_pessoas',{campus,busca:v.busca});if(!isCurrent())return;
        const ja=new Set(vigentes.map(o=>o.pessoa));
        resultado.replaceChildren(r.length?table(['Genesiano',''],r.map(p=>[p.nome,ja.has(p.id)?el('span',{class:'muted',text:'Já é Obreiro'}):
          acao('Designar',async()=>{await mudar('zeladoria_obreiro_definir',{pessoa:p.id,ativo:true},'Obreiro designado.');},false)]))
          :el('p',{class:'muted',text:'Nenhum Genesiano com vínculo ativo neste campus encontrado.'}));
      }),resultado,
      el('p',{class:'muted',text:'A confirmação pelo autenticador (2FA) é pedida ao designar ou destituir. Ninguém designa a si mesmo.'})]));
    const hist=ob?.historico||[];
    raiz.append(panel('Histórico de designações encerradas',[hist.length?table(['Obreiro','Início','Fim','Designado por','Encerrado por'],
      hist.map(h=>[h.nome,dataHora(h.inicio),dataHora(h.fim),h.autor||'—',h.encerrado_por||'—'])):el('p',{class:'muted',text:'Nenhuma designação encerrada.'})]));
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
