'use strict';
const $=id=>document.getElementById(id);
const show=(id)=>{for(const name of ['login','home']) $(name).hidden=name!==id; $('logout').hidden=id==='login'};
const msg=(value)=>{$('message').textContent=value||'';$('message').hidden=!value};
const setBusy=(on)=>document.querySelectorAll('form button').forEach(b=>b.disabled=on);
$('theme').onclick=()=>document.body.classList.toggle('dark');
// A15-C01-R007 · Olho dentro do campo: alterna por toque/clique (não por pressionar), sem enviar nem limpar a senha.
function setPasswordVisible(visible){
  $('password').type=visible?'text':'password';
  $('togglePassword').setAttribute('aria-pressed',String(visible));
  $('togglePassword').setAttribute('aria-label',visible?'Ocultar senha':'Mostrar senha');
}
$('togglePassword').addEventListener('mousedown',event=>event.preventDefault());
$('togglePassword').addEventListener('click',()=>{
  const field=$('password'), start=field.selectionStart, end=field.selectionEnd, focused=document.activeElement===field;
  setPasswordVisible(field.type==='password');
  if(focused){try{field.setSelectionRange(start,end);}catch{}}
});
// ML05 · "Lembrar meu e-mail neste dispositivo": desmarcado por padrão; guarda só o e-mail, após consentimento e login
// bem-sucedido; desmarcar remove o valor. Nunca guarda senha nem token. Sem armazenamento disponível, o login segue normal.
const rememberKey='genesis.lembrarEmail';
const storage={
  get(){try{return localStorage.getItem(rememberKey);}catch{return null;}},
  set(value){try{localStorage.setItem(rememberKey,value);}catch{}},
  clear(){try{localStorage.removeItem(rememberKey);}catch{}}
};
{
  const saved=storage.get();
  if(saved&&/^[^\s@]+@[^\s@]+$/.test(saved)){$('email').value=saved;$('rememberEmail').checked=true;}
  else if(saved)storage.clear();
}
// DIR-ARQ-MENU-GESTAO-E-LOGIN (reaberto): ao marcar, confere se o navegador permite guardar; se não, avisa de modo discreto.
// No iPhone, Safari e o atalho da Tela de Início guardam dados separados: marcar em cada um.
storage.works=()=>{try{const k=rememberKey+'.teste';localStorage.setItem(k,'1');const ok=localStorage.getItem(k)==='1';localStorage.removeItem(k);return ok;}catch{return false;}};
$('rememberEmail').addEventListener('change',()=>{
  const note=$('rememberNote');note.hidden=true;note.textContent='';
  if(!$('rememberEmail').checked){storage.clear();return;}
  if(!storage.works()){$('rememberEmail').checked=false;note.textContent='Este navegador não permitiu guardar o e-mail neste dispositivo.';note.hidden=false;}
});
// A15-C01-R008 · Carregamento com progresso real: cada etapa avança quando concluída.
const loadingSteps=['Validando sua sessão','Carregando permissões','Preparando seu ambiente'];
function loading(step){
  const screen=$('loadingScreen');
  if(step===null){screen.hidden=true;return;}
  screen.hidden=false;
  const percent=Math.round((step+1)/loadingSteps.length*100);
  $('loadingBar').style.width=percent+'%';
  screen.querySelector('[role=progressbar]').setAttribute('aria-valuenow',String(percent));
  $('loadingStep').textContent=loadingSteps[step];
}
let client=null;
let unmountDashboard;
let changingMode=false,pendingMode=null;
function clearPrivate(){document.getElementById('ato954415a')?.remove();$('retryContext').hidden=true;unmountDashboard?.();unmountDashboard=undefined;document.body.classList.remove('dashboard');$('dashboardRoot').replaceChildren();$('password').value='';setPasswordVisible(false);$('identity').textContent='';$('campuses').replaceChildren();$('access').textContent=''}
async function proceed(){
let u;
try{
  loading(0);
  const result=await client.auth.getUser();
  if(result.error||!result.data?.user)throw Error('Não foi possível validar esta sessão. Tente novamente ou saia e entre.');
  u=result.data.user;
  clearPrivate();show('home');$('identity').textContent=u.email||'Conta autenticada';
  $('access').textContent='Carregando acesso…';
  loading(1);
  const resultContexto=await client.rpc('contexto_sessao_aplicacao');
  if(resultContexto.error||!resultContexto.data?.modo||!resultContexto.data?.pessoas)
    throw Error('Não foi possível carregar suas permissões. Tente novamente.');
  loading(2);
  const titular=await client.rpc('meu_titular_united');
  // Uma falha na leitura do novo perfil mantém as permissões legadas do contexto.
  openContext(resultContexto.data);
  if(!titular.error && titular.data===true){
    $('welcome').textContent='Master United';
    $('identity').textContent=(u.email||'Conta autenticada')+' · Master United';
    const modoAtual=document.querySelector('.gn-current-mode');
    if(modoAtual)modoAtual.textContent+=' · Master United';
  }
  if(new URLSearchParams(location.search).get('ato')==='954415a') mostrarAtoInaugural();
  await new Promise(done=>requestAnimationFrame(()=>done()));
  loading(null);
}catch(error){
  loading(null);
  clearPrivate();show('home');
  $('welcome').textContent='Minha conta';
  $('identity').textContent=u?.email||'';
  $('access').textContent=error.message||'Não foi possível carregar seu acesso.';
  $('retryContext').hidden=false;
}
}
function mostrarAtoInaugural(){
  document.getElementById('ato954415a')?.remove();
  const area=document.createElement('section');
  area.id='ato954415a';
  const button=document.createElement('button');
  button.type='button';
  button.textContent='Confirmar ato inaugural 954415a';
  const status=document.createElement('p');
  status.setAttribute('role','status');
  area.append(button,status);
  $('home').prepend(area);
  button.onclick=async()=>{
    button.disabled=true;
    const verifier=window.genesisTotp(client.auth);
    let completed=false;
    try{
      if(!await verifier.confirm())return;
      const response=await client.rpc('confirmar_ato_954415a');
      if(response.error)throw response.error;
      completed=true;
      status.textContent='Ato registrado. Recibo: '+response.data;
    }catch{
      status.textContent='A confirmação não foi concluída. Confira a sessão e a validade do mandato.';
    }finally{
      verifier.destroy();
      button.disabled=completed;
    }
  };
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
  // Toque durante uma troca em andamento não é descartado: aplica-se ao final (CO-0006, retorno Gestão/Genesiano).
  if(changingMode){pendingMode=genesiano;return;}
  changingMode=true;
  clearPrivate();
  $('access').textContent='Atualizando modo de acesso…';
  msg('');
  try{
    const {error}=await client.rpc('alternar_modo_sessao',{op:crypto.randomUUID(),genesiano});
    if(error)throw Error(error.message);
    history.replaceState(null,'',genesiano?'#genesiano':'#inicio');
    await proceed();
  }catch(error){
    await proceed();
    msg(error.message||'Não foi possível alterar o modo de acesso.');
  }finally{
    changingMode=false;
    const next=pendingMode;pendingMode=null;
    if(next!==null&&next!==genesiano)alternarModo(next);
  }
}
$('retryContext').onclick=async()=>{
  const action=$('retryContext');
  if(action.disabled)return;
  action.disabled=true;
  try{await proceed();}finally{action.disabled=false;}
};
async function run(action){setBusy(true);msg('');try{await action()}catch(e){msg(e.message||'Não foi possível concluir a operação.')}finally{setBusy(false)}}
$('loginForm').onsubmit=e=>{e.preventDefault();if(!client)return;run(async()=>{const email=$('email').value.trim(),password=$('password').value;$('password').value='';loading(0);let result;try{result=await client.auth.signInWithPassword({email,password});}finally{if(!result||result.error)loading(null);}if(result.error)throw Error('Não foi possível entrar. Confira seu e-mail, senha e ativação da conta.');if($('rememberEmail').checked)storage.set(email);else storage.clear();await proceed()})};
$('logout').onclick=()=>run(async()=>{const {error}=await client.auth.signOut({scope:'local'});clearPrivate();show('login');if(error)msg('Sessão local encerrada. Feche esta página.')});
try{client=window.supabase.createClient(window.genesisConfig.endpoint,window.genesisConfig.key,{auth:{persistSession:false,autoRefreshToken:true,detectSessionInUrl:false}});$('enter').disabled=false}catch(e){msg('Não foi possível carregar o serviço de autenticação. Recarregue a página.')}
