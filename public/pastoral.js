'use strict';
// A15-08/10/11 · Equipe Pastoral de Acolhimento e Integração (equipe paralela, não ministério).
// Autorização no servidor (pastoral_painel e RPCs); a tela só reflete o que o servidor devolve.
window.genesisPastoral=async function({target,campus,local,ui,service,isCurrent,state}) {
  const {el,button,panel,field,sel,form,moduleTabs,metrics}=ui;
  const {rpc,notify,op,reload,getPeople}=service;
  const data=await rpc('pastoral_painel',{campus});
  if(!isCurrent())return;
  const papeis=data.papeis||[];
  const resp=papeis.includes('responsavel');
  const categories=[['novo_convertido','Novo convertido'],['filho_prodigo','Filho pródigo'],['visitante','Visitante'],['nao_enturmado','Não enturmado']];
  const intentions=[['integrar','Deseja integrar a Gênesis'],['visitando','Está visitando'],['indeciso','Ainda não decidiu']];
  const origins=[['sala_pastoral','Sala Pastoral'],['recepcao','Recepção geral'],['connect','Connect'],['outro','Outro canal']];
  const roles=[['responsavel','Responsável'],['participante','Participante'],['pastor','Pastor'],['presbitero','Presbítero']];
  const cafeStates=[['convidado','Convidado'],['confirmado','Confirmou'],['recusou','Não poderá'],['presente','Participou'],['ausente','Não participou']];
  const careStates={aberto:'Aberto',em_atendimento:'Em atendimento',encerrado:'Encerrado'};
  const label=(items,id)=>items.find(([code])=>code===id)?.[1]||'—';
  const stamp=new Intl.DateTimeFormat('pt-BR-u-ca-gregory-nu-latn',{dateStyle:'short',timeStyle:'short',timeZone:data.fuso});
  // Horários do Café são locais do campus (Agenda): exibidos sem conversão de fuso.
  const localTime=v=>{const [d,t]=String(v).split('T');const [y,m,dd]=d.split('-');return dd+'/'+m+'/'+y+' '+t.slice(0,5);};
  const tabs=[
    ...(data.gestor?[['fila','Interessados','pessoas']]:[]),
    ...(papeis.length?[['acolher','Sala Pastoral','missao']]:[]),
    ...(data.gestor?[['cafe','Café de Recepção','agenda']]:[]),
    ...(papeis.length?[['cuidado','Cuidado pastoral','pessoas']]:[]),
    ...(data.gestor?[['equipe','Equipe','pessoas']]:[])
  ];
  const active=tabs.some(([id])=>id===state.tab)?state.tab:tabs[0][0];
  const body=el('div',{class:'gn-connect-body'});
  target.replaceChildren(el('div',{class:'gn-connect-title'},[el('h1',{text:'Equipe Pastoral'}),el('p',{class:'muted',text:local})]),
    moduleTabs('Áreas da Equipe Pastoral',active,tabs,id=>{state.tab=id;reload();}),body);
  async function mutate(name,args,message) {
    await rpc(name,{op:op(),campus,...args});
    if(!isCurrent())return;
    await reload();
    notify(message);
  }
  const act=(text,fn)=>button(text,async()=>{try{await fn();}catch(error){if(isCurrent())notify(error.message);}});
  const line=(title,detail,actions=[])=>el('div',{class:'gn-connect-line'},[
    el('div',{class:'gn-connect-grow'},[el('strong',{text:title}),...[].concat(detail).filter(Boolean).map(t=>el('p',{class:'muted',text:t}))]),...actions]);

  if(active==='fila'){
    const fila=data.fila||[];
    const open=fila.filter(c=>!c.encerrado_em);
    body.append(metrics([['Interessados em integrar',open.length],['Sem Café registrado',open.filter(c=>!c.cafe).length],
      ['Encaminhados à Trilha',fila.filter(c=>c.trilha).length]]));
    const upcoming=(data.cafes||[]).filter(c=>!c.cancelado&&!c.iniciado);
    const chosen=new Set();
    const invite=resp&&upcoming.length?form([
      sel('Café','cafe',[['','Selecione'],...upcoming.map(c=>[c.cafe_id,c.titulo+' · '+localTime(c.inicio)])])
    ],'Convidar selecionados',({cafe})=>{
      if(!cafe)throw Error('Selecione o Café.');
      if(!chosen.size)throw Error('Selecione ao menos uma pessoa.');
      return mutate('pastoral_convidar',{cafe,contatos:[...chosen]},'Convites registrados.');
    }):null;
    body.append(panel('Pessoas que desejam integrar a Gênesis',[
      el('p',{class:'muted',text:'Aparecem aqui independentemente de quem acolheu. O Café é facultativo e não bloqueia a Trilha, o GC ou o Batismo.'}),
      invite,
      ...(fila.length?fila.map(c=>{
        const box=resp&&!c.encerrado_em?el('input',{type:'checkbox','aria-label':'Selecionar '+c.nome}):null;
        if(box)box.onchange=()=>box.checked?chosen.add(c.contato_id):chosen.delete(c.contato_id);
        return el('div',{class:'gn-connect-line'},[box,el('div',{class:'gn-connect-grow'},[
          el('strong',{text:c.nome}),
          el('p',{class:'muted',text:[label(categories,c.classificacao),label(origins,c.origem),c.acolhido_por?'Acolhido por '+c.acolhido_por:'Autoatendimento',stamp.format(new Date(c.recebido_em))].join(' · ')}),
          el('p',{class:'muted',text:['Connect: '+(c.responsavel_connect||'aguardando distribuição'),'Café: '+(c.cafe?label(cafeStates,c.cafe):'—'),c.trilha?'Encaminhado à Trilha':null,c.encerrado_em?'Acompanhamento encerrado':null].filter(Boolean).join(' · ')}),
          el('p',{text:[c.telefone,c.bairro,c.cidade].join(' · ')})
        ]),resp&&!c.trilha?act('Encaminhar à Trilha',()=>mutate('pastoral_trilha',{contato:c.contato_id},'Encaminhamento à Trilha registrado.')):null]);
      }):[el('p',{class:'muted',text:'Nenhum interessado no momento.'})])
    ]));
    return;
  }
  if(active==='acolher'){
    const required={required:''};
    body.append(panel('Acolhimento na Sala Pastoral',[el('p',{class:'muted',text:'Mesmo registro do Connect. Você fica identificado como quem acolheu; a continuidade segue com o Connect e os responsáveis da equipe.'}),form([
      field('Nome completo','nome','text','',{...required,minlength:3,maxlength:160}),
      sel('Sexo','sexo',[['','Selecione'],['feminino','Feminino'],['masculino','Masculino']]),
      field('Data de nascimento','nascimento','date','',required),
      field('Telefone ou celular','telefone','tel','',{...required,maxlength:25}),
      field('Cidade','cidade','text','',{...required,maxlength:100}),
      field('Bairro','bairro','text','',{...required,maxlength:100}),
      sel('Primeira visita?','primeira_visita',[['','Selecione'],['sim','Sim'],['nao','Não']]),
      sel('Classificação','classificacao',[['','Selecione'],...categories]),
      sel('Intenção','intencao',[['','Selecione'],...intentions]),
      sel('Local do acolhimento','canal',origins,'sala_pastoral')
    ],'Registrar acolhimento',ficha=>{
      if(['sexo','primeira_visita','classificacao','intencao'].some(key=>!ficha[key]))throw Error('Preencha as opções do acolhimento.');
      return mutate('connect_acolher',{ficha:{...ficha,primeira_visita:ficha.primeira_visita==='sim'}},'Acolhimento registrado.');
    })]));
    return;
  }
  if(active==='cafe'){
    if(resp)body.append(panel('Novo Café de Recepção',[el('p',{class:'muted',text:'O Café entra na Agenda do campus como atividade única. Datas livres, conforme a demanda.'}),form([
      field('Título','titulo','text','Café de Recepção',{required:'',minlength:3,maxlength:140}),
      field('Início','inicio','datetime-local','',{required:''}),
      field('Término','fim','datetime-local','',{required:''}),
      sel('Visibilidade na Agenda','visibilidade',[['gestao','Gestão'],['liderancas','Lideranças'],['campus','Campus']],'gestao'),
      field('Descrição (opcional)','descricao','text','',{maxlength:500})
    ],'Criar Café',dados=>mutate('pastoral_cafe_criar',{dados},'Café criado e incluído na Agenda.'))]));
    const cafes=data.cafes||[];
    body.append(panel('Cafés',cafes.length?cafes.map(c=>{
      const box=el('div',{class:'gn-panel'},[el('strong',{text:c.titulo}),
        el('p',{class:'muted',text:localTime(c.inicio)+' – '+localTime(c.fim).slice(-5)+(c.cancelado?' · Cancelado':c.iniciado?' · Iniciado':'')})]);
      const counts=cafeStates.map(([code,name])=>[name,c.convites.filter(v=>v.estado===code).length]).filter(([,n])=>n);
      if(counts.length)box.append(el('p',{text:counts.map(([n,q])=>n+': '+q).join(' · ')}));
      c.convites.forEach(v=>{
        const options=cafeStates.filter(([code])=>c.iniciado||!['presente','ausente'].includes(code));
        const pick=el('select',{'aria-label':'Situação de '+v.nome},options.map(([code,name])=>el('option',{value:code,text:name})));
        pick.value=v.estado;pick.disabled=!resp||c.cancelado;
        pick.onchange=async()=>{try{await mutate('pastoral_convite',{cafe:c.cafe_id,contato:v.contato_id,estado:pick.value},'Situação atualizada.');}
          catch(error){pick.value=v.estado;if(isCurrent())notify(error.message);}};
        box.append(el('div',{class:'gn-connect-line'},[el('span',{class:'gn-connect-grow',text:v.nome}),pick]));
      });
      if(!c.convites.length)box.append(el('p',{class:'muted',text:'Sem convidados. Convide pela aba Interessados.'}));
      if(resp&&!c.cancelado&&!c.iniciado)box.append(act('Cancelar Café',()=>mutate('pastoral_cafe_cancelar',{cafe:c.cafe_id},'Café cancelado na Agenda.')));
      return box;
    }):[el('p',{class:'muted',text:'Nenhum Café nos últimos 180 dias.'})]));
    return;
  }
  if(active==='cuidado'){
    const cases=data.cuidados||[];
    body.append(panel('Cuidado pastoral',[el('p',{class:'muted',text:'Conteúdo confidencial. Visível apenas aos responsáveis da equipe e ao atendente designado.'}),
      ...(cases.length?cases.map(k=>{
        const box=el('div',{class:'gn-panel'},[el('strong',{text:k.contato}),
          el('p',{class:'muted',text:[careStates[k.estado],k.atribuido_nome?'Atendente: '+k.atribuido_nome:'Sem atendente',stamp.format(new Date(k.aberto_em))].join(' · ')}),
          el('p',{text:k.motivo}),el('p',{class:'muted',text:k.telefone}),
          ...k.registros.map(g=>el('p',{class:'muted',text:stamp.format(new Date(g.em))+' · '+g.autor+' · '+({nota:'Anotação',atribuicao:'Atribuição',encerramento:'Encerramento',reabertura:'Reabertura'}[g.tipo])+(g.texto?': '+g.texto:'')}))]);
        const upd=(acao,dados,msg)=>mutate('pastoral_cuidado_atualizar',{caso:k.caso_id,versao:k.versao,acao,dados},msg);
        if(resp&&k.estado!=='encerrado')box.append(form([sel('Atendente','pessoa',[['','Selecione'],...(data.atendentes||[]).map(a=>[a.pessoa,a.nome])],k.atribuido||'')],
          'Designar atendente',({pessoa})=>{if(!pessoa)throw Error('Selecione o atendente.');return upd('atribuir',{pessoa},'Atendente designado.');}));
        if(k.estado!=='encerrado'){
          box.append(form([el('label',{class:'gn-field'},[el('span',{text:'Anotação confidencial'}),el('textarea',{name:'texto',maxlength:2000,rows:3,required:''})])],
            'Registrar anotação',({texto})=>upd('nota',{texto},'Anotação registrada.')));
          box.append(act('Encerrar caso',()=>upd('encerrar',{},'Caso encerrado.')));
        }else box.append(act('Reabrir caso',()=>upd('reabrir',{},'Caso reaberto.')));
        return box;
      }):[el('p',{class:'muted',text:'Nenhum caso sob sua responsabilidade.'})])]));
    return;
  }
  if(active==='equipe'){
    const team=panel('Equipe Pastoral de Acolhimento e Integração',[
      el('p',{class:'muted',text:'Equipe paralela ao Connect, sem status de ministério. Pastores e presbíteros designados acolhem na Sala Pastoral sem acesso aos dados confidenciais.'}),
      ...(data.equipe.length?data.equipe.map(row=>line(row.nome,label(roles,row.papel))):[el('p',{class:'muted',text:'Nenhuma designação ativa neste campus.'})])]);
    body.append(team);
    if(data.admin)team.append(act('Gerenciar designações',async()=>{
      const people=await getPeople(campus);
      if(!isCurrent())return;
      team.querySelector('form')?.remove();
      team.append(form([
        sel('Genesiano','pessoa',[['','Selecione'],...people.map(p=>[p.pessoa_id,p.nome])]),
        sel('Papel','papel',roles,'participante'),
        sel('Ação','ativo',[['true','Designar'],['false','Encerrar designação']],'true')
      ],'Salvar designação',values=>{
        if(!values.pessoa)throw Error('Selecione o Genesiano.');
        return mutate('pastoral_designar',{pessoa:values.pessoa,papel:values.papel,ativo:values.ativo==='true'},'Designação atualizada.');
      }));
    }));
  }
};
