// Intercessão V01 (I01–I19). Autorização, privacidade e regras no servidor (intercessao_*).
// A caixa de oração nunca mostra autor; o painel da liderança não mostra autor de pedido; participação sem ranking.
// Entrada pública fechada até a validação de privacidade: só usuário autenticado chega a esta tela.
(function(){
  const CATEGORIAS=[['familia_casamento','Família/casamento'],['saude_fisica','Saúde física'],['saude_emocional','Saúde emocional'],
    ['financas_trabalho','Finanças/trabalho'],['vida_espiritual','Vida espiritual'],['conversao_salvacao','Conversão/salvação'],
    ['libertacao','Libertação'],['luto','Luto'],['outros','Outros']];
  const dt=v=>v?new Intl.DateTimeFormat('pt-BR',{day:'2-digit',month:'2-digit',year:'numeric'}).format(new Date(v)):'—';
  const dth=v=>v?new Intl.DateTimeFormat('pt-BR',{day:'2-digit',month:'2-digit',hour:'2-digit',minute:'2-digit'}).format(new Date(v)):'—';
  const iso=d=>d.toISOString().slice(0,10);

  window.genesisIntercessao=async function({target,ui,service,state,isCurrent}){
    const {el,button,panel,field,sel,form,moduleTabs,metrics}=ui;
    const {rpc,notify,op}=service;
    const area=(label,name,attrs={})=>el('label',{class:'gn-field'},[el('span',{text:label}),el('textarea',{name,rows:'5',...attrs})]);
    const head=el('header',{class:'gn-page-heading'},[el('p',{class:'gn-breadcrumb',text:'Início / Intercessão'}),
      el('h1',{text:'Intercessão'}),el('p',{class:'muted',text:'Pedidos de oração e testemunhos.'})]);
    let ctx;
    try{ctx=await rpc('intercessao_contexto');}
    catch(error){
      if(!isCurrent())return;
      target.replaceChildren(el('div',{class:'gn-equipe gn-escala gn-intercessao'},[head,
        panel('Intercessão',[el('p',{class:'muted',text:/function|schema cache/i.test(error.message||'')?
          'A Intercessão ainda não está disponível neste ambiente.':error.message||'Não foi possível abrir a Intercessão.'})])]));
      return;
    }
    if(!isCurrent())return;
    const campi=ctx.campi||[], caixa=ctx.caixa||[], lideranca=ctx.lideranca||[];
    const nomeCampus=id=>campi.find(c=>c.campus_id===id)?.nome||'Campus';
    const tabs=[['enviar','Enviar','missao'],['meus','Meus pedidos'+(ctx.encorajamentos_novos?' ('+ctx.encorajamentos_novos+')':''),'usuario']];
    if(caixa.length)tabs.push(['caixa','Caixa de oração','pessoas']);
    if(lideranca.length)tabs.push(['painel','Painel','geral'],['testemunhos','Testemunhos','culto'],['historico','Histórico','agenda']);
    if(!tabs.some(([id])=>id===state.tab))state.tab='enviar';
    const body=el('div',{});
    const root=el('div',{class:'gn-equipe gn-escala gn-intercessao'},[head,
      moduleTabs('Intercessão',state.tab,tabs,id=>{state.tab=id;window.genesisIntercessao({target,ui,service,state,isCurrent});}),body]);
    target.replaceChildren(root);
    const campusSel=(lista,chave)=>{
      if(!lista.includes(state[chave]))state[chave]=lista[0];
      if(lista.length<2)return null;
      const s=sel('Campus','campus',lista.map(id=>[id,nomeCampus(id)]),state[chave]);
      s.querySelector('select').addEventListener('change',e=>{state[chave]=e.target.value;window.genesisIntercessao({target,ui,service,state,isCurrent});});
      return s;
    };

    if(state.tab==='enviar'){
      // I01–I03: identificado ou anônimo; categoria só para pedido; sem nome de terceiro; confirmação acolhedora.
      const lista=campi.map(c=>c.campus_id);
      const tipo=sel('Tipo','tipo',[['pedido','Pedido de oração'],['gratidao','Gratidão / testemunho']],'pedido');
      const ident=sel('Identificação','identificacao',[['genesiano','Identificado (meu nome)'],['anonimo','Anônimo']],'genesiano');
      const cat=sel('Categoria','categoria',[['','Escolha a categoria'],...CATEGORIAS],'');
      const campus=sel('Campus','campus',campi.map(c=>[c.campus_id,c.nome]),lista.includes(ctx.campus_vinculo)?ctx.campus_vinculo:lista[0]||'');
      tipo.querySelector('select').addEventListener('change',e=>{cat.hidden=e.target.value!=='pedido';});
      const aviso=el('p',{class:'muted',text:'Anônimo: seu nome não fica registrado no pedido. Identificado: só você vê os registros e encorajamentos recebidos.'});
      let pendente=null;
      const f=form([tipo,ident,cat,campus,area('Relato','descricao',{maxlength:'2000',required:'',placeholder:'Escreva em nome próprio. Não inclua nome, telefone ou dados de outras pessoas.'})],
        'Enviar',async d=>{
          const dados={tipo:d.tipo,identificacao:d.identificacao,descricao:d.descricao};
          if(d.tipo==='pedido')dados.categoria=d.categoria;
          const chave=JSON.stringify([d.campus,dados]);
          if(!pendente||pendente.chave!==chave)pendente={chave,op:op()};
          await rpc('intercessao_enviar',{op:pendente.op,campus:d.campus,dados});
          pendente=null;
          if(!isCurrent())return;
          body.replaceChildren(panel(d.tipo==='pedido'?'Pedido recebido':'Testemunho recebido',[
            el('p',{text:d.tipo==='pedido'?'Recebemos seu pedido. Ele seguirá para a equipe de Intercessão do campus.':
              'Obrigado por compartilhar. Seu testemunho foi recebido pela liderança da Intercessão.'}),
            button('Enviar outro',()=>window.genesisIntercessao({target,ui,service,state,isCurrent}))]));
          notify('');
        });
      body.append(panel('Como podemos orar por você?',[aviso,f]));
      return;
    }

    if(state.tab==='meus'){
      // I14–I15: registros só como horários (sem nomes) e encorajamentos da liderança.
      const lista=await rpc('intercessao_meus_pedidos');
      if(!isCurrent())return;
      if(ctx.encorajamentos_novos)rpc('intercessao_marcar_lidos').catch(()=>{});
      body.append(panel('Meus pedidos identificados',[
        el('p',{class:'muted',text:'Pedidos anônimos não aparecem aqui, pois não ficam ligados a você.'}),
        ...(lista.length?lista.map(p=>el('article',{class:'gn-card'},[
          el('strong',{text:(p.tipo==='pedido'?'Pedido · '+p.categoria:'Gratidão / testemunho')+' · '+p.campus}),
          el('p',{text:p.descricao}),
          el('p',{class:'muted',text:'Enviado em '+dt(p.criado_em)+(p.tipo==='pedido'?' · '+(p.arquivado?'Arquivado':'Em oração')+' · ciclo '+p.ciclo:'')}),
          p.tipo==='pedido'?el('p',{text:p.registros.length?'Intercessores registraram oração '+p.registros.length+' vez(es). Último registro: '+dth(p.registros[p.registros.length-1])+'.':'Ainda sem registro de oração.'}):null,
          ...p.encorajamentos.map(e=>el('blockquote',{class:'gn-encorajamento'},[
            el('p',{text:(e.novo?'Novo · ':'')+e.texto}),el('p',{class:'muted',text:e.versiculo+' · '+dt(e.criado_em)})]))
        ])):[el('p',{class:'muted',text:'Você ainda não enviou pedido identificado.'})])]));
      return;
    }

    if(state.tab==='caixa'){
      // I06–I09: sem autor; um registro por pessoa por ciclo; some da caixa após registrar.
      const s=campusSel(caixa,'campusCaixa');
      const data=await rpc('intercessao_caixa',{campus:state.campusCaixa});
      if(!isCurrent())return;
      const ops=state.registroOps||(state.registroOps={});
      body.append(panel('Caixa de oração · '+nomeCampus(state.campusCaixa),[s,
        el('p',{class:'muted',text:'Pedidos sem identificação do autor. Registre só depois de orar. Registros hoje: '+data.registrados_hoje+'.'}),
        ...(data.pendentes.length?data.pendentes.map(p=>el('article',{class:'gn-card'},[
          el('strong',{text:p.categoria+(p.ciclo>1?' · ciclo '+p.ciclo:'')}),el('p',{text:p.descricao}),
          el('p',{class:'muted',text:'Recebido em '+dt(p.recebido_em)+' · na caixa até '+dt(p.vence_em)}),
          button('Orei por este pedido',async e=>{const b=e.currentTarget;b.disabled=true;
            try{ops[p.pedido_id]=ops[p.pedido_id]||op();await rpc('intercessao_registrar',{op:ops[p.pedido_id],pedido:p.pedido_id});
              delete ops[p.pedido_id];notify('Registro feito.');window.genesisIntercessao({target,ui,service,state,isCurrent});}
            catch(err){b.disabled=false;notify(err.message);}},false)
        ])):[el('p',{class:'muted',text:'Nenhum pedido pendente para você neste campus.'})])]));
      return;
    }

    // Liderança (Modo Gestão, liderança vigente da Intercessão no campus): painel, testemunhos e histórico.
    const s=campusSel(lideranca,'campusLider');
    const hoje=new Date();
    state.ate=state.ate||iso(hoje);
    state.de=state.de||iso(new Date(hoje.getTime()-89*864e5));
    const periodo=form([field('De','de','date',state.de),field('Até','ate','date',state.ate)],'Aplicar período',async d=>{
      state.de=d.de;state.ate=d.ate;window.genesisIntercessao({target,ui,service,state,isCurrent});});
    periodo.classList.add('gn-inline');
    const p=await rpc('intercessao_painel',{campus:state.campusLider,de:state.de,ate:state.ate});
    if(!isCurrent())return;
    const recarregar=()=>window.genesisIntercessao({target,ui,service,state,isCurrent});
    body.append(el('div',{},[s,periodo].filter(Boolean)));

    if(state.tab==='painel'){
      const i=p.indicadores;
      body.append(metrics([['Recebidos',i.recebidos],['Com registro',i.com_registro,'green'],['Sem registro',i.sem_registro],['Atendidos',i.percentual+'%','blue']]),
        panel('Por categoria',[el('div',{class:'gn-scroll'},[el('table',{},[el('thead',{},[el('tr',{},['Categoria','Recebidos','Com registro'].map(x=>el('th',{text:x})))]),
          el('tbody',{},p.categorias.length?p.categorias.map(c=>el('tr',{},[c.categoria,c.recebidos,c.com_registro].map(v=>el('td',{text:String(v)})))):
            [el('tr',{},[el('td',{colspan:'3',text:'Sem pedidos no período.'})])])])])]),
        panel('Participação individual',[el('p',{class:'muted',text:'Participação individual, sem ranking. Registro não mede oração não registrada.'}),
          ...(p.participacao.length?p.participacao.map(x=>el('p',{text:x.nome+' · '+x.registros+' registro(s)'})):[el('p',{class:'muted',text:'Sem registros no período.'})])]),
        panel('Escalas e momentos de oração',[el('p',{class:'muted',text:'Próximos 30 dias, pelas Escalas e pela Agenda institucionais.'}),
          ...(p.escalas.length?p.escalas.map(x=>el('p',{text:dt(x.dia+'T12:00:00')+' · '+x.titulo+' · '+x.pessoa+(x.publicada?'':' (rascunho)')})):[el('p',{class:'muted',text:'Nenhuma escala da Intercessão nos próximos 30 dias.'})])]));
      return;
    }

    if(state.tab==='testemunhos'){
      body.append(panel('Testemunhos e gratidão',[el('p',{class:'muted',text:'Não entram nos indicadores de pedidos.'}),
        ...(p.testemunhos.length?p.testemunhos.map(t=>el('article',{class:'gn-card'},[el('p',{text:t.descricao}),
          el('p',{class:'muted',text:dt(t.criado_em)+' · '+(t.identificado?'Identificado':'Anônimo')})])):[el('p',{class:'muted',text:'Nenhum testemunho no período.'})])]));
      return;
    }

    // Histórico (I10–I13): reativar arquivado, extrato anônimo e encorajamento ao autor identificado.
    const acoes=state.acoes||(state.acoes={});
    const opDe=(k)=>acoes[k]||(acoes[k]=op());
    body.append(panel('Histórico de pedidos',[el('p',{class:'muted',text:'O autor não é exibido. Arquivamento automático 15 dias após o início do ciclo.'}),
      ...(p.pedidos.length?p.pedidos.map(x=>{
        const extra=el('div',{});
        const card=el('article',{class:'gn-card'},[
          el('strong',{text:x.categoria+' · '+(x.arquivado?'Arquivado':'Em oração até '+dt(x.vence_em))+' · ciclo '+x.ciclo}),
          el('p',{text:x.descricao}),
          el('p',{class:'muted',text:'Recebido em '+dt(x.criado_em)+' · registros no ciclo: '+x.registros_ciclo+' · total: '+x.registros_total+(x.identificado?' · encorajamentos: '+x.encorajamentos:' · anônimo')}),
          el('div',{class:'gn-actions'},[
            x.arquivado?button('Reativar por 15 dias',async()=>{try{await rpc('intercessao_reativar',{op:opDe('r'+x.pedido_id+x.ciclo),pedido:x.pedido_id});notify('Pedido reativado.');recarregar();}catch(e){notify(e.message);}}):null,
            button('Preparar extrato anônimo',()=>{
              const f=form([area('Texto do extrato (10 a 600 caracteres, sem nomes, telefones, e-mails ou links)','texto',{maxlength:'600',required:''})],'Gerar extrato',async d=>{
                const k='x'+x.pedido_id+d.texto;const r=await rpc('intercessao_extrato',{op:opDe(k),pedido:x.pedido_id,texto:d.texto});
                const saida=el('textarea',{rows:'8',readonly:''});saida.value=r.texto;
                extra.replaceChildren(panel('Extrato pronto',[saida,button('Copiar',async()=>{try{await navigator.clipboard.writeText(r.texto);notify('Extrato copiado.');}catch{saida.select();notify('Selecione e copie o texto manualmente.');}})]));
              });
              extra.replaceChildren(f);}),
            x.identificado?button('Enviar encorajamento',()=>{
              const f=form([area('Mensagem','texto',{maxlength:'1000',required:''}),field('Versículo','versiculo','text','',{maxlength:'200',required:''})],'Enviar',async d=>{
                await rpc('intercessao_encorajar',{op:opDe('e'+x.pedido_id+d.texto+d.versiculo),pedido:x.pedido_id,texto:d.texto,versiculo:d.versiculo});
                notify('Encorajamento enviado.');recarregar();});
              extra.replaceChildren(f);}):null
          ].filter(Boolean)),extra]);
        return card;
      }):[el('p',{class:'muted',text:'Nenhum pedido no período.'})])]));
  };
})();
