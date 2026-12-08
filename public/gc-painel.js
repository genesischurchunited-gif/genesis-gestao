'use strict';

window.genesisPainelGC = async function ({target, campus, el, panel, button, rpc, notify, isCurrent, go, reload, directory, semVinculo=false, abrir=null}) {
  const buscaNorm=t=>String(t??'').toLocaleLowerCase('pt-BR').normalize('NFD').replace(/\p{Diacritic}/gu,'');
  const d=x=>x?new Date(x+'T12:00:00Z').toLocaleDateString('pt-BR-u-ca-gregory-nu-latn',{timeZone:'UTC'}):'—';
  const dia=x=>new Date(Date.now()+x*86400000).toISOString().slice(0,10);
  const dias=['Domingo','Segunda','Terça','Quarta','Quinta','Sexta','Sábado'];
  const guard=async fn=>{try{await fn();}catch(error){if(isCurrent())notify(error.message);}};
  const select=(label,name,items,required=true)=>el('label',{},[label,el('select',{name,required:required?'':null},items.map(([value,text])=>el('option',{value,text})))]);
  const field=(label,name,type='text',attrs={})=>el('label',{},[label,el('input',{name,type,required:'',...attrs})]);
  const form=(fields,label,save)=>{
    const submit=el('button',{type:'submit',class:'small',text:label});
    const f=el('form',{class:'gn-form'},[...fields,submit]);
    let last,operation;
    f.onsubmit=e=>{
      e.preventDefault();
      if(submit.disabled)return;
      const values=Object.fromEntries(new FormData(f)),key=JSON.stringify(values);
      if(key!==last){last=key;operation=crypto.randomUUID();}
      submit.disabled=true;
      void guard(async()=>{try{await save(values,operation);}finally{submit.disabled=false;}});
    };
    return f;
  };
  const table=(headers,rows)=>el('div',{class:'gn-scroll'},[el('table',{},[
    el('thead',{},[el('tr',{},headers.map(text=>el('th',{text,scope:'col'})))]),
    el('tbody',{},rows.map(row=>el('tr',{},row.map(x=>el('td',{},[x])))))
  ])]);
  const scope={campus_alvo:campus};
  if(directory){
    const list=await rpc('gc_diretorio',scope);
    if(!isCurrent())return;
    const query=el('input',{type:'search','aria-label':'Buscar grupos',placeholder:'Nome, bairro, dia ou horário'});
    const out=el('div');
    const confirm=el('div');
    // Quero participar v1.0 · somente GC: interesse privado à liderança vigente; sem vínculo, fila, acompanhamento ou retirada.
    const enviados=new Set();
    const ask=g=>{
      const ok=button('Confirmar envio',()=>guard(async()=>{
        ok.disabled=true;
        try{await rpc('gc_interesse_enviar',{op:crypto.randomUUID(),grupo:g.id});}finally{ok.disabled=false;}
        if(!isCurrent())return;
        enviados.add(g.id);confirm.replaceChildren();draw();
        notify('Interesse recebido. A liderança do '+g.nome+' poderá entrar em contato.');
      }));
      const cancel=button('Cancelar',()=>{confirm.replaceChildren();});
      cancel.classList.add('gn-secondary');
      confirm.replaceChildren(panel('Quero participar · '+g.nome,[
        el('p',{text:'Enviar à liderança deste GC um pedido privado de contato? Isso não cria vínculo, visita nem inscrição.'}),
        el('div',{class:'gn-actions'},[ok,cancel])]));
      confirm.scrollIntoView?.({block:'nearest'});
    };
    const action=g=>enviados.has(g.id)?el('span',{class:'muted',text:'Interesse enviado'}):
      g.lider_habilitado?button('Quero participar',()=>ask(g)):el('span',{class:'muted',text:'Sem liderança para receber interesse'});
    const draw=()=>{
      const term=buscaNorm(query.value.trim());
      const rows=list.filter(g=>buscaNorm([g.nome,g.bairro,dias[g.dia],g.horario,g.perfil||''].join(' ')).includes(term))
        .map(g=>[g.nome,g.bairro,g.endereco||'Endereço a confirmar com a liderança',dias[g.dia],g.horario.slice(0,5),...(semVinculo?[action(g)]:[])]);
      out.replaceChildren(rows.length?table(['GC','Bairro / região','Endereço','Dia','Horário',...(semVinculo?['Participar']:[])],rows):
        el('p',{text:'Nenhum GC encontrado neste campus.'}));
    };
    query.oninput=draw;draw();
    target.append(panel('Diretório de GCs',[
      el('p',{class:'muted',text:semVinculo?'Escolha um GC e peça contato da liderança. Você pode visitar um GC sem vínculo.':
        'Você já tem um GC. Para conhecer outro, faça uma visita; mudanças seguem a transferência.'}),query,out]),confirm);return;
  }

  const data=await rpc('gc_estrutura',scope);
  const pessoas=data.admin?await rpc('listar_pessoas_campus',scope):[];
  if(!isCurrent())return;
  const {grupos,supervisoes,coordenacoes,admin}=data;
  const edit=el('div');
  const detail=el('div');
  const counts=el('div');
  const relation=el('div');
  // DIR-ARQ-LAYOUT-PAINEL-GC-20261206: indicadores primeiro, período compacto, filtros recolhidos com resumo; mesmas consultas.
  const filters=el('div',{class:'gn-form',id:'gc-filtros',hidden:''},[
    field('De','de','date',{value:dia(-30)}),field('Até','ate','date',{value:dia(7)}),
    select('Supervisão','supervisao',[['','Todas'],...supervisoes.map(x=>[x.id,x.nome])]),
    select('Coordenação','coordenacao',[['','Todas'],...coordenacoes.map(x=>[x.id,x.nome])]),
    select('GC','grupo',[['','Todos'],...grupos.map(x=>[x.id,x.nome])]),
    select('Liderança','lider',[['','Todas'],...new Map(grupos.flatMap(g=>g.lideres.map(l=>[l.id,l.nome])))])
  ]);
  const get=n=>filters.querySelector('[name='+n+']').value;
  const period=el('span',{class:'gn-gc-period'});
  const summary=el('p',{class:'muted gn-gc-summary'});
  const toggle=el('button',{type:'button',class:'small gn-gc-toggle','aria-expanded':'false','aria-controls':'gc-filtros',text:'Filtros'});
  toggle.onclick=()=>{const open=filters.hidden;filters.hidden=!open;toggle.setAttribute('aria-expanded',String(open));};
  const labelOf=n=>{const s=filters.querySelector('[name='+n+']');return s.options?s.options[s.selectedIndex]?.text:s.value;};
  const describe=()=>{
    period.textContent=d(get('de'))+' a '+d(get('ate'));
    const active=[['supervisao','Supervisão'],['coordenacao','Coordenação'],['grupo','GC'],['lider','Liderança']].filter(([n])=>get(n)).map(([n,t])=>t+': '+labelOf(n));
    summary.textContent=active.length?active.join(' · '):'Todos os grupos autorizados · sem filtros';
  };
  const apply=button('Aplicar filtros',()=>{
    if(!get('de')||!get('ate')||get('ate')<get('de')){notify('Informe um período válido: a data final não pode ser anterior à inicial.');return;}
    void render();
  });
  const clear=button('Limpar',()=>{
    for(const s of filters.querySelectorAll('select'))s.value='';
    filters.querySelector('[name=de]').value=dia(-30);filters.querySelector('[name=ate]').value=dia(7);void render();
  });
  clear.classList.add('gn-secondary');
  filters.append(el('div',{class:'gn-actions gn-gc-filter-actions'},[apply,clear]));
  let seq=0;
  const render=()=>guard(async()=>{
    const token=++seq;
    const de=get('de'),ate=get('ate');
    const rows=await rpc('gc_pendencias',{...scope,de,ate});
    if(!isCurrent()||token!==seq)return;
    const selection=grupos.filter(g=>(!get('grupo')||g.id===get('grupo'))&&
      (!get('coordenacao')||g.coordenacao===get('coordenacao'))&&
      (!get('supervisao')||coordenacoes.find(x=>x.id===g.coordenacao)?.supervisao===get('supervisao'))&&
      (!get('lider')||g.lideres.some(x=>x.id===get('lider'))));
    const sum=key=>selection.reduce((a,g)=>a+(rows.find(r=>r.id===g.id)?.[key]||0),0);
    const totals=[['GCs ativos',selection.filter(g=>g.ativo).length],['Vínculos',selection.reduce((a,g)=>a+g.vinculados,0)],
      ['Acima da referência',selection.filter(g=>g.capacidade_contagem>g.capacidade).length],['Previstos',sum('previstos')],
      ['Realizados',sum('realizados')],['Não realizados',sum('nao_realizados')],['Sem registro',sum('sem_registro')],['Pendências após 24 h',sum('pendentes')],['Visitantes',sum('visitantes')]];
    describe();
    counts.replaceChildren(el('div',{class:'gn-stats'},totals.map(([label,n])=>el('div',{class:'gn-stat'},[
      el('strong',{text:String(n)}),el('span',{text:label})]))));
    relation.replaceChildren(selection.length?
      table(['GC','Coordenação','Liderança','Capacidade','Pendências','Ação'],selection.map(g=>{
        const x=rows.find(r=>r.id===g.id);
        return [g.nome,coordenacoes.find(c=>c.id===g.coordenacao)?.nome||'—',x?.lideres||'—',
          g.capacidade_contagem+'/'+g.capacidade,x?.prolongado?(x.pendentes+' · 30 dias sem realização'):String(x?.pendentes??0),
          button('Detalhar '+g.nome,()=>guard(()=>openGroup(g)))];
      })):el('p',{class:'muted',text:'Nenhum GC corresponde aos filtros.'}));
  });

  function adminForm(kind){
    const person=pessoas.filter(p=>['genesiano','genesiano_membro'].includes(p.situacao)).map(p=>[p.pessoa_id,p.nome]);
    const group=grupos.map(g=>[g.id,g.nome]);
    const fields={
      supervisao:[field('Nome da supervisão','nome','text',{maxlength:120}),select('Pastor responsável','pastor',person),select('Supervisor','pessoa',person),
        // GC10: a mesma ficha pode ocupar os dois papéis; o Supervisor exige 18 anos comprovados no Cadastro Único.
        el('p',{class:'muted',text:'A mesma pessoa pode ser Pastor responsável e Supervisor. O Supervisor precisa ter 18 anos, com data de nascimento no Cadastro Único.'})],
      coordenacao:[field('Nome da coordenação','nome','text',{maxlength:120}),select('Supervisão','pai',supervisoes.map(x=>[x.id,x.nome])),select('Coordenador','pessoa',person)],
      grupo:[select('GC','grupo',group),select('Coordenação','pai',coordenacoes.map(x=>[x.id,x.nome]))],
      lider:[select('GC','grupo',group),select('Liderança','pessoa',person)]
    };
    edit.replaceChildren(form(fields[kind],'Salvar atribuição',(dados,op)=>rpc('gc_estrutura_salvar',{...scope,op,acao:kind,dados}).then(reload)));
  }

  async function openGroup(g){
    const [members,slots,plans,cobrancas]=await Promise.all([
      rpc('gc_participantes_escopo',{grupo:g.id}),rpc('gc_encontros',{grupo:g.id,de:get('de'),ate:get('ate')}),
      rpc('gc_multiplicacoes',{grupo:g.id}),rpc('gc_historico_cobrancas',{grupo:g.id,de:get('de'),ate:get('ate')})
    ]);
    if(!isCurrent())return;
    const editor=el('div');
    const after=async()=>{await openGroup(g);await render();};
    const status={previsto:'Previsto',sem_registro:'Sem registro',realizado:'Realizado',nao_realizado:'Não realizado',reagendado:'Reagendado'};
    function registrar(slot,estado){
      const campos=estado==='realizado'?[field('Tema','tema','text',{maxlength:200}),field('Visitantes','visitantes','number',{min:0,value:0})]:
        estado==='nao_realizado'?[field('Justificativa','motivo','text',{maxlength:500})]:[field('Novo horário','novo_horario','datetime-local')];
      editor.replaceChildren(form(campos,'Salvar '+status[estado].toLowerCase(),
        (dados,op)=>rpc('gc_resultado_salvar',{op,grupo:g.id,dia:slot.dia,estado,dados}).then(after)));
    }
    function cobrar(slot){
      editor.replaceChildren(form([field('Mensagem para a liderança (opcional)','mensagem','text',{maxlength:500,required:null})],
        'Registrar cobrança',(dados,op)=>rpc('gc_cobrar_encontro',{op,grupo:g.id,dia_previsto:slot.dia,mensagem:dados.mensagem}).then(after)));
      editor.scrollIntoView({block:'nearest'});
    }
    async function frequencia(slot){
      const [rows,resultados,origens]=await Promise.all([
        rpc('gc_frequencia',{encontro:slot.id}),rpc('gc_encontros',{grupo:g.id,de:slot.dia,ate:slot.dia}),rpc('gc_origens_visita',{grupo:g.id})
      ]);
      if(!isCurrent())return;
      const inscritos=rows.filter(r=>r.situacao!=='visitante');
      const frequencias={presente:'Presente',ausente:'Ausente',justificada:'Justificada',pendente:'Pendente'};
      editor.replaceChildren(panel('Frequência do encontro',[
        resultados[0]?.frequencia?table(['Principal','Adolescentes','Crianças','Sem idade informada','Total de vinculados presentes'],[
          ['principal','adolescentes','criancas','sem_idade','total'].map(chave=>resultados[0].frequencia[chave])
        ]):null,
        table(['Participante','Frequência'],inscritos.map(m=>[m.nome,frequencias[m.situacao]])),
        inscritos.length?form([select('Participante','pessoa',inscritos.map(m=>[m.pessoa,m.nome])),
          select('Frequência','estado',[['presente','Presente'],['ausente','Ausente'],['justificada','Justificada']])],
          'Salvar frequência',(v,op)=>rpc('gc_frequencia_salvar',{op,encontro:slot.id,...v}).then(async()=>{await frequencia(slot);await render();})):null,
        form([select('Congregação de origem','campus_origem',origens.map(o=>[o.id,o.nome])),field('Nome completo do visitante Genesiano','nome_completo','text',{maxlength:200})],
          'Localizar visitante',async v=>{
            const found=await rpc('gc_localizar_visitante',{grupo:g.id,...v});
            if(!isCurrent())return;
            if(found.length!==1){notify('Confira o nome completo com o visitante.');return;}
            editor.append(button('Registrar visita de '+found[0].nome,()=>guard(async()=>{
              await rpc('gc_registrar_visita',{op:crypto.randomUUID(),encontro:slot.id,pessoa:found[0].id,campus_origem:v.campus_origem});
              await frequencia(slot);
              await render();
            })));
          }),
        ...rows.filter(r=>r.situacao==='visitante').map(r=>el('p',{text:'Visitante · '+r.nome}))
      ]));
    }
    const destinations=grupos.filter(o=>o.id!==g.id&&o.ativo);
    function plan(){
      editor.replaceChildren(form(members.map(m=>select(m.nome,'g'+m.id,[['','Permanece no grupo'],...destinations.map(x=>[x.id,x.nome])],false)),
        'Salvar plano',(v,op)=>rpc('gc_multiplicacao_planejar',{op,grupo:g.id,distribuicao:Object.entries(v)
          .filter(([,destino])=>destino).map(([key,destino])=>({participacao:key.slice(1),destino}))}).then(after)));
    }
    function perfil(){
      editor.replaceChildren(form([
        field('Perfil','perfil_novo','text',{maxlength:120,value:g.perfil||'',required:null}),
        field('Data de início','inicio','date',{value:g.data_inicio||'',required:null}),
        select('Endereço autorizado pelo anfitrião para consulta no campus','divulgar_endereco',
          g.endereco_autorizado?[['true','Sim'],['false','Não']]:[['false','Não'],['true','Sim']])
      ],'Salvar dados do GC',(v,op)=>rpc('gc_perfil_salvar',{op,grupo:g.id,perfil_novo:v.perfil_novo,
        inicio:v.inicio||null,divulgar_endereco:v.divulgar_endereco==='true'}).then(reload)));
    }
    detail.replaceChildren(panel(g.nome,[
      g.competencia>=5?button('Editar perfil, início e divulgação',perfil):null,
      el('p',{text:g.vinculados+' vinculados · '+g.capacidade_contagem+' com 12 anos ou mais · Referência '+g.capacidade}),
      table(['Data original','Situação','Horário','Justificativa / tema','Ações'],slots.map(s=>[
        d(s.dia),status[s.situacao],String(s.novo_horario||s.inicio).replace('T',' ').slice(0,16),s.motivo||s.tema||'—',
        s.situacao==='realizado'?el('div',{class:'gn-actions'},[button('Frequência',()=>guard(()=>frequencia(s))),
          g.competencia>=2&&s.pendente?button('Cobrar lançamento',()=>cobrar(s)):null]):
          s.situacao==='nao_realizado'?null:el('div',{class:'gn-actions'},[
            s.situacao!=='previsto'?button('Realizado',()=>registrar(s,'realizado')):null,
            s.situacao!=='previsto'?button('Não realizado',()=>registrar(s,'nao_realizado')):null,
            button('Reagendar',()=>registrar(s,'reagendado')),
            g.competencia>=2&&s.pendente?
              button('Cobrar lançamento',()=>cobrar(s)):null
          ])
      ])),
      cobrancas.length?panel('Histórico de cobranças',[
        table(['Encontro','Registro','Responsável','Mensagem'],cobrancas.map(x=>[d(x.dia),
          new Date(x.data).toLocaleString('pt-BR-u-ca-gregory-nu-latn'),x.autor,x.mensagem||'Lembrete de lançamento']))
      ]):null,
      el('h3',{text:'Participantes'}),table(['Genesiano'],members.map(m=>[m.nome])),
      el('h3',{text:'Multiplicações'}),members.length&&destinations.length?button('Planejar distribuição',plan):null,
      ...plans.map(x=>el('div',{class:'gn-actions'},[
        el('p',{text:(x.situacao==='planejada'?'Planejada':'Efetivada')+' · '+x.quantidade+' transferência(s)'}),
        g.competencia>=2&&x.situacao==='planejada'?button('Revisar e efetivar',()=>guard(async()=>{
          const dados=await rpc('gc_multiplicacao_detalhar',{plano:x.id});
          if(!isCurrent())return;
          editor.replaceChildren(panel('Confirmar distribuição',[
            table(['Genesiano','Grupo de destino'],dados.map(m=>[m.nome,m.destino])),
            button('Efetivar e notificar participantes',()=>guard(()=>rpc('gc_multiplicacao_efetivar',{op:crypto.randomUUID(),plano:x.id}).then(after)))
          ]));
        })):null
      ])),editor
    ]));
  }
  target.append(el('div',{class:'gn-actions'},[button('Organograma de GCs',()=>go('gcorganograma'))]),
    panel('Acompanhamento semanal',[counts,el('div',{class:'gn-gc-period-row'},[period,toggle]),filters,summary]),
    panel('Relação de GCs',[el('p',{class:'muted',text:'Capacidade: vínculos ativos de pessoas com 12 anos ou mais sobre a referência do GC (padrão 16). Visitantes não entram na contagem. Passar da referência não bloqueia.'}),relation]),
    admin?panel('Organização de GCs',[
    button('Cadastro e relação de GCs',()=>go('gcs')),
    button('Nova supervisão',()=>adminForm('supervisao')),button('Nova coordenação',()=>adminForm('coordenacao')),
    button('Vincular GC à coordenação',()=>adminForm('grupo')),button('Adicionar liderança',()=>adminForm('lider')),edit,
    // GC10: dois papéis distintos sobre a mesma ficha; nenhuma linha extra nem elo entre a pessoa e ela mesma.
    supervisoes.length?el('div',{class:'gn-gc-supervisoes'},[el('h3',{text:'Supervisões'}),
      table(['Supervisão','Pastor responsável','Supervisor'],supervisoes.map(x=>[x.nome,x.pastor||'—',x.supervisor||'—']))]):null
  ]):'',detail);
  describe();
  void render();
  // GC17: "Abrir no Painel de GCs" a partir do organograma abre o detalhe já existente, com as mesmas guardas.
  const alvo=abrir&&grupos.find(g=>g.id===abrir);
  if(alvo)void guard(()=>openGroup(alvo));
};
