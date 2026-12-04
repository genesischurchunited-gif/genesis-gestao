'use strict';

window.genesisConnect=async function({target,campus,local,ui,service,isCurrent,state}) {
  const {el,button,panel,field,sel,form,moduleTabs,metrics}=ui;
  const {rpc,notify,op,reload,getPeople}=service;
  const data=await rpc('connect_painel',{campus});
  if(!isCurrent())return;
  const leadership=['lider','auxiliar'].includes(data.papel);
  const categories=[['novo_convertido','Novo convertido'],['filho_prodigo','Filho pródigo'],['visitante','Visitante'],['nao_enturmado','Não enturmado']];
  const intentions=[['integrar','Deseja integrar a Gênesis'],['visitando','Está visitando'],['indeciso','Ainda não decidiu']];
  const reasons=[['integrado','Integrado'],['sem_integracao','Acompanhado sem integração'],['sem_retorno','Sem retorno'],['nao_deseja','Não deseja continuar'],['outro','Outro']];
  const origins=[['recepcao','Recepção geral'],['sala_pastoral','Sala Pastoral'],['connect','Connect'],['outro','Outro canal']];
  const roles=[['lider','Líder'],['auxiliar','Auxiliar da liderança'],['integrante','Integrante']];
  const label=(items,id)=>items.find(([code])=>code===id)?.[1]||'—';
  const stamp=new Intl.DateTimeFormat('pt-BR',{dateStyle:'short',timeStyle:'short',timeZone:data.fuso});
  const personNames=new Map(data.equipe.map(x=>[x.pessoa,x.nome]));
  const title=el('div',{class:'gn-connect-title'},[
    el('h1',{text:'Connect'}),el('p',{class:'muted',text:local})
  ]);
  const tabs=[
    ...(data.papel?[['painel','Painel','geral'],['contatos','Contatos','pessoas'],['acompanhar','Acompanhamento','missao'],['cadastro','Queremos te conhecer','pessoas']]:[]),
    ...(leadership||data.admin?[['equipe','Equipe','pessoas']]:[])
  ];
  const active=tabs.some(([id])=>id===state.tab)?state.tab:tabs[0][0];
  const body=el('div',{class:'gn-connect-body'});
  target.replaceChildren(title,moduleTabs('Áreas do Connect',active,tabs,id=>{state.tab=id;reload();}),body);

  async function mutate(name,args,message,after) {
    await rpc(name,{op:op(),campus,...args});
    if(!isCurrent())return;
    if(after)after();
    await reload();
    notify(message);
  }
  function edit(action,values,message) {
    return mutate('connect_acompanhar',{alvo:current.contato_id,versao:current.versao,acao:action,dados:values},message);
  }
  const current=data.contatos.find(row=>row.contato_id===state.contact);
  const now=Date.parse(data.agora);
  const open=data.contatos.filter(c=>!c.encerrado_em);
  const overdue=c=>now-Date.parse(c.ultimo_contato||c.iniciado_em) >= (c.tentativa?7:1)*86400000;
  const follow=row=>{state.contact=row.contato_id;state.tab='acompanhar';reload();};

  if(active==='painel'){
    body.append(metrics([
      ['Pessoas acolhidas',data.contatos.length],
      ...categories.map(([id,text])=>[text,data.contatos.filter(c=>c.classificacao===id).length]),
      ['Em acompanhamento',open.length],['Contato em atraso',open.filter(overdue).length],
      ['Avaliar acompanhamento',open.filter(c=>Date.parse(c.prazo_em)<=now).length]
    ]),panel('Pendências',[
      ...open.filter(c=>overdue(c)||Date.parse(c.prazo_em)<=now).map(c=>el('div',{class:'gn-connect-line'},[
        el('strong',{text:c.nome}),el('span',{class:'muted',text:overdue(c)?'Contato em atraso':'Avaliar acompanhamento'}),button('Abrir',()=>follow(c))
      ])),
      open.some(c=>overdue(c)||Date.parse(c.prazo_em)<=now)?null:el('p',{class:'muted',text:'Nenhuma pendência no momento.'})
    ]));
    return;
  }
  if(active==='cadastro'){
    const required={required:''};
    body.append(el('section',{class:'gn-connect-welcome'},[el('h2',{text:'Queremos te conhecer'}),
      el('p',{text:'É uma alegria receber você. Mais que uma igreja, uma família.'})]));
    body.append(panel('Seus dados',[form([
      field('Nome completo','nome','text','',{...required,minlength:3,maxlength:160}),
      sel('Sexo','sexo',[['','Selecione'],['feminino','Feminino'],['masculino','Masculino']]),
      field('Data de nascimento','nascimento','date','',required),
      field('Telefone ou celular','telefone','tel','',{...required,maxlength:25}),
      field('Cidade','cidade','text','',{...required,maxlength:100}),
      field('Bairro','bairro','text','',{...required,maxlength:100}),
      sel('Primeira visita?','primeira_visita',[['','Selecione'],['sim','Sim'],['nao','Não']]),
      sel('Classificação','classificacao',[['','Selecione'],...categories]),
      sel('Intenção','intencao',[['','Selecione'],...intentions]),
      sel('Local do acolhimento','canal',[['','Selecione'],...origins])
    ],'Registrar acolhimento',ficha=>{
      if(['sexo','primeira_visita','classificacao','intencao','canal'].some(key=>!ficha[key]))throw Error('Preencha as opções do acolhimento.');
      return mutate('connect_acolher',{ficha:{...ficha,primeira_visita:ficha.primeira_visita==='sim'}},'Acolhimento registrado.');
    })]));
    return;
  }
  if(active==='equipe'){
    const team=panel('Equipe do Connect',data.equipe.length?data.equipe.map(row=>el('div',{class:'gn-connect-line'},[
      el('strong',{text:row.nome}),el('span',{text:label(roles,row.papel)})
    ])):[el('p',{class:'muted',text:'Nenhuma designação ativa neste campus.'})]);
    body.append(team);
    if(data.admin){
      team.append(button('Gerenciar designações',async()=>{
        try{
          const people=await getPeople(campus);
          if(!isCurrent())return;
          team.querySelector('form')?.remove();
          team.append(form([
            sel('Genesiano','pessoa',[['','Selecione'],...people.map(p=>[p.pessoa_id,p.nome])]),
            sel('Papel','papel',[...roles,['retirar','Encerrar designação']],'integrante')
          ],'Salvar designação',values=>{
            if(!values.pessoa)throw Error('Selecione o Genesiano.');
            return mutate('connect_equipe_definir',values,'Designação atualizada.');
          }));
        }catch(error){if(isCurrent())notify(error.message);}
      }));
    }
    return;
  }
  if(active==='contatos'){
    const toolbar=el('div',{class:'gn-a14-toolbar'});
    const search=el('input',{type:'search','aria-label':'Buscar contato',placeholder:'Buscar por nome, bairro ou cidade'});
    toolbar.append(search);
    const list=el('div');
    const chosen=new Set();
    const roster=panel('Contatos',[toolbar,list]);
    const draw=()=>{
      const keyword=search.value.trim().toLocaleLowerCase('pt-BR');
      const visible=data.contatos.filter(c=>[c.nome,c.cidade,c.bairro].some(v=>v.toLocaleLowerCase('pt-BR').includes(keyword)));
      list.replaceChildren(...visible.map(c=>{
        const pick=el('input',{type:'checkbox','aria-label':'Selecionar '+c.nome});
        pick.checked=chosen.has(c.contato_id);
        pick.onchange=()=>pick.checked?chosen.add(c.contato_id):chosen.delete(c.contato_id);
        return el('div',{class:'gn-connect-line'},[
          leadership&&!c.encerrado_em?pick:null,
          el('div',{class:'gn-connect-grow'},[el('strong',{text:c.nome}),el('p',{class:'muted',text:
            label(categories,c.classificacao)+' · '+(c.responsavel?personNames.get(c.responsavel)||'Responsável designado':'Não atribuído')})]),
          el('span',{class:'gn-connect-tag',text:c.encerrado_em?'Encerrado':'Em acompanhamento'}),button('Abrir',()=>follow(c))
        ]);
      }),visible.length?null:el('p',{class:'muted',text:'Nenhum contato encontrado.'}));
    };
    search.oninput=draw;
    draw();
    if(leadership&&data.equipe.length){
      const assignment=form([sel('Responsável','responsavel',[['','Selecione'],...data.equipe.map(e=>[e.pessoa,e.nome])])],
        'Atribuir selecionados',values=>{
          if(!chosen.size||!values.responsavel)throw Error('Selecione os contatos e o responsável.');
          return mutate('connect_atribuir',{contatos:[...chosen],responsavel:values.responsavel},'Distribuição registrada.');
        });
      toolbar.after(assignment);
    }
    body.append(roster);
    return;
  }

  if(!current){
    body.append(panel('Acompanhamento',[el('p',{class:'muted',text:'Selecione um contato para consultar o acompanhamento.'}),
      button('Abrir contatos',()=>{state.tab='contatos';reload();})]));
    return;
  }
  const [history,referrals]=await Promise.all([
    rpc('connect_detalhes',{campus,alvo:current.contato_id}),
    rpc('connect_gc_opcoes',{campus,alvo:current.contato_id})
  ]);
  if(!isCurrent())return;
  const summary=panel(current.nome,[
    el('p',{class:'muted',text:label(categories,current.classificacao)+' · '+label(intentions,current.intencao)}),
    el('p',{text:current.cidade+' · '+current.bairro}),
    el('p',{text:current.encerrado_em?'Encerrado · '+label(reasons,current.motivo):'Avaliação prevista · '+stamp.format(new Date(current.prazo_em))})
  ]);
  if(current.encerrado_automaticamente){
    summary.append(el('p',{class:'gn-connect-tag',text:'Encerrado automaticamente após três tentativas sem resposta'}));
  }else if(Number.isInteger(current.tentativas_sem_resposta)){
    summary.append(el('p',{class:'gn-connect-tag',text:current.tentativas_sem_resposta+' de 3 tentativas consecutivas sem resposta'}));
  }
  if(!current.encerrado_em){
    summary.append(form([
      sel('Canal','canal',[['whatsapp','WhatsApp'],['ligacao','Telefone'],['presencial','Presencial'],['outro','Outro']],'whatsapp'),
      sel('Resultado','resultado',[['efetivo','Contato efetivo'],['sem_resposta','Sem resposta']],'efetivo'),
      field('Observação (opcional)','observacao','text','',{maxlength:500})
    ],'Registrar contato',values=>edit('contato',values,'Contato registrado.')));
    summary.append(form([
      sel('Classificação','classificacao',categories,current.classificacao),sel('Intenção','intencao',intentions,current.intencao)
    ],'Atualizar classificação e intenção',values=>edit('revisao',values,'Acompanhamento atualizado.')));
    summary.append(form([
      field('Dias adicionais','dias','number','',{min:1,required:''})
    ],'Prorrogar',values=>edit('prorrogacao',values,'Acompanhamento prorrogado.')));
    summary.append(form([sel('Motivo do encerramento','motivo',[['','Selecione'],...reasons])],'Encerrar',values=>{
      if(!values.motivo)throw Error('Selecione o motivo.');
      return edit('encerramento',values,'Acompanhamento encerrado.');
    }));
  }else{
    summary.append(button('Reabrir acompanhamento',async()=>{
      try{await edit('reabertura',{},'Acompanhamento reaberto.');}
      catch(error){if(isCurrent())notify(error.message);}
    }));
  }
  const eventLabels={acolhimento:'Acolhimento',atribuicao:'Alteração de responsável',contato:'Contato',revisao:'Atualização da classificação',encerramento:'Encerramento',reabertura:'Reabertura',prorrogacao:'Prorrogação',vinculacao:'Vínculo com Cadastro Único'};
  const contactDetail=h=>h.dados.canal+' · '+(h.dados.resultado==='efetivo'?'Contato efetivo':'Sem resposta');
  const gc=panel('Encaminhamentos para GC',referrals.historico.map(item=>el('p',{text:item.gc+' · '+gcSituation(item)})));
  if(!current.encerrado_em && referrals.grupos.length){
    gc.append(form([sel('Grupo','grupo',[['','Selecione'],...referrals.grupos.map(group=>[
      group.id,[group.nome,group.bairro,group.perfil,group.horario?.slice(0,5)].filter(Boolean).join(' · ')
    ])])],'Encaminhar ao GC',({grupo})=>{
      if(!grupo)throw Error('Selecione o grupo.');
      return mutate('connect_gc_enviar',{alvo:current.contato_id,grupo},'Encaminhamento registrado.');
    }));
  }
  if(!referrals.historico.length&&!referrals.grupos.length)gc.append(el('p',{class:'muted',text:'Nenhum encaminhamento ou grupo disponível.'}));
  body.append(summary,gc,panel('Histórico',history.map(h=>el('article',{class:'gn-connect-line'},[
    el('div',{class:'gn-connect-grow'},[
      el('strong',{text:eventLabels[h.tipo]}),
      el('p',{class:'muted',text:[stamp.format(new Date(h.data)),h.autor].filter(Boolean).join(' · ')}),
      h.tipo==='acolhimento'?el('p',{text:label(origins,h.dados.canal)}):null,
      h.tipo==='contato'?el('p',{text:contactDetail(h)}):null,
      h.dados.observacao?el('p',{text:h.dados.observacao}):null
    ])
  ]))));
};

