// AC01–AC05 · autocadastro: orientação de confirmação, reenvio neutro e limite do servidor.
// Execução: node tests/autocadastro-confirmacao.mjs (sem rede; Auth simulada; credenciais fictícias).
import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {readFile} from 'node:fs/promises';
import {extname} from 'node:path';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url);
const {chromium,devices}=require('playwright');
const endpoint='https://parpcubvauslnoxszdis.supabase.co';
const server=createServer(async(req,res)=>{
  const path=new URL(req.url,'http://x').pathname;
  if(path==='/config.js'){res.setHeader('Content-Type','application/javascript');
    res.end("window.genesisConfig=Object.freeze({endpoint:'"+endpoint+"',key:'sb_publishable_teste',ambiente:'teste'});");return;}
  try{const data=await readFile('public'+(path.endsWith('/')?path+'index.html':path));
    res.setHeader('Content-Type',{'.js':'application/javascript','.css':'text/css','.html':'text/html'}[extname(path)]||'text/html');res.end(data);}
  catch{res.writeHead(404);res.end();}
});
await new Promise(r=>server.listen(0,'127.0.0.1',r));
const origin='http://127.0.0.1:'+server.address().port;
// Auth simulada: o comportamento de cada chamada é escolhido pelo teste em window.cenario.
const fake=`window.chamadas=[];window.cenario={signUp:'ok',signIn:'nao_confirmado',resend:'ok'};
const erro=(status,code)=>({status,code,message:code});
window.supabase={createClient(){return {
  rpc:async(name)=>name==='config_autocadastro'?{data:{pais:'BR',termos:{sistema:{termo_id:'t',versao:'1',conteudo:'Aviso fictício'}}}}:{data:[]},
  auth:{getUser:async()=>({data:{user:null}}),signOut:async()=>({}),
    signUp:async(c)=>{chamadas.push(['signUp',c.email,!!c.password,c.options?.emailRedirectTo]);
      return cenario.signUp==='limite'?{data:{},error:erro(429,'over_email_send_rate_limit')}:cenario.signUp==='falha'?{data:{},error:erro(500,'unexpected_failure')}:{data:{user:{email:c.email},session:null},error:null};},
    signInWithPassword:async(c)=>{chamadas.push(['signIn',c.email]);
      return cenario.signIn==='nao_confirmado'?{data:{},error:erro(400,'email_not_confirmed')}:{data:{},error:erro(400,'invalid_credentials')};},
    resend:async(o)=>{chamadas.push(['resend',o.type,o.email,o.options?.emailRedirectTo,Object.keys(o).join(',')]);
      return cenario.resend==='limite'?{error:erro(429,'over_email_send_rate_limit')}:cenario.resend==='falha'?{error:erro(500,'unexpected_failure')}:{data:{},error:null};}}};}};`;
