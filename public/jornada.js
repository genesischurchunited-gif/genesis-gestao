'use strict';

// A15-21 · Minha jornada: histórico individual somente da própria pessoa (jornada_minha).
// Não exibe Sala Pastoral, dispensa de Gabinete nem dados de terceiros; o servidor já omite esses dados.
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

window.genesisMinhaJornada=async function({target,ui,service,isCurrent}) {
  const {el,panel}=ui;
  const data=await service.rpc('jornada_minha');
  if(!isCurrent())return;
  const ramos=data?.ramos||[];
  const header=el('div',{class:'gn-connect-title'},[el('h1',{text:'Minha jornada'}),
    el('p',{class:'muted',text:'Caminhos em paralelo. Um caminho não precisa esperar o outro.'})]);
  if(!ramos.length){
    target.replaceChildren(header,panel('Jornada indisponível',[
      el('p',{text:'Seu cadastro ainda não está vinculado a uma pessoa. Procure a secretaria do seu campus.'})]));
    return;
  }
  const card=ramo=>panel(ramo.nome,[el('ol',{class:'gn-jornada-etapas'},(ramo.etapas||[]).map(etapa=>
    el('li',{class:'gn-jornada-etapa','data-situacao':etapa.situacao},[
      el('span',{class:'gn-jornada-marca','aria-hidden':'true'}),
      el('span',{class:'gn-jornada-texto'},[el('strong',{text:etapa.etapa}),
        etapa.detalhe?el('small',{text:etapa.detalhe}):null]),
      el('span',{class:'gn-status',text:JORNADA_SITUACOES[etapa.situacao]||etapa.situacao})
    ])))]);
  target.replaceChildren(header,el('div',{class:'gn-jornada-ramos'},ramos.map(card)),
    el('p',{class:'muted',text:'Situação calculada a partir dos registros do Connect, Café, Trilha, Escola do Batismo e GC.'}));
};
