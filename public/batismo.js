'use strict';
// A15-18/19/20/21 · Escola do Batismo (DIR-BATISMO-FECHAMENTO: ficha aprovada, duas aprovações, seleção manual). Autorização integral no servidor (batismo_contexto, batismo_painel e RPCs batismo_*);
// a tela só reflete o que o servidor devolve. O texto da avaliação de menor só é lido pela liderança, por batismo_menor_detalhe.
(()=>{
const fases={nao_batizado:'Informado não batizado',interessado:'Interessado',preparacao:'Em preparação',apto:'Aulas concluídas · aguardando aprovações',
  liberado:'Liberado para batismo',agendado:'Celebração agendada',batizado:'Batizado'};
const ordemFases=['liberado','apto','agendado','preparacao','interessado','nao_batizado','batizado'];
const tons={liberado:'orange',agendado:'blue',batizado:'green'};
const papeis={secretaria:'Secretaria',pastor:'pastor do campus',lider:'líder da Escola do Batismo'};
const origens={proprio:'própria',secretaria:'Secretaria',lideranca:'liderança'};
const dataHora=v=>v?new Date(v).toLocaleString('pt-BR-u-ca-gregory-nu-latn',{dateStyle:'short',timeStyle:'short'}):'';
const aprovacoesTexto=l=>(l||[]).map(a=>(a.nome||'—')+' ('+(papeis[a.papel]||a.papel)+') em '+dataHora(a.em)).join(' · ');
const situacoes={batizado:'Batizado na Gênesis',batizado_anterior:'Batismo anterior registrado',nao_batizado:'Não batizado',nao_informado:'Não informado'};
const eventos={interessado:'Candidatura registrada',curriculo:'Versão do currículo alterada',celebracao:'Celebração alterada',encerrar:'Candidatura encerrada',
  batizado:'Batismo confirmado',menor_avaliado:'Avaliação de menor registrada',menor_autorizado:'Autorização do responsável',
  menor_autorizacao_revogada:'Autorização revogada',transportado:'Registro levado ao Cadastro Único',aprovacao:'Aprovação registrada',liberado:'Liberado para batismo'};
const localTime=v=>{if(!v)return 'Data a definir';const [d,t]=String(v).split('T');const [y,m,dd]=d.split('-');return dd+'/'+m+'/'+y+(t?' '+t.slice(0,5):'');};
const textarea=(label,name,attrs={})=>{const t=document.createElement('textarea');t.name=name;Object.entries(attrs).forEach(([k,v])=>t.setAttribute(k,v));
  const l=document.createElement('label');l.className='gn-field';const s=document.createElement('span');s.textContent=label;l.append(s,t);return l;};
const progressoTexto=p=>!p||!p.curriculo?'Currículo não definido':p.concluidas+' de '+p.exigidas+' aulas obrigatórias (versão '+p.curriculo_versao+')';

window.genesisBatismo=async function({target,campus,local,ui,service,isCurrent,state}) {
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
  const ctx=await rpc('batismo_contexto',{campus});
  if(!isCurrent())return;
  const body=el('div',{class:'gn-connect-body'});
  target.replaceChildren(el('div',{class:'gn-connect-title'},[el('h1',{text:'Escola do Batismo'}),el('p',{class:'muted',text:local})]),body);
  if(!ctx||!ctx.papel){body.append(panel('Escola do Batismo',[el('p',{class:'muted',text:'Sem liderança da Escola do Batismo, aprovação ou administração neste campus.'})]));return;}
  const cursos=ctx.cursos||[];
  const celebracoes=ctx.celebracoes||[];
  const tabs=[['painel','Acompanhamento','pessoas'],...(ctx.lider?[['turmas','Turmas','agenda'],['celebracoes','Celebrações','agenda'],['curriculo','Currículo','agenda']]:[])];
  const active=tabs.some(([id])=>id===state.tab)?state.tab:'painel';
  body.before(moduleTabs('Áreas da Escola do Batismo',active,tabs,id=>{state.tab=id;reload();}));
  const cursoSel=()=>sel('Curso','curso_id',cursos.length===1?[[cursos[0].curso_id,cursos[0].titulo]]:[['','Selecione'],...cursos.map(c=>[c.curso_id,c.titulo])],cursos.length===1?cursos[0].curso_id:'');

  if(active==='curriculo'){
    for(const curso of cursos){
      const atual=(curso.curriculos||[])[0];
      const box=panel(curso.titulo,[el('p',{class:'muted',text:atual?'Versão vigente: '+atual.versao+' · '+atual.aulas+' aulas obrigatórias. Candidaturas já registradas mantêm a própria versão.':
        'Defina o currículo a partir de uma turma: todas as aulas ativas da turma passam a ser obrigatórias.'})]);
      const turmas=(curso.turmas||[]).filter(t=>t.aulas.length);
      box.append(turmas.length?form([sel('Turma de referência','edicao',[['','Selecione'],...turmas.map(t=>[t.edicao_id,t.identificacao+' · '+t.aulas.length+' aulas'])])],
        atual?'Criar nova versão':'Definir currículo',({edicao})=>{
          if(!edicao)throw Error('Selecione a turma de referência.');
          if(!confirm(atual?'Criar a versão '+(atual.versao+1)+' do currículo? Quem já tem candidatura mantém a versão atual.':'Definir o currículo a partir desta turma?'))return;
          return mutate('batismo_curriculo_definir',{curso:curso.curso_id,edicao},'Currículo registrado.');
        }):el('p',{class:'muted',text:'Nenhuma turma deste campus com aulas. Crie a turma em Cursos.'}));
      if(atual){
        const nomes=new Map();
        for(const t of curso.turmas||[])for(const a of t.aulas)if(!nomes.has(a.chave))nomes.set(a.chave,a.titulo);
        const exigidas=(atual.chaves||[]);
        box.append(el('h3',{text:'Equivalências da versão '+atual.versao}),
          el('p',{class:'muted',text:'Use para turmas montadas do zero: a aula escolhida passa a contar como a aula obrigatória indicada.'}));
        for(const t of curso.turmas||[]){
          const fora=t.aulas.filter(a=>!exigidas.includes(a.chave));
          if(!fora.length)continue;
          box.append(el('h3',{text:t.identificacao}));
          for(const a of fora)box.append(line(a.ordem+'. '+a.titulo,'Fora do currículo',[form([sel('Conta como','exigida',[['','Selecione'],...exigidas.map((c,i)=>[c,(i+1)+'. '+(nomes.get(c)||'Aula obrigatória')])])],
            'Registrar equivalência',({exigida})=>{
              if(!exigida)throw Error('Selecione a aula obrigatória.');
              return mutate('batismo_equivalencia_definir',{curriculo:atual.curriculo_id,chave_exigida:exigida,aula:a.aula_id},'Equivalência registrada.');
            })]));
        }
      }
      body.append(box);
    }
    if(!cursos.length)body.append(panel('Currículo',[el('p',{class:'muted',text:'Nenhum curso ativo no ministério Batismo. Crie o curso em Cursos.'})]));
    return;
  }

  // DIR-BATISMO-DIVULGACAO-FINAL: divulgação única por turma (avisos internos); remarcação e cancelamento avisam os inscritos automaticamente.
  if(active==='turmas'){
    const tiposAviso={divulgacao:'Divulgação',remarcacao:'Aviso de remarcação',cancelamento:'Aviso de cancelamento'};
    const lista=panel('Divulgação das turmas',[el('p',{class:'muted',text:'Criar a turma não divulga. A divulgação avisa Genesianos com ficha aprovada e não batizados (menores somente pelo responsável legal) e os pastores do campus, sem inscrição automática e sem envio externo. Remarcação ou cancelamento gera novo aviso aos inscritos.'})]);
    let total=0;
    for(const curso of cursos)for(const t of curso.turmas||[]){
      total++;
      const d=t.divulgacao||{};const avisos=t.avisos||[];const divulgada=avisos.find(a=>a.tipo==='divulgacao');
      const falta=d.faltando||[];
      const encerrada=t.situacao==='cancelada'||t.situacao==='concluida';
      const item=line(t.identificacao+' · '+curso.titulo,[d.texto||'',
        divulgada?'Divulgada em '+dataHora(divulgada.em)+' · '+divulgada.destinatarios+' destinatário(s)'+(divulgada.sem_canal?' · '+divulgada.sem_canal+' sem canal interno':''):
          encerrada?'Turma encerrada.':falta.length?'Para divulgar, complete: '+falta.join(', ')+'.':'Ainda não divulgada.',
        ...avisos.filter(a=>a.tipo!=='divulgacao').map(a=>(tiposAviso[a.tipo]||a.tipo)+' em '+dataHora(a.em)+' · '+a.destinatarios+' destinatário(s)'+(a.sem_canal?' · '+a.sem_canal+' sem canal interno':''))],
        !divulgada&&!encerrada&&!falta.length?[act('Divulgar turma',async()=>{
          if(!confirm('Divulgar esta turma?\n\n'+d.texto+'\n\nA divulgação é única; alterações posteriores geram aviso próprio.'))return;
          await mutate('batismo_turma_divulgar',{edicao:t.edicao_id},'Turma divulgada por aviso interno.');
        },false)]:[]);
      item.classList.add('gn-batismo-turma');
      lista.append(item);
    }
    if(!total)lista.append(el('p',{class:'muted',text:'Nenhuma turma do Batismo neste campus. Crie a turma em Cursos.'}));
    body.append(lista);
    return;
  }

  if(active==='celebracoes'){
    const pastores=ctx.pastores||[];
    const formCelebracao=(c)=>{
      const marcados=new Set((c?.pastores||[]).map(p=>p.pessoa_id));
      const caixas=el('fieldset',{class:'gn-field'},[el('legend',{text:'Pastores da celebração'}),...pastores.map(p=>{
        const i=el('input',{type:'checkbox',name:'pastor',value:p.pessoa_id});i.checked=marcados.has(p.pessoa_id);
        return el('label',{},[i,document.createTextNode(' '+p.nome)]);})]);
      let f=null;
      f=form([field('Início','inicio','datetime-local',c?String(c.inicio).slice(0,16):'',{required:''}),
        field('Fim','fim','datetime-local',c?String(c.fim).slice(0,16):'',{required:''}),
        field('Local','local','text',c?.local||'',{maxlength:160}),caixas],c?'Salvar alteração':'Agendar celebração',v=>{
        const escolhidos=[...f.querySelectorAll('input[name=pastor]:checked')].map(i=>i.value);
        if(!escolhidos.length)throw Error('Escolha ao menos um pastor da Equipe Pastoral.');
        return mutate('batismo_celebracao_salvar',{dados:{celebracao_id:c?.celebracao_id||null,versao:c?.versao||null,inicio:v.inicio,fim:v.fim,local:v.local,pastores:escolhidos}},
          c?'Celebração atualizada na Agenda.':'Celebração agendada na Agenda.');
      });
      return f;
    };
    const nova=panel('Nova celebração',pastores.length?[el('p',{class:'muted',text:'A celebração entra na Agenda do campus (tipo Celebração) e no calendário dos pastores escolhidos.'}),formCelebracao(null)]:
      [el('p',{class:'muted',text:'Nenhum pastor na Equipe Pastoral deste campus.'})]);
    const lista=panel('Celebrações',celebracoes.length?[]:[el('p',{class:'muted',text:'Nenhuma celebração agendada.'})]);
    for(const c of celebracoes){
      const item=line(localTime(c.inicio)+(c.local?' · '+c.local:''),[c.situacao==='cancelada'?'Cancelada':'Agendada',
        'Pastores: '+((c.pastores||[]).map(p=>p.nome).join(', ')||'—'),'Candidatos: '+c.candidatos],
        c.situacao==='agendada'?[act('Alterar',()=>{item.querySelector('form')?.remove();item.append(formCelebracao(c));}),
          act('Cancelar',async()=>{const motivo=prompt('Motivo do cancelamento');if(motivo===null)return;
            await mutate('batismo_celebracao_cancelar',{celebracao:c.celebracao_id,versao:c.versao,motivo},'Celebração cancelada. Candidatos voltam a aguardar data.');})]:[]);
      lista.append(item);
    }
    body.append(nova,lista);
    return;
  }

  const painel=await rpc('batismo_painel',{campus});
  if(!isCurrent())return;
  const pessoas=painel.pessoas||[];
  const resumo=painel.resumo||{};
  body.append(metrics(ordemFases.map(f=>[fases[f],resumo[f]||0,tons[f]])));
  if(ctx.lider||ctx.secretaria){
    const novo=panel('Registrar',ctx.secretaria?[el('p',{class:'muted',text:'Inscrição só para pessoa com ficha aprovada pela Secretaria neste campus. O próprio Genesiano também pode se inscrever pela turma.'})]:[]);
    if(ctx.secretaria)novo.append(act('Nova candidatura',async()=>{
      const people=await getPeople(campus);
      if(!isCurrent())return;
      novo.querySelector('form')?.remove();
      novo.append(form([sel('Pessoa com ficha aprovada','pessoa_id',[['','Selecione'],...people.map(p=>[p.pessoa_id,p.nome])]),cursoSel()],'Registrar candidatura',v=>{
        if(!v.pessoa_id)throw Error('Selecione a pessoa.');
        if(!v.curso_id)throw Error('Selecione o curso.');
        return mutate('batismo_candidato_definir',{dados:{pessoa_id:v.pessoa_id,curso_id:v.curso_id}},'Candidatura registrada.');
      }));
    },false));
    if(ctx.lider)novo.append(act('Informar situação de batismo',async()=>{
      const people=await getPeople(campus);
      if(!isCurrent())return;
      novo.querySelector('form')?.remove();
      novo.append(form([sel('Pessoa','pessoa_id',[['','Selecione'],...people.map(p=>[p.pessoa_id,p.nome])]),
        sel('Situação','situacao',[['nao_batizado','Não batizado'],['batizado_anterior','Batizado em outra igreja evangélica']]),
        field('Igreja do batismo anterior','igreja','text','',{maxlength:160}),field('Data do batismo anterior','data','date'),
        sel('Forma','forma',[['','—'],['imersao','Imersão'],['aspersao','Aspersão']])],'Registrar situação',v=>{
        if(!v.pessoa_id)throw Error('Selecione a pessoa.');
        return mutate('batismo_situacao_informar',{dados:v},'Situação registrada.');
      }));
    }));
    body.append(novo);
  }
  if(painel.completo===false)body.append(el('p',{class:'muted',text:'Recorte de aprovação: aparecem só candidaturas com todas as aulas obrigatórias concluídas.'}));
  const filtro=state.fase&&fases[state.fase]?state.fase:'';
  body.append(el('div',{class:'gn-connect-line'},[sel('Fase','fase',[['','Todas'],...ordemFases.map(f=>[f,fases[f]])],filtro)]));
  body.lastChild.querySelector('select').addEventListener('change',e=>{state.fase=e.target.value;reload();});
  const lista=pessoas.filter(p=>!filtro||p.fase===filtro).sort((a,b)=>ordemFases.indexOf(a.fase)-ordemFases.indexOf(b.fase)||String(a.nome).localeCompare(b.nome,'pt-BR'));
  const box=panel('Acompanhamento da Escola do Batismo',lista.length?[]:[el('p',{class:'muted',text:'Nenhuma pessoa nesta fase.'})]);
  const agendadas=celebracoes.filter(c=>c.situacao==='agendada');
  for(const p of lista){
    const id=p.candidato_id||p.pessoa_id||p.contato_id;
    const cel=p.celebracao&&celebracoes.find(c=>c.celebracao_id===p.celebracao.id);
    const detalhes=[fases[p.fase]+' · '+(situacoes[p.situacao_batismo]||p.situacao_batismo),
      p.candidato_id?progressoTexto(p.progresso):null,
      p.candidato_id&&(p.aprovacoes||[]).length?'Aprovações: '+aprovacoesTexto(p.aprovacoes):p.candidato_id&&p.progresso?.completo&&p.fase!=='batizado'?'Aguarda duas aprovações de pessoas distintas (Secretaria, pastor do campus ou líder).':null,
      p.liberado?'Liberado para batismo em '+dataHora(p.liberado_em):null,
      (p.cadastro?'':'Contato do Connect sem cadastro')+(p.telefone?(p.cadastro?'':' · ')+p.telefone:''),
      p.menor?'Menor de idade · avaliação: '+(p.menor_apto===true?'favorável':p.menor_apto===false?'não favorável':'pendente')+' · responsável: '+(p.menor_autorizado?'autorizou':'autorização pendente'):null,
      p.candidato_id&&p.nascimento_registrado===false?'Data de nascimento não registrada: a confirmação fica bloqueada.':null,
      p.celebracao?'Celebração: '+localTime(p.celebracao.inicio)+(p.celebracao.local?' · '+p.celebracao.local:''):null,
      p.realizado_em?'Batizado em '+localTime(p.realizado_em)+(p.pastor?' por '+p.pastor:''):null];
    const acoes=[];
    if(ctx.secretaria&&!p.candidato_id&&p.pessoa_id&&p.ficha_aprovada)acoes.push(act('Inscrever',()=>anexar(id,form([cursoSel()],'Registrar candidatura',v=>{
      if(!v.curso_id)throw Error('Selecione o curso.');
      return mutate('batismo_candidato_definir',{dados:{pessoa_id:p.pessoa_id,curso_id:v.curso_id}},'Candidatura registrada.');}))));
    const ativo=p.candidato_id&&p.fase!=='batizado';
    const jaAprovei=(p.aprovacoes||[]).some(a=>a.pessoa_id===ctx.pessoa);
    if(ativo&&p.progresso?.completo&&!p.liberado&&!jaAprovei)for(const papel of ctx.aprovacao||[])acoes.push(act('Aprovar como '+(papeis[papel]||papel),async()=>{
      if(!confirm('Registrar sua aprovação de '+p.nome+' como '+(papeis[papel]||papel)+'? A liberação exige duas pessoas distintas; aprovar não realiza o batismo.'))return;
      await mutate('batismo_aprovar',{candidato:p.candidato_id,versao:p.versao,papel},'Aprovação registrada.');},false));
    if(ctx.lider&&ativo){
      if(p.liberado||p.celebracao)acoes.push(act('Celebração',()=>anexar(id,form([sel('Celebração','celebracao_id',[['','Sem celebração'],...agendadas.map(c=>[c.celebracao_id,localTime(c.inicio)+(c.local?' · '+c.local:'')])],p.celebracao?.id||'')],
        'Salvar',v=>mutate('batismo_candidato_atualizar',{candidato:p.candidato_id,versao:p.versao,acao:'celebracao',dados:{celebracao_id:v.celebracao_id||null}},'Celebração atualizada.')))));
      const curso=cursos.find(c=>c.curso_id===p.curso_id);
      if((curso?.curriculos||[]).length>1)acoes.push(act('Versão do currículo',()=>anexar(id,form([sel('Versão','curriculo_id',curso.curriculos.map(q=>[q.curriculo_id,'Versão '+q.versao+' · '+q.aulas+' aulas']))],
        'Aplicar versão',v=>{if(!confirm('Alterar a versão do currículo desta candidatura? A mudança fica no histórico.'))return;
          return mutate('batismo_candidato_atualizar',{candidato:p.candidato_id,versao:p.versao,acao:'curriculo',dados:{curriculo_id:v.curriculo_id}},'Versão do currículo alterada.');}))));
      if(p.liberado&&cel&&new Date(String(cel.inicio))<=new Date())acoes.push(act('Confirmar batismo',()=>anexar(id,form([
        el('p',{class:'muted',text:'Confirmação individual. O servidor exige todas as aulas obrigatórias, as duas aprovações e, para menor, avaliação favorável e autorização do responsável legal.'}),
        sel('Pastor que realizou','pastor',[['','Selecione'],...(cel.pastores||[]).map(x=>[x.pessoa_id,x.nome])])],'Confirmar batismo',v=>{
          if(!v.pastor)throw Error('Selecione o pastor.');
          if(!confirm('Confirmar o batismo de '+p.nome+'?'))return;
          return mutate('batismo_confirmar',{candidato:p.candidato_id,versao:p.versao,pastor:v.pastor},'Batismo confirmado.');})),false));
      if(p.menor)acoes.push(act('Avaliação de menor',async()=>{
        const d=await rpc('batismo_menor_detalhe',{campus,candidato:p.candidato_id});
        if(!isCurrent())return;
        anexar(id,form([el('p',{class:'muted',text:'Registro restrito à liderança da Escola do Batismo.'+(d&&d.avaliado_em?' Última avaliação: '+new Date(d.avaliado_em).toLocaleString('pt-BR-u-ca-gregory-nu-latn')+'.':'')}),
          sel('Resultado','apto',[['true','Favorável'],['false','Não favorável']],d&&d.apto===false?'false':'true'),
          textarea('Compreensão e maturidade','avaliacao',{required:'',minlength:'3',maxlength:'3000',rows:'3'})],'Registrar avaliação',v=>
          mutate('batismo_menor_avaliar',{candidato:p.candidato_id,apto:v.apto==='true',avaliacao:v.avaliacao},'Avaliação registrada.')));
        const t=box.querySelector('[data-batismo="'+id+'"] textarea');if(t&&d&&d.avaliacao)t.value=d.avaliacao;
      }));
      acoes.push(act('Encerrar',async()=>{const motivo=prompt('Motivo do encerramento');if(motivo===null)return;
        await mutate('batismo_candidato_atualizar',{candidato:p.candidato_id,versao:p.versao,acao:'encerrar',dados:{motivo}},'Candidatura encerrada.');}));
    }
    if(ctx.lider&&p.candidato_id)acoes.push(act('Histórico',async()=>{
      const h=await rpc('batismo_historico',{campus,candidato:p.candidato_id});
      if(!isCurrent())return;
      const item=box.querySelector('[data-batismo="'+id+'"]');
      item?.querySelector('.gn-trilha-hist')?.remove();
      item?.append(el('div',{class:'gn-trilha-hist'},h.map(e=>el('p',{class:'muted',text:new Date(e.registrado_em).toLocaleString('pt-BR-u-ca-gregory-nu-latn')+' · '+(eventos[e.evento]||e.evento)+
        (e.papel?' · '+(papeis[e.papel]||e.papel):'')+(e.origem?' · inscrição '+(origens[e.origem]||e.origem):'')+
        (e.pastor?' · '+e.pastor:'')+(e.data?' · '+localTime(e.data):'')+(e.autor?' · por '+e.autor:'')}))));
    }));
    const item=line(p.nome||'Sem nome',detalhes,acoes);
    item.dataset.batismo=id;
    box.append(item);
  }
  body.append(box);
  function anexar(id,f){
    const item=box.querySelector('[data-batismo="'+id+'"]');
    item?.querySelector('form')?.remove();
    item?.append(f);
  }
};

// Visão própria e autorizações do responsável legal, acrescentadas à página Meus cursos.
window.genesisMeuBatismo=async function({target,ui,service,isCurrent}) {
  const {el,button,panel}=ui;
  const {rpc,notify,op,reload}=service;
  const [m,aut,avisos]=await Promise.all([rpc('batismo_minha').catch(()=>null),rpc('batismo_minhas_autorizacoes').catch(()=>[]),rpc('batismo_avisos_meus').catch(()=>[])]);
  if(!isCurrent())return;
  const corpo=target.querySelector('.gn-connect-body')||target;
  if(Array.isArray(avisos)&&avisos.length){
    corpo.prepend(panel('Avisos da Escola do Batismo',avisos.map(a=>el('div',{class:'gn-connect-line gn-batismo-aviso'},[
      el('div',{class:'gn-connect-grow'},[el('strong',{text:a.titulo}),el('p',{class:'muted',text:a.texto||''}),
        el('p',{class:'muted',text:new Date(a.criado_em).toLocaleString('pt-BR-u-ca-gregory-nu-latn',{dateStyle:'short',timeStyle:'short'})+(a.lido?' · lido':'')})]),
      a.lido?null:button('Marcar como lido',async()=>{try{await rpc('alerta_marcar_lido',{alerta:a.id});if(!isCurrent())return;await reload();}catch(error){if(isCurrent())notify(error.message);}})].filter(Boolean)))));
  }
  if(Array.isArray(aut)&&aut.length){
    corpo.prepend(panel('Autorizações de batismo',aut.map(a=>el('div',{class:'gn-connect-line'},[
      el('div',{class:'gn-connect-grow'},[el('strong',{text:a.nome}),el('p',{class:'muted',text:a.campus+(a.celebracao?' · celebração em '+localTime(a.celebracao):' · celebração a definir')}),
        el('p',{class:'muted',text:a.autorizado?'Você autorizou o batismo.':'Aguarda a sua autorização como responsável legal.'})]),
      button(a.autorizado?'Revogar autorização':'Autorizar batismo',async()=>{
        if(!confirm(a.autorizado?'Revogar a autorização do batismo de '+a.nome+'?':'Autorizar eletronicamente o batismo de '+a.nome+'?'))return;
        try{await rpc('batismo_menor_autorizar',{op:op(),candidato:a.candidato_id,autorizar:!a.autorizado});if(!isCurrent())return;await reload();notify(a.autorizado?'Autorização revogada.':'Autorização registrada.');}
        catch(error){if(isCurrent())notify(error.message);}
      },!a.autorizado)]))));
  }
  if(m&&(m.fase||m.situacao==='batizado'||m.situacao==='batizado_anterior')){
    corpo.prepend(panel('Meu batismo',[el('p',{},[el('strong',{text:m.fase?fases[m.fase]||m.fase:situacoes[m.situacao]})]),
      m.fase&&m.fase!=='batizado'?el('p',{class:'muted',text:progressoTexto(m.progresso)}):null,
      (m.aprovacoes||[]).length&&m.fase!=='batizado'?el('p',{class:'muted',text:'Aprovações: '+aprovacoesTexto(m.aprovacoes)}):null,
      m.liberado&&m.fase!=='batizado'?el('p',{class:'muted',text:'Liberado para batismo em '+dataHora(m.liberado_em)+'. A data da celebração é definida pela liderança.'}):null,
      m.celebracao&&m.fase!=='batizado'?el('p',{class:'muted',text:'Celebração: '+localTime(m.celebracao.inicio)+(m.celebracao.local?' · '+m.celebracao.local:'')}):null,
      m.realizado_em?el('p',{class:'muted',text:'Batizado em '+localTime(m.realizado_em)+(m.pastor?' por '+m.pastor:'')}):null].filter(Boolean)));
  }
};
})();