const NEUTRA='Se você já pediu o cadastro, procure o e-mail de confirmação na caixa de entrada, no spam ou no lixo eletrônico. Clique no link e volte para Entrar. Não precisa criar outra conta. Se não encontrar o e-mail, aguarde antes de pedir um novo envio.';
const browser=await chromium.launch({executablePath:process.env.GENESIS_TEST_CHROMIUM||undefined});
const failures=[];
for(const device of ['iPhone 13','Desktop Chrome']){
  try{
    const context=await browser.newContext({...devices[device]});
    const page=await context.newPage();
    page.on('pageerror',e=>failures.push(device+': '+e.message));
    await page.route('**/vendor/supabase-js-*',r=>r.fulfill({contentType:'application/javascript',body:fake}));
    await page.route(endpoint+'/**',r=>r.abort());
    await page.route(endpoint+'/auth/v1/settings',r=>r.fulfill({contentType:'application/json',body:JSON.stringify({disable_signup:false})}));
    await page.goto(origin+'/autocadastro/');
    await page.selectOption('#gp-campus',{index:1});
    await page.click('#gp-content button[type=submit]');
    await page.waitForSelector('text=Criar conta');
    const preencher=async(mail,senha)=>{await page.fill('input[type=email]',mail);await page.fill('input[type=password]',senha);};
    const texto=()=>page.textContent('body');
    const botao=nome=>page.locator('#gp-content button',{hasText:nome});

    // AC01 · conta criada com confirmação pendente: orientação neutra, sem sessão, senha limpa.
    await preencher('pessoa.ficticia@example.invalid','senha-ficticia-1');
    await botao('Criar conta').click();
    await page.waitForSelector('.gp-confirmacao');
    assert.equal(await page.textContent('.gp-confirmacao'),NEUTRA);
    assert.match(await page.textContent('#gp-status'),/Falta confirmar o e-mail/);
    assert.equal(await page.evaluate(()=>!!document.querySelector('input[type=password]')?.value),false,'senha não permanece na tela');
    const signUp=await page.evaluate(()=>chamadas.find(c=>c[0]==='signUp'));
    assert.equal(signUp[3],origin+'/autocadastro/','redirect autorizado preservado');

    // AC03 · reenvio só por pedido explícito, resposta neutra, sem nova senha.
    assert.equal(await page.evaluate(()=>chamadas.filter(c=>c[0]==='resend').length),0,'nenhum reenvio automático');
    await botao('Reenviar e-mail de confirmação').click();
    await page.waitForFunction(()=>document.body.textContent.includes('um novo link foi enviado'));
    const resend=await page.evaluate(()=>chamadas.filter(c=>c[0]==='resend'));
    assert.deepEqual(resend[0].slice(1,4),['signup','pessoa.ficticia@example.invalid',origin+'/autocadastro/']);
    assert.equal(resend[0][4],'type,email,options','reenvio não envia senha');
    const respostaExistente=await page.textContent('#gp-content [role=status]');
    // Endereço inexistente: o servidor também responde sem erro; a mensagem é idêntica (sem enumeração).
    await botao('Voltar para Entrar').click();
    assert.equal(await page.inputValue('input[type=email]'),'pessoa.ficticia@example.invalid');
    await preencher('nao.existe@example.invalid','senha-ficticia-2');
    await botao('Criar conta').click();
    await page.waitForSelector('.gp-confirmacao');
    await botao('Reenviar e-mail de confirmação').click();
    await page.waitForFunction(()=>document.body.textContent.includes('um novo link foi enviado'));
    assert.equal(await page.textContent('#gp-content [role=status]'),respostaExistente,'mesma resposta para conta existente e inexistente');

    // AC02/AC03 · limite do servidor: mensagem de espera, sem prazo inventado; botão volta a ficar disponível.
    await page.evaluate(()=>{cenario.resend='limite';});
    await botao('Reenviar e-mail de confirmação').click();
    await page.waitForFunction(()=>document.body.textContent.includes('Aguarde antes de pedir um novo envio.'));
    assert.doesNotMatch(await page.textContent('#gp-content [role=status]'),/\d+\s*(s|seg|min)/,'sem prazo fixo no produto');
    assert.equal(await botao('Reenviar e-mail de confirmação').isEnabled(),true);
    // Falha genuína do reenvio: identificada, sem fingir sucesso.
    await page.evaluate(()=>{cenario.resend='falha';});
    await botao('Reenviar e-mail de confirmação').click();
    await page.waitForFunction(()=>document.body.textContent.includes('Não foi possível pedir o reenvio agora'));

    // AC02 · cadastro repetido em pouco tempo (limite): orientação neutra, sem declarar criação.
    await botao('Voltar para Entrar').click();
    await page.evaluate(()=>{cenario.signUp='limite';});
    await preencher('pessoa.ficticia@example.invalid','senha-ficticia-3');
    await botao('Criar conta').click();
    await page.waitForSelector('.gp-confirmacao');
    assert.doesNotMatch(await page.textContent('#gp-status'),/criada|criamos/i);
    // Falha genuína do cadastro: identificada, sem orientação de sucesso.
    await botao('Voltar para Entrar').click();
    await page.evaluate(()=>{cenario.signUp='falha';});
    await preencher('pessoa.ficticia@example.invalid','senha-ficticia-4');
    await botao('Criar conta').click();
    await page.waitForFunction(()=>document.getElementById('gp-status').textContent.includes('Não foi possível criar a conta agora'));
    assert.equal(await page.$('.gp-confirmacao'),null);

    // AC04 · Entrar com e-mail não confirmado: orientação e reenvio; senha errada: mensagem genérica.
    await preencher('pessoa.ficticia@example.invalid','senha-ficticia-5');
    await page.click('#gp-content button[type=submit]');
    await page.waitForSelector('.gp-confirmacao');
    assert.match(await page.textContent('#gp-status'),/ainda não foi confirmado/);
    await botao('Voltar para Entrar').click();
    await page.evaluate(()=>{cenario.signIn='credenciais';});
    await preencher('pessoa.ficticia@example.invalid','senha-errada');
    await page.click('#gp-content button[type=submit]');
    await page.waitForFunction(()=>document.getElementById('gp-status').textContent.startsWith('Não foi possível entrar'));

    // AC05 · nenhuma chamada além de Auth e configuração do campus; nenhum dado sensível no armazenamento.
    assert.equal(await page.evaluate(()=>Object.keys(localStorage).length),0);
    assert.equal(await page.evaluate(()=>document.documentElement.scrollWidth===document.documentElement.clientWidth),true);
    assert.ok(await page.$eval('.gp-confirmacao-bloco button,#gp-content button',b=>b.getBoundingClientRect().height>=40));
    await context.close();
    console.log('Autocadastro · '+device+': orientação neutra, reenvio explícito e neutro, limite do servidor, falhas reais, e-mail não confirmado: OK');
  }catch(error){failures.push(device+': '+(error.stack||String(error)));}
}
await browser.close();server.close();
if(failures.length){console.error(failures.join('\n'));process.exit(1);}
