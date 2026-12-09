'use strict';
// A15-15/16/17 e DIR-TRILHA-FECHAMENTO · Trilha, Gabinete Pastoral e requisitos para servir. Autorização integral no servidor
// (trilha_contexto, trilha_painel e RPCs trilha_*/gabinete_*/servir_requisitos); a tela só reflete o que o servidor devolve.
// O parecer do Gabinete é confidencial: só o pastor autor o lê, por gabinete_parecer.
(()=>{
const fases={nao_iniciou:'Não iniciou',uma:'1 de 3 aulas',duas:'2 de 3 aulas',aguarda_gabinete:'Aguarda Gabinete',gabinete_agendado:'Gabinete agendado',concluida:'Trilha concluída'};
const ordemFases=['aguarda_gabinete','gabinete_agendado','duas','uma','nao_iniciou','concluida'];
const tons={aguarda_gabinete:'orange',gabinete_agendado:'blue',concluida:'green'};
const eventos={aberto:'Pendência aberta',agendado:'Agendado',reagendado:'Reagendado',cancelado:'Agendamento cancelado',realizado:'Gabinete realizado'};
const estados={atendido:'Atendido',pendente:'Pendente',dispensado:'Dispensado (autorização excepcional)',alerta:'Alerta',nao_aplicavel:'Não se aplica'};
const eventosLinha={aula:'Aula',termo:'Termo do Genesiano assinado',gabinete_aberto:'Gabinete: pendência aberta',gabinete_agendado:'Gabinete agendado',
  gabinete_reagendado:'Gabinete reagendado',gabinete_cancelado:'Gabinete: agendamento cancelado',gabinete_realizado:'Gabinete realizado',
  mentor_designado:'Mentor designado',mentor_encerrado:'Mentoria encerrada',concluida:'Trilha concluída (conclusão integral registrada)'};
const dataHora=v=>v?new Date(v).toLocaleString('pt-BR-u-ca-gregory-nu-latn',{dateStyle:'short',timeStyle:'short'}):'';
const textoLinha=e=>dataHora(e.quando)+' · '+(eventosLinha[e.evento]||e.evento)+(e.evento==='aula'?' '+e.aula+(e.turma?' · '+e.turma:'')+(e.reposicao?' (reposição)':''):'')+
  (e.pastor?' · '+e.pastor:'')+(e.mentor?' · '+e.mentor:'')+(e.autor?' · por '+e.autor:'');
// DIR-TRILHA-FECHAMENTO (5): extrato para envio manual pelo WhatsApp; nada é enviado automaticamente.
function extratoTrilha(p,local){
  const g=p.gabinete,faltam=[1,2,3].filter(n=>!(p.aulas||[]).includes(n));
  return ['*GÊNESIS | TRILHA*',local,'','Olá, '+String(p.nome||'').split(' ')[0]+'!','*Sua Trilha:* '+(fases[p.fase]||p.fase),
    'Aulas concluídas: '+((p.aulas||[]).join(', ')||'nenhuma')+' de 3'+(faltam.length&&p.fase!=='concluida'?' · faltam: '+faltam.join(', '):''),
    p.termo?'Termo do Genesiano: assinado':'Termo do Genesiano: pendente (assinado ao final das três aulas)',
    g?('Gabinete Pastoral: '+(g.situacao==='agendado'?'agendado em '+localTime(g.inicio):g.situacao==='realizado'?'realizado':'aguardando agendamento')):null,
    p.mentor?'Mentor: '+p.mentor.nome:null,'','Acompanhe em Meus cursos no Gênesis | Gestão:',location.origin+'/#meuscursos'].filter(v=>v!==null).join('\n');
}
function painelExtrato(el,button,notify,texto,telefone){
  const area=el('textarea',{readonly:'',rows:Math.min(14,texto.split('\n').length+1),class:'gn-whatsapp-texto','aria-label':'Mensagem para o WhatsApp'});
  area.value=texto;
  const fone=String(telefone||'').replace(/\D/g,'');
  const destino=fone.length>=10&&fone.length<=11?'55'+fone:fone.length>=12?fone:'';
  return el('div',{class:'gn-whatsapp gn-trilha-extrato'},[area,el('div',{class:'gn-actions'},[
    el('a',{class:'gn-whatsapp-abrir',href:'https://wa.me/'+destino+'?text='+encodeURIComponent(texto),target:'_blank',rel:'noopener noreferrer',text:'Abrir no WhatsApp'}),
    button('Copiar texto',async()=>{try{await navigator.clipboard.writeText(texto);notify('Texto copiado.');}catch{area.select();notify('Selecione e copie o texto.');}})]),
    el('p',{class:'muted',text:'Envio manual: confira o texto antes de enviar. Nenhuma mensagem é disparada pelo sistema.'})]);
}
const localTime=v=>{if(!v)return 'Data a definir';const [d,t]=String(v).split('T');const [y,m,dd]=d.split('-');return dd+'/'+m+'/'+y+(t?' '+t.slice(0,5):'');};
const textarea=(label,name,attrs={})=>{const t=document.createElement('textarea');t.name=name;Object.entries(attrs).forEach(([k,v])=>t.setAttribute(k,v));
  const l=document.createElement('label');l.className='gn-field';const s=document.createElement('span');s.textContent=label;l.append(s,t);return l;};

window.genesisTrilha=async function({target,campus,local,ui,service,isCurrent,state}) {
  const {el,button,panel,field,sel,form,moduleTabs,metrics}=ui;
  const {rpc,notify,op,reload,getPeople}=service;
  const act=(text,fn,secondary=true)=>button(text,async()=>{try{await fn();}catch(error){if(isCurrent())notify(error.message);}},secondary);
  const line=(title,detail,actions=[])=>el('div',{class:'gn-connect-line'},[
    el('div',{class:'gn-connect-grow'},[el('strong',{text:title}),...[].concat(detail).filter(Boolean).map(t=>el('p',{class:'muted',text:t}))]),...actions.filter(Boolean)]);
  async function mutate(name,args,message) {
    const id=await rpc(name,{op:op(),campus,...args});
    if(!isCurrent())return id;
    await reload();
    notify(message);
    return id;
  }
  const ctx=await rpc('trilha_contexto',{campus});
  if(!isCurrent())return;
  const body=el('div',{class:'gn-connect-body'});
  target.replaceChildren(el('div',{class:'gn-connect-title'},[el('h1',{text:'Trilha e Gabinete'}),el('p',{class:'muted',text:local})]),body);
  if(!ctx||!ctx.papel){body.append(panel('Trilha',[el('p',{class:'muted',text:'Sem liderança da Trilha, designação de Gabinete ou administração neste campus.'})]));return;}
  const tabs=[['painel','Acompanhamento','pessoas'],
    ...(ctx.lider?[['curriculo','Currículo','agenda']]:[]),
    ...(ctx.lider||ctx.admin?[['pastores','Pastores do Gabinete','estrutura']]:[]),
    ...(ctx.lider||ctx.admin?[['requisitos','Requisitos para servir','estrutura']]:[])];
  const active=tabs.some(([id])=>id===state.tab)?state.tab:'painel';
  body.before(moduleTabs('Áreas da Trilha',active,tabs,id=>{state.tab=id;reload();}));

  if(active==='curriculo'){
    for(const curso of ctx.cursos||[]){
      const definido=(curso.curriculo||[]).length===3;
      const box=panel(curso.titulo,[el('p',{class:'muted',text:definido?'Currículo definido: aulas 1, 2 e 3. Turmas montadas do zero contam após a equivalência de cada aula.':
        'Defina o currículo a partir de uma turma com exatamente três aulas. A ordem das aulas define os números 1, 2 e 3.'})]);
      if(!definido){
        const aptas=(curso.turmas||[]).filter(t=>t.aulas.length===3);
        box.append(aptas.length?form([sel('Turma de referência','edicao',[['','Selecione'],...aptas.map(t=>[t.edicao_id,t.identificacao])])],'Definir currículo',({edicao})=>{
          if(!edicao)throw Error('Selecione a turma de referência.');
          if(!confirm('O currículo é definido uma única vez. Confirmar?'))return;
          return mutate('trilha_curriculo_definir',{curso:curso.curso_id,edicao},'Currículo definido.');
        }):el('p',{class:'muted',text:'Nenhuma turma deste campus com exatamente três aulas.'}));
      }else{
        for(const t of curso.turmas||[]){
          box.append(el('h3',{text:t.identificacao}));
          for(const a of t.aulas){
            box.append(line(a.ordem+'. '+a.titulo,a.numero?'Corresponde à aula '+a.numero+' da Trilha':'Sem correspondência no currículo',[
              a.numero?null:form([sel('Corresponde à aula','numero',[['','Selecione'],['1','Aula 1'],['2','Aula 2'],['3','Aula 3']])],'Registrar equivalência',({numero})=>{
                if(!numero)throw Error('Selecione o número da aula.');
                return mutate('trilha_aula_equivaler',{aula:a.aula_id,numero:Number(numero)},'Equivalência registrada.');
              })]));
          }
        }
      }
      body.append(box);
    }
    if(!(ctx.cursos||[]).length)body.append(panel('Currículo',[el('p',{class:'muted',text:'Nenhum curso ativo no ministério Trilha. Crie o curso em Cursos.'})]));
    return;
  }

  if(active==='pastores'){
    const box=panel('Pastores do Gabinete',[
      el('p',{class:'muted',text:'Pastores designados realizam o Gabinete Pastoral deste campus. A liderança da Trilha agenda para qualquer pastor designado; o pastor agenda para si.'}),
      ...((ctx.pastores||[]).length?ctx.pastores.map(p=>line(p.nome,null,[act('Encerrar',()=>{
        if(!confirm('Encerrar a designação de '+p.nome+'?'))return;
        return mutate('gabinete_pastor_definir',{pessoa:p.pessoa_id,ativo:false},'Designação encerrada.');})])):[el('p',{class:'muted',text:'Nenhum pastor designado.'})])]);
    box.append(act('Designar pastor',async()=>{
      const people=await getPeople(campus);
      if(!isCurrent())return;
      box.querySelector('form')?.remove();
      box.append(form([sel('Genesiano','pessoa',[['','Selecione'],...people.filter(p=>p.pessoa_id!==ctx.pessoa).map(p=>[p.pessoa_id,p.nome])])],'Salvar designação',({pessoa})=>{
        if(!pessoa)throw Error('Selecione o Genesiano.');
        return mutate('gabinete_pastor_definir',{pessoa,ativo:true},'Pastor designado.');
      }));
    },false));
    body.append(box);
    return;
  }

  if(active==='requisitos'){
    const [people,cursosCtx]=await Promise.all([getPeople(campus),rpc('cursos_contexto',{campus}).catch(()=>({}))]);
    if(!isCurrent())return;
    const componentes=(cursosCtx.componentes||[]);
    const resultado=el('div');
    body.append(panel('Requisitos para servir',[
      el('p',{class:'muted',text:'Consulta de elegibilidade. Elegibilidade não é nomeação: nenhum vínculo ou escala é criado.'}),
      form([sel('Genesiano','pessoa',[['','Selecione'],...people.map(p=>[p.pessoa_id,p.nome])]),
        sel('Ministério','componente',[['','Sem ministério específico'],...componentes.map(c=>[c.componente_id,c.nome])])],'Consultar',async({pessoa,componente})=>{
        if(!pessoa)throw Error('Selecione o Genesiano.');
        const r=await rpc('servir_requisitos',{campus,pessoa,componente:componente||null});
        if(!isCurrent())return;
        resultado.replaceChildren(...r.requisitos.map(q=>line(q.rotulo,[estados[q.estado]||q.estado,q.aviso].filter(Boolean))),
          el('p',{class:'muted',text:r.observacao}));
      }),resultado]));
    return;
  }

  const painel=await rpc('trilha_painel',{campus});
  if(!isCurrent())return;
  const pessoas=painel.pessoas||[];
  const resumo=painel.resumo||{};
  body.append(metrics([...ordemFases.map(f=>[fases[f],resumo[f]||0,tons[f]]),['Sem mentor',painel.sem_mentor||0,'orange']]));
  const filtro=state.fase&&fases[state.fase]?state.fase:'';
  body.append(el('div',{class:'gn-connect-line'},[sel('Fase','fase',[['','Todas'],...ordemFases.map(f=>[f,fases[f]])],filtro)]));
  body.lastChild.querySelector('select').addEventListener('change',e=>{state.fase=e.target.value;reload();});
  const lista=pessoas.filter(p=>!filtro||p.fase===filtro).sort((a,b)=>ordemFases.indexOf(a.fase)-ordemFases.indexOf(b.fase)||String(a.nome).localeCompare(b.nome,'pt-BR'));
  const box=panel('Acompanhamento da Trilha',lista.length?[]:[el('p',{class:'muted',text:'Nenhuma pessoa nesta fase.'})]);
  for(const p of lista){
    const g=p.gabinete;
    const detalhes=[fases[p.fase]+' · aulas concluídas: '+((p.aulas||[]).join(', ')||'nenhuma'),
      (p.cadastro?'':'Contato do Connect sem cadastro · ')+(p.termo?'Termo assinado':'Termo pendente')+(p.telefone?' · '+p.telefone:''),
      g?('Gabinete: '+(g.situacao==='agendado'?'agendado com '+g.pastor+' em '+localTime(g.inicio):g.situacao==='realizado'?'realizado com '+g.pastor:'aguardando agendamento')):null,
      p.mentor?'Mentor: '+p.mentor.nome:(p.sem_mentor?'Pendência: sem mentor designado':null),
      p.concluida_em?'Conclusão integral registrada em '+dataHora(p.concluida_em):null,
      p.excecao_trilha?'Autorização excepcional de Trilha ativa':null,
      p.dispensa_gabinete?'Gabinete dispensado por autorização excepcional (aviso permanente)':null];
    const acoes=[];
    const podeAgendar=g&&g.situacao!=='realizado'&&(ctx.lider||painel.pastor_atual);
    if(podeAgendar)acoes.push(act(g.situacao==='agendado'?'Reagendar':'Agendar',()=>abrirAgenda(p,g)));
    if(g&&g.situacao==='agendado'&&(ctx.lider||g.pastor_id===ctx.pessoa))acoes.push(act('Cancelar',async()=>{
      const motivo=prompt('Motivo do cancelamento');
      if(motivo===null)return;
      await mutate('gabinete_cancelar',{atendimento:g.id,versao:g.versao,motivo},'Agendamento cancelado. A pendência continua aberta.');
    }));
    if(g&&g.situacao==='agendado'&&g.pastor_id===ctx.pessoa)acoes.push(act('Registrar realização',()=>abrirRealizar(p,g),false));
    if(g&&g.situacao==='realizado'&&g.pastor_id===ctx.pessoa)acoes.push(act('Meu parecer',async()=>{
      const r=await rpc('gabinete_parecer',{campus,atendimento:g.id});
      if(!isCurrent())return;
      alert(r&&r.texto?r.texto:'Nenhum parecer registrado.');
    }));
    if(g&&(ctx.lider||painel.pastor_atual))acoes.push(act('Histórico',async()=>{
      const h=await rpc('gabinete_historico',{campus,atendimento:g.id});
      if(!isCurrent())return;
      const item=box.querySelector('[data-pessoa="'+(p.pessoa_id||p.contato_id)+'"]');
      item?.querySelector('.gn-trilha-hist')?.remove();
      item?.append(el('div',{class:'gn-trilha-hist'},h.map(e=>el('p',{class:'muted',text:new Date(e.registrado_em).toLocaleString('pt-BR-u-ca-gregory-nu-latn')+' · '+(eventos[e.evento]||e.evento)+
        (e.pastor?' · '+e.pastor:'')+(e.inicio?' · '+localTime(e.inicio):'')+(e.motivo?' · '+e.motivo:'')+(e.autor?' · por '+e.autor:'')}))));
    }));
    if(ctx.admin&&p.cadastro)acoes.push(act('Autorização excepcional',()=>abrirExcecao(p)));
    if(ctx.lider&&p.fase!=='concluida')acoes.push(act(p.mentor?'Trocar mentor':'Designar mentor',()=>abrirMentor(p)));
    if(ctx.lider&&p.mentor)acoes.push(act('Encerrar mentoria',()=>{
      if(!confirm('Encerrar a mentoria de '+p.nome+' com '+p.mentor.nome+'?'))return;
      return mutate('trilha_mentor_definir',{pessoa:p.pessoa_id,contato:p.pessoa_id?null:p.contato_id,mentor:null},'Mentoria encerrada.');}));
    acoes.push(act('Linha do tempo',async()=>{
      const h=await rpc('trilha_historico',{campus,pessoa:p.pessoa_id,contato:p.pessoa_id?null:p.contato_id});
      if(!isCurrent())return;
      const item=box.querySelector('[data-pessoa="'+(p.pessoa_id||p.contato_id)+'"]');
      item?.querySelector('.gn-trilha-linha')?.remove();
      item?.append(el('div',{class:'gn-trilha-linha'},h.length?h.map(e=>el('p',{class:'muted',text:textoLinha(e)})):[el('p',{class:'muted',text:'Nenhum registro.'})]));
    }));
    acoes.push(act('Extrato WhatsApp',()=>{
      const item=box.querySelector('[data-pessoa="'+(p.pessoa_id||p.contato_id)+'"]');
      item?.querySelector('.gn-trilha-extrato')?.remove();
      item?.append(painelExtrato(el,button,notify,extratoTrilha(p,local),p.telefone));
    }));
    const item=line(p.nome,detalhes,acoes);
    item.dataset.pessoa=p.pessoa_id||p.contato_id;
    box.append(item);
  }
  body.append(box);

  function anexar(p,f){
    const item=box.querySelector('[data-pessoa="'+(p.pessoa_id||p.contato_id)+'"]');
    item?.querySelector('form')?.remove();
    item?.append(f);
  }
  function abrirAgenda(p,g){
    const pastores=ctx.lider?(ctx.pastores||[]):(ctx.pastores||[]).filter(x=>x.pessoa_id===ctx.pessoa);
    anexar(p,form([
      sel('Pastor','pastor_id',[['','Selecione'],...pastores.map(x=>[x.pessoa_id,x.nome])],g.pastor_id||(ctx.lider?'':ctx.pessoa)),
      field('Início','inicio','datetime-local','',{required:''}),
      field('Fim','fim','datetime-local','',{required:''}),
      field('Local','local','text','',{maxlength:160})],'Salvar agendamento',v=>{
      if(!v.pastor_id)throw Error('Selecione o pastor.');
      return mutate('gabinete_agendar',{atendimento:g.id,versao:g.versao,dados:{pastor_id:v.pastor_id,inicio:v.inicio,fim:v.fim,local:v.local}},'Gabinete agendado na Agenda.');
    }));
  }
  function abrirRealizar(p,g){
    anexar(p,form([el('p',{class:'muted',text:'O Termo do Genesiano deve estar assinado. O parecer é opcional e só você poderá lê-lo.'}),
      textarea('Parecer confidencial (opcional)','parecer',{maxlength:'5000',rows:'3'})],'Confirmar realização',v=>
      mutate('gabinete_realizar',{atendimento:g.id,versao:g.versao,parecer:(v.parecer||'').trim()||null},'Gabinete registrado.')));
  }
  function abrirMentor(p){
    const opcoes=(painel.mentores||[]).filter(m=>m.pessoa_id!==p.pessoa_id&&m.pessoa_id!==p.mentor?.pessoa_id);
    anexar(p,form([el('p',{class:'muted',text:'O mentor acompanha o participante. A designação não concede acesso ao painel nem a dados pastorais.'}),
      sel('Mentor (Genesiano do campus)','mentor',[['','Selecione'],...opcoes.map(m=>[m.pessoa_id,m.nome])])],'Salvar mentor',v=>{
      if(!v.mentor)throw Error('Selecione o mentor.');
      return mutate('trilha_mentor_definir',{pessoa:p.pessoa_id,contato:p.pessoa_id?null:p.contato_id,mentor:v.mentor},'Mentor designado.');
    }));
  }
  function abrirExcecao(p){
    anexar(p,form([el('p',{class:'muted',text:'Exige verificação em duas etapas recente. A autorização não marca o requisito como cumprido. O Termo do Genesiano nunca é dispensado.'}),
      sel('Tipo','tipo',[['trilha','Antecipar etapas da Trilha'],['gabinete','Dispensar o Gabinete (aviso permanente)']]),
      textarea('Justificativa','justificativa',{required:'',minlength:'10',maxlength:'1000',rows:'3'})],'Conceder autorização',v=>
      mutate('trilha_excecao_conceder',{pessoa:p.pessoa_id,tipo:v.tipo,justificativa:v.justificativa},'Autorização registrada.')));
  }
};

// Visão própria: acrescenta "Minha Trilha" à página Meus cursos.
window.genesisMinhaTrilha=async function({target,ui,service,isCurrent}) {
  const {el,button,panel}=ui;
  const {rpc,notify,op,reload}=service;
  const t=await rpc('trilha_minha').catch(()=>null);
  if(!isCurrent()||!t||!t.fase)return;
  const g=t.gabinete;
  const itens=[el('p',{},[el('strong',{text:fases[t.fase]||t.fase})]),
    el('p',{class:'muted',text:'Aulas concluídas: '+((t.aulas||[]).join(', ')||'nenhuma')+' de 3'}),
    el('p',{class:'muted',text:t.termo?'Termo do Genesiano assinado.':'Termo do Genesiano pendente: ele é assinado ao final das três aulas, antes do Gabinete.'}),
    g?el('p',{class:'muted',text:'Gabinete Pastoral: '+(g.situacao==='agendado'?'agendado com '+g.pastor+' em '+localTime(g.inicio):g.situacao==='realizado'?'realizado':'aguardando agendamento')}):null,
    t.mentor?el('p',{class:'muted',text:'Mentor: '+t.mentor.nome}):null,
    t.concluida_em?el('p',{class:'muted',text:'Conclusão integral registrada em '+dataHora(t.concluida_em)}):null,
    (t.historico||[]).length?el('details',{},[el('summary',{text:'Linha do tempo'}),...t.historico.map(e=>el('p',{class:'muted',text:textoLinha(e)}))]):null];
  if(!t.termo&&!t.termo_publicado&&(t.aulas||[]).length===3)itens.push(el('p',{class:'muted',text:'O texto oficial do Termo ainda não foi publicado. Procure a liderança da Trilha.'}));
  if(t.pode_assinar&&t.termo_texto){
    const texto=el('pre',{class:'gn-extract',text:t.termo_texto.conteudo});
    itens.push(el('h3',{text:'Termo do Genesiano · versão '+t.termo_texto.versao}),texto,button('Li e aceito o Termo do Genesiano',async()=>{
      if(!confirm('Confirmar a assinatura eletrônica do Termo do Genesiano?'))return;
      try{await rpc('trilha_termo_assinar',{op:op(),termo:t.termo_texto.id});if(!isCurrent())return;await reload();notify('Termo assinado.');}
      catch(error){if(isCurrent())notify(error.message);}
    },false));
  }
  target.querySelector('.gn-connect-body')?.prepend(panel('Minha Trilha',itens.filter(Boolean)));
};
})();