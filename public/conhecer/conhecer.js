'use strict';
// A15-03/04/05 · Formulário público "Queremos te conhecer". Sem login; persistência pela RPC pública limitada.
(async()=>{
  const $=id=>document.getElementById(id);
  const el=(tag,props={},kids=[])=>{const x=document.createElement(tag);
    for(const [k,v] of Object.entries(props)){if(k==='text')x.textContent=v;else if(v!==null&&v!==undefined&&v!==false)x.setAttribute(k,v===true?'':String(v));}
    x.append(...kids.filter(Boolean));return x;};
  const T={
    pt:{titulo:'Queremos te conhecer',lead:'É uma alegria receber você. Mais que uma igreja, uma família.',nome:'Nome completo',sexo:'Sexo',
      feminino:'Feminino',masculino:'Masculino',nascimento:'Data de nascimento',telefone:'Telefone ou celular (com DDD)',cidade:'Cidade',bairro:'Bairro',
      primeira:'É sua primeira visita?',sim:'Sim',nao:'Não',classificacao:'Como você se identifica hoje?',
      novo_convertido:'Tomei a decisão de seguir Jesus agora (novo convertido)',filho_prodigo:'Estou voltando para Jesus (filho pródigo)',
      visitante:'Estou visitando',nao_enturmado:'Já frequento, mas ainda não estou enturmado',intencao:'O que você deseja?',
      integrar:'Desejo fazer parte da Gênesis',visitando:'Estou apenas visitando',indeciso:'Ainda não decidi',aviso:'Aviso de privacidade',
      ciente:'Li o aviso de privacidade e concordo com o tratamento dos meus dados para este acolhimento.',
      menor:'Tenho menos de 18 anos e meu responsável legal está ciente e autoriza este registro.',enviar:'Enviar',enviando:'Enviando…',
      selecione:'Selecione',pronto:'Recebemos seus dados!',pronto2:'Em breve alguém da nossa equipe entrará em contato com você. Seja muito bem-vindo(a)!',
      outro:'Enviar outro cadastro',indisponivel:'O cadastro ainda não está disponível neste campus. Fale com a equipe de recepção.',
      escolher:'Este link não identifica o campus. Peça à equipe de recepção o QR Code correto.',erro:'Não foi possível enviar. Confira os dados e tente novamente.',
      dica:'Seus dados são usados somente pela equipe de acolhimento da igreja.',instagram:'Instagram',agenda:'Agenda pública',obrigatorio:'Preencha todos os campos.'},
    es:{titulo:'Queremos conocerte',lead:'Es una alegría recibirte. Más que una iglesia, una familia.',nome:'Nombre completo',sexo:'Sexo',
      feminino:'Femenino',masculino:'Masculino',nascimento:'Fecha de nacimiento',telefone:'Teléfono o celular (con código de área)',cidade:'Ciudad',bairro:'Barrio',
      primeira:'¿Es tu primera visita?',sim:'Sí',nao:'No',classificacao:'¿Cómo te identificás hoy?',
      novo_convertido:'Tomé la decisión de seguir a Jesús ahora (nuevo convertido)',filho_prodigo:'Estoy volviendo a Jesús (hijo pródigo)',
      visitante:'Estoy de visita',nao_enturmado:'Ya asisto, pero todavía no estoy integrado',intencao:'¿Qué deseás?',
      integrar:'Deseo formar parte de Génesis',visitando:'Solo estoy de visita',indeciso:'Todavía no decidí',aviso:'Aviso de privacidad',
      ciente:'Leí el aviso de privacidad y acepto el tratamiento de mis datos para esta recepción.',
      menor:'Tengo menos de 18 años y mi responsable legal está al tanto y autoriza este registro.',enviar:'Enviar',enviando:'Enviando…',
      selecione:'Seleccioná',pronto:'¡Recibimos tus datos!',pronto2:'Pronto alguien de nuestro equipo se pondrá en contacto. ¡Bienvenido(a)!',
      outro:'Enviar otro registro',indisponivel:'El registro todavía no está disponible en esta sede. Hablá con el equipo de recepción.',
      escolher:'Este enlace no identifica la sede. Pedí al equipo de recepción el código QR correcto.',erro:'No fue posible enviar. Revisá los datos e intentá de nuevo.',
      dica:'Tus datos son usados solo por el equipo de recepción de la iglesia.',instagram:'Instagram',agenda:'Agenda pública',obrigatorio:'Completá todos los campos.'}
  };
  const params=new URLSearchParams(location.search);
  const campus=params.get('campus')||'';
  const origens=['recepcao','sala_pastoral','connect','outro'];
  const origem=origens.includes(params.get('origem'))?params.get('origem'):'recepcao';
  const celebracao=(params.get('celebracao')||'').slice(0,80);
  const status=$('kc-status'),root=$('kc-content');
  let t=T.pt;
  if(!/^[a-z_]{2,40}$/.test(campus)){status.textContent=t.escolher;return;}
  const {endpoint,key}=window.genesisConfig||{};
  // CDX-02: endereço fora dos domínios autorizados não conecta a banco algum.
  if(!endpoint||!key){status.textContent=t.indisponivel;return;}
  const client=window.supabase.createClient(endpoint,key,{auth:{persistSession:false,autoRefreshToken:false}});
  let config;
  try{
    const r=await client.rpc('connect_publico_config',{codigo_campus:campus});
    if(r.error||!r.data)throw Error();
    config=r.data;
  }catch{status.textContent=t.escolher;return;}
  t=T[config.idioma]||T.pt;
  document.documentElement.lang=config.idioma==='es'?'es':'pt-BR';
  document.title=t.titulo+' · '+config.nome;
  $('kc-title').textContent=t.titulo;$('kc-lead').textContent=t.lead;$('kc-campus').textContent=config.nome;
  $('kc-agenda').textContent=t.agenda;
  if(config.instagram)$('kc-foot').append(el('a',{href:config.instagram,target:'_blank',rel:'noopener noreferrer',text:t.instagram}));
  if(!config.ativo){status.textContent=t.indisponivel;return;}
  status.textContent=t.dica;

  const opts=(list)=>[el('option',{value:'',text:t.selecione}),...list.map(v=>el('option',{value:v,text:t[v]}))];
  const field=(id,label,input,hint)=>[el('label',{for:'kc-'+id,text:label}),input,hint?el('p',{class:'kc-hint',text:hint}):null];
  const input=(id,type,attrs={})=>el('input',{id:'kc-'+id,name:id,type,required:true,...attrs});
  const select=(id,list)=>el('select',{id:'kc-'+id,name:id,required:true},opts(list));
  const radios=(name,legend,list)=>el('fieldset',{},[el('legend',{text:legend}),...list.map(v=>el('label',{class:'kc-choice'},[
    el('input',{type:'radio',name,value:v,required:true}),el('span',{text:t[v]})]))]);
  const today=new Date().toISOString().slice(0,10);
  const menorBox=el('label',{class:'kc-choice',hidden:true},[el('input',{type:'checkbox',name:'responsavel_ciente'}),el('span',{text:t.menor})]);
  const nasc=input('nascimento','date',{max:today,min:'1900-01-01'});
  const form=el('form',{class:'kc-form',novalidate:true},[
    ...field('nome',t.nome,input('nome','text',{minlength:3,maxlength:160,autocomplete:'name'})),
    ...field('sexo',t.sexo,select('sexo',['feminino','masculino'])),
    ...field('nascimento',t.nascimento,nasc),
    ...field('telefone',t.telefone,input('telefone','tel',{maxlength:25,autocomplete:'tel',inputmode:'tel'})),
    ...field('cidade',t.cidade,input('cidade','text',{maxlength:100,autocomplete:'address-level2'})),
    ...field('bairro',t.bairro,input('bairro','text',{maxlength:100})),
    radios('primeira_visita',t.primeira,['sim','nao']),
    radios('classificacao',t.classificacao,['novo_convertido','filho_prodigo','visitante','nao_enturmado']),
    radios('intencao',t.intencao,['integrar','visitando','indeciso']),
    el('div',{class:'kc-hp','aria-hidden':'true'},[el('label',{for:'kc-site',text:'Site'}),el('input',{id:'kc-site',name:'site',type:'text',tabindex:'-1',autocomplete:'off'})]),
    el('h2',{text:t.aviso,style:null}),
    el('div',{class:'kc-aviso',tabindex:'0',text:config.aviso.conteudo}),
    el('label',{class:'kc-choice'},[el('input',{type:'checkbox',name:'ciente',required:true}),el('span',{text:t.ciente})]),
    menorBox,
    el('button',{type:'submit',text:t.enviar})
  ]);
  const isMinor=()=>{const v=nasc.value;if(!v)return false;const d=new Date(v+'T12:00:00'),limit=new Date();limit.setFullYear(limit.getFullYear()-18);return d>limit;};
  nasc.addEventListener('change',()=>{menorBox.hidden=!isMinor();menorBox.querySelector('input').required=isMinor();});
  form.addEventListener('submit',async event=>{
    event.preventDefault();
    const f=new FormData(form),btn=form.querySelector('button');
    if(!form.checkValidity()){status.textContent=t.obrigatorio;form.reportValidity();return;}
    const ficha={nome:f.get('nome'),sexo:f.get('sexo'),nascimento:f.get('nascimento'),telefone:f.get('telefone'),cidade:f.get('cidade'),
      bairro:f.get('bairro'),primeira_visita:f.get('primeira_visita')==='sim',classificacao:f.get('classificacao'),intencao:f.get('intencao'),
      origem,celebracao:celebracao||undefined,site:f.get('site')||'',aviso:config.aviso.id,ciente:f.get('ciente')==='on',
      responsavel_ciente:isMinor()?f.get('responsavel_ciente')==='on':undefined};
    btn.disabled=true;btn.textContent=t.enviando;
    try{
      const r=await client.rpc('connect_publico_enviar',{codigo_campus:campus,ficha});
      if(r.error)throw Error(r.error.message);
      status.textContent='';
      root.replaceChildren(el('section',{class:'kc-done',role:'status'},[el('h2',{text:t.pronto}),el('p',{text:t.pronto2}),
        el('button',{type:'button',class:'kc-again',text:t.outro})]));
      root.querySelector('.kc-again').addEventListener('click',()=>{form.reset();menorBox.hidden=true;root.replaceChildren(form);btn.disabled=false;btn.textContent=t.enviar;});
      window.scrollTo(0,0);
    }catch(error){
      status.textContent=error.message&&config.idioma!=='es'?error.message:t.erro;
      btn.disabled=false;btn.textContent=t.enviar;
    }
  });
  root.replaceChildren(form);
})();
