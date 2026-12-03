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

  async function dashboard({root, campus, isCurrent, reload, ui, rpc, getPeople}) {
    const {el, panel, field, sel, form, dateLabel, stamp, button, notify, op} = ui;
    const data = await rpc('comunicacao_painel', {campus});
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

    const origins = [
      ...(data.lider ? [['', 'Comunicação · demanda interna']] : []),
      ...data.eixos.map(e => [e.id, e.nome])
    ];
    if (origins.length) {
      const editor = el('details', {class:'gn-com-details'}, [
        el('summary', {text:'Nova solicitação'}),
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
      root.append(editor);
    }
    if (data.gestao) {
      const admin = el('details', {class:'gn-com-details'}, [el('summary', {text:'Gerenciar equipe da Central'})]);
      const body = el('div');
      admin.append(body);
      admin.addEventListener('toggle', async () => {
        if (!admin.open || body.childNodes.length) return;
        body.append(el('p', {text:'Carregando Genesianos do campus…'}));
        try {
          const people = await getPeople(campus);
          if (!isCurrent()) return;
          if (!people.length) {
            body.replaceChildren(el('p', {text:'Nenhuma ficha disponível neste campus.'}));
            return;
          }
          body.replaceChildren(form([
            sel('Genesiano do campus', 'pessoa', people.map(p=>[p.pessoa_id,p.nome]), people[0].pessoa_id),
            sel('Atribuição', 'papel', [['lider','Liderança da Central'],['integrante','Equipe da Central'],['retirar','Retirar atribuição']], 'integrante')
          ], 'Salvar atribuição', values => send('comunicacao_equipe_definir', {campus,...values}, 'Atribuição atualizada.')));
        } catch(error) {
          body.replaceChildren(el('p', {text:error.message}));
        }
      });
      const team = data.equipe.map(p => p.nome+' · '+(p.papel==='lider'?'Liderança':'Equipe'));
      if (team.length) admin.append(el('ul', {}, team.map(text=>el('li',{text}))));
      root.append(admin);
    }

    function demandCard(demand) {
      const item = el('details', {class:'gn-com-details gn-com-card'}, [
        el('summary', {}, [
          el('span', {text:demand.titulo}),
          el('span', {class:'gn-com-status', text:situations[demand.situacao]})
        ]),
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
      item.append(el('details', {class:'gn-com-history'}, [
        el('summary', {text:'Histórico'}),
        el('ol', {}, demand.historico.map(h=>el('li',{text:
          stamp(h.data)+' · '+situations[h.situacao]+(h.observacao?' · '+h.observacao:'')
        })))
      ]));
      return item;
    }
    const list=el('div',{class:'gn-com-list'},data.demandas.map(demandCard));
    if(!data.demandas.length) list.append(el('p',{text:'Nenhuma demanda registrada no seu escopo.'}));
    let cursor = data.demandas.at(-1);
    const queue=panel(data.lider?'Fila de demandas':'Minhas solicitações',[list]);
    if(data.demandas.length===50) {
      const more=button('Carregar anteriores', async () => {
        more.disabled=true;
        try {
          const next=await rpc('comunicacao_painel',{campus,antes:cursor.criada_em,anterior_id:cursor.id});
          if (!isCurrent()) return;
          list.append(...next.demandas.map(demandCard));
          cursor=next.demandas.at(-1);
          more.hidden=next.demandas.length<50;
        } catch(error) { if (isCurrent()) notify(error.message); }
        finally {more.disabled=false;}
      });
      queue.append(more);
    }
    root.append(queue);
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
