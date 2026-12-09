'use strict';

window.genesisConnect=async function({target,campus,local,ui,service,isCurrent,state}) {
  const buscaNorm=t=>String(t??'').toLocaleLowerCase('pt-BR').normalize('NFD').replace(/\p{Diacritic}/gu,'');
  const {el,button,panel,field,sel,form,moduleTabs,metrics}=ui;
  const {rpc,notify,op,reload,getPeople}=service;
  const data=await rpc('connect_painel',{campus});
  if(!isCurrent())return;
  const leadership=['lider','auxiliar'].includes(data.papel);
  const categories=[['novo_convertido','Novo convertido'],['filho_prodigo','Filho pródigo'],['visitante','Visitante'],['nao_enturmado','Não enturmado']];
  const intentions=[['integrar','Deseja integrar a Gênesis'],['visitando','Está visitando'],['indeciso','Ainda não decidiu']];
  const reasons=[['integrado','Integrado'],['sem_integracao','Acompanhado sem integração'],['sem_retorno','Encerrado sem resposta'],['nao_deseja','Não deseja continuar'],['outro','Outro']];
  const origins=[['recepcao','Recepção geral'],['sala_pastoral','Sala Pastoral'],['connect','Connect'],['outro','Outro canal']];
  const roles=[['lider','Líder'],['auxiliar','Auxiliar da liderança'],['integrante','Integrante']];
  const channels=[['whatsapp','WhatsApp'],['ligacao','Telefone'],['presencial','Presencial'],['outro','Outro']];
  const label=(items,id)=>items.find(([code])=>code===id)?.[1]||'—';
  const stamp=new Intl.DateTimeFormat('pt-BR-u-ca-gregory-nu-latn',{dateStyle:'short',timeStyle:'short',timeZone:data.fuso});
  const dayStamp=new Intl.DateTimeFormat('pt-BR-u-ca-gregory-nu-latn',{dateStyle:'short',timeZone:data.fuso});
  const personNames=new Map(data.equipe.map(x=>[x.pessoa,x.nome]));
  const title=el('div',{class:'gn-connect-title'},[
    el('h1',{text:'Connect'}),el('p',{class:'muted',text:local})
  ]);
  // DIR-CONNECT-SECRETARIA-CONSULTA: Secretaria autorizada do campus consulta contatos e histórico, somente leitura.
  const consulta=!data.papel&&!!data.secretaria;
  const tabs=[
    ...(consulta?[['painel','Painel','geral'],['contatos','Contatos','pessoas'],['acompanhar','Acompanhamento','missao']]:[]),
    ...(data.papel?[['painel','Painel','geral'],['contatos','Contatos','pessoas'],['acompanhar','Acompanhamento','missao'],['cadastro','Queremos te conhecer','pessoas'],['biblioteca','Biblioteca','geral']]:[]),
    ...(data.papel==='lider'||data.admin?[['publico','Formulário e QR Code','geral']]:[]),
    ...(leadership||data.admin?[['indicadores','Indicadores','geral'],['equipe','Equipe','pessoas']]:[])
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
  // Contatos em leitura (Secretaria) não entram no painel de quem também tem papel no Connect.
  const scope=data.papel?data.contatos.filter(c=>!c.leitura):data.contatos;
  const open=scope.filter(c=>!c.encerrado_em);
  const ownerOf=c=>c.responsavel?personNames.get(c.responsavel)||c.responsavel_nome||'Responsável designado':'Não atribuído';
  // Alertas calculados no servidor (A15-07): 24 h, semanal e avaliação ao fim do prazo.
  const alertOf=c=>c.primeiro_contato_atrasado?'Primeiro contato em atraso (24 h)':c.contato_semanal_atrasado?'Contato semanal em atraso':c.avaliar?'Avaliar encerramento ou prorrogação':null;
  const follow=row=>{state.contact=row.contato_id;state.tab='acompanhar';reload();};
  const line=(c,text)=>el('div',{class:'gn-connect-line'},[
    el('div',{class:'gn-connect-grow'},[el('strong',{text:c.nome}),el('p',{class:'muted',text})]),button('Abrir',()=>follow(c))
  ]);
  const download=(name,rows)=>{
    const csv=rows.map(r=>r.map(v=>'"'+String(v??'').replace(/"/g,'""')+'"').join(';')).join('\r\n');
    const a=el('a',{href:URL.createObjectURL(new Blob(['﻿'+csv],{type:'text/csv;charset=utf-8'})),download:name});
    document.body.append(a);a.click();setTimeout(()=>{URL.revokeObjectURL(a.href);a.remove();},1000);
  };

  if(active==='painel'){
    const pending=open.filter(alertOf);
    const unassigned=open.filter(c=>!c.responsavel);
    const awareness=scope.filter(c=>c.ciencia_pendente);
    body.append(metrics([
      ['Pessoas acolhidas',scope.length],
      ...categories.map(([id,text])=>[text,scope.filter(c=>c.classificacao===id).length]),
      ['Em acompanhamento',open.length],['Com alerta',pending.length],
      ...(leadership?[['Aguardando distribuição',unassigned.length],['Ciência pendente',awareness.length]]:[]),
      ['Desejam integrar',open.filter(c=>c.intencao==='integrar').length]
    ]),panel('Pendências',[
      ...pending.map(c=>line(c,alertOf(c)+(c.responsavel?' · '+ownerOf(c):''))),
      pending.length?null:el('p',{class:'muted',text:'Nenhuma pendência de contato no momento.'})
    ]));
    if(consulta)body.append(el('p',{class:'muted gn-connect-consulta',text:'Consulta da Secretaria · somente leitura. Registro, distribuição e encerramento ficam com a equipe do Connect.'}));
    if(leadership){
      body.append(panel('Aguardando distribuição',[
        ...unassigned.map(c=>line(c,label(categories,c.classificacao)+' · '+label(intentions,c.intencao)+' · '+label(origins,c.origem)+(c.menor?' · Menor de idade':''))),
        unassigned.length?null:el('p',{class:'muted',text:'Todos os contatos em acompanhamento têm integrante de referência.'})
      ]),panel('Encerramentos aguardando ciência da liderança',[
        ...awareness.map(c=>line(c,label(reasons,c.motivo)+(c.encerrado_automaticamente?' · automático':'')+(c.detalhe_motivo?' · '+c.detalhe_motivo:''))),
        awareness.length?null:el('p',{class:'muted',text:'Nenhum encerramento pendente de ciência.'})
      ]));
    }
    return;
  }
  if(active==='cadastro'){
    const required={required:''};
    body.append(el('section',{class:'gn-connect-welcome'},[el('h2',{text:'Queremos te conhecer'}),
      el('p',{text:'É uma alegria receber você. Mais que uma igreja, uma família.'})]));
    body.append(panel('Registro pelo Connect',[el('p',{class:'muted',text:'Registro feito por integrante autenticado: o sistema identifica você como operador. Para autoatendimento, use o QR Code público.'}),form([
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
  if(active==='publico'){
    const pub=data.publico||{};
    const base=location.origin+'/conhecer/?campus='+encodeURIComponent(data.codigo);
    const status=!data.aviso_publicado?'Aguardando publicação do aviso de privacidade validado pelo responsável institucional (A01 §30).'
      :pub.ativo?'Formulário público ativo.':'Formulário público desativado.';
    body.append(panel('Situação do formulário público',[el('p',{text:status}),form([
      sel('Formulário','ativo',[['false','Desativado'],['true','Ativo']],String(!!pub.configurado))
    ],'Salvar configuração',values=>mutate('connect_publico_definir',{ativo:values.ativo==='true'},'Configuração salva.')),
      el('p',{class:'muted',text:'Instagram e canais de WhatsApp do campus são mantidos no Cadastro Base (Administração).'})]));
    if(!window.genesisQr)await import('/qr.js?v=0.5.8-rc.3');
    if(!isCurrent())return;
    const celebration=el('input',{type:'text',maxlength:80,placeholder:'Opcional · ex.: Celebração de domingo 18h','aria-label':'Celebração'});
    const grid=el('div',{class:'gn-connect-qr-grid'});
    const draw=()=>grid.replaceChildren(...origins.map(([code,name])=>{
      const url=base+'&origem='+code+(celebration.value.trim()?'&celebracao='+encodeURIComponent(celebration.value.trim()):'');
      const copy=button('Copiar link',async()=>{try{await navigator.clipboard.writeText(url);notify('Link copiado.');}catch{notify('Copie o link manualmente.');}});
      return el('figure',{class:'gn-connect-qr'},[window.genesisQr.svg(url,{size:200,title:'QR Code · '+name}),
        el('figcaption',{},[el('strong',{text:name}),el('p',{class:'gn-connect-url',text:url}),copy])]);
    }));
    celebration.oninput=draw;draw();
    body.append(panel('QR Codes e links do formulário',[
      el('p',{class:'muted',text:'Um único formulário para recepção geral, Sala Pastoral, impressos e Connect. A origem fica registrada pelo QR Code utilizado. O link aponta para o endereço publicado deste ambiente.'}),
      el('label',{class:'gn-field'},[el('span',{text:'Celebração (opcional)'}),celebration]),
      grid,button('Imprimir QR Codes',()=>window.print())
    ]));
    return;
  }
  if(active==='biblioteca'){
    const libData=await rpc('connect_modelos',{campus});
    if(!isCurrent())return;
    const lib={modelos:libData?.modelos||[],instagram:libData?.instagram||null,canais:libData?.canais||[]};
    const types=[['mensagem','Mensagem'],['video','Vídeo'],['orientacao','Orientação'],['link','Link útil']];
    const cats=[...categories,['geral','Geral']];
    const editor=el('div');
    const openEditor=m=>{
      editor.replaceChildren(panel(m?'Editar modelo local':'Novo modelo local',[form([
        sel('Categoria','categoria',cats,m?.categoria||'geral'),sel('Tipo','tipo',types,m?.tipo||'mensagem'),
        field('Título','titulo','text',m?.titulo||'',{required:'',minlength:3,maxlength:120}),
        el('label',{class:'gn-field'},[el('span',{text:'Conteúdo (use {nome}, {campus} e {instagram})'}),el('textarea',{name:'conteudo',maxlength:2000,rows:5,text:m?.conteudo||''})]),
        field('Endereço (https://)','url','url',m?.url||'',{maxlength:500}),
        ...(m?[sel('Situação','ativo',[['true','Ativo'],['false','Arquivado']],'true')]:[])
      ],'Salvar modelo',values=>mutate('connect_modelo_salvar',{modelo:m?.id||null,dados:{...values,versao:m?.versao,ativo:values.ativo!=='false'}},'Modelo salvo.'))]));
    };
    body.append(panel('Biblioteca do Connect',[
      el('p',{class:'muted',text:'Modelos United (globais) e do campus. Os globais não são alterados pelo campus. Vídeos e materiais não têm sequência obrigatória.'}),
      leadership?button('Novo modelo local',()=>openEditor(null)):null,
      lib.instagram||lib.canais.length?el('div',{class:'gn-connect-lib'},[el('h3',{text:'Canais institucionais do campus'}),
        lib.instagram?el('p',{},[el('a',{href:lib.instagram,target:'_blank',rel:'noopener noreferrer',text:'Instagram oficial'})]):null,
        ...lib.canais.map(k=>el('p',{},[el('a',{href:'https://wa.me/'+k.telefone,target:'_blank',rel:'noopener noreferrer',text:'WhatsApp · '+k.nome})]))]):null,
      ...cats.map(([code,name])=>{
        const items=lib.modelos.filter(m=>m.categoria===code);
        if(!items.length)return null;
        return el('div',{class:'gn-connect-lib'},[el('h3',{text:name}),...items.map(m=>el('article',{class:'gn-connect-line'},[
          el('div',{class:'gn-connect-grow'},[el('strong',{text:m.titulo}),el('p',{class:'muted',text:label(types,m.tipo)+(m.global?' · United':' · Campus')}),
            m.conteudo?el('p',{class:'gn-connect-msg',text:m.conteudo}):null,
            m.url?el('a',{href:m.url,target:'_blank',rel:'noopener noreferrer',text:'Abrir material'}):null]),
          leadership&&!m.global?button('Editar',()=>openEditor(m)):null
        ]))]);
      }),
      lib.modelos.length?null:el('p',{class:'muted',text:'Nenhum modelo cadastrado. A liderança local pode cadastrar mensagens, vídeos, orientações e links.'})
    ]),editor);
    return;
  }
  if(active==='indicadores'){
    const today=new Date().toISOString().slice(0,10);
    state.de=state.de||new Date(Date.now()-90*86400000).toISOString().slice(0,10);
    state.ate=state.ate||today;
    // Etapa 08 · A15-09: filtros por categoria e celebração (texto do primeiro acolhimento). Integração, GC, Café e Trilha aguardam definição.
    const filtros={categoria:state.categoria||null,celebracao:state.celebracao||null};
    const kpi=await rpc('connect_indicadores',{campus,de:state.de,ate:state.ate,...filtros});
    if(!isCurrent())return;
    const celebrations=[...new Set([...(kpi.celebracoes||[]),...(state.celebracao?[state.celebracao]:[])])];
    const filter=form([field('De','de','date',state.de,{required:''}),field('Até','ate','date',state.ate,{required:''}),
      sel('Categoria','categoria',[['','Todas'],...categories],state.categoria||''),
      sel('Celebração','celebracao',[['','Todas'],...celebrations.map(x=>[x,x])],state.celebracao||'')],'Aplicar filtros',values=>{
      state.de=values.de;state.ate=values.ate;state.categoria=values.categoria||'';state.celebracao=values.celebracao||'';return reload();
    });
    const filterNote=[filtros.categoria?'Categoria: '+label(categories,filtros.categoria):'',filtros.celebracao?'Celebração: '+filtros.celebracao:''].filter(Boolean).join(' · ');
    const rowsOf=(items,obj)=>items.map(([code,name])=>[name,obj[code]||0]);
    const agg=[['Indicador','Valor'],['Período',state.de+' a '+state.ate],...(filterNote?[['Filtros',filterNote]]:[]),['Pessoas acolhidas',kpi.total],['Em acompanhamento',kpi.em_acompanhamento],
      ['Sem responsável',kpi.sem_responsavel],['Com alerta de contato',kpi.atrasados],['Encaminhados a GC',kpi.gc_encaminhados],['Conectados a GC',kpi.gc_conectados],
      ['Vinculados ao Cadastro Único',kpi.vinculados_cadastro],
      ...rowsOf(categories,kpi.por_categoria).map(([n,v])=>['Categoria · '+n,v]),...rowsOf(intentions,kpi.por_intencao).map(([n,v])=>['Intenção · '+n,v]),
      ...rowsOf(origins,kpi.por_origem).map(([n,v])=>['Origem · '+n,v]),...rowsOf(reasons,kpi.por_motivo).map(([n,v])=>['Encerramento · '+n,v])];
    const tableOf=rows=>el('div',{class:'gn-scroll'},[el('table',{},[el('tbody',{},rows.map(r=>el('tr',{},r.map(v=>el('td',{text:String(v)})))))])]);
    // Etapa 08 · A15-09: visão consolidada só dos campus em que o servidor já autoriza os indicadores; sem dados nominais.
    let united=null;
    try{united=await rpc('connect_indicadores_consolidado',{de:state.de,ate:state.ate,...filtros});}catch(_){united=null;}
    if(!isCurrent())return;
    const unitedPanel=united&&united.campi.length>1?panel('Visão United · campus autorizados',[
      el('p',{class:'muted',text:'Somente indicadores agregados dos campus em que você já tem acesso aos indicadores do Connect.'}),
      el('div',{class:'gn-scroll'},[el('table',{class:'gn-connect-united'},[
        el('thead',{},[el('tr',{},['Campus','Acolhidas','Em acompanhamento','Com alerta','Encaminhados a GC','Conectados a GC'].map(t=>el('th',{text:t})))]),
        el('tbody',{},[...united.campi,{campus:'Total',...united.total,total_row:true}].map(x=>el('tr',x.total_row?{class:'gn-total'}:{},
          [x.campus,x.total,x.em_acompanhamento,x.atrasados,x.gc_encaminhados,x.gc_conectados].map(v=>el('td',{text:String(v??0)})))))
      ])])
    ]):null;
    const printPdf=()=>{
      const close=()=>document.body.classList.remove('gn-print-indicadores');
      document.body.classList.add('gn-print-indicadores');
      window.addEventListener('afterprint',close,{once:true});
      try{window.print();}catch(error){window.removeEventListener('afterprint',close);close();throw error;}
    };
    const report=el('div',{class:'gn-connect-print'},[
      el('div',{class:'gn-connect-print-head'},[el('h2',{text:'Connect · Indicadores'}),el('p',{text:local+' · '+state.de+' a '+state.ate+(filterNote?' · '+filterNote:'')})]),
      metrics([
      ['Pessoas acolhidas',kpi.total],['Em acompanhamento',kpi.em_acompanhamento],['Com alerta',kpi.atrasados],
      ['Encaminhados a GC',kpi.gc_encaminhados],['Conectados a GC',kpi.gc_conectados],['Vinculados ao Cadastro Único',kpi.vinculados_cadastro]
    ]),panel('Distribuição',[tableOf(agg.slice(filterNote?10:9))]),unitedPanel]);
    body.append(panel('Período e filtros',[filter,...(filterNote?[el('p',{class:'muted',text:'Filtros aplicados: '+filterNote})]:[])]),report,
    kpi.por_responsavel.length?panel('Por integrante',[tableOf([['Integrante','Contatos','Em aberto','Pendências'],...kpi.por_responsavel.map(r=>[r.nome,r.contatos,r.abertos,r.pendencias])])]):el('span'),
    panel('Exportações',[
      el('p',{class:'muted',text:'O PDF e o CSV de indicadores não contêm dados pessoais. A lista nominal é minimizada (sem telefone, nascimento ou observações), exige confirmação em duas etapas e fica registrada na auditoria.'}),
      button('Exportar indicadores (PDF)',printPdf),
      button('Exportar indicadores (CSV)',()=>download('connect-indicadores-'+state.de+'-'+state.ate+'.csv',agg)),
      leadership?button('Exportar lista nominal (CSV)',async()=>{
        try{
          const rows=await rpc('connect_exportar',{campus,de:state.de,ate:state.ate});
          if(!isCurrent())return;
          download('connect-nominal-'+state.de+'-'+state.ate+'.csv',[['Nome','Recebido em','Classificação','Intenção','Bairro','Responsável','Situação','Motivo'],
            ...rows.map(r=>[r.nome,r.recebido,label(categories,r.classificacao),label(intentions,r.intencao),r.bairro,r.responsavel||'',
              r.situacao==='encerrado'?'Encerrado':'Em acompanhamento',r.motivo?label(reasons,r.motivo):''])]);
          notify('Exportação registrada na auditoria.');
        }catch(error){if(isCurrent())notify(error.message);}
      }):null
    ]));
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
    const situation=el('select',{'aria-label':'Situação'},[['abertos','Em acompanhamento'],['alerta','Com alerta'],['sem','Sem responsável'],['encerrados','Encerrados'],['todos','Todos']]
      .map(([v,t])=>el('option',{value:v,text:t})));
    situation.value=state.situacao||'abertos';
    toolbar.append(search,situation);
    const list=el('div');
    const chosen=new Set();
    const roster=panel('Contatos',[toolbar,list]);
    const draw=()=>{
      state.situacao=situation.value;
      const keyword=buscaNorm(search.value.trim());
      const visible=data.contatos.filter(c=>[c.nome,c.cidade,c.bairro].some(v=>buscaNorm(v).includes(keyword)))
        .filter(c=>({abertos:!c.encerrado_em,alerta:!!alertOf(c),sem:!c.encerrado_em&&!c.responsavel,encerrados:!!c.encerrado_em,todos:true})[situation.value]);
      list.replaceChildren(...visible.map(c=>{
        const pick=el('input',{type:'checkbox','aria-label':'Selecionar '+c.nome});
        pick.checked=chosen.has(c.contato_id);
        pick.onchange=()=>pick.checked?chosen.add(c.contato_id):chosen.delete(c.contato_id);
        return el('div',{class:'gn-connect-line'},[
          leadership&&!c.encerrado_em?pick:null,
          el('div',{class:'gn-connect-grow'},[el('strong',{text:c.nome}),el('p',{class:'muted',text:
            label(categories,c.classificacao)+' · '+ownerOf(c)+(alertOf(c)?' · '+alertOf(c):'')})]),
          el('span',{class:'gn-connect-tag',text:(c.leitura?'Consulta · ':'')+(c.encerrado_em?'Encerrado':'Em acompanhamento')}),button('Abrir',()=>follow(c))
        ]);
      }),...(visible.length?[]:[el('p',{class:'muted',text:'Nenhum contato encontrado.'})]));
    };
    search.oninput=draw;situation.onchange=draw;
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
  const readOnly=!!current.leitura;
  const [history,referrals,libData]=await Promise.all([
    rpc('connect_detalhes',{campus,alvo:current.contato_id}),
    readOnly?null:rpc('connect_gc_opcoes',{campus,alvo:current.contato_id}),
    readOnly?null:rpc('connect_modelos',{campus}).catch(()=>({modelos:[],instagram:null}))
  ]);
  if(!isCurrent())return;
  const lib={modelos:libData?.modelos||[],instagram:libData?.instagram||null};
  const summary=panel(current.nome,[
    el('p',{class:'muted',text:label(categories,current.classificacao)+' · '+label(intentions,current.intencao)+' · Origem: '+label(origins,current.origem)}),
    el('p',{text:current.cidade+' · '+current.bairro}),
    current.menor?el('p',{class:'gn-connect-tag',text:'Menor de idade · responsável legal declarado ciente'}):null,
    el('p',{text:current.encerrado_em?(current.motivo==='sem_retorno'?'':'Encerrado · ')+label(reasons,current.motivo)+(current.detalhe_motivo?' · '+current.detalhe_motivo:''):'Avaliação prevista · '+dayStamp.format(new Date(current.prazo_em))}),
    alertOf(current)?el('p',{class:'gn-connect-alert',text:alertOf(current)}):null,
    readOnly?el('p',{class:'gn-connect-tag gn-connect-consulta',text:'Consulta da Secretaria · somente leitura · Responsável: '+ownerOf(current)}):null
  ]);
  if(current.encerrado_automaticamente){
    summary.append(el('p',{class:'gn-connect-tag',text:'Encerrado automaticamente após três tentativas sem resposta'}));
  }else if(Number.isInteger(current.tentativas_sem_resposta)){
    summary.append(el('p',{class:'gn-connect-tag',text:current.tentativas_sem_resposta+' de 3 tentativas consecutivas sem resposta'}));
  }
  if(readOnly){
    // Somente leitura: sem WhatsApp, tentativas, edição, prorrogação, encerramento, ciência, reabertura ou encaminhamentos.
  }else if(!current.encerrado_em){
    // WhatsApp prepara a mensagem; o envio é manual e abrir o link não registra contato (A15-02, A15-07).
    const messages=lib.modelos.filter(m=>m.tipo==='mensagem'&&[current.classificacao,'geral'].includes(m.categoria));
    const first=current.nome.split(' ')[0];
    const fill=text=>text.replaceAll('{nome}',first).replaceAll('{campus}',local).replaceAll('{instagram}',lib.instagram||'');
    const phone=current.telefone.length<=11?'55'+current.telefone:current.telefone;
    const pick=el('select',{'aria-label':'Modelo de mensagem'},[el('option',{value:'',text:'Sem modelo'}),...messages.map(m=>el('option',{value:m.id,text:m.titulo}))]);
    const wa=el('a',{class:'gn-connect-wa',target:'_blank',rel:'noopener noreferrer',text:'Preparar mensagem no WhatsApp'});
    const sync=()=>{const m=messages.find(x=>x.id===pick.value);wa.href='https://wa.me/'+phone+(m?'?text='+encodeURIComponent(fill(m.conteudo)):'');};
    pick.onchange=sync;sync();
    summary.append(el('div',{class:'gn-connect-wa-box'},[pick,wa,el('p',{class:'muted',text:'Abrir o WhatsApp não registra contato. Após conversar, registre a tentativa abaixo.'})]));
    summary.append(form([
      sel('Canal','canal',channels,'whatsapp'),
      sel('Resultado','resultado',[['efetivo','Contato efetivo'],['sem_resposta','Sem resposta']],'efetivo'),
      field('Observação (opcional)','observacao','text','',{maxlength:500})
    ],'Registrar contato',values=>edit('contato',values,'Contato registrado.')));
    summary.append(form([
      sel('Classificação','classificacao',categories,current.classificacao),sel('Intenção','intencao',intentions,current.intencao)
    ],'Atualizar classificação e intenção',values=>edit('revisao',values,'Acompanhamento atualizado.')));
    summary.append(form([
      field('Dias adicionais','dias','number','',{min:1,max:90,required:''})
    ],'Prorrogar',values=>edit('prorrogacao',values,'Acompanhamento prorrogado.')));
    summary.append(form([sel('Motivo do encerramento','motivo',[['','Selecione'],...reasons]),
      field('Detalhamento (obrigatório para "Outro")','detalhe','text','',{maxlength:300})],'Encerrar',values=>{
      if(!values.motivo)throw Error('Selecione o motivo.');
      if(values.motivo==='outro'&&values.detalhe.trim().length<3)throw Error('Descreva o motivo do encerramento.');
      return edit('encerramento',values,leadership?'Acompanhamento encerrado.':'Acompanhamento encerrado. A liderança foi sinalizada para ciência.');
    }));
  }else{
    if(leadership&&current.ciencia_pendente)summary.append(button('Registrar ciência da liderança',async()=>{
      try{await edit('ciencia',{},'Ciência registrada.');}catch(error){if(isCurrent())notify(error.message);}
    }));
    summary.append(button('Reabrir acompanhamento',async()=>{
      try{await edit('reabertura',{},'Acompanhamento reaberto.');}
      catch(error){if(isCurrent())notify(error.message);}
    }));
  }
  const eventLabels={acolhimento:'Acolhimento',atribuicao:'Alteração de responsável',contato:'Contato',revisao:'Atualização da classificação',encerramento:'Encerramento',reabertura:'Reabertura',prorrogacao:'Prorrogação',vinculacao:'Vínculo com Cadastro Único',ciencia:'Ciência da liderança',cafe:'Café de Recepção',trilha:'Encaminhamento à Trilha'};
  const cafeStates={convidado:'Convidado',confirmado:'Confirmou presença',recusou:'Não poderá participar',presente:'Participou',ausente:'Não participou'};
  const contactDetail=h=>label(channels,h.dados.canal)+' · '+(h.dados.resultado==='efetivo'?'Contato efetivo':'Sem resposta')+(h.dados.conta===false?' · mesma janela de 24 h':'');
  const gc=readOnly?null:panel('Encaminhamentos para GC',referrals.historico.map(item=>el('p',{text:item.gc+' · '+gcSituation(item)})));
  if(!readOnly && !current.encerrado_em && referrals.grupos.length){
    gc.append(form([sel('Grupo','grupo',[['','Selecione'],...referrals.grupos.map(group=>[
      group.id,[group.nome,group.bairro,group.perfil,group.horario?.slice(0,5)].filter(Boolean).join(' · ')
    ])])],'Encaminhar ao GC',({grupo})=>{
      if(!grupo)throw Error('Selecione o grupo.');
      return mutate('connect_gc_enviar',{alvo:current.contato_id,grupo},'Encaminhamento registrado.');
    }));
  }
  if(!readOnly&&!referrals.historico.length&&!referrals.grupos.length)gc.append(el('p',{class:'muted',text:'Nenhum encaminhamento ou grupo disponível.'}));
  // A15-08: cuidado pastoral confidencial. O conteúdo vai somente à Equipe Pastoral; não aparece no Connect.
  const care=readOnly?null:panel('Cuidado pastoral',[el('p',{class:'muted',text:'O motivo fica restrito aos responsáveis da Equipe Pastoral e ao atendente designado. Ele não aparece no Connect.'}),form([
    el('label',{class:'gn-field'},[el('span',{text:'Motivo do encaminhamento'}),el('textarea',{name:'motivo',maxlength:1000,minlength:3,rows:3,required:''})])
  ],'Encaminhar ao cuidado pastoral',({motivo})=>{
    if((motivo||'').trim().length<3)throw Error('Descreva o motivo do encaminhamento.');
    return mutate('pastoral_cuidado_solicitar',{contato:current.contato_id,motivo},'Encaminhado ao cuidado pastoral.');
  })]);
  body.append(...[summary,gc,care].filter(Boolean),panel('Histórico',history.map(h=>el('article',{class:'gn-connect-line'},[
    el('div',{class:'gn-connect-grow'},[
      el('strong',{text:eventLabels[h.tipo]||h.tipo}),
      el('p',{class:'muted',text:[stamp.format(new Date(h.data)),h.autor||(h.dados.autoatendimento?'Autoatendimento (QR Code)':h.dados.automatico?'Sistema':null)].filter(Boolean).join(' · ')}),
      h.tipo==='acolhimento'?el('p',{text:label(origins,h.dados.canal)+(h.dados.celebracao?' · '+h.dados.celebracao:'')+(h.dados.atuacao==='equipe_pastoral'?' · Equipe Pastoral':'')}):null,
      h.tipo==='cafe'?el('p',{text:cafeStates[h.dados.estado]||h.dados.estado}):null,
      h.tipo==='contato'?el('p',{text:contactDetail(h)}):null,
      // DIR-CONNECT-FECHAMENTO: retorno da própria pessoa reabre o encerrado sem resposta; responsável mantido.
      h.tipo==='reabertura'&&h.dados.origem==='retorno'?el('p',{text:'Reaberto automaticamente pelo retorno da pessoa · contagem de tentativas zerada'}):null,
      h.tipo==='encerramento'&&h.dados.motivo?el('p',{text:label(reasons,h.dados.motivo)+(h.dados.detalhe?' · '+h.dados.detalhe:'')}):null,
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
