'use strict';

// A15-21 · Minha jornada: histórico individual somente da própria pessoa (jornada_minha).
// Não exibe Sala Pastoral, dispensa de Gabinete nem dados de terceiros; o servidor já omite esses dados.
// DIR-MINHA-JORNADA-PACOTE-V04-20261207: caminhada em zigue-zague (V04) e seção Minha Formação.
// Somente leitura dos contratos existentes (jornada_minha, trilha_minha via trilha.js, cursos_meus);
// as ações continuam nos fluxos já autorizados (Termo em trilha.js, inscrições em Meus cursos).
const JORNADA_SITUACOES={
  realizada:'Realizada',
  em_andamento:'Em andamento',
  pendente:'Pendente',
  nao_iniciada:'Não iniciada',
  facultativa:'Facultativa · não é obrigatória',
  nao_aplicavel:'Não se aplica',
  dispensada:'Dispensada'
};
window.genesisJornadaSituacoes=JORNADA_SITUACOES;

(function(){
const SVGNS='http://www.w3.org/2000/svg';
const PASSO=120, LARGURA=340, X_DIR=245, X_ESQ=95;
let abaAtual='caminhada';

// Percurso V04 (viewBox 0 0 340 480 com quatro etapas); altura adaptada ao número real de etapas.
function percurso(n){
  const svg=document.createElementNS(SVGNS,'svg');
  svg.setAttribute('viewBox','0 0 '+LARGURA+' '+(n*PASSO));
  svg.setAttribute('preserveAspectRatio','none');
  svg.setAttribute('aria-hidden','true');
  const x=i=>i%2===0?X_DIR:X_ESQ, y=i=>PASSO/2+i*PASSO;
  let d='M'+x(0)+' '+y(0);
  for(let i=1;i<n;i++)d+=i===1?' C'+x(0)+' '+(y(0)+PASSO/2)+' '+x(1)+' '+(y(1)-PASSO/2)+' '+x(1)+' '+y(1)
    :' S'+x(i)+' '+(y(i)-PASSO/2)+' '+x(i)+' '+y(i);
  const path=document.createElementNS(SVGNS,'path');
  [['d',d],['fill','none'],['stroke','#e98236'],['stroke-width','4'],['stroke-linecap','round'],['vector-effect','non-scaling-stroke']]
    .forEach(([k,v])=>path.setAttribute(k,v));
  svg.append(path);
  return svg;
}

const acha=(ramo,trecho)=>(ramo?.etapas||[]).find(e=>String(e.etapa||'').toLowerCase().includes(trecho));

// Batismo: usa somente o que o servidor devolve; reconhecimento só quando a etapa vier realizada.
function situacaoBatismo(etapas){
  if(!etapas.length)return null;
  if(etapas.some(e=>e.situacao==='realizada'&&/confirmado|reconhecido/i.test(e.etapa)))return 'realizada';
  if(etapas.some(e=>e.situacao==='realizada'||e.situacao==='em_andamento'))return 'em_andamento';
  return etapas[0].situacao||'nao_iniciada';
}

function montarEtapas(ramos){
  const ramo=nome=>ramos.find(r=>String(r.nome||'').toLowerCase()===nome);
  const trilha=ramo('trilha'), batismo=ramo('escola do batismo');
  const usadas=new Set(), etapas=[];
  const add=(id,titulo,origem,extra={})=>{
    if(!origem)return;
    usadas.add(origem);
    etapas.push({id,titulo,situacao:origem.situacao,detalhe:origem.detalhe||'',...extra});
  };
  add('cadastro','Cadastro Único',acha(trilha,'cadastro'),{texto:'A caminhada começa pelo seu Cadastro Único. Mantenha seus dados atualizados em Meu cadastro.',rota:['Abrir Meu cadastro','meu']});
  const bEtapas=batismo?.etapas||[];
  if(bEtapas.length)etapas.push({id:'batismo',titulo:'Batismo',situacao:situacaoBatismo(bEtapas),subetapas:bEtapas,
    texto:'Caminho paralelo à Trilha: um não precisa esperar o outro. A confirmação depende do registro da igreja; a declaração, sozinha, não conta como reconhecimento.'});
  add('trilha','Trilha Genesiana',acha(trilha,'aulas'),{texto:'Três aulas, em qualquer ordem. A Trilha começa quando a primeira aula é registrada.'});
  add('termo','Termo Genesiano',acha(trilha,'termo'),{texto:'Assinado ao final das três aulas, antes do Gabinete Pastoral, quando o texto oficial estiver publicado.'});
  add('gabinete','Gabinete Pastoral',acha(trilha,'gabinete'),{texto:'Acompanhamento pastoral depois das aulas e do Termo. Aqui aparece só a sua situação.'});
  add('conclusao','Conclusão integral',acha(trilha,'conclus'),{texto:'Registrada quando todas as etapas obrigatórias forem cumpridas.'});
  (trilha?.etapas||[]).filter(e=>!usadas.has(e)).forEach((e,i)=>etapas.push({id:'trilha-extra-'+i,titulo:e.etapa,situacao:e.situacao,detalhe:e.detalhe||''}));
  return etapas;
}

function atual(etapas){
  return etapas.find(e=>e.situacao==='em_andamento')||etapas.find(e=>e.situacao==='pendente'||e.situacao==='nao_iniciada')||null;
}

function caminhada({ui,service,isCurrent,ramos}){
  const {el,button,panel}=ui;
  const etapas=montarEtapas(ramos);
  const agora=atual(etapas);
  const textoSituacao=e=>e.situacao==='dispensada'?'Autorização excepcional · não conta como concluída':JORNADA_SITUACOES[e.situacao]||e.situacao||'Sem registro';
  const detalhes=new Map();
  const abrir=id=>{
    const d=detalhes.get(id);
    if(!d)return;
    d.open=true;
    d.scrollIntoView?.({block:'nearest',behavior:'smooth'});
    d.querySelector('summary')?.focus({preventScroll:true});
  };
  const walk=el('div',{class:'gn-walk',style:'height:'+(etapas.length*PASSO)+'px'},[percurso(etapas.length),
    ...etapas.map((e,i)=>{
      const lado=i%2===0?'direita':'esquerda';
      const rotulo=e.titulo+': '+textoSituacao(e);
      return el('div',{class:'gn-walk-step '+lado+(e===agora?' atual':''),'data-situacao':e.situacao||''},[
        el('button',{type:'button',class:'gn-walk-node','aria-label':rotulo,onclick:()=>abrir(e.id),text:e.situacao==='realizada'?'✓':String(i+1)}),
        el('button',{type:'button',class:'gn-walk-label',onclick:()=>abrir(e.id),'aria-hidden':'true',tabindex:'-1'},[
          el('strong',{text:e.titulo}),el('small',{text:textoSituacao(e)+(e.detalhe?' · '+e.detalhe:'')})])
      ]);
    })]);
  const trilhaBox=el('div',{class:'gn-walk-trilha'},[el('div',{class:'gn-connect-body'})]);
  const lista=etapas.map(e=>{
    const corpo=[el('p',{text:e.texto||''})];
    if(e.subetapas)corpo.push(el('ul',{class:'gn-walk-sub'},e.subetapas.map(s=>el('li',{text:s.etapa+' · '+(JORNADA_SITUACOES[s.situacao]||s.situacao)}))));
    if(e.id==='trilha')corpo.push(trilhaBox);
    if(e.id==='termo'&&e.situacao!=='realizada')corpo.push(button('Ver aulas e Termo na Trilha Genesiana',()=>abrir('trilha')));
    if(e.rota)corpo.push(button(e.rota[0],()=>{location.hash='#'+e.rota[1];}));
    const d=el('details',{class:'gn-panel gn-walk-detail',id:'jornada-'+e.id},[
      el('summary',{},[el('strong',{text:e.titulo}),' · '+textoSituacao(e)]),...corpo.filter(Boolean)]);
    if(e===agora)d.open=true;
    detalhes.set(e.id,d);
    return d;
  });
  const fora=ramos.filter(r=>['acolhimento','café','cafe','gc'].includes(String(r.nome||'').toLowerCase()));
  const nodes=[
    el('div',{class:'gn-walk-agora',role:'status'},[el('strong',{text:'Seu momento atual'}),
      el('p',{text:agora?agora.titulo+' · '+textoSituacao(agora):etapas.length&&etapas.every(e=>e.situacao==='realizada')?'Caminhada concluída':'Sem etapa em andamento'})]),
    panel('Minha caminhada',[el('p',{class:'muted',text:'Toque em uma etapa para ver o detalhe.'}),walk,
      el('p',{class:'muted gn-walk-nota',text:'O percurso é uma representação visual. A ordem e a disponibilidade de cada etapa seguem as regras vigentes; Batismo e Trilha podem andar ao mesmo tempo.'})]),
    ...lista];
  if(fora.length)nodes.push(panel('Acolhimento e comunhão',[
    el('p',{class:'muted',text:'Fora da caminhada pessoal: não são pré-requisito para as etapas acima.'}),
    el('ol',{class:'gn-jornada-etapas'},fora.flatMap(r=>(r.etapas||[]).map(e=>el('li',{class:'gn-jornada-etapa','data-situacao':e.situacao},[
      el('span',{class:'gn-jornada-marca','aria-hidden':'true'}),
      el('span',{class:'gn-jornada-texto'},[el('strong',{text:r.nome+' · '+e.etapa})]),
      el('span',{class:'gn-status',text:JORNADA_SITUACOES[e.situacao]||e.situacao})])))),
    button('Abrir Meu GC',()=>{location.hash='#meugc';})]));
  return {nodes,trilhaBox};
}

function formacao({ui,cursos}){
  const {el,button,panel,metrics}=ui;
  const irCursos=button('Abrir Meus cursos',()=>{location.hash='#meuscursos';});
  if(!cursos)return [panel('Minha Formação',[el('p',{text:'Não foi possível carregar seus cursos agora.'}),irCursos])];
  const inscricoes=cursos.inscricoes||[], atuacoes=cursos.atuacoes||[], disponiveis=cursos.disponiveis||[];
  const concluidos=inscricoes.filter(i=>i.situacao==='concluida');
  const andamento=inscricoes.filter(i=>['planejada','aberta','fechada'].includes(i.situacao));
  const linha=i=>{
    const passadas=(i.aulas||[]).filter(a=>a.iniciada);
    return el('p',{},[el('strong',{text:i.curso+' · '+i.identificacao}),
      el('small',{class:'muted',text:' · presença em '+passadas.filter(a=>a.presente).length+' de '+passadas.length+' aula(s) realizada(s)'})]);
  };
  return [
    panel('Meu desenvolvimento',[metrics([['Cursos concluídos',concluidos.length],['Em andamento',andamento.length],['Atuações',atuacoes.length]])]),
    panel('Meus cursos',[
      el('h3',{text:'Em andamento'}),...(andamento.length?andamento.map(linha):[el('p',{class:'muted',text:'Nenhum curso em andamento.'})]),
      el('h3',{text:'Concluídos'}),...(concluidos.length?concluidos.map(linha):[el('p',{class:'muted',text:'Nenhum curso concluído registrado.'})])]),
    panel('Minhas conquistas',[
      el('p',{class:'muted',text:'Certificados, pontos, medalhas e habilidades desenvolvidas aparecerão aqui quando forem registrados pela Formação. Ainda não há registros desse tipo para exibir.'})]),
    panel('Cursos disponíveis',[
      el('p',{class:'muted',text:disponiveis.length?disponiveis.length+' turma(s) com inscrições abertas para o seu vínculo.':'Nenhuma turma com inscrições abertas para o seu vínculo.'}),
      el('p',{class:'muted',text:'Inscrições e cancelamentos ficam em Meus cursos.'}),irCursos])
  ];
}

window.genesisMinhaJornada=async function({target,ui,service,isCurrent}) {
  const {el,button,panel,moduleTabs}=ui;
  const header=el('header',{class:'gn-page-heading'},[el('p',{class:'gn-breadcrumb',text:'Modo Genesiano / Minha Jornada'}),
    el('h1',{text:'Minha Jornada'}),el('p',{class:'muted',text:'Cada passo importa. Cresça na fé e fortaleça seus vínculos.'})]);
  let data, erro=null;
  const [jornada,cursos]=await Promise.all([
    service.rpc('jornada_minha').then(d=>{data=d;},e=>{erro=e;}),
    service.rpc('cursos_meus').catch(()=>null)]);
  void jornada;
  if(!isCurrent())return;
  if(erro){
    target.replaceChildren(header,panel('Não foi possível carregar sua jornada',[
      el('p',{text:'A consulta falhou. Nenhuma etapa foi alterada. Tente novamente em instantes.'}),
      button('Tentar novamente',()=>service.reload(),false)]));
    return;
  }
  const ramos=data?.ramos||[];
  if(!ramos.length){
    target.replaceChildren(header,panel('Jornada indisponível',[
      el('p',{text:'Seu cadastro ainda não está vinculado a uma pessoa. Procure a secretaria do seu campus.'}),
      el('p',{class:'muted',text:'Use esta mesma conta: a secretaria faz o vínculo, sem criar um novo cadastro.'})]));
    return;
  }
  const corpo=el('div',{class:'gn-walk-corpo'});
  const view=caminhada({ui,service,isCurrent,ramos});
  const mostrar=aba=>{
    abaAtual=aba;
    tabs.replaceWith(tabs=criarAbas());
    corpo.replaceChildren(...(aba==='formacao'?formacao({ui,cursos}):view.nodes));
  };
  const criarAbas=()=>moduleTabs('Seções de Minha Jornada',abaAtual,[['caminhada','Minha caminhada','usuario'],['formacao','Minha Formação','estrutura']],mostrar);
  let tabs=criarAbas();
  target.replaceChildren(header,tabs,corpo);
  mostrar(abaAtual);
  if(!window.genesisMinhaTrilha)await import('/trilha.js?v=0.5.8-rc.14').catch(()=>null);
  if(isCurrent()&&window.genesisMinhaTrilha)await window.genesisMinhaTrilha({target:view.trilhaBox,ui,service,isCurrent}).catch(()=>null);
};
})();
