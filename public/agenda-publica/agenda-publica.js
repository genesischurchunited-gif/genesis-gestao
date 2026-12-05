'use strict';
// A15-C01-R010 · Agenda pública (protótipo 16): calendário mensal de 7 colunas no modelo A14, somente atividades públicas.
// Sem campus informado, nenhum campus é presumido; ?campus=<código> filtra o campus e mostra suas redes ativas.
const $=id=>document.getElementById(id);
const params=new URLSearchParams(location.search);
const weekdays=['DOM','SEG','TER','QUA','QUI','SEX','SÁB'];
const pad=n=>String(n).padStart(2,'0');
const iso=d=>d.getFullYear()+'-'+pad(d.getMonth()+1)+'-'+pad(d.getDate());
const longDay=new Intl.DateTimeFormat('pt-BR-u-ca-gregory-nu-latn',{day:'numeric',month:'long'});
const monthName=new Intl.DateTimeFormat('pt-BR-u-ca-gregory-nu-latn',{month:'long',year:'numeric'});
const networkNames={instagram:'Instagram',youtube:'YouTube',facebook:'Facebook',tiktok:'TikTok',x:'X',site:'Site'};
let client, view='mes', events=[], loadedRange='', request=0, campusFilter='';
const initialMonth=/^\d{4}-\d{2}$/.test(params.get('mes')||'')?params.get('mes'):null;
let date=initialMonth?new Date(Number(initialMonth.slice(0,4)),Number(initialMonth.slice(5,7))-1,1):new Date();

