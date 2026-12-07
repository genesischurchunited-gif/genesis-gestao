'use strict';
// Worship B6 e A16-15 · extrato para WhatsApp (A10 §§7 e 12; A09 §§19–21; W19). Compartilhamento iniciado pela pessoa:
// menu nativo do aparelho, WhatsApp com a mensagem preenchida (wa.me) ou cópia do texto. Sem API paga, sem disparo
// automático e sem número de WhatsApp no cadastro. O texto usa só o que o servidor já entregou à pessoa.
(()=>{
const fmtData=d=>new Intl.DateTimeFormat('pt-BR-u-ca-gregory-nu-latn',{timeZone:'UTC',weekday:'long',day:'2-digit',month:'2-digit',year:'numeric'}).format(new Date(String(d).slice(0,10)+'T12:00:00Z'));
const hora=t=>t?String(t).slice(11,16):'';
const maiusc=s=>String(s||'').toLocaleUpperCase('pt-BR');
const link=rota=>location.origin+'/#'+rota;

// Escala de um ministério num culto: funções agrupadas, só designações publicadas (rascunho fica interno),
// EM ABERTO apenas para as funções marcadas pelo líder (quantitativo de referência não gera vaga falsa).
function textoEscala({ministerio,culto,campus,situacao,abertas}){
  const pub=(ministerio.designacoes||[]).filter(d=>d.publicada&&d.resposta!=='recusada');
  const grupos=new Map();
  for(const d of pub){if(!grupos.has(d.funcao))grupos.set(d.funcao,[]);grupos.get(d.funcao).push(d.nome);}
  for(const f of abertas||[])if(!grupos.has(f))grupos.set(f,[]);
  const linhas=['*GÊNESIS | '+maiusc(ministerio.nome)+'*',campus,'','*ESCALA '+maiusc(situacao)+'*',
    '*'+culto.titulo+'*',fmtData(culto.dia||culto.inicio_local)+' · '+hora(culto.inicio_local)+(culto.fim_local?'–'+hora(culto.fim_local):''),''];
  for(const [funcao,nomes] of grupos){
    for(const n of nomes)linhas.push(funcao+': '+n);
    if((abertas||[]).includes(funcao))linhas.push(funcao+': *EM ABERTO*');
  }
  if(!grupos.size)linhas.push('Nenhuma designação publicada.');
  linhas.push('');
  if((abertas||[]).length)linhas.push('Há funções em aberto. Fale com a liderança do ministério.','');
  linhas.push('Confirme sua participação no Gênesis | Gestão:',link('minhaescala'));
  return linhas.join('\n');
}

// Repertório homologado: sequência, medleys com ordem interna, intérpretes, tons e links (A10 §12).
function textoRepertorio({repertorio,campus}){
  const r=repertorio,h=r.homologada;
  const musica=m=>m.nome+(m.interprete?' — '+m.interprete:'')+(m.tom?' · Tom '+m.tom:m.tom_original?' · Tom '+m.tom_original:'')+(m.link&&/^https?:\/\//i.test(m.link)?'\n   '+m.link:'');
  const linhas=['*GÊNESIS | WORSHIP*',campus,'','*REPERTÓRIO · VERSÃO '+h.versao+' HOMOLOGADA*','*'+r.ocorrencia.titulo+'*',
    fmtData(r.ocorrencia.dia||r.ocorrencia.inicio_local)+' · '+hora(r.ocorrencia.inicio_local),''];
  (h.itens||[]).forEach((i,k)=>{
    if(i.tipo==='medley'){linhas.push((k+1)+'. *Medley*');(i.itens||[]).forEach((m,j)=>linhas.push('   '+(k+1)+'.'+(j+1)+' '+musica(m)));}
    else linhas.push((k+1)+'. '+musica(i));
  });
  linhas.push('','Repertório no Gênesis | Gestão:',link('minhaescala'));
  return linhas.join('\n');
}

// Painel de compartilhamento: prévia, menu nativo, WhatsApp com texto preenchido e cópia.
function painel(ui,texto,notify){
  const {el,button}=ui;
  const area=el('textarea',{readonly:'',rows:Math.min(18,texto.split('\n').length+1),class:'gn-whatsapp-texto','aria-label':'Mensagem para o WhatsApp'});
  area.value=texto;
  const wa=el('a',{class:'gn-whatsapp-abrir',href:'https://wa.me/?text='+encodeURIComponent(texto),target:'_blank',rel:'noopener noreferrer',text:'Abrir no WhatsApp'});
  return el('div',{class:'gn-whatsapp gn-equipe'},[area,el('div',{class:'gn-actions'},[
    navigator.share?button('Compartilhar',async()=>{try{await navigator.share({text:texto});}catch(error){if(error?.name!=='AbortError')notify('Não foi possível abrir o compartilhamento do aparelho.');}},false):null,
    wa,
    button('Copiar texto',async()=>{try{await navigator.clipboard.writeText(texto);notify('Texto copiado.');}catch{area.select();notify('Selecione e copie o texto.');}})
  ].filter(Boolean)),el('p',{class:'muted',text:'O link exige login e respeita as permissões de cada pessoa.'})]);
}

// Formulário da escala: situação e funções em aberto escolhidas pelo líder; a prévia atualiza na hora.
function escala({ui,notify,ministerio,culto,campus}){
  const {el,sel}=ui;
  const funcoes=[...new Set([...(ministerio.vagas||[]).map(v=>v.funcao),...(ministerio.designacoes||[]).map(d=>d.funcao)])];
  const situacaoPadrao=ministerio.estado==='publicada'?'Definitiva':ministerio.estado==='publicada_com_alteracoes'?'Atualizada':'Parcial';
  const s=sel('Situação da escala','situacao',[['Parcial','Parcial'],['Definitiva','Definitiva'],['Atualizada','Atualizada']],situacaoPadrao);
  const marcas=funcoes.map(f=>{const i=el('input',{type:'checkbox',value:f});return [f,i,el('label',{class:'gn-repertorio-caixa'},[i,el('span',{text:f})])];});
  const saida=el('div',{});
  const atualizar=()=>saida.replaceChildren(painel(ui,textoEscala({ministerio,culto,campus,situacao:s.querySelector('select').value,
    abertas:marcas.filter(([,i])=>i.checked).map(([f])=>f)}),notify));
  s.querySelector('select').addEventListener('change',atualizar);
  marcas.forEach(([,i])=>i.addEventListener('change',atualizar));
  atualizar();
  return el('div',{class:'gn-whatsapp-form gn-equipe'},[s,
    funcoes.length?el('fieldset',{class:'gn-ensaio-ministerios'},[el('legend',{text:'Funções em aberto (opcional)'}),...marcas.map(([,,l])=>l)]):null,
    el('p',{class:'muted',text:'Só entram designações publicadas deste ministério. Marque EM ABERTO apenas o que estiver realmente sem pessoa.'}),saida].filter(Boolean));
}

// A16-04 · extrato de necessidade de compra após a conferência, para encaminhamento manual à Tesouraria. Reposição sugerida
// não é autorização de despesa; nenhum envio automático.
const qtd=n=>Number(n).toLocaleString('pt-BR-u-ca-gregory-nu-latn',{maximumFractionDigits:3});
function textoNecessidade({campus,competencia,necessidade}){
  const mes=new Intl.DateTimeFormat('pt-BR-u-ca-gregory-nu-latn',{timeZone:'UTC',month:'long',year:'numeric'}).format(new Date(String(competencia).slice(0,10)+'T12:00:00Z'));
  const linhas=['*GÊNESIS | ZELADORIA*',campus,'','*NECESSIDADE DE REPOSIÇÃO*','Conferência de '+mes,''];
  for(const n of necessidade||[])linhas.push('• '+n.nome+': atual '+qtd(n.saldo)+' '+n.unidade+' · mínimo '+qtd(n.minimo)+' · repor '+qtd(n.faltam)+' '+n.unidade);
  if(!(necessidade||[]).length)linhas.push('Nenhum material no mínimo ou abaixo.');
  linhas.push('','Reposição sugerida para análise da Tesouraria. Não é autorização de despesa.');
  return linhas.join('\n');
}

// A16-15 · Escala de limpeza: próximas ocorrências com equipe, ambientes, líder e participantes; canceladas sinalizadas.
function textoLimpeza({campus,ocorrencias}){
  const linhas=['*GÊNESIS | ZELADORIA*',campus,'','*ESCALA DE LIMPEZA*',''];
  for(const o of ocorrencias||[]){
    linhas.push('*'+fmtData(o.inicio)+' · '+hora(o.inicio)+'–'+hora(o.fim)+'*'+(o.cancelada?' · *CANCELADA*':''));
    linhas.push(o.nome+(o.ambientes?' · '+o.ambientes:''));
    if(!o.cancelada){
      if(o.lider)linhas.push('Líder: '+o.lider);
      linhas.push('Participantes: '+((o.participantes||[]).join(', ')||'a definir'));
    }
    linhas.push('');
  }
  if(!(ocorrencias||[]).length)linhas.push('Nenhuma limpeza programada no período.','');
  linhas.push('Consulte sua escala no Gênesis | Gestão:',location.origin+'/');
  return linhas.join('\n');
}

window.genesisWhatsapp={textoEscala,textoRepertorio,textoNecessidade,textoLimpeza,limpeza:({ui,notify,...d})=>painel(ui,textoLimpeza(d),notify),necessidade:({ui,notify,...d})=>painel(ui,textoNecessidade(d),notify),escala,repertorio:({ui,notify,repertorio,campus})=>painel(ui,textoRepertorio({repertorio,campus}),notify)};
})();
