'use strict';
// A15-C01-R001 a R006 · Cadastro Base institucional por campus.
// Autorização, pendências, histórico e alertas são decididos no servidor; a tela só reflete o que o servidor devolve.
window.genesisCadastroBase=async function({target,campus,local,ui,service,isCurrent,state}) {
  const {el,button,panel,field,sel,form,moduleTabs,metrics}=ui;
  const {rpc,notify,op,reload,getPeople,goPage,canOpen}=service;
  const [data,alertas]=await Promise.all([rpc('cadastro_base',{campus}),rpc('alertas_meus').catch(()=>[])]);
  if(!isCurrent())return;
  const perm=data.permissoes||{};
  const platforms=[['instagram','Instagram'],['youtube','YouTube'],['facebook','Facebook'],['tiktok','TikTok'],['x','X'],['site','Site'],['outra','Outra']];
  const purposes=[['secretaria','Secretaria'],['connect','Connect'],['atendimento_pastoral','Atendimento pastoral'],['outro','Outro']];
  const pixTypes=[['cpf','CPF'],['cnpj','CNPJ'],['email','E-mail'],['telefone','Telefone'],['aleatoria','Chave aleatória']];
  const accountTypes=[['corrente','Conta corrente'],['poupanca','Poupança']];
  const roles=[['pastor_responsavel','Pastor responsável'],['tesouraria','Tesouraria']];
  const actions={criacao:'Criação',alteracao:'Alteração',inativacao:'Inativação',reativacao:'Reativação'};
  const label=(items,id)=>items.find(([code])=>code===id)?.[1]||'—';
  const stamp=v=>v?new Date(v).toLocaleString('pt-BR-u-ca-gregory-nu-latn'):'—';
  const tabs=[
    ['dados','Dados institucionais','estrutura'],
    ['responsaveis','Pastor e Tesouraria','pessoas'],
    ['cultos','Horários de culto','culto'],
    ['espacos','Espaços','comunidade'],
    ...(perm.redes?[['redes','Redes sociais','missao'],['canais','Canais de atendimento','missao']]:[]),
    ...(perm.financeiro?[['contribuicoes','Contribuições','geral'],['historico','Histórico financeiro','agenda']]:[])
  ];
  const active=tabs.some(([id])=>id===state.tab)?state.tab:(perm.redes&&!perm.admin&&!perm.financeiro?'redes':'dados');
  const body=el('div',{class:'gn-connect-body'});
  const open=destino=>{
    if((destino==='cultos'||destino==='espacos')&&canOpen(destino)){goPage(destino);return;}
    state.tab=tabs.some(([id])=>id===destino)?destino:active;reload();
  };

  // Pendências (R002): obrigatório × complementar, cada item leva ao ponto de regularização.
  const pend=data.pendencias||[];
  const obrig=pend.filter(p=>p.nivel==='obrigatorio'), compl=pend.filter(p=>p.nivel==='complementar');
  const pendLine=p=>el('div',{class:'gn-connect-line'},[
    el('div',{class:'gn-connect-grow'},[el('strong',{text:p.titulo}),el('p',{class:'muted',text:p.nivel==='obrigatorio'?'Obrigatório':'Complementar'})]),
    button('Regularizar',()=>open(p.destino))]);
  const unread=(alertas||[]).filter(a=>!a.lido);
  target.replaceChildren(
    el('div',{class:'gn-connect-title'},[el('h1',{text:'Cadastro Base'}),el('p',{class:'muted',text:local+' · Administração'})]),
    unread.length?panel('Alertas internos',unread.map(a=>el('div',{class:'gn-connect-line'},[
      el('div',{class:'gn-connect-grow'},[el('strong',{text:a.titulo}),el('p',{class:'muted',text:a.campus+' · '+stamp(a.criado_em)})]),
      button('Marcar como lido',async()=>{try{await rpc('alerta_marcar_lido',{alerta:a.id});if(isCurrent())reload();}catch(e){notify(e.message);}})]))):'',
    panel('Pendências do Cadastro Base',[
      metrics([['Obrigatórias',obrig.length,obrig.length?'orange':'success'],['Complementares',compl.length,compl.length?'neutral':'success']]),
      ...(pend.length?pend.map(pendLine):[el('p',{class:'muted',text:'Cadastro completo para este campus.'})])
    ]),
    moduleTabs('Áreas do Cadastro Base',active,tabs,id=>{state.tab=id;reload();}),body);

  async function mutate(name,args,message) {
    await rpc(name,{op:op(),campus,...args});
    if(!isCurrent())return;
    await reload();
    notify(message);
  }
  const act=(text,fn)=>button(text,async()=>{try{await fn();}catch(error){if(isCurrent())notify(error.message);}});
  const line=(title,detail,actionsList=[])=>el('div',{class:'gn-connect-line'},[
    el('div',{class:'gn-connect-grow'},[el('strong',{text:title}),...[].concat(detail).filter(Boolean).map(t=>el('p',{class:'muted',text:t}))]),...actionsList]);
  const editor=el('div');

  if(active==='dados'){
    // DIR-CAMPUS-DADOS-JURIDICOS-20261208: dados jurídicos no mesmo cadastro; o servidor valida CNPJ, país, e-mail e escopo.
    const d=data.dados||{}, cp=data.campus||{}, br=cp.pais==='BR';
    const digits=v=>String(v||'').replace(/\D/g,'');
    const cnpjMask=v=>{const x=digits(v);return x.length===14?x.replace(/^(\d{2})(\d{3})(\d{3})(\d{4})(\d{2})$/,'$1.$2.$3/$4-$5'):String(v||'');};
    const cnpjOk=v=>{const x=digits(v);if(x.length!==14||/^(\d)\1{13}$/.test(x))return false;
      const dv=n=>{let s=0,p=n-7;for(let i=0;i<n;i++){s+=Number(x[i])*p--;if(p<2)p=9;}const r=s%11;return r<2?0:11-r;};
      return dv(12)===Number(x[12])&&dv(13)===Number(x[13]);};
    const fixed=(label,value)=>el('div',{class:'gn-field'},[el('span',{text:label}),el('strong',{text:value||'—'})]);
    const idFields=br
      ?[field('CNPJ','identificador','text',d.identificador_tipo==='cnpj'?cnpjMask(d.identificador):'',{maxlength:18,inputmode:'numeric',placeholder:'00.000.000/0000-00',autocomplete:'off'})]
      :[field('Identificador jurídico do país (ex.: CUIT, RUC)','identificador_rotulo','text',d.identificador_rotulo||'',{maxlength:40}),
        field('Número do identificador','identificador','text',d.identificador_tipo==='outro'?d.identificador||'':'',{maxlength:40,autocomplete:'off'})];
    const fields=[
      field('Razão social','razao_social','text',d.razao_social||'',{maxlength:200}),
      ...idFields,
      field('Endereço institucional','endereco','text',d.endereco||'',{maxlength:200}),
      field('Bairro','bairro','text',d.bairro||'',{maxlength:100}),
      field('Cidade','cidade','text',d.cidade||'',{maxlength:100}),
      field('CEP / código postal','cep','text',d.cep||'',{maxlength:12}),
      field('E-mail institucional (opcional)','email_institucional','email',d.email_institucional||'',{maxlength:254,autocomplete:'off'})
    ];
    if(!perm.admin)fields.forEach(f=>f.querySelector('input').disabled=true);
    const save=values=>{
      if(br&&values.identificador&&!cnpjOk(values.identificador))throw Error('CNPJ inválido. Confira os 14 dígitos.');
      if(!br&&values.identificador&&!values.identificador_rotulo?.trim())throw Error('Informe o nome do identificador jurídico do país.');
      return mutate('cadastro_dados_salvar',{versao:d.versao??null,dados:values},'Dados salvos.');
    };
    const names={razao_social:'Razão social',identificador:'Identificador',identificador_rotulo:'Tipo de identificador',endereco:'Endereço',
      bairro:'Bairro',cidade:'Cidade',cep:'CEP',email_institucional:'E-mail institucional'};
    const changed=h=>Object.keys(names).filter(k=>(h.antes?.[k]??null)!==(h.depois?.[k]??null)).map(k=>names[k]).join(', ')||'Sem alteração de campo';
    body.append(panel('Dados institucionais',[
      el('div',{class:'gn-form'},[fixed('Nome da igreja',cp.nome),fixed('País',cp.pais),
        fixed('Atendimento à privacidade','Secretaria da igreja')]),
      el('p',{class:'muted',text:'Nome e país vêm do cadastro do campus. Preencha somente dados oficiais; campos vazios ficam em branco e não aparecem nas telas públicas.'}),
      perm.admin?form(fields,'Salvar dados',save):el('div',{},fields)
    ]));
    if(perm.admin&&data.dados_historico?.length)body.append(panel('Histórico dos dados institucionais',
      data.dados_historico.map(h=>line(changed(h),[h.autor+' · '+stamp(h.em),'Versão '+h.versao]))));
    return;
  }

  if(active==='responsaveis'){
    // Obreiro é designado na Zeladoria (A16 · COMPLEMENTO OBREIRO); aqui só pastor responsável e Tesouraria.
    const list=(data.responsaveis||[]).filter(r=>roles.some(x=>x[0]===r.funcao));
    body.append(panel('Pastor responsável e Tesouraria',[
      el('p',{class:'muted',text:'Recebem os alertas internos de alteração das formas de contribuição. A designação exige confirmação em dois fatores.'}),
      ...(list.length?list.map(r=>line(r.nome,label(roles,r.funcao),perm.admin?[act('Encerrar',()=>{
        if(!confirm('Encerrar a designação de '+r.nome+'? O histórico é preservado.'))return;
        return mutate('cadastro_responsavel_definir',{pessoa:r.pessoa,funcao:r.funcao,ativo:false},'Designação encerrada.');
      })]:[])):[el('p',{class:'muted',text:'Nenhuma designação ativa.'})])
    ]));
    if(perm.admin){
      const people=await getPeople(campus);
      if(!isCurrent())return;
      body.append(panel('Nova designação',[form([
        sel('Pessoa','pessoa',[['','Selecione'],...people.map(p=>[p.pessoa_id,p.nome])]),
        sel('Função','funcao',roles,'pastor_responsavel')
      ],'Designar',values=>{
        if(!values.pessoa)throw Error('Selecione a pessoa.');
        return mutate('cadastro_responsavel_definir',{pessoa:values.pessoa,funcao:values.funcao,ativo:true},'Designação registrada.');
      })]));
    }
    return;
  }

  if(active==='cultos'||active==='espacos'){
    const cultos=active==='cultos';
    const count=cultos?data.cultos:data.espacos;
    body.append(panel(cultos?'Horários de culto':'Espaços do campus',[
      el('p',{text:cultos?(count?count+' tipo(s) de culto com dia e horário definidos.':'Nenhum tipo de culto com dia e horário definidos.')
        :(count?count+' espaço(s) ativo(s).':'Nenhum espaço ativo cadastrado.')}),
      el('p',{class:'muted',text:cultos?'Os horários vêm do catálogo de cultos já existente; não há cadastro paralelo.':'Os espaços vêm do cadastro de Espaços já existente; não há cadastro paralelo.'}),
      canOpen(active)?button(cultos?'Abrir catálogo de cultos':'Abrir Espaços',()=>goPage(active),false)
        :el('p',{class:'muted',text:'A manutenção é feita pela administração do campus.'})
    ]));
    return;
  }

  if(active==='redes'){
    const redes=data.redes||[];
    const openEditor=r=>{
      editor.replaceChildren(panel(r?'Editar rede':'Nova rede',[form([
        sel('Plataforma','plataforma',platforms,r?.plataforma||'instagram'),
        field('Nome exibido (obrigatório em “Outra”)','rotulo','text',r?.rotulo||'',{maxlength:40}),
        field('Endereço (https://)','url','url',r?.url||'',{required:'',maxlength:300,placeholder:'https://'}),
        ...(r?[sel('Situação','ativo',[['true','Ativo'],['false','Inativo']],String(r.ativo))]:[])
      ],'Salvar rede',values=>mutate('cadastro_rede_salvar',{rede:r?.id||null,versao:r?.versao??null,
        dados:{...values,ativo:values.ativo!=='false'}},'Rede salva.'))]));
      editor.querySelector('select')?.focus();
    };
    body.append(panel('Redes sociais',[
      el('p',{class:'muted',text:'Somente redes ativas aparecem para o público, com ícone pequeno. Mantidas pela liderança de Comunicação, Gestor e Master.'}),
      button('Nova rede',()=>openEditor(null),false),
      ...(redes.length?redes.map(r=>line(r.rotulo||label(platforms,r.plataforma),[r.url,r.ativo?'Ativa':'Inativa'],[
        button('Editar',()=>openEditor(r)),
        act(r.ativo?'Inativar':'Reativar',()=>mutate('cadastro_rede_salvar',{rede:r.id,versao:r.versao,
          dados:{plataforma:r.plataforma,rotulo:r.rotulo,url:r.url,ativo:!r.ativo}},r.ativo?'Rede inativada.':'Rede reativada.'))
      ])):[el('p',{class:'muted',text:'Nenhuma rede cadastrada.'})])
    ]),editor);
    return;
  }

  if(active==='canais'){
    const canais=data.canais||[];
    const openEditor=k=>{
      editor.replaceChildren(panel(k?'Editar canal':'Novo canal',[form([
        field('Nome do canal','nome','text',k?.nome||'',{required:'',minlength:2,maxlength:60}),
        sel('Finalidade','finalidade',purposes,k?.finalidade||'secretaria'),
        field('WhatsApp com DDI e DDD','telefone','tel',k?.telefone||'',{required:'',maxlength:20,placeholder:'+55 75 99999-0000',inputmode:'tel'}),
        ...(k?[sel('Situação','ativo',[['true','Ativo'],['false','Inativo']],String(k.ativo))]:[])
      ],'Salvar canal',values=>mutate('cadastro_canal_salvar',{canal:k?.id||null,versao:k?.versao??null,
        dados:{...values,ativo:values.ativo!=='false'}},'Canal salvo.'))]));
      editor.querySelector('input')?.focus();
    };
    body.append(panel('Canais de atendimento (WhatsApp)',[
      el('p',{class:'muted',text:'Vários canais por campus, identificados pela finalidade. Não há envio automático: o canal apenas abre a conversa.'}),
      button('Novo canal',()=>openEditor(null),false),
      ...(canais.length?canais.map(k=>line(k.nome,[label(purposes,k.finalidade)+' · +'+k.telefone,k.ativo?'Ativo':'Inativo'],[
        button('Editar',()=>openEditor(k)),
        act(k.ativo?'Inativar':'Reativar',()=>mutate('cadastro_canal_salvar',{canal:k.id,versao:k.versao,
          dados:{nome:k.nome,finalidade:k.finalidade,telefone:k.telefone,ativo:!k.ativo}},k.ativo?'Canal inativado.':'Canal reativado.'))
      ])):[el('p',{class:'muted',text:'Nenhum canal cadastrado.'})])
    ]),editor);
    return;
  }

  if(active==='contribuicoes'){
    const items=data.contribuicoes||[];
    const describe=c=>c.modalidade==='pix'?'Pix · '+label(pixTypes,c.pix_tipo)+' · '+c.pix_chave
      :c.banco+' · Ag. '+c.agencia+' · '+label(accountTypes,c.tipo_conta)+' '+c.conta;
    const payload=(c,extra={})=>({modalidade:c.modalidade,finalidade:c.finalidade,titular:c.titular,pix_tipo:c.pix_tipo,pix_chave:c.pix_chave,
      banco:c.banco,agencia:c.agencia,conta:c.conta,tipo_conta:c.tipo_conta,divulgar:c.divulgar,ativo:c.ativo,...extra});
    const openEditor=c=>{
      const pixBox=el('div',{},[sel('Tipo de chave','pix_tipo',pixTypes,c?.pix_tipo||'cnpj'),field('Chave Pix','pix_chave','text',c?.pix_chave||'',{maxlength:120})]);
      const accountBox=el('div',{},[field('Banco','banco','text',c?.banco||'',{maxlength:80}),field('Agência','agencia','text',c?.agencia||'',{maxlength:12}),
        field('Conta','conta','text',c?.conta||'',{maxlength:20}),sel('Tipo de conta','tipo_conta',accountTypes,c?.tipo_conta||'corrente')]);
      const kind=sel('Modalidade','modalidade',[['pix','Pix'],['conta','Conta bancária']],c?.modalidade||'pix');
      const sync=()=>{const pix=kind.querySelector('select').value==='pix';pixBox.hidden=!pix;accountBox.hidden=pix;};
      kind.querySelector('select').addEventListener('change',sync);sync();
      editor.replaceChildren(panel(c?'Editar forma de contribuição':'Nova forma de contribuição',[form([
        kind,
        field('Finalidade','finalidade','text',c?.finalidade||'',{required:'',minlength:2,maxlength:80,placeholder:'Ex.: Dízimos e ofertas'}),
        field('Titular','titular','text',c?.titular||'',{required:'',minlength:2,maxlength:120}),
        pixBox,accountBox,
        sel('Divulgar no aplicativo','divulgar',[['true','Sim'],['false','Não']],String(c?.divulgar??true)),
        ...(c?[sel('Situação','ativo',[['true','Ativa'],['false','Inativa']],String(c.ativo))]:[])
      ],'Salvar contribuição',values=>{
        const pix=values.modalidade==='pix';
        if(pix&&!values.pix_chave?.trim())throw Error('Informe a chave Pix.');
        if(!pix&&['banco','agencia','conta'].some(k=>!values[k]?.trim()))throw Error('Informe banco, agência e conta.');
        return mutate('cadastro_contribuicao_salvar',{contribuicao:c?.contribuicao_id||null,versao:c?.versao??null,
          dados:{...values,divulgar:values.divulgar==='true',ativo:values.ativo!=='false'}},
          'Contribuição salva. Pastor responsável e Tesouraria foram alertados quando aplicável.');
      })]));
      editor.querySelector('select')?.focus();
    };
    body.append(panel('Formas de contribuição',[
      el('p',{class:'muted',text:'Sem processamento de pagamentos. Somente formas ativas e marcadas para divulgação aparecem no aplicativo. Alterações de chave ou conta geram histórico e alerta interno ao pastor responsável e à Tesouraria.'}),
      button('Nova forma de contribuição',()=>openEditor(null),false),
      ...(items.length?items.map(c=>line(c.finalidade,[describe(c),'Titular: '+c.titular,(c.ativo?'Ativa':'Inativa')+(c.divulgar?' · divulgada':' · não divulgada')],[
        button('Editar',()=>openEditor(c)),
        act(c.ativo?'Inativar':'Reativar',()=>{
          if(c.ativo&&!confirm('Inativar '+c.finalidade+'? Ela deixa de aparecer no aplicativo.'))return;
          return mutate('cadastro_contribuicao_salvar',{contribuicao:c.contribuicao_id,versao:c.versao,dados:payload(c,{ativo:!c.ativo})},
            c.ativo?'Contribuição inativada.':'Contribuição reativada.');
        })
      ])):[el('p',{class:'muted',text:'Nenhuma forma de contribuição cadastrada.'})])
    ]),editor);
    return;
  }

  if(active==='historico'){
    const hist=await rpc('cadastro_contribuicoes_historico',{campus});
    if(!isCurrent())return;
    const fields=[['modalidade','Modalidade'],['finalidade','Finalidade'],['titular','Titular'],['pix_tipo','Tipo de chave'],['pix_chave','Chave Pix'],
      ['banco','Banco'],['agencia','Agência'],['conta','Conta'],['tipo_conta','Tipo de conta'],['divulgar','Divulgar'],['ativo','Ativa']];
    const show=v=>v===null||v===undefined||v===''?'—':v===true?'Sim':v===false?'Não':String(v);
    body.append(panel('Histórico das formas de contribuição',[
      el('p',{class:'muted',text:'Registro imutável com valores anteriores e posteriores de cada alteração.'}),
      ...(hist.length?hist.map(h=>{
        const changes=fields.filter(([k])=>show(h.antes?.[k])!==show(h.depois?.[k]));
        return line((actions[h.acao]||h.acao)+' · '+(h.depois?.finalidade||''),[
          stamp(h.em)+' · '+h.ator,
          ...changes.map(([k,name])=>name+': '+(h.antes?show(h.antes[k])+' → ':'')+show(h.depois[k]))
        ]);
      }):[el('p',{class:'muted',text:'Nenhuma alteração registrada.'})])
    ]));
  }
};
