'use strict';
// Worship B5a · catálogo musical e repertório (A10 §§8–13; Complemento Worship integrado v1.0, deliberações 2 e 3; W12–W15, W18).
// O servidor decide quem consulta, edita e homologa (musicas_catalogo, musica_salvar, repertorio_culto, repertorio_salvar,
// repertorio_homologar). A tela só reflete o que ele devolve. Links externos abrem fora do sistema, sem incorporar conteúdo.
(()=>{
const fmtDia=d=>new Intl.DateTimeFormat('pt-BR-u-ca-gregory-nu-latn',{timeZone:'UTC',weekday:'short',day:'2-digit',month:'2-digit'}).format(new Date(String(d).slice(0,10)+'T12:00:00Z'));
const hora=t=>t?String(t).slice(11,16):'';
const quando=o=>fmtDia(o.dia||o.inicio_local)+' · '+hora(o.inicio_local)+(o.fim_local?'–'+hora(o.fim_local):'');
const momento=v=>v?new Date(v).toLocaleString('pt-BR-u-ca-gregory-nu-latn',{day:'2-digit',month:'2-digit',hour:'2-digit',minute:'2-digit'}):'—';
const seguro=u=>/^https?:\/\//i.test(String(u||''));
const normal=s=>String(s||'').normalize('NFD').replace(/[̀-ͯ]/g,'').toLowerCase();
const rotulo=m=>m.nome+(m.interprete?' · '+m.interprete:'')+(m.tom_original?' · tom original '+m.tom_original:'');

// Lista hierárquica do repertório: sequência, medleys com ordem interna, intérpretes, links e tons (A10 §§11–12).
function lista(el,itens){
  const musica=m=>el('div',{class:'gn-repertorio-musica'},[
    el('strong',{text:m.nome}),
    m.interprete?el('span',{class:'muted',text:' · '+m.interprete}):null,
    m.tom?el('span',{class:'gn-repertorio-tom',text:'Tom '+m.tom+(m.tom_original&&m.tom_original!==m.tom?' (original '+m.tom_original+')':'')}):
      m.tom_original?el('span',{class:'gn-repertorio-tom',text:'Tom original '+m.tom_original}):null,
    seguro(m.link)?el('a',{href:m.link,target:'_blank',rel:'noopener noreferrer',text:'Abrir link'}):null]);
  return el('ol',{class:'gn-repertorio-lista'},(itens||[]).map(i=>i.tipo==='medley'?
    el('li',{'data-tipo':'medley'},[el('strong',{text:'Medley'}),el('ol',{class:'gn-repertorio-medley'},(i.itens||[]).map(m=>el('li',{},[musica(m)])))]):
    el('li',{'data-tipo':'musica'},[musica(i)])));
}

// Editor: pesquisa e inclusão do catálogo, nova música, caixa Medley, repetição, tom por item, ordem por botões.
function editor({ui,service,isCurrent,campus,ocorrencia,dia,base,podeHomologar,catalogo,recarregar}){
  const {el,button,field,form}=ui;
  const {rpc,notify,op}=service;
  const copia=m=>({musica_id:m.musica_id,nome:m.nome,interprete:m.interprete,tom_original:m.tom_original,tom:m.tom||''});
  let itens=(base||[]).map(i=>i.tipo==='medley'?{tipo:'medley',itens:i.itens.map(copia)}:{tipo:'musica',...copia(i)});
  let musicas=catalogo.musicas.filter(m=>m.ativa!==false);
  const raiz=el('div',{class:'gn-repertorio-editor'});
  const mover=(arr,i,d)=>{const j=i+d;if(j<0||j>=arr.length)return;[arr[i],arr[j]]=[arr[j],arr[i]];desenhar();};
  const tirar=(arr,i)=>{arr.splice(i,1);desenhar();};
  const escolha=(rotuloCampo,onAdd)=>{
    const busca=el('input',{type:'search',placeholder:'Pesquisar no catálogo','aria-label':'Pesquisar no catálogo'});
    const select=el('select',{'aria-label':rotuloCampo});
    const preencher=()=>{const q=normal(busca.value);
      select.replaceChildren(el('option',{value:'',text:'Selecione a música'}),...musicas.filter(m=>!q||normal(m.nome+' '+(m.interprete||'')).includes(q))
        .map(m=>el('option',{value:m.musica_id,text:rotulo(m)})));};
    busca.addEventListener('input',preencher);preencher();
    return el('div',{class:'gn-repertorio-escolha'},[busca,select,button(rotuloCampo,()=>{
      const m=musicas.find(x=>x.musica_id===select.value);
      if(!m){notify('Selecione uma música do catálogo.');return;}
      onAdd(copia(m));desenhar();})]);
  };
  const tom=(m)=>{const i=el('input',{type:'text',maxlength:12,value:m.tom||'',placeholder:m.tom_original||'Tom','aria-label':'Tom de execução de '+m.nome,class:'gn-repertorio-tom-campo'});
    i.addEventListener('input',()=>{m.tom=i.value;});return i;};
  const ordem=(arr,i,nome)=>[
    button('↑',()=>mover(arr,i,-1)),button('↓',()=>mover(arr,i,1)),button('Retirar',()=>tirar(arr,i))
  ].map((b,k)=>{b.setAttribute('aria-label',['Subir ','Descer ','Retirar '][k]+nome);if(k<2)b.classList.add('gn-repertorio-seta');return b;});
  function desenhar(){
    const linhas=itens.map((item,i)=>{
      const medley=el('input',{type:'checkbox'});medley.checked=item.tipo==='medley';
      medley.addEventListener('change',()=>{
        if(medley.checked)itens[i]={tipo:'medley',itens:[item.tipo==='medley'?item.itens[0]:item]};
        else if(item.tipo==='medley'){if(item.itens.length>1){medley.checked=true;notify('Deixe uma só música no medley antes de desmarcar.');return;}itens[i]={tipo:'musica',...item.itens[0]};}
        desenhar();});
      const caixa=el('label',{class:'gn-repertorio-caixa'},[medley,el('span',{text:'Medley'})]);
      if(item.tipo!=='medley')return el('li',{class:'gn-repertorio-linha','data-tipo':'musica'},[
        el('div',{class:'gn-connect-grow'},[el('strong',{text:item.nome}),item.interprete?el('span',{class:'muted',text:' · '+item.interprete}):null]),
        tom(item),caixa,el('div',{class:'gn-actions'},ordem(itens,i,item.nome))]);
      return el('li',{class:'gn-repertorio-linha','data-tipo':'medley'},[
        el('div',{class:'gn-connect-grow'},[el('strong',{text:'Medley · '+item.itens.length+(item.itens.length===1?' música':' músicas')}),
          item.itens.length<2?el('p',{class:'gn-equipe-sem',text:'Um medley precisa de pelo menos duas músicas.'}):null]),
        caixa,el('div',{class:'gn-actions'},ordem(itens,i,'medley')),
        el('ol',{class:'gn-repertorio-medley'},item.itens.map((m,k)=>el('li',{class:'gn-repertorio-linha'},[
          el('div',{class:'gn-connect-grow'},[el('strong',{text:m.nome}),m.interprete?el('span',{class:'muted',text:' · '+m.interprete}):null]),
          tom(m),el('div',{class:'gn-actions'},ordem(item.itens,k,m.nome))]))),
        escolha('Adicionar ao medley',m=>item.itens.push(m))]);
    });
    const salvar=homologar=>button(homologar?'Salvar e homologar':'Salvar proposta',async()=>{
      const envio=itens.map(i=>i.tipo==='medley'?{tipo:'medley',itens:i.itens.map(m=>({musica_id:m.musica_id,tom:m.tom||null}))}:{tipo:'musica',musica_id:i.musica_id,tom:i.tom||null});
      if(!envio.length){notify('Inclua pelo menos uma música.');return;}
      try{await rpc('repertorio_salvar',{op:op(),campus,ocorrencia,dia,itens:envio,homologar});if(!isCurrent())return;
        await recarregar();notify(homologar?'Repertório homologado. A equipe escalada e a Projeção veem esta versão.':'Proposta salva. A versão homologada anterior continua válida até a homologação.');}
      catch(error){if(isCurrent())notify(error.message);}
    },!homologar);
    const nova=el('details',{class:'gn-repertorio-nova'},[el('summary',{text:'Cadastrar nova música no catálogo'}),
      form([field('Nome da música','nome','text','',{required:'',maxlength:200}),field('Cantor ou intérprete de referência','interprete','text','',{maxlength:200}),
        field('Link externo (YouTube, Spotify ou outra plataforma)','link','url','',{maxlength:500,placeholder:'https://'}),field('Tom original (opcional)','tom_original','text','',{maxlength:12})],
        'Cadastrar música',async({nome,interprete,link,tom_original})=>{
          const id=await rpc('musica_salvar',{op:op(),campus,musica:null,nome,interprete:interprete||null,link:link||null,tom_original:tom_original||null,ativa:true});
          if(!isCurrent())return;
          const atual=await rpc('musicas_catalogo',{campus});if(!isCurrent())return;
          musicas=(atual.musicas||[]).filter(m=>m.ativa!==false);
          const m=musicas.find(x=>x.musica_id===id);if(m)itens.push({tipo:'musica',...copia(m)});
          desenhar();notify('Música cadastrada no catálogo do campus e incluída no repertório.');})]);
    raiz.replaceChildren(
      linhas.length?el('ol',{class:'gn-repertorio-lista gn-repertorio-edicao'},linhas):el('p',{class:'muted',text:'Nenhuma música no repertório.'}),
      escolha('Adicionar música',m=>itens.push({tipo:'musica',...m})),nova,
      el('p',{class:'muted',text:'Tom de execução: definido pelo Condutor em alinhamento com o Instrumental. Deixe vazio para usar o tom original.'}),
      el('div',{class:'gn-actions'},[salvar(false),podeHomologar?salvar(true):null].filter(Boolean)));
  }
  desenhar();
  return raiz;
}

// Repertório de uma ocorrência: versão homologada para leitores; proposta, edição, homologação e histórico para quem edita.
window.genesisRepertorioCulto=async function({target,campus,ocorrencia,dia,ui,service,isCurrent,local}){
  const {el,button,panel}=ui;
  const {rpc,notify,op}=service;
  const recarregar=()=>window.genesisRepertorioCulto({target,campus,ocorrencia,dia,ui,service,isCurrent,local});
  let r;
  try{r=await rpc('repertorio_culto',{campus,ocorrencia,dia});}
  catch(error){if(isCurrent())target.replaceChildren(panel('Repertório',[el('p',{class:'muted',text:error.message})]));return;}
  if(!isCurrent())return;
  const titulo=r.ocorrencia.titulo+' · '+quando(r.ocorrencia);
  const corpo=[];
  if(r.urgente)corpo.push(el('p',{class:'gn-repertorio-urgente',role:'status',text:'Urgente: faltam menos de 24 horas e '+(r.homologada?'há alteração aguardando homologação.':'o repertório ainda não foi homologado.')}));
  if(r.homologada)corpo.push(el('section',{class:'gn-repertorio-versao','data-versao':'homologada'},[
    el('h3',{text:'Versão homologada '+r.homologada.versao}),
    el('p',{class:'muted',text:'Homologada'+(r.homologada.por?' por '+r.homologada.por:'')+' em '+momento(r.homologada.homologada_em)}),
    lista(el,r.homologada.itens)]));
  else corpo.push(el('p',{class:'muted',text:'Ainda não há repertório homologado para este culto.'}));
  if(r.proposta)corpo.push(el('section',{class:'gn-repertorio-versao','data-versao':'proposta'},[
    el('h3',{text:'Proposta '+r.proposta.versao+' · aguardando homologação'}),
    el('p',{class:'muted',text:'Por '+(r.proposta.autor||'—')+' em '+momento(r.proposta.criada_em)+'. A versão homologada anterior continua válida.'}),
    lista(el,r.proposta.itens),
    r.pode_homologar?el('div',{class:'gn-actions'},[button('Homologar proposta '+r.proposta.versao,async()=>{
      try{await rpc('repertorio_homologar',{op:op(),campus,versao:r.proposta.versao_id});if(!isCurrent())return;await recarregar();
        notify('Repertório homologado. A equipe escalada e a Projeção veem esta versão.');}
      catch(error){if(isCurrent())notify(error.message);}
    },false)]):null]));
  const slot=el('div',{class:'gn-equipe-slot'});
  if(r.pode_editar)corpo.push(el('div',{class:'gn-actions'},[button(r.homologada||r.proposta?'Alterar repertório':'Montar repertório',async()=>{
    try{const catalogo=await rpc('musicas_catalogo',{campus});if(!isCurrent())return;
      slot.replaceChildren(editor({ui,service,isCurrent,campus,ocorrencia,dia,base:(r.proposta||r.homologada)?.itens||[],podeHomologar:r.pode_homologar,catalogo,recarregar}));}
    catch(error){if(isCurrent())notify(error.message);}
  },false)]),slot);
  // Worship B6: extrato do repertório homologado para WhatsApp, por quem edita o repertório (A10 §12). Sem API paga.
  if(r.homologada&&r.pode_editar)corpo.push(el('div',{class:'gn-actions'},[button('Compartilhar repertório no WhatsApp',async()=>{
    try{if(!window.genesisWhatsapp)await import('/whatsapp.js?v=0.5.8-rc.36');if(!isCurrent())return;
      slot.replaceChildren(window.genesisWhatsapp.repertorio({ui,notify,repertorio:r,campus:local||''}));}
    catch(error){if(isCurrent())notify(error.message);}
  })]),slot);
  if((r.historico||[]).length)corpo.push(el('details',{class:'gn-repertorio-historico'},[el('summary',{text:'Histórico de versões ('+r.historico.length+')'}),
    el('ul',{},r.historico.map(h=>el('li',{text:'Versão '+h.versao+' · '+momento(h.criada_em)+' · '+(h.autor||'—')+' · '+(h.homologada?'homologada':'não homologada')}))) ]));
  target.replaceChildren(panel('Repertório · '+titulo,corpo.filter(Boolean)));
};

// Gestão: catálogo musical do campus (líder) e repertórios dos cultos da Agenda, inclusive com antecedência (A10 §10).
window.genesisRepertorio=async function({target,campus,local,ui,service,isCurrent,state}){
  const {el,button,panel,sel,form,field}=ui;
  const {rpc,notify,op,reload}=service;
  const hoje=new Date(Date.now()-new Date().getTimezoneOffset()*60000).toISOString().slice(0,10);
  const ate=new Date(Date.parse(hoje+'T12:00:00Z')+60*864e5).toISOString().slice(0,10);
  const [agenda,catalogo]=await Promise.all([rpc('agenda_consultar',{campus_alvo:campus,de:hoje,ate}),rpc('musicas_catalogo',{campus}).catch(()=>null)]);
  if(!isCurrent())return;
  const raiz=el('div',{class:'gn-equipe gn-escala gn-repertorio'});
  target.replaceChildren(el('div',{class:'gn-connect-title'},[el('h1',{text:'Repertório do culto'}),el('p',{class:'muted',text:local})]),raiz);
  if(!catalogo){raiz.append(panel('Repertório do culto',[el('p',{class:'muted',text:'O repertório é gerido pela liderança do Worship Vocal. Quem está escalado vê o repertório em Minha escala.'})]));return;}
  const ocorrencias=(agenda?.ocorrencias||[]).filter(o=>!['cancelada','realizada'].includes(o.estado)&&Date.parse(o.inicio_utc||o.inicio_local)>Date.now()-3*3600e3);
  const area=el('div',{});
  if(ocorrencias.length){
    const atual=ocorrencias.find(o=>o.id===state.ocorrencia)||ocorrencias[0];
    const seletor=sel('Ocorrência da Agenda','ocorrencia',ocorrencias.map(o=>[o.id,quando(o)+' · '+o.titulo]),atual.id);
    seletor.querySelector('select').addEventListener('change',e=>{state.ocorrencia=e.target.value;reload();});
    raiz.append(seletor,area);
    await window.genesisRepertorioCulto({target:area,campus,ocorrencia:atual.id,dia:String(atual.inicio_local).slice(0,10),ui,service,isCurrent,local});
    if(!isCurrent())return;
  }else raiz.append(panel('Repertório do culto',[el('p',{class:'muted',text:'Nenhuma ocorrência na Agenda nos próximos 60 dias.'})]));
  if(!catalogo.pode_gerir)return;
  const slot=el('div',{class:'gn-equipe-slot'});
  const salvar=(m,dados,mensagem)=>rpc('musica_salvar',{op:op(),campus,musica:m?m.musica_id:null,nome:dados.nome,interprete:dados.interprete||null,link:dados.link||null,
    tom_original:dados.tom_original||null,ativa:dados.ativa}).then(async()=>{if(!isCurrent())return;await reload();notify(mensagem);});
  const campos=(m={})=>[field('Nome da música','nome','text',m.nome||'',{required:'',maxlength:200}),field('Cantor ou intérprete de referência','interprete','text',m.interprete||'',{maxlength:200}),
    field('Link externo','link','url',m.link||'',{maxlength:500,placeholder:'https://'}),field('Tom original (opcional)','tom_original','text',m.tom_original||'',{maxlength:12})];
  const musicas=catalogo.musicas||[];
  raiz.append(panel('Catálogo musical do campus',[
    el('p',{class:'muted',text:'Catálogo próprio deste campus, compartilhado por Vocal e Instrumental. Editar ou retirar uma música não altera repertórios já salvos.'}),
    musicas.length?el('div',{class:'gn-equipe-lista'},musicas.map(m=>el('div',{class:'gn-equipe-item','data-ativa':String(m.ativa!==false)},[
      el('div',{class:'gn-connect-grow'},[el('strong',{text:m.nome}),el('p',{class:'muted',text:[m.interprete,m.tom_original?'Tom original '+m.tom_original:null,m.ativa===false?'Retirada do catálogo':null].filter(Boolean).join(' · ')||'—'}),
        seguro(m.link)?el('a',{href:m.link,target:'_blank',rel:'noopener noreferrer',text:'Abrir link'}):null]),
      el('div',{class:'gn-actions'},[
        button('Editar',()=>slot.replaceChildren(form(campos(m),'Salvar música',d=>salvar(m,{...d,ativa:m.ativa!==false},'Música atualizada. Repertórios salvos mantêm o histórico.')))),
        button(m.ativa===false?'Reativar':'Retirar do catálogo',async()=>{try{await salvar(m,{...m,ativa:m.ativa===false},m.ativa===false?'Música reativada.':'Música retirada. Repertórios salvos mantêm o histórico.');}
          catch(error){if(isCurrent())notify(error.message);}})])]))):el('p',{class:'muted',text:'Nenhuma música no catálogo.'}),
    el('details',{class:'gn-repertorio-nova'},[el('summary',{text:'Cadastrar música'}),form(campos(),'Cadastrar música',d=>salvar(null,{...d,ativa:true},'Música cadastrada no catálogo do campus.'))]),
    slot]));
};
})();
