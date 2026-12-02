'use strict';

const mes=document.getElementById('mes');
const estado=document.getElementById('estado');
const lista=document.getElementById('agenda');
const horario=new Intl.DateTimeFormat('pt-BR',{timeZone:'UTC',dateStyle:'full',timeStyle:'short'});
let client;
try{
  client=window.supabase.createClient(document.body.dataset.endpoint,document.body.dataset.key,{
    auth:{persistSession:false,autoRefreshToken:false,detectSessionInUrl:false}
  });
}catch{
  estado.textContent='Agenda indisponível. Recarregue a página para tentar novamente.';
}
const hoje=new Intl.DateTimeFormat('en-CA',{timeZone:'America/Bahia',year:'numeric',month:'2-digit'}).formatToParts();
mes.value=hoje.find(p=>p.type==='year').value+'-'+hoje.find(p=>p.type==='month').value;
let pedido=0;
async function consultar(){
  if(!client||!mes.value)return;
  const token=++pedido;
  const de=mes.value+'-01';
  const ultimo=new Date(de+'T12:00:00Z');
  ultimo.setUTCMonth(ultimo.getUTCMonth()+1,0);
  lista.replaceChildren();
  estado.textContent='Consultando atividades publicadas…';
  try{
    const {data,error}=await client.rpc('agenda_publica',{de,ate:ultimo.toISOString().slice(0,10)});
    if(token!==pedido)return;
    if(error)throw error;
    estado.textContent=data.length?'':'Nenhuma atividade publicada para este mês.';
    for(const item of data){
      const card=document.createElement('article');
      const nome=document.createElement('h2');
      const quando=document.createElement('p');
      nome.textContent=item.titulo;
      quando.textContent=horario.format(new Date(item.inicio+'Z'))+' · '+item.campus+' · '+item.fuso;
      card.append(nome,quando);
      if(item.descricao){
        const descricao=document.createElement('p');
        descricao.textContent=item.descricao;
        card.append(descricao);
      }
      lista.append(card);
    }
  }catch{
    if(token===pedido)estado.textContent='Não foi possível carregar as atividades. Tente novamente.';
  }
}
mes.onchange=consultar;
void consultar();