function el(tag,props={},children=[]){
  const node=document.createElement(tag);
  for(const [key,value] of Object.entries(props)){
    if(key==='class')node.className=value;else if(key==='text')node.textContent=value;
    else if(key.startsWith('on'))node.addEventListener(key.slice(2),value);
    else if(value!==null&&value!==undefined)node.setAttribute(key,String(value));
  }
  for(const child of children)if(child!==null&&child!==undefined)node.append(child);
  return node;
}
function svgIcon(){
  const svg=document.createElementNS('http://www.w3.org/2000/svg','svg');
  svg.setAttribute('viewBox','0 0 24 24');svg.setAttribute('aria-hidden','true');
  const path=document.createElementNS('http://www.w3.org/2000/svg','path');
  path.setAttribute('d','M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18ZM3 12h18M12 3c3 3 3 15 0 18M12 3c-3 3-3 15 0 18');
  svg.append(path);return svg;
}
function range(){
  const y=date.getFullYear(), m=date.getMonth(), first=new Date(y,m,1);
  const start=new Date(y,m,1-first.getDay());
  const days=Math.ceil((first.getDay()+new Date(y,m+1,0).getDate())/7)*7;
  return {start,end:new Date(start.getFullYear(),start.getMonth(),start.getDate()+days-1),days};
}
const dayOf=e=>String(e.inicio).slice(0,10);
const timeOf=e=>String(e.inicio).slice(11,16);
function visible(){
  const q=$('search').value.trim().toLowerCase();
  return events.filter(e=>(!campusFilter||e.campus===campusFilter)&&(!q||[e.titulo,e.descricao,e.campus].join(' ').toLowerCase().includes(q)));
}
const onDay=(list,key)=>list.filter(e=>dayOf(e)===key).sort((a,b)=>timeOf(a).localeCompare(timeOf(b)));
function card(e,withDate){
  return el('article',{class:'ap-event'},[
    el('time',{text:(withDate?dayOf(e).slice(8)+'/'+dayOf(e).slice(5,7)+' · ':'')+timeOf(e)}),
    el('div',{class:'ap-grow'},[el('h3',{text:e.titulo}),
      el('p',{class:'ap-muted',text:e.campus}),
      e.descricao?el('p',{text:e.descricao}):null])
  ]);
}
function dayCell(d,list){
  const key=iso(d), items=onDay(list,key);
  const classes=['ap-day'];
  if(d.getMonth()!==date.getMonth()&&view==='mes')classes.push('ap-out');
  if(key===iso(date))classes.push('ap-selected');
  if(key===iso(new Date()))classes.push('ap-today');
  return el('button',{type:'button',class:classes.join(' '),'aria-label':longDay.format(d)+', '+items.length+(items.length===1?' atividade':' atividades'),
    'aria-pressed':String(key===iso(date)),onclick:()=>{date=new Date(d);load();}},[
    el('strong',{text:String(d.getDate())}),
    ...items.slice(0,2).map(e=>el('span',{class:'ap-pill',text:timeOf(e)+' '+e.titulo})),
    items.length?el('span',{class:'ap-dots','aria-hidden':'true'},items.slice(0,3).map(()=>el('i'))):null
  ]);
}
function render(){
  const title=monthName.format(date);
  $('monthTitle').textContent=title.charAt(0).toUpperCase()+title.slice(1);
  $('dayTitle').textContent=longDay.format(date);
  [...$('views').children].forEach(b=>b.setAttribute('aria-pressed',String(b.dataset.view===view)));
  const list=visible(), box=$('calendar');
  if(view==='lista'||view==='dia'){
    const items=view==='dia'?onDay(list,iso(date)):list.filter(e=>dayOf(e).startsWith(iso(date).slice(0,7)))
      .sort((a,b)=>String(a.inicio).localeCompare(String(b.inicio)));
    box.replaceChildren(...(items.length?items.map(e=>card(e,view==='lista')):[el('p',{class:'ap-empty',text:'Nenhuma atividade neste período.'})]));
  }else{
    let {start,days}=range();
    if(view==='semana'){start=new Date(date.getFullYear(),date.getMonth(),date.getDate()-date.getDay());days=7;}
    box.replaceChildren(el('div',{class:'ap-calendar'},[
      ...weekdays.map(w=>el('div',{class:'ap-weekday',text:w})),
      ...Array.from({length:days},(_,i)=>dayCell(new Date(start.getFullYear(),start.getMonth(),start.getDate()+i),list))
    ]));
  }
  const today=onDay(list,iso(date));
  $('events').replaceChildren(...(today.length?today.map(e=>card(e,false)):[el('p',{class:'ap-empty',text:'Nenhuma atividade para este dia.'})]));
}
async function load(){
  if(!client)return;
  let {start,end}=range();
  if(view==='semana'){
    const weekStart=new Date(date.getFullYear(),date.getMonth(),date.getDate()-date.getDay());
    if(weekStart<start)start=weekStart;
    const weekEnd=new Date(weekStart.getFullYear(),weekStart.getMonth(),weekStart.getDate()+6);
    if(weekEnd>end)end=weekEnd;
  }
  const key=iso(start)+'/'+iso(end);
  if(key===loadedRange){render();return;}
  const token=++request;
  $('estado').textContent='Consultando atividades publicadas…';
  try{
    const {data,error}=await client.rpc('agenda_publica',{de:iso(start),ate:iso(end)});
    if(token!==request)return;
    if(error)throw error;
    events=Array.isArray(data)?data:[];
    loadedRange=key;
    if(!params.get('campus')){
      const names=[...new Set(events.map(e=>e.campus))].sort((a,b)=>a.localeCompare(b,'pt-BR'));
      const select=$('campus'), chosen=select.value;
      select.replaceChildren(el('option',{value:'',text:'Todos os campus'}),...names.map(n=>el('option',{value:n,text:n})));
      select.value=names.includes(chosen)?chosen:'';
      select.hidden=names.length<2;
    }
    $('estado').textContent=events.length?'Selecione uma data para visualizar as atividades.':'Nenhuma atividade publicada neste período.';
    render();
  }catch{
    if(token===request){$('estado').textContent='Não foi possível carregar as atividades. Tente novamente.';render();}
  }
}
async function loadCampus(){
  const code=params.get('campus');
  if(!client||!code)return;
  const {data}=await client.rpc('campus_publico',{codigo_campus:code});
  if(!data){$('campusName').textContent='Campus não identificado';campusFilter='\u0000';render();return;}
  campusFilter=data.nome;
  $('campusName').textContent=data.nome;
  const redes=data.redes||[];
  $('redes').replaceChildren(...redes.map(r=>{
    const name=r.rotulo||networkNames[r.plataforma]||'Rede';
    return el('a',{href:r.url,target:'_blank',rel:'noopener noreferrer','aria-label':name,title:name},[svgIcon(),el('span',{text:name})]);
  }));
  $('redes').hidden=!redes.length;
  render();
}
$('prev').onclick=()=>{date=view==='semana'?new Date(date.getFullYear(),date.getMonth(),date.getDate()-7):view==='dia'?new Date(date.getFullYear(),date.getMonth(),date.getDate()-1):new Date(date.getFullYear(),date.getMonth()-1,1);load();};
$('next').onclick=()=>{date=view==='semana'?new Date(date.getFullYear(),date.getMonth(),date.getDate()+7):view==='dia'?new Date(date.getFullYear(),date.getMonth(),date.getDate()+1):new Date(date.getFullYear(),date.getMonth()+1,1);load();};
$('today').onclick=()=>{date=new Date();load();};
$('views').addEventListener('click',event=>{const b=event.target.closest('button[data-view]');if(!b)return;view=b.dataset.view;load();});
$('search').addEventListener('input',render);
$('campus').addEventListener('change',()=>{campusFilter=$('campus').value;$('campusName').textContent=campusFilter||'Todos os campus';render();});
try{
  client=window.supabase.createClient(window.genesisConfig.endpoint,window.genesisConfig.key,{
    auth:{persistSession:false,autoRefreshToken:false,detectSessionInUrl:false}
  });
}catch{
  $('estado').textContent='Agenda indisponível. Recarregue a página para tentar novamente.';
}
render();
void loadCampus().catch(()=>{});
void load();
