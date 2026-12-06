'use strict';
// A15-12/13/14 · Motor de Cursos. Autorização integral no servidor (cursos_contexto, curso_edicao_detalhe e RPCs curso_*);
// a tela só reflete o que o servidor devolve. Datas das aulas são locais do campus (Agenda): exibidas sem conversão de fuso.
(()=>{
const situacoes={planejada:'Planejada',aberta:'Inscrições abertas',fechada:'Inscrições fechadas',concluida:'Concluída',cancelada:'Cancelada'};
const classes={principal:'Líder principal',compartilhada:'Liderança compartilhada'};
const transicoes={planejada:['aberta','cancelada'],aberta:['fechada','cancelada'],fechada:['aberta','concluida','cancelada'],concluida:[],cancelada:[]};
const funcoes={coordenador:'Coordenador',adjunto:'Coordenador adjunto',professor:'Professor',monitor:'Monitor'};
const publicos=[['genesianos','Somente genesianos'],['externo','Aberta a contatos do Connect']];
const visibilidades=[['campus','Campus'],['liderancas','Lideranças'],['gestao','Gestão']];
const eventos={curso_criado:'Curso criado',curso_alterado:'Curso alterado',turma_criada:'Turma criada',turma_alterada:'Turma alterada',
  aula_criada:'Aula criada',aula_alterada:'Aula alterada',aula_removida:'Aula removida',atuacao_designada:'Atuação designada',
  atuacao_removida:'Atuação removida',atuacao_efetiva:'Atuação confirmada',presenca_registrada:'Presença registrada',presenca_retirada:'Presença retirada'};
const localTime=v=>{if(!v)return 'Data a definir';const [d,t]=String(v).split('T');const [y,m,dd]=d.split('-');return dd+'/'+m+'/'+y+(t?' '+t.slice(0,5):'');};
const link=codigo=>location.origin+'/?turma='+encodeURIComponent(codigo)+'#meuscursos';

window.genesisCursos=async function({target,campus,local,ui,service,isCurrent,state}) {
  const {el,button,panel,field,sel,form,moduleTabs,metrics}=ui;
  const {rpc,notify,op,reload,getPeople}=service;
  const act=(text,fn,secondary=true)=>button(text,async()=>{try{await fn();}catch(error){if(isCurrent())notify(error.message);}},secondary);
  const line=(title,detail,actions=[])=>el('div',{class:'gn-connect-line'},[
    el('div',{class:'gn-connect-grow'},[el('strong',{text:title}),...[].concat(detail).filter(Boolean).map(t=>el('p',{class:'muted',text:t}))]),...actions.filter(Boolean)]);
  async function mutate(name,args,message,after) {
    const id=await rpc(name,{op:op(),campus,...args});
    if(!isCurrent())return id;
    if(after)after(id);
    await reload();
    notify(message);
    return id;
  }
  if(state.edicao)return detalhe();
  const data=await rpc('cursos_contexto',{campus});
  if(!isCurrent())return;
  const componentes=data.componentes||[];
  const lidera=componentes.filter(c=>c.lidera);
  const tabs=[
    ...(lidera.length?[['cursos','Cursos e turmas','agenda']]:[]),
    ...((data.atuacoes||[]).length?[['atuacoes','Minhas turmas','pessoas']]:[]),
    ...(componentes.some(c=>c.designa)?[['liderancas','Lideranças ministeriais','estrutura']]:[])
  ];
  const body=el('div',{class:'gn-connect-body'});
  target.replaceChildren(el('div',{class:'gn-connect-title'},[el('h1',{text:'Cursos'}),el('p',{class:'muted',text:local})]),body);
  if(!tabs.length){body.append(panel('Cursos',[el('p',{class:'muted',text:'Nenhuma liderança ou atuação em cursos neste campus.'})]));return;}
  const active=tabs.some(([id])=>id===state.tab)?state.tab:tabs[0][0];
  body.before(moduleTabs('Áreas de Cursos',active,tabs,id=>{state.tab=id;reload();}));
  const abrir=id=>{state.edicao=id;reload();};

  if(active==='liderancas'){
    for(const comp of componentes.filter(c=>c.designa)){
      const historico=comp.ativo===false;
      const box=panel(comp.nome+' · '+comp.eixo,[
        el('p',{class:'muted',text:historico?'Ministério preservado só para histórico. Encerre as lideranças vigentes; novas designações são feitas nos ministérios ativos.':'A liderança ministerial habilita a gestão de cursos e turmas deste ministério no campus.'}),
        ...(comp.liderancas?.length?comp.liderancas.map(l=>line(l.nome,[classes[l.classe]||'Não classificada','Desde '+new Date(l.desde).toLocaleDateString('pt-BR-u-ca-gregory-nu-latn')],[
          ...['principal','compartilhada'].filter(c=>!historico&&c!==l.classe).map(c=>act(c==='principal'?'Tornar principal':'Tornar compartilhada',
            ()=>mutate('ministerio_lideranca_definir',{componente:comp.componente_id,pessoa:l.pessoa_id,ativo:true,classe:c},'Liderança reclassificada.'))),
          act('Encerrar',()=>mutate('ministerio_lideranca_definir',{componente:comp.componente_id,pessoa:l.pessoa_id,ativo:false},'Liderança encerrada.'))])):
          [el('p',{class:'muted',text:'Nenhuma liderança ativa.'})])]);
      if(!historico)box.append(act('Designar liderança',async()=>{
        const people=await getPeople(campus);
        if(!isCurrent())return;
        box.querySelector('form')?.remove();
        box.append(form([sel('Genesiano','pessoa',[['','Selecione'],...people.map(p=>[p.pessoa_id,p.nome])]),
          sel('Classe da liderança','classe',[['','Selecione'],['principal',classes.principal],['compartilhada',classes.compartilhada]])],'Salvar designação',({pessoa,classe})=>{
          if(!pessoa)throw Error('Selecione o Genesiano.');
          if(!classe)throw Error('Selecione a classe da liderança.');
          return mutate('ministerio_lideranca_definir',{componente:comp.componente_id,pessoa,ativo:true,classe},'Liderança designada.');
        }));
      }));
      body.append(box);
    }
    return;
  }
  if(active==='atuacoes'){
    body.append(panel('Turmas em que você atua',(data.atuacoes||[]).map(a=>line(a.curso+' · '+a.identificacao,
      [situacoes[a.situacao],a.papel==='coordenacao'?'Coordenação':'Professor ou monitor'],[button('Abrir turma',()=>abrir(a.edicao_id),false)]))));
    return;
  }
  const cursos=data.cursos||[];
  const todas=cursos.flatMap(c=>c.edicoes||[]);
  body.append(metrics([['Cursos ativos',cursos.filter(c=>c.ativo).length],['Turmas com inscrições abertas',todas.filter(e=>e.situacao==='aberta').length],
    ['Inscrições ativas',todas.filter(e=>!['cancelada','concluida'].includes(e.situacao)).reduce((n,e)=>n+e.inscritos,0)]]));
  body.append(panel('Novo curso',[el('p',{class:'muted',text:'O catálogo é do ministério. Cada campus cria as próprias turmas.'}),form([
    sel('Ministério','componente_id',lidera.filter(c=>c.ativo!==false).map(c=>[c.componente_id,c.nome]),lidera.find(c=>c.ativo!==false)?.componente_id),
    field('Título','titulo','text','',{required:'',minlength:3,maxlength:120}),
    field('Descrição (opcional)','descricao','text','',{maxlength:2000}),
    sel('Reposição de aula em outra turma','permite_reposicao',[['false','Não permitir'],['true','Permitir']],'false')
  ],'Criar curso',v=>mutate('curso_salvar',{dados:{...v,permite_reposicao:v.permite_reposicao==='true'}},'Curso criado.'))]));
  for(const curso of cursos){
    const comp=componentes.find(c=>c.componente_id===curso.componente_id);
    const box=el('section',{class:'gn-panel'},[el('h2',{text:curso.titulo}),
      el('p',{class:'muted',text:[comp?.nome,curso.ativo?null:'Inativo',curso.permite_reposicao?'Permite reposição':null].filter(Boolean).join(' · ')}),
      curso.descricao?el('p',{text:curso.descricao}):null,
      ...(curso.edicoes.length?curso.edicoes.map(e=>line(e.identificacao,[situacoes[e.situacao],e.inscritos+' de '+e.limite+' inscrições',
        e.publico==='externo'?'Aberta a contatos do Connect':null].filter(Boolean).join(' · '),[button('Abrir turma',()=>abrir(e.edicao_id),false)])):
        [el('p',{class:'muted',text:'Nenhuma turma neste campus.'})])]);
    const slot=el('div');
    box.append(el('div',{class:'gn-actions'},[
      curso.ativo?act('Nova turma',async()=>{
        const sug=await rpc('curso_edicao_sugestao',{campus,curso:curso.curso_id});
        if(!isCurrent())return;
        slot.replaceChildren(form([
          field('Identificação','identificacao','text',sug?.identificacao||'',{required:'',maxlength:80}),
          field('Número (opcional)','numero','number',sug?.numero??'',{min:1,max:9999}),
          field('Limite de inscrições','limite','number','',{required:'',min:1,max:5000}),
          sel('Público','publico',publicos,'genesianos'),
          field('Inscrições a partir de (opcional)','inscricao_inicio','datetime-local'),
          field('Inscrições até (opcional)','inscricao_fim','datetime-local'),
          sel('Importar aulas de','importar_de',[['','Não importar'],...curso.edicoes.map(e=>[e.edicao_id,e.identificacao])])
        ],'Criar turma',v=>{
          const dados=Object.fromEntries(Object.entries(v).filter(([,x])=>x!==''));
          return mutate('curso_edicao_salvar',{dados:{curso_id:curso.curso_id,...dados}},'Turma criada. Cadastre as aulas e as atuações.',id=>{state.edicao=id;});
        }));
      }):null,
      act('Editar curso',()=>slot.replaceChildren(form([
        field('Título','titulo','text',curso.titulo,{required:'',minlength:3,maxlength:120}),
        field('Descrição','descricao','text',curso.descricao||'',{maxlength:2000}),
        sel('Reposição de aula em outra turma','permite_reposicao',[['false','Não permitir'],['true','Permitir']],String(curso.permite_reposicao)),
        sel('Situação','ativo',[['true','Ativo'],['false','Inativo']],String(curso.ativo))
      ],'Salvar curso',v=>mutate('curso_salvar',{dados:{curso_id:curso.curso_id,versao:curso.versao,titulo:v.titulo,descricao:v.descricao,
        permite_reposicao:v.permite_reposicao==='true',ativo:v.ativo==='true'}},'Curso atualizado.'))))
    ]),slot);
    body.append(box);
  }

  async function detalhe(){
    const d=await rpc('curso_edicao_detalhe',{campus,edicao:state.edicao});
    if(!isCurrent())return;
    const voltar=button('Voltar às turmas',()=>{state.edicao=null;reload();});
    if(!d||!d.edicao){state.edicao=null;target.replaceChildren(panel('Turma indisponível',[el('p',{class:'muted',text:'Turma não encontrada ou sem acesso neste campus.'}),voltar]));return;}
    const e=d.edicao, gestor=['lider','coordenacao'].includes(d.papel), lider=d.papel==='lider';
    const encerrada=['concluida','cancelada'].includes(e.situacao);
    const aulas=d.aulas.filter(a=>!a.removida);
    const pessoaAula=(aula,f)=>d.atuacoes.filter(t=>t.aula_id===aula&&t.funcao===f).map(t=>t.nome).join(', ');
    const body=el('div',{class:'gn-connect-body'});
    target.replaceChildren(el('div',{class:'gn-connect-title'},[el('h1',{text:d.curso.titulo+' · '+e.identificacao}),
      el('p',{class:'muted',text:local+' · '+situacoes[e.situacao]})]),el('div',{class:'gn-actions'},[voltar]),body);
    body.append(metrics([['Inscrições',d.inscricoes.length+' de '+e.limite],['Aulas',aulas.length],['Presenças registradas',d.presencas.length]]));

    if(gestor){
      const slot=el('div');
      const turma=panel('Turma',[
        el('p',{class:'muted',text:[publicos.find(([k])=>k===e.publico)[1],
          e.inscricao_inicio||e.inscricao_fim?'Inscrições: '+(e.inscricao_inicio?localTime(e.inscricao_inicio):'agora')+' até '+(e.inscricao_fim?localTime(e.inscricao_fim):'fechamento manual'):null].filter(Boolean).join(' · ')}),
        encerrada?null:el('div',{class:'gn-actions'},[
          ...transicoes[e.situacao].map(s=>act({aberta:'Abrir inscrições',fechada:'Fechar inscrições',concluida:'Concluir turma',cancelada:'Cancelar turma'}[s],()=>{
            if(s==='cancelada'&&!confirm('Cancelar a turma? As aulas futuras serão canceladas na Agenda.'))return;
            return mutate('curso_edicao_salvar',{dados:{edicao_id:e.edicao_id,versao:e.versao,situacao:s}},'Situação atualizada.');
          })),
          act('Editar dados',()=>slot.replaceChildren(form([
            field('Identificação','identificacao','text',e.identificacao,{required:'',maxlength:80}),
            field('Número (opcional)','numero','number',e.numero??'',{min:1,max:9999}),
            field('Limite de inscrições','limite','number',e.limite,{required:'',min:1,max:5000}),
            sel('Público','publico',publicos,e.publico),
            field('Inscrições a partir de','inscricao_inicio','datetime-local',e.inscricao_inicio||''),
            field('Inscrições até','inscricao_fim','datetime-local',e.inscricao_fim||'')
          ],'Salvar turma',v=>mutate('curso_edicao_salvar',{dados:{edicao_id:e.edicao_id,versao:e.versao,...v,
            inscricao_inicio:v.inscricao_inicio||null,inscricao_fim:v.inscricao_fim||null}},'Turma atualizada.'))))
        ]),slot]);
      body.append(turma);
      if(!window.genesisQr)await import('/qr.js?v=0.5.8-rc.3');
      if(!isCurrent())return;
      const url=link(e.codigo);
      body.append(panel('QR Code e link da turma',[
        el('p',{class:'muted',text:'Para genesianos autenticados com vínculo ativo neste campus. Não substitui o formulário público do Connect.'}),
        el('figure',{class:'gn-connect-qr'},[window.genesisQr.svg(url,{size:200,title:'QR Code · '+e.identificacao}),
          el('figcaption',{},[el('p',{class:'gn-connect-url',text:url}),
            act('Copiar link',async()=>{try{await navigator.clipboard.writeText(url);notify('Link copiado.');}catch{notify('Copie o link manualmente.');}})])])]));
    }

    // Aulas: cada aula datada entra na Agenda do campus como atividade de Formação.
    const aulaSlot=el('div');
    const aulaForm=a=>form([
      field('Título','titulo','text',a?.titulo||'',{required:'',maxlength:120}),
      field('Ordem','ordem','number',a?.ordem??(aulas.length+1),{required:'',min:1,max:999}),
      field('Início (opcional)','inicio','datetime-local',a?.inicio||''),
      field('Término','fim','datetime-local',a?.fim||''),
      field('Local (opcional)','local','text',a?.local||'',{maxlength:160}),
      sel('Visibilidade na Agenda','visibilidade',visibilidades,a?.visibilidade||'campus')
    ],a?'Salvar aula':'Incluir aula',v=>{
      if(Boolean(v.inicio)!==Boolean(v.fim))throw Error('Informe início e término, ou deixe ambos em branco.');
      const dados={edicao_id:e.edicao_id,...v,ordem:Number(v.ordem),inicio:v.inicio||null,fim:v.fim||null};
      if(a)Object.assign(dados,{aula_id:a.aula_id,versao:a.versao});
      return mutate('curso_aula_salvar',{dados},a?'Aula atualizada.':'Aula incluída.');
    });
    const aulaBox=panel('Aulas',[
      ...(aulas.length?aulas.map(a=>{
        const quem=[pessoaAula(a.aula_id,'professor')&&'Professor: '+pessoaAula(a.aula_id,'professor'),pessoaAula(a.aula_id,'monitor')&&'Monitor: '+pessoaAula(a.aula_id,'monitor')].filter(Boolean).join(' · ');
        return line(a.ordem+'. '+a.titulo,[localTime(a.inicio)+(a.local?' · '+a.local:'')+(a.estado==='cancelada'?' · Cancelada na Agenda':''),quem||null],
          gestor&&!encerrada?[act('Editar',()=>aulaSlot.replaceChildren(aulaForm(a))),
            a.iniciada?null:act('Remover',()=>{if(!confirm('Remover a aula? O histórico é preservado.'))return;
              return mutate('curso_aula_remover',{aula:a.aula_id,versao:a.versao},'Aula removida.');})]:[]);
      }):[el('p',{class:'muted',text:'Nenhuma aula cadastrada.'})]),
      gestor&&!encerrada?act('Nova aula',()=>aulaSlot.replaceChildren(aulaForm(null))):null,aulaSlot]);
    body.append(aulaBox);

    // Atuações: designação separada da atuação efetiva (confirmada após o início da aula).
    const atuSlot=el('div');
    const atuBox=panel('Atuações',[
      el('p',{class:'muted',text:'Designação não equivale a atuação efetiva. A confirmação ocorre após o início da aula e não pode ser feita pela própria pessoa.'}),
      ...(d.atuacoes.length?d.atuacoes.map(t=>{
        const aula=d.aulas.find(a=>a.aula_id===t.aula_id);
        const pode=t.aula_id?gestor:lider;
        return line(t.nome,[funcoes[t.funcao]+(aula?' · '+aula.ordem+'. '+aula.titulo:''),t.aula_id?(t.efetiva?'Atuação confirmada':'Designado'):null],
          pode&&!encerrada?[t.aula_id&&!t.efetiva&&aula?.iniciada?act('Confirmar atuação',()=>mutate('curso_atuacao_efetivar',{atuacao:t.atuacao_id},'Atuação confirmada.')):null,
            act('Retirar',()=>mutate('curso_atuacao_definir',{dados:{edicao_id:e.edicao_id,pessoa_id:t.pessoa_id,funcao:t.funcao,aula_id:t.aula_id,ativo:false}},'Atuação retirada.'))]:[]);
      }):[el('p',{class:'muted',text:'Nenhuma atuação designada.'})]),
      gestor&&!encerrada?act('Designar atuação',async()=>{
        const people=await getPeople(campus);
        if(!isCurrent())return;
        const tipos=Object.entries(funcoes).filter(([f])=>lider||!['coordenador','adjunto'].includes(f));
        atuSlot.replaceChildren(form([
          sel('Genesiano','pessoa_id',[['','Selecione'],...people.map(p=>[p.pessoa_id,p.nome])]),
          sel('Função','funcao',tipos,tipos[0][0]),
          sel('Aula (professor e monitor)','aula_id',[['','Não se aplica'],...aulas.map(a=>[a.aula_id,a.ordem+'. '+a.titulo])])
        ],'Designar',v=>{
          if(!v.pessoa_id)throw Error('Selecione o Genesiano.');
          const porAula=['professor','monitor'].includes(v.funcao);
          if(porAula&&!v.aula_id)throw Error('Selecione a aula.');
          return mutate('curso_atuacao_definir',{dados:{edicao_id:e.edicao_id,pessoa_id:v.pessoa_id,funcao:v.funcao,aula_id:porAula?v.aula_id:null,ativo:true}},'Atuação designada.');
        }));
      }):null,atuSlot]);
    body.append(atuBox);

    // Inscrições: celular obrigatório (pré-preenchido pelo cadastro ou pelo contato do Connect).
    const insSlot=el('div');
    const insBox=panel('Inscrições',[
      ...(d.inscricoes.length?d.inscricoes.map(i=>line(i.nome,[[i.tipo==='contato'?'Contato do Connect':'Genesiano',i.origem==='proprio'?'Inscrição própria':'Inscrito pela liderança',i.telefone].filter(Boolean).join(' · ')],
        gestor&&!encerrada?[act('Cancelar inscrição',()=>{if(!confirm('Cancelar a inscrição de '+i.nome+'?'))return;
          return mutate('curso_inscricao_cancelar',{inscricao:i.inscricao_id},'Inscrição cancelada.');})]:[])):[el('p',{class:'muted',text:'Nenhuma inscrição ativa.'})]),
      gestor&&e.situacao==='aberta'?act('Inscrever pessoa',()=>{
        const busca=el('input',{type:'search',minlength:3,maxlength:80,placeholder:'Digite ao menos 3 letras do nome','aria-label':'Buscar pessoa'});
        const lista=el('div');
        let serie=0;
        busca.oninput=async()=>{
          const n=++serie, q=busca.value.trim();
          if(q.length<3){lista.replaceChildren();return;}
          try{
            const rows=await rpc('curso_candidatos',{campus,edicao:e.edicao_id,busca:q});
            if(n!==serie||!isCurrent())return;
            lista.replaceChildren(...(rows.length?rows.map(r=>{
              const fone=el('input',{type:'tel',maxlength:25,placeholder:r.telefone_final?'Celular do cadastro (final '+r.telefone_final+')':'Celular obrigatório','aria-label':'Celular de '+r.nome});
              return line(r.nome,r.tipo==='contato'?'Contato do Connect':'Genesiano',[fone,act('Inscrever',()=>mutate('curso_inscrever',
                {dados:{edicao_id:e.edicao_id,[r.tipo==='contato'?'contato_id':'pessoa_id']:r.id,telefone:fone.value.trim()||null}},'Inscrição registrada.'),false)]);
            }):[el('p',{class:'muted',text:'Nenhuma pessoa encontrada.'})]));
          }catch(error){if(isCurrent())notify(error.message);}
        };
        insSlot.replaceChildren(el('label',{class:'gn-field'},[el('span',{text:'Buscar genesiano'+(e.publico==='externo'?' ou contato do Connect':'')}),busca]),lista);
        busca.focus();
      }):null,insSlot]);
    body.append(insBox);

    // Presença por aula, só depois do início; reposição de inscritos de outra turma do mesmo curso, quando permitida.
    const iniciadas=aulas.filter(a=>a.iniciada);
    const presBox=panel('Presença',[el('p',{class:'muted',text:'Registro por aula, liberado após o início. Cada pessoa conta uma única vez por aula.'})]);
    if(!iniciadas.length)presBox.append(el('p',{class:'muted',text:'Nenhuma aula iniciada.'}));
    for(const a of iniciadas){
      const pres=d.presencas.filter(p=>p.aula_id===a.aula_id);
      const grupo=el('div',{class:'gn-panel'},[el('strong',{text:a.ordem+'. '+a.titulo+' · '+localTime(a.inicio)}),
        el('p',{class:'muted',text:pres.length+' presença(s)'})]);
      for(const i of d.inscricoes){
        const box=el('input',{type:'checkbox','aria-label':'Presença de '+i.nome+' em '+a.titulo});
        box.checked=pres.some(p=>p.inscricao_id===i.inscricao_id);
        box.onchange=async()=>{try{await mutate('curso_presenca_registrar',{aula:a.aula_id,inscricao:i.inscricao_id,presente:box.checked},box.checked?'Presença registrada.':'Presença retirada.');}
          catch(error){box.checked=!box.checked;if(isCurrent())notify(error.message);}};
        grupo.append(el('label',{class:'gn-connect-line'},[box,el('span',{class:'gn-connect-grow',text:i.nome})]));
      }
      for(const p of pres.filter(p=>p.reposicao))grupo.append(line(p.nome,'Reposição',[act('Retirar',()=>mutate('curso_presenca_registrar',{aula:a.aula_id,inscricao:p.inscricao_id,presente:false},'Presença retirada.'))]));
      if(d.curso.permite_reposicao){
        const busca=el('input',{type:'search',maxlength:80,placeholder:'Reposição: nome de inscrito de outra turma','aria-label':'Buscar reposição em '+a.titulo});
        const lista=el('div');
        let serie=0;
        busca.oninput=async()=>{
          const n=++serie, q=busca.value.trim();
          if(q.length<3){lista.replaceChildren();return;}
          try{
            const rows=await rpc('curso_reposicao_candidatos',{campus,aula:a.aula_id,busca:q});
            if(n!==serie||!isCurrent())return;
            lista.replaceChildren(...rows.map(r=>line(r.nome,r.turma,[act('Registrar reposição',()=>mutate('curso_presenca_registrar',{aula:a.aula_id,inscricao:r.inscricao_id,presente:true},'Reposição registrada.'),false)])));
          }catch(error){if(isCurrent())notify(error.message);}
        };
        grupo.append(busca,lista);
      }
      presBox.append(grupo);
    }
    body.append(presBox);
    const removidas=d.aulas.filter(a=>a.removida);
    if(removidas.length)body.append(panel('Aulas removidas',removidas.map(a=>line(a.ordem+'. '+a.titulo,localTime(a.inicio)))));
    if(Array.isArray(d.historico))body.append(panel('Histórico da turma',d.historico.length?d.historico.map(h=>el('p',{class:'muted',
      text:new Date(h.em).toLocaleString('pt-BR-u-ca-gregory-nu-latn')+' · '+(eventos[h.evento]||h.evento)})):[el('p',{class:'muted',text:'Sem registros.'})]));
  }
};

// Genesiano: turmas abertas dos campus de vínculo, inscrição própria, presença e histórico de atuação.
window.genesisMeusCursos=async function({target,ui,service,isCurrent}) {
  const {el,button,panel,field,form}=ui;
  const {rpc,notify,op,reload}=service;
  const codigo=new URLSearchParams(location.search).get('turma');
  const [data,turma]=await Promise.all([rpc('cursos_meus'),codigo?rpc('curso_turma_por_codigo',{codigo}).catch(()=>null):null]);
  if(!isCurrent())return;
  const disponiveis=data.disponiveis||[], inscricoes=data.inscricoes||[], atuacoes=data.atuacoes||[];
  const body=el('div',{class:'gn-connect-body'});
  target.replaceChildren(el('div',{class:'gn-connect-title'},[el('h1',{text:'Meus cursos'}),el('p',{class:'muted',text:'Turmas abertas, inscrições e participação'})]),body);
  const inscrever=t=>{
    const campos=data.tem_celular?[]:[field('Celular para contato da turma','telefone','tel','',{required:'',maxlength:25,autocomplete:'tel'})];
    return form(campos,'Inscrever-me',async v=>{
      await rpc('curso_inscrever_proprio',{op:op(),campus:t.campus_id,edicao:t.edicao_id,telefone:v.telefone||null});
      if(!isCurrent())return;
      if(codigo)history.replaceState(null,'',location.pathname+location.hash);
      await reload();
      notify('Inscrição registrada.');
    });
  };
  if(codigo){
    const alvo=turma&&turma.edicao_id?disponiveis.find(t=>t.edicao_id===turma.edicao_id):null;
    body.append(panel('Turma do link',!turma||!turma.edicao_id?[el('p',{class:'muted',text:'Turma não encontrada ou indisponível para o seu vínculo.'})]:[
      el('strong',{text:turma.curso+' · '+turma.identificacao}),
      turma.inscrito?el('p',{text:'Você já está inscrito nesta turma.'}):alvo?inscrever(alvo):el('p',{class:'muted',text:'Inscrições indisponíveis para esta turma no momento.'})]));
  }
  body.append(panel('Turmas com inscrições abertas',[
    data.tem_celular?null:el('p',{class:'muted',text:'Seu cadastro não tem celular válido. Informe um celular para concluir a inscrição.'}),
    ...(disponiveis.length?disponiveis.map(t=>el('div',{class:'gn-panel'},[
      el('strong',{text:t.curso+' · '+t.identificacao}),
      el('p',{class:'muted',text:t.campus+' · '+(t.vagas>0?t.vagas+' vaga(s)':'Sem vagas')}),
      t.descricao?el('p',{text:t.descricao}):null,
      ...t.aulas.map(a=>el('p',{class:'muted',text:a.ordem+'. '+a.titulo+' · '+localTime(a.inicio)+(a.local?' · '+a.local:'')})),
      t.vagas>0?inscrever(t):null
    ])):[el('p',{class:'muted',text:'Nenhuma turma com inscrições abertas para o seu vínculo.'})])]));
  body.append(panel('Minhas inscrições',inscricoes.length?inscricoes.map(i=>{
    const passadas=i.aulas.filter(a=>a.iniciada);
    return el('div',{class:'gn-panel'},[el('strong',{text:i.curso+' · '+i.identificacao}),
      el('p',{class:'muted',text:situacoes[i.situacao]+' · Presença em '+passadas.filter(a=>a.presente).length+' de '+passadas.length+' aula(s) realizada(s)'}),
      ...i.aulas.map(a=>el('p',{class:'muted',text:a.ordem+'. '+a.titulo+' · '+localTime(a.inicio)+(a.iniciada?(a.presente?' · Presente':' · Sem presença registrada'):'')})),
      ['aberta','fechada','planejada'].includes(i.situacao)?button('Cancelar inscrição',async()=>{
        if(!confirm('Cancelar sua inscrição em '+i.curso+'?'))return;
        try{await rpc('curso_inscricao_cancelar',{op:op(),campus:i.campus_id,inscricao:i.inscricao_id});if(!isCurrent())return;await reload();notify('Inscrição cancelada.');}
        catch(error){if(isCurrent())notify(error.message);}
      }):null]);
  }):[el('p',{class:'muted',text:'Nenhuma inscrição ativa.'})]));
  if(atuacoes.length)body.append(panel('Histórico de atuação',atuacoes.map(t=>el('p',{},[el('strong',{text:funcoes[t.funcao]}),
    ' · '+t.curso+' · '+t.identificacao+(t.aula?' · '+t.aula:'')+(t.funcao==='professor'||t.funcao==='monitor'?(t.efetiva?' · Atuação confirmada':' · Designado'):'')]))));
};
})();
