'use strict';
window.genesisComunicacao = (() => {
  const situations = {
    nova: 'Nova',
    em_analise: 'Em análise',
    aguardando_informacoes: 'Aguardando informações',
    prazo_em_negociacao: 'Prazo em negociação',
    em_producao: 'Em produção',
    aguardando_aprovacao: 'Aguardando aprovação',
    aprovada: 'Aprovada',
    concluida: 'Concluída',
    nao_atendida: 'Não atendida'
  };

  async function dashboard({root, campus, local, isCurrent, reload, ui, rpc, getPeople, state, openAgenda}) {
    const {el, panel, field, sel, form, dateLabel, stamp, button, notify, op, moduleTabs} = ui;
    const data = await rpc('comunicacao_painel', {campus});
    const metricsAllowed=data.lider||data.eixos.length>0;
    const tabs=[
      ...(metricsAllowed?[['visao','Visão geral','geral']]:[]),
      ...(data.lider||data.gestao?[['escalas','Escalas','agenda']]:[]),
      ['demandas','Demandas','producao'],
      ['eventos','Eventos','culto'],
      ['biblioteca','Biblioteca','estrutura'],
      ...(data.gestao?[['configuracoes','Configurações','usuario']]:[])
    ];
    const active=tabs.some(([id])=>id===state.tab)?state.tab:tabs[0][0];
    if (!isCurrent()) return;
    const send = async (action, payload, message) => {
      await rpc(action, {op: op(), ...payload});
      if (isCurrent()) {
        await reload();
        notify(message);
      }
    };
    const textArea = (label, name, max, required = false) => el('label', {class:'gn-field'}, [
      el('span', {text:label}),
      el('textarea', {name, maxlength:max, rows:3, required:required?'':null})
    ]);

    const menu=moduleTabs('Áreas da Comunicação',active,tabs,id=>{state.tab=id;reload();});
    menu.classList.add('gn-com-tabs');
    root.append(menu);
    if(active==='visao'){
      await overview({root,campus,local,isCurrent,ui,rpc,state,reload,today:data.hoje});
      return;
    }
    if(active==='escalas'||active==='eventos'){
      const result=await rpc('agenda_consultar',{campus_alvo:campus,de:data.hoje,ate:dateAfter(data.hoje,30)});
      if(!isCurrent())return;
      const events=result.ocorrencias.filter(item=>!['cancelada','rascunho'].includes(item.estado));
      const coverage=active==='escalas'?await rpc('comunicacao_necessidades_agenda',{campus}):{};
      if(!isCurrent())return;
      const list=events.filter(item=>active==='eventos'||coverage[item.id]?.length);
      root.append(panel(active==='eventos'?'Próximas atividades da Agenda':'Necessidades de serviço da Comunicação',
        list.length?list.map(item=>el('article',{class:'gn-com-line'},[
          el('div',{},[el('strong',{text:item.titulo}),el('p',{class:'muted',text:dateLabel(item.inicio_local.slice(0,10))+' · '+item.inicio_local.slice(11,16)})]),
          ...(coverage[item.id]||[]).map(need=>el('span',{class:'gn-com-status',text:need.funcao+' · '+need.vagas+' vagas'})),
          button('Abrir na Agenda',()=>openAgenda(item.inicio_local.slice(0,10)))
        ])):[el('p',{class:'muted',text:'Nenhum registro nos próximos 30 dias.'})]));
      return;
    }
    if(active==='biblioteca'){
      const references=data.demandas.filter(item=>item.referencias);
      root.append(panel('Referências das demandas',references.length?references.map(item=>el('article',{class:'gn-com-line'},[
        el('strong',{text:item.titulo}),el('p',{class:'gn-com-text',text:item.referencias})
      ])):[el('p',{class:'muted',text:'Nenhuma referência nas demandas recentes acessíveis.'})]));
      return;
    }
    if(active==='configuracoes'){
      const assignments=panel('Equipe da Central',[
        el('ul',{},data.equipe.map(p=>el('li',{text:p.nome+' · '+(p.papel==='lider'?'Liderança':'Equipe')})))
      ]);
      root.append(assignments);
      const people=await getPeople(campus);
      if(!isCurrent())return;
      if(!people.length){
        assignments.append(el('p',{text:'Nenhuma ficha disponível neste campus.'}));
        return;
      }
      assignments.append(form([
        sel('Genesiano do campus','pessoa',people.map(p=>[p.pessoa_id,p.nome]),people[0].pessoa_id),
        sel('Atribuição','papel',[['lider','Liderança da Central'],['integrante','Equipe da Central'],['retirar','Retirar atribuição']],'integrante')
      ],'Salvar atribuição',values=>send('comunicacao_equipe_definir',{campus,...values},'Atribuição atualizada.')));
      return;
    }
    const dialog=el('dialog',{class:'gn-com-dialog', 'aria-labelledby':'gn-com-dialog-title'});
    root.append(dialog);
    const origins = [
      ...(data.lider ? [['', 'Comunicação · demanda interna']] : []),
      ...data.eixos.map(e => [e.id, e.nome])
    ];
    const toolbar=el('div',{class:'gn-com-toolbar'});
    const newDemand=el('div');
    if (origins.length) {
      const editor = el('section', {class:'gn-com-details', hidden:''}, [
        el('h2', {text:'Nova solicitação'}),
        form([
          sel('Origem', 'eixo', origins, origins[0][0]),
          field('Título', 'titulo', 'text', '', {maxlength:160, required:''}),
          field('Tipo de serviço', 'tipo', 'text', '', {maxlength:120, required:''}),
          field('Finalidade', 'finalidade', 'text', '', {maxlength:500, required:''}),
          field('Data desejada', 'data_desejada', 'date', '', {required:''}),
          textArea('Descrição', 'descricao', 4000, true),
          textArea('Referências (opcional)', 'referencias', 1000)
        ], 'Enviar solicitação', v => send('comunicacao_abrir', {
          campus, ...v, eixo:v.eixo||null, referencias:v.referencias||null
        }, 'Solicitação registrada.'))
      ]);
      const create=button('+ Nova solicitação',()=>{
        editor.hidden=!editor.hidden;
        create.setAttribute('aria-expanded',String(!editor.hidden));
        if(!editor.hidden)editor.querySelector('[name=titulo]').focus();
      },false);
      create.setAttribute('aria-expanded','false');
      toolbar.append(create);
      newDemand.append(editor);
    }
    const statusFilter=sel('Situação','filtro_status',[['','Todas as situações'],...Object.entries(situations)],state.status||'');
    toolbar.append(statusFilter);
    root.append(toolbar,newDemand);
    function demandCard(demand) {
      const item = el('article',{},[
        el('h2',{id:'gn-com-dialog-title',text:demand.titulo}),
        el('p',{class:'gn-com-status',text:situations[demand.situacao]}),
        el('p', {class:'muted', text:demand.tipo+' · '+demand.solicitante_nome}),
        el('p', {class:'gn-com-text', text:demand.descricao}),
        el('p', {text:'Finalidade · '+demand.finalidade}),
        el('p', {text:'Data desejada · '+dateLabel(demand.data_desejada)+' · Prazo acordado · '+dateLabel(demand.prazo_acordado)}),
        demand.referencias ? el('p', {class:'gn-com-text',text:'Referências · '+demand.referencias}) : null
      ]);
      if (data.lider) {
        const current = new Set(demand.responsaveis);
        const responsibilityFields = data.equipe.map(person => el('label',{class:'gn-com-checkbox'},[
          el('input',{type:'checkbox', name:'p_'+person.id, checked:current.has(person.id)?'':null}),
          el('span',{text:person.nome})
        ]));
        let states=Object.entries(situations);
        if (demand.situacao!=='nova') states=states.filter(([key])=>key!=='nova');
        if (!['aprovada','concluida'].includes(demand.situacao)) states=states.filter(([key])=>key!=='concluida');
        item.append(form([
          sel('Situação','situacao',states,demand.situacao),
          sel('Prioridade','prioridade',[['','A definir'],['baixa','Baixa'],['normal','Normal'],['alta','Alta']],demand.prioridade),
          field('Prazo acordado','prazo','date',demand.prazo_acordado||''),
          textArea('Observação para o histórico (opcional)','observacao',1000),
          el('fieldset',{class:'gn-com-team'},[el('legend',{text:'Responsáveis'}),...responsibilityFields])
        ],'Salvar triagem', v => send('comunicacao_triar', {
          demanda:demand.id, versao:demand.versao, situacao:v.situacao, prioridade:v.prioridade||null,
          prazo:v.prazo||null, observacao:v.observacao||null,
          responsaveis:Object.keys(v).filter(k=>k.startsWith('p_')).map(k=>k.slice(2))
        },'Triagem registrada.')));
      }
      const mayAsk=data.lider&&!['concluida','nao_atendida','aprovada'].includes(demand.situacao);
      const mayAnswer=!data.lider&&data.pessoa===demand.solicitante&&demand.situacao==='aguardando_informacoes';
      if(mayAsk||mayAnswer){
        item.append(el('details',{class:'gn-com-history'},[
          el('summary',{text:mayAsk?'Pedir complemento':'Responder solicitação de complemento'}),
          form([textArea('Mensagem', 'mensagem', 1500, true)],
            mayAsk?'Enviar pedido':'Enviar complemento',v=>send('comunicacao_complementos',{
              demanda:demand.id,versao:demand.versao,mensagem:v.mensagem
            },mayAsk?'Pedido de complemento registrado.':'Complemento registrado.'))
        ]));
      }
      item.append(el('details', {class:'gn-com-history'}, [
        el('summary', {text:'Histórico'}),
        el('ol', {}, demand.historico.map(h=>el('li',{},[
          el('span',{text:stamp(h.data)+' · '+situations[h.situacao]+(h.observacao?' · '+h.observacao:'')}),
          h.mensagem_solicitante?el('p',{class:'gn-com-text',text:h.autor_nome+' · '+h.mensagem_solicitante}):null
        ])))
      ]));
      const open=button(data.lider?'Gerenciar':'Detalhes',()=>{
        dialog.replaceChildren(item,button('Fechar',()=>dialog.close()));
        dialog.showModal();
      });
      return el('article',{class:'gn-com-line gn-com-card','data-status':demand.situacao},[
        el('div',{},[el('strong',{text:demand.titulo}),el('p',{class:'muted',text:demand.tipo+' · '+demand.solicitante_nome})]),
        el('span',{class:'gn-com-status',text:situations[demand.situacao]}),open
      ]);
    }
    const list=el('div',{class:'gn-com-list'},data.demandas.map(demandCard));
    const empty=el('p',{text:'Nenhuma demanda carregada para esta situação.'});
    const select=statusFilter.querySelector('select');
    function filter() {
      state.status=select.value;
      let shown=0;
      for(const card of list.querySelectorAll('.gn-com-card')){
        card.hidden=!!select.value&&card.dataset.status!==select.value;
        if(!card.hidden)shown++;
      }
      empty.hidden=shown>0;
    }
    select.addEventListener('change',filter);
    filter();
    let cursor = data.demandas.at(-1);
    const queue=panel(data.lider?'Fila de demandas':'Minhas solicitações',[list,empty]);
    if(data.demandas.length===50) {
      const more=button('Carregar anteriores', async () => {
        more.disabled=true;
        try {
          const next=await rpc('comunicacao_painel',{campus,antes:cursor.criada_em,anterior_id:cursor.id});
          if (!isCurrent()) return;
          list.append(...next.demandas.map(demandCard));
          cursor=next.demandas.at(-1);
          filter();
          more.hidden=next.demandas.length<50;
        } catch(error) { if (isCurrent()) notify(error.message); }
        finally {more.disabled=false;}
      });
      queue.append(more);
    }
    root.append(queue);
  }

  function dateAfter(iso,days){
    const date=new Date(iso+'T12:00:00Z');
    date.setUTCDate(date.getUTCDate()+days);
    return date.toISOString().slice(0,10);
  }

  async function overview({root,campus,local,isCurrent,ui,rpc,state,reload,today}) {
    const {el, panel, field, sel, form, dateLabel, metrics, button} = ui;
    const selected=state.filters?.[campus]||{de:today.slice(0,8)+'01',ate:today};
    const info=el('p',{class:'muted',role:'status',text:'Carregando indicadores…'});
    root.append(info);
    try {
      const result=await rpc('comunicacao_indicadores',{campus,...selected});
      if(!isCurrent())return;
      info.remove();
      const options=(items)=>[['','Todos'],...items.map(i=>[i.id,i.nome])];
      root.append(el('div',{class:'gn-com-toolbar'},[
        button('Gerenciar demandas',()=>{state.tab='demandas';reload();},false)
      ]));
      root.append(panel('Período e filtros',[form([
        field('De','de','date',selected.de,{required:''}),
        field('Até','ate','date',selected.ate,{required:''}),
        sel('Origem','origem',options(result.filtros.origens),selected.origem||''),
        sel('Solicitante','pessoa_alvo',options(result.filtros.solicitantes),selected.pessoa_alvo||''),
        sel('Tipo de serviço','tipo_servico',[['','Todos'],...result.filtros.tipos.map(t=>[t,t])],selected.tipo_servico||'')
      ],'Aplicar filtros',async v=>{
        if(v.ate<v.de||Date.parse(v.ate)-Date.parse(v.de)>366*86400000)throw Error('Selecione um intervalo de até 366 dias.');
        state.filters??={};
        state.filters[campus]={de:v.de,ate:v.ate,origem:v.origem||null,pessoa_alvo:v.pessoa_alvo||null,tipo_servico:v.tipo_servico||null};
        await reload();
      })]));
      const totals=result.totais;
      root.append(metrics([
        ['Solicitações',totals.registradas],['Atendidas',totals.atendidas],['Não atendidas',totals.nao_atendidas],
        ['Pendentes',totals.pendentes],['Pendentes após o prazo acordado',totals.atrasadas],
        ['Tempo médio das concluídas',result.horas_medias==null?'—':result.horas_medias.toLocaleString('pt-BR-u-ca-gregory-nu-latn')+' h']
      ]));
      const ranking=(title,items)=>panel(title,items.length?items.map(item=>el('div',{class:'gn-com-ranking'},[
        el('div',{},[el('span',{text:item.nome}),el('strong',{text:item.total})]),
        el('meter',{min:0,max:Math.max(1,items[0].total),value:item.total,'aria-label':item.nome})
      ])):[el('p',{class:'muted',text:'Nenhum registro no período.'})]);
      const rankings=[ranking('Solicitações por origem',result.origens),ranking('Solicitações por pessoa',result.solicitantes),
        ranking('Tipos mais solicitados',result.tipos)];
      if(result.carga.length)rankings.push(ranking('Demandas pendentes por integrante',result.carga));
      root.append(el('div',{class:'gn-com-grid'},rankings));
      root.append(el('p',{class:'muted',text:local+' · '+dateLabel(selected.de)+' a '+dateLabel(selected.ate)+
        ' · Solicitações registradas no sistema. Uma demanda pode contar para vários responsáveis na carga de trabalho.'}));
    } catch(error) {
      if(!isCurrent())return;
      info.textContent=error.message;
      root.append(button('Limpar filtros',()=>{if(state.filters)delete state.filters[campus];reload();}));
    }
  }

  async function assignments({root, isCurrent, ui, rpc}) {
    const {el, panel, dateLabel, stamp} = ui;
    const items=await rpc('comunicacao_minhas_atribuicoes');
    if (!isCurrent()) return;
    root.append(panel('Demandas atribuídas a você',items.length ? items.map(item=>el('article',{class:'gn-com-assignment'},[
      el('h3',{text:item.titulo}),
      el('p',{class:'muted',text:item.congregacao+' · '+item.tipo+' · '+situations[item.situacao]}),
      el('p',{class:'gn-com-text',text:item.descricao}),
      el('p',{text:'Finalidade · '+item.finalidade}),
      el('p',{text:'Atribuída em '+stamp(item.atribuida_em)+' · Prazo acordado · '+dateLabel(item.prazo_acordado)})
    ])) : [el('p',{text:'Você não tem demandas ativas atribuídas.'})]));
  }

  return {dashboard,assignments};
})();
