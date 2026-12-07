// rc.39 · DIR-LOGIN-CADASTRE-SE, DIR-AUTOCADASTRO-ENTRADA-LOGIN, DIR-ARQ-MENU-GESTAO-E-LOGIN (lembrar e-mail) e Agenda Pública.
// Páginas reais servidas de public/, sem rede externa (Supabase bloqueado ou suspenso). Dados fictícios.
import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {readFile,stat} from 'node:fs/promises';
import {createRequire} from 'node:module';
const require=createRequire(import.meta.url);
const {chromium,devices}=require('playwright');
const tipos={'.html':'text/html','.js':'application/javascript','.css':'text/css','.svg':'image/svg+xml','.png':'image/png','.json':'application/json'};
const server=createServer(async(req,res)=>{
  let path=decodeURIComponent(new URL(req.url,'http://x').pathname);
  if(path.endsWith('/'))path+='index.html';
  try{await stat('public'+path);const ext=path.slice(path.lastIndexOf('.'));res.setHeader('Content-Type',tipos[ext]||'application/octet-stream');res.end(await readFile('public'+path));}
  catch{res.writeHead(404);res.end();}
});
await new Promise(r=>server.listen(0,'127.0.0.1',r));
const origin='http://127.0.0.1:'+server.address().port;
const browser=await chromium.launch({executablePath:process.env.GENESIS_TEST_CHROMIUM||undefined});
const failures=[];
const cenarios=[['iPhone 13',{...devices['iPhone 13']}],['320 px',{viewport:{width:320,height:640}}],['390 px',{viewport:{width:390,height:844}}],['1440 px',{viewport:{width:1440,height:900}}]];
const semRolagem=async pg=>assert.ok(await pg.evaluate(()=>document.documentElement.scrollWidth<=window.innerWidth),'sem rolagem horizontal');
for(const [nome,opts] of cenarios){
  try{
    const context=await browser.newContext(opts);
    // Supabase: suspenso (nunca responde), para observar o estado intermediário sem rede real.
    await context.route('**/*',route=>{const u=route.request().url();
      if(u.startsWith(origin+'/config.js'))return route.fulfill({contentType:'application/javascript',body:"window.genesisConfig=Object.freeze({endpoint:'https://parpcubvauslnoxszdis.supabase.co',key:'chave-ficticia',ambiente:'teste'});"});
      if(u.startsWith(origin))return route.continue();if(/supabase\.co/.test(u))return;return route.abort();});
    const pg=await context.newPage();
    const erros=[];pg.on('pageerror',e=>erros.push(e.message));
    // Login: "Cadastre-se" como ação secundária abaixo de "Entrar".
    await pg.goto(origin+'/');
    const cad=await pg.$('.gl-links a.gl-cadastre');
    assert.ok(cad,'link Cadastre-se');
    assert.equal(await cad.textContent(),'Cadastre-se');assert.equal(await cad.getAttribute('href'),'/autocadastro/');
    assert.equal(await pg.$$eval('.gl-links a',x=>x.map(a=>a.textContent).join('|')),'Agenda pública|Cadastre-se');
    const [be,bc]=[await pg.$eval('#enter',x=>x.getBoundingClientRect().bottom),await cad.evaluate(x=>x.getBoundingClientRect().top)];
    assert.ok(bc>be,'Cadastre-se abaixo de Entrar');
    assert.ok(await cad.evaluate(x=>x.getBoundingClientRect().height>=44),'alvo de toque');
    assert.match(await cad.evaluate(x=>getComputedStyle(x).borderTopStyle),/solid/);
    assert.notEqual(await pg.$eval('#enter',x=>getComputedStyle(x).backgroundColor),await cad.evaluate(x=>getComputedStyle(x).backgroundColor),'Entrar continua principal');
    await semRolagem(pg);
    // Lembrar e-mail com armazenamento disponível: marca sem aviso.
    await pg.check('#rememberEmail');
    assert.equal(await pg.isHidden('#rememberNote'),true);
    await pg.uncheck('#rememberEmail');
    // Autocadastro: escolha da igreja sem "Escolher igreja"; faixa de entrada abaixo de "Continuar".
    await pg.goto(origin+'/autocadastro/');
    await pg.waitForSelector('#gp-campus');
    const corpo=await pg.textContent('body');
    assert.doesNotMatch(corpo,/Escolher igreja|Acessar Gênesis Gestão/);
    assert.equal(await pg.isHidden('#gp-trocar'),true,'Trocar igreja oculto na escolha');
    const faixa=await pg.$('#gp-content a.gp-faixa');
    assert.equal(await faixa.textContent(),'Já sou cadastrado · Entrar');assert.equal(await faixa.getAttribute('href'),'/');
    const [bt,bf]=[await pg.$eval('#gp-content button[type=submit]',x=>x.getBoundingClientRect().bottom),await faixa.evaluate(x=>x.getBoundingClientRect().top)];
    assert.ok(bf>bt,'faixa abaixo de Continuar (nunca ao lado)');
    assert.ok(await faixa.evaluate(x=>x.getBoundingClientRect().height>=44),'faixa tocável');
    await semRolagem(pg);
    // Depois de escolher: "Trocar igreja" visível e leva à seleção.
    const opcao=await pg.$eval('#gp-campus option:nth-child(2)',o=>o.value);
    await pg.selectOption('#gp-campus',opcao);
    await pg.click('#gp-content button[type=submit]');
    await pg.waitForSelector('#gp-trocar:not([hidden])');
    assert.equal(await pg.$('#gp-content a.gp-faixa'),null,'faixa de entrada fora das etapas seguintes');
    await pg.click('#gp-trocar a');
    await pg.waitForSelector('#gp-campus');
    assert.equal(await pg.isHidden('#gp-trocar'),true,'voltou à seleção');
    // Recuperação: faixa "Voltar ao login" abaixo da ação principal.
    await pg.goto(origin+'/recuperar-senha/');
    const volta=await pg.$('a.gp-faixa');
    assert.equal(await volta.textContent(),'Voltar ao login');assert.equal(await volta.getAttribute('href'),'/');
    assert.ok(await volta.evaluate(x=>x.getBoundingClientRect().top)>await pg.$eval('#send',x=>x.getBoundingClientRect().bottom),'abaixo de Solicitar recuperação');
    assert.doesNotMatch(await pg.textContent('body'),/Voltar para entrar/);
    await semRolagem(pg);
    // Agenda Pública: vocabulário "campos".
    await pg.goto(origin+'/agenda-publica/');
    assert.equal(await pg.textContent('#campusName'),'Todos os campos');
    assert.doesNotMatch(await pg.content(),/Todos os campus/);
    assert.deepEqual(erros,[]);
    await context.close();
    // Lembrar e-mail com armazenamento bloqueado: desmarca e avisa, sem quebrar o login.
    const ctx2=await browser.newContext(opts);
    await ctx2.addInitScript(()=>{const f=()=>{throw new Error('bloqueado');};Object.defineProperty(window,'localStorage',{get:()=>({getItem:f,setItem:f,removeItem:f})});});
    await ctx2.route('**/*',route=>route.request().url().startsWith(origin)?route.continue():route.abort());
    const p2=await ctx2.newPage();
    await p2.goto(origin+'/');
    await p2.click('#rememberEmail');
    assert.equal(await p2.isChecked('#rememberEmail'),false,'desmarcado quando não pode guardar');
    assert.match(await p2.textContent('#rememberNote'),/não permitiu guardar/);
    assert.equal(await p2.isHidden('#rememberNote'),false);
    await semRolagem(p2);
    await ctx2.close();
  }catch(e){failures.push(nome+': '+e.message);}
}
await browser.close();server.close();
if(failures.length){console.error(failures.join('\n'));process.exit(1);}
console.log('login-autocadastro-rc39: OK (iPhone 13, 320, 390, 1440)');
