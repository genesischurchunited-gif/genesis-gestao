'use strict';
const $=id=>document.getElementById(id);
const show=(id)=>{for(const name of ['login','home']) $(name).hidden=name!==id; $('logout').hidden=id==='login'};
const msg=(value)=>{$('message').textContent=value||'';$('message').hidden=!value};
const setBusy=(on)=>document.querySelectorAll('form button').forEach(b=>b.disabled=on);
$('theme').onclick=()=>document.body.classList.toggle('dark');
$('togglePassword').onclick=()=>{
  const visible=$('password').type==='password';
  $('password').type=visible?'text':'password';
  $('togglePassword').textContent=visible?'Ocultar senha':'Mostrar senha';
  $('togglePassword').setAttribute('aria-pressed',String(visible));
};
let client=null;
let unmountDashboard;
let changingMode=false;
function clearPrivate(){$('retryContext').hidden=true;unmountDashboard?.();unmountDashboard=undefined;document.body.classList.remove('dashboard');$('dashboardRoot').replaceChildren();$('password').value='';$('identity').textContent='';$('campuses').replaceChildren();$('access').textContent=''}
async function proceed(){
let u;
try{
  const result=await client.auth.getUser();
  if(result.error||!result.data?.user)throw Error('Não foi possível validar esta sessão. Tente novamente ou saia e entre.');
  u=result.data.user;
  clearPrivate();show('home');$('identity').textContent=u.email||'Conta autenticada';
  $('access').textContent='Carregando acesso…';
  const resultContexto=await client.rpc('contexto_sessao_aplicacao');
  if(resultContexto.error||!resultContexto.data?.modo||!resultContexto.data?.pessoas)
    throw Error('Não foi possível carregar suas permissões. Tente novamente.');
  return openContext(resultContexto.data);
}catch(error){
  clearPrivate();show('home');
  $('welcome').textContent='Minha conta';
  $('identity').textContent=u?.email||'';
  $('access').textContent=error.message||'Não foi possível carregar seu acesso.';
  $('retryContext').hidden=false;
}
}
function openContext(contexto){
$('access').textContent='';
const {pessoas:c,ficha,campus_mapa:campusMapa,modo:modoSessao}=contexto;
if((c?.campus||[]).some(campus=>campus.ler===true)||ficha?.pessoa===true||campusMapa?.length||modoSessao.alternavel===true){
  c.ficha=ficha;c.campusMapa=campusMapa||[];c.modoSessao=modoSessao;c.alternarModo=alternarModo;$('welcome').textContent=c?.gestao?'Gênesis United':'Minha igreja';
  document.body.classList.add('dashboard');unmountDashboard=window.mountGenesis(client,c,$('dashboardRoot'));return;
}
else if(Array.isArray(c?.campus)&&c.campus.length){$('welcome').textContent='Minha igreja';$('access').textContent='Campus autorizados:'}
else{$('welcome').textContent='Minha conta';$('access').textContent='Conta autenticada. Aguardando vinculação e autorização administrativa.'}
for(const campus of c?.campus||[]){const li=document.createElement('li');li.textContent=campus.nome;$('campuses').append(li)}
}
async function alternarModo(genesiano){
  if(changingMode)return;
  changingMode=true;
  clearPrivate();
  $('access').textContent='Atualizando modo de acesso…';
  msg('');
  try{
    const {error}=await client.rpc('alternar_modo_sessao',{op:crypto.randomUUID(),genesiano});
    if(error)throw Error(error.message);
    history.replaceState(null,'',genesiano?'#meu':'#inicio');
    await proceed();
  }catch(error){
    await proceed();
    msg(error.message||'Não foi possível alterar o modo de acesso.');
  }finally{
    changingMode=false;
  }
}
$('retryContext').onclick=async()=>{
  const action=$('retryContext');
  if(action.disabled)return;
  action.disabled=true;
  try{await proceed();}finally{action.disabled=false;}
};
async function run(action){setBusy(true);msg('');try{await action()}catch(e){msg(e.message||'Não foi possível concluir a operação.')}finally{setBusy(false)}}
$('loginForm').onsubmit=e=>{e.preventDefault();if(!client)return;run(async()=>{const email=$('email').value.trim(),password=$('password').value;$('password').value='';const {error}=await client.auth.signInWithPassword({email,password});if(error)throw Error('Não foi possível entrar. Confira seu e-mail, senha e ativação da conta.');await proceed()})};
$('logout').onclick=()=>run(async()=>{const {error}=await client.auth.signOut({scope:'local'});clearPrivate();show('login');if(error)msg('Sessão local encerrada. Feche esta página.')});
try{client=window.supabase.createClient(window.genesisConfig.endpoint,window.genesisConfig.key,{auth:{persistSession:false,autoRefreshToken:true,detectSessionInUrl:false}});$('enter').disabled=false}catch(e){msg('Não foi possível carregar o serviço de autenticação. Recarregue a página.')}