function gcSituation(item){
  if(item.resultado==='conectado')return 'Conectado';
  if(item.resultado==='nao_conectado')return 'Não conectado';
  return item.recebido_em?'Recebido · aguardando resultado':'Aguardando recebimento';
}

window.genesisConnectRecebidos=async function({target,campus,el,panel,form,sel,button,rpc,op,notify,reload,isCurrent}){
  const items=await rpc('connect_gc_recebidos',{campus});
  if(!isCurrent()||!items.length)return;
  const send=async(alvo,resposta)=>{
    await rpc('connect_gc_responder',{op:op(),campus,alvo,resposta});
    if(isCurrent()){await reload();notify('Encaminhamento atualizado.');}
  };
  const rows=items.map(item=>{
    let action=null;
    if(!item.recebido_em)action=button('Confirmar recebimento',async()=>{
      try{await send(item.id,'recebido');}catch(error){if(isCurrent())notify(error.message);}
    });
    else if(!item.resultado)action=form([
      sel('Resultado','resposta',[['','Selecione'],['conectado','Conectado'],['nao_conectado','Não conectado']])
    ],'Registrar resultado',({resposta})=>{
      if(!resposta)throw Error('Selecione o resultado.');
      return send(item.id,resposta);
    });
    return el('div',{class:'gn-panel'},[
      el('strong',{text:item.nome}),el('p',{class:'muted',text:item.gc+' · '+gcSituation(item)}),action
    ]);
  });
  const count=items.filter(item=>!item.recebido_em).length;
  target.prepend(panel(count?'Encaminhamentos do Connect · '+count+' aguardando recebimento':'Encaminhamentos do Connect',rows));
};
