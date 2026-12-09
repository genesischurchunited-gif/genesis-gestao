import assert from 'node:assert/strict';
import {createServer} from 'node:http';
import {readFile} from 'node:fs/promises';
import {randomUUID} from 'node:crypto';
import {execFileSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';
import {PGlite} from '@electric-sql/pglite';
import engine from '@sparticuz/chromium';
import {chromium} from 'playwright-core';
import {approvalFunctions} from './approval-source.mjs';

const file = path => readFile(new URL(path,import.meta.url),'utf8');
const base = '7365bc223ab922031b92a21f57811bd2fa01b3f4';
const root = fileURLToPath(new URL('../../../', import.meta.url));
const legacyAsset = path => process.env.GENESIS_RC65_ASSETS
  ? readFile(process.env.GENESIS_RC65_ASSETS + '/' + path, 'utf8')
  : execFileSync('git', ['show', base + ':public/' + path], {cwd:root, encoding:'utf8'});
const sql = {
  fixture: await file('./aptidoes-fixture.sql'),
  enviar: await file('../../migrations/20261208183733_obrigatorios_autocadastro_publico.sql'),
  source: await file('../../migrations/20261129210922_pessoas_autocadastro.sql'),
  approval: await file('./approval-fixture.sql'),
  apt: await file('../../migrations/20261209150000_catalogo_aptidoes_v01.sql')
};
const rpc = {
  config_autocadastro:['codigo_campus','idioma_escolhido'],
  meus_autocadastros:['codigo_campus'],
  enviar_autocadastro:['op','codigo_campus','dados','sistema','genesiano','idioma_escolhido'],
  listar_autocadastros:['campus_alvo'],
  resumo_autocadastros:['campus_alvo'],
  revisar_autocadastro:['op','solicitacao','campus_alvo','aprovar'],
  catalogo_aptidoes:[]
};
const observed = JSON.parse(await file('./approval-contract.json'));
async function verifyApprovalContract(db) {
  for (const expected of observed) {
    const result = await db.query(`select pg_get_userbyid(p.proowner) owner, p.prosecdef as "securityDefiner",
      p.proconfig config, (select jsonb_agg(grantee order by grantee) from (
        select case when a.grantee=0 then 'PUBLIC' else pg_get_userbyid(a.grantee) end as grantee
        from aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a
        where a.privilege_type='EXECUTE'
      ) acl) acl from pg_proc p where p.oid=to_regprocedure($1)`,[expected.signature]);
    assert.deepEqual(result.rows[0], {
      owner:expected.owner, acl:expected.acl,
      securityDefiner:expected.securityDefiner, config:expected.config
    },expected.signature);
  }
}
const browser = await chromium.launch({executablePath:await engine.executablePath(),args:engine.args});
try {
  for (const scenario of ['base','candidata-vazia','candidata-com-aptidoes']) await test(scenario);
} finally { await browser.close(); }

async function test(scenario) {
  const candidate = scenario!=='base';
  const withAptitudes=scenario==='candidata-com-aptidoes';
  const db = new PGlite();
  const val = async (q,p=[]) => Object.values((await db.query(q,p)).rows[0]||{})[0];
  await db.exec(sql.fixture+sql.enviar+sql.approval+approvalFunctions(sql.source));
  await verifyApprovalContract(db);
  if (candidate) await db.exec(sql.apt);
  const ids = Object.fromEntries(['public','secretaria','rio','sem-modo'].map(x=>[x,{sub:randomUUID(),session_id:randomUUID()}]));
  const x = await val("select campus_id from public.campus where codigo='bahia'");
  const y = await val("select campus_id from public.campus where codigo='rio'");
  const email='ficticio@example.invalid';
  for (const [role, user] of Object.entries(ids)) {
    await db.query('insert into auth.users values($1,$2,now())',[user.sub,role==='public'?email:role+'@example.invalid']);
    await db.query('insert into auth.sessions values($1,$2,null)',[user.session_id,user.sub]);
  }
  for (const [role, campus] of [['secretaria',x],['rio',y],['sem-modo',x]]) {
    const person=ids[role];
    await db.query('insert into genesis_private.usuarios(usuario_id,auth_user_id,ativo) values($1,$2,true)',[person.session_id,person.sub]);
    await db.query(`insert into genesis_private.atribuicoes_acesso(usuario_id,campus_id,escopo,papel)
      values($1,$2,'campus','admin_campus')`,[person.session_id,campus]);
    if (role!=='sem-modo') await db.query('insert into genesis_private.sessoes_modo_gestao values($1)',[person.session_id]);
  }
  if(candidate) await db.query('insert into genesis_private.usuarios(auth_user_id,ativo) values($1,true)',[ids.public.sub]);

  let attempts=Promise.resolve(), sent, voted;
  const runRpc = (role,name,args) => {
    const result = attempts.then(async()=>{
      if (name==='autocadastro_sugerir_familiar') return {data:{habilitada:false,nomes:[]}};
      if (!Object.hasOwn(rpc,name)) return {data:[]}; // módulos periféricos da navegação
      try {
        await db.query("select set_config('request.jwt.claims',$1,false)",[JSON.stringify({...ids[role],role:'authenticated',aal:'aal1'})]);
        await db.exec('set role authenticated');
        const params=rpc[name].map(key=>typeof args[key]==='object'&&args[key]!==null?JSON.stringify(args[key]):args[key]);
        const data=await val('select public.'+name+'('+params.map((_,i)=>'$'+(i+1)).join(',')+')',params);
        if (name==='enviar_autocadastro') sent={args,data};
        if (name==='revisar_autocadastro') voted={args,data};
        return {data};
      } catch(error) { return {error:{message:error.message,code:error.code}}; }
      finally {await db.exec('reset role');}
    });
    attempts=result.catch(()=>{});
    return result;
  };
  const config = `
    window.genesisConfig={endpoint:location.origin,key:'isolado'};
    window.genesisTotp=()=>({destroy(){},confirm:async()=>false});
    window.localClient=(role)=>({
      from:()=>({select:()=>({order:async()=>({data:[]})})}),
      auth:{getUser:async()=>({data:{user:{email:'${email}',email_confirmed_at:'2026-12-09'}}})},
      rpc:async (name,args={})=>(await fetch('/rpc/'+role+'/'+name,{method:'POST',body:JSON.stringify(args)})).json()
    });
    window.supabase={createClient:()=>window.localClient('public')};
  `;
  const assets = {};
  for (const part of ['pessoas.js','autocadastro.js','app.js']) {
    assets['/'+part]=await (candidate ? file('../../../public/'+part) : legacyAsset(part));
  }
  const html=(await file('../../../public/autocadastro/index.html')).replace(/connect-src [^;]+/,"connect-src 'self'");
  const server=createServer(async(req,res)=>{
    try {
      const path=new URL(req.url,'http://localhost').pathname;
      if(path.startsWith('/rpc/')) {
        const [,,role,name]=path.split('/');
        let body='';for await(const chunk of req)body+=chunk;
        return res.end(JSON.stringify(await runRpc(role,name,JSON.parse(body))));
      }
      if(path==='/autocadastro/') {res.setHeader('Content-Type','text/html');return res.end(html);}
      if(path==='/gestao') {
        res.setHeader('Content-Type','text/html');
        return res.end('<!doctype html><div id="root"></div><script src="/config.js"></script><script src="/app.js"></script><script src="/mount.js"></script>');
      }
      if(path==='/config.js') {res.setHeader('Content-Type','application/javascript');return res.end(config);}
      if(path==='/mount.js') {
        res.setHeader('Content-Type','application/javascript');
        const campus={campus_id:x,nome:'Gênesis Bahia',ler:true};
        return res.end(`mountGenesis(localClient('secretaria'),${JSON.stringify({campus:[campus],ficha:{admin:[x],campus_vinculo:x}})},document.getElementById('root'));`);
      }
      if(Object.hasOwn(assets,path)){res.setHeader('Content-Type','application/javascript');return res.end(assets[path]);}
      if(path.endsWith('.css')){res.setHeader('Content-Type','text/css');return res.end(await file('../../../public'+path));}
      res.end('');
    } catch (error) {res.writeHead(500).end(String(error));}
  });
  await new Promise(resolve=>server.listen(0,'127.0.0.1',resolve));
  const origin='http://127.0.0.1:'+server.address().port;
  const context=await browser.newContext({viewport:{width:candidate?390:1200,height:920}});
  context.setDefaultTimeout(4500);
  await context.route('**/*',route=>route.request().url().startsWith(origin+'/')?route.continue():route.abort());
  try{
    const page=await context.newPage();
    const browserErrors=[];
    page.on('pageerror',e=>browserErrors.push(e.message));
    await page.goto(origin+'/autocadastro/');
    const next=()=>page.getByRole('button',{name:'Continuar',exact:true}).click();
    await page.getByLabel('Igreja',{exact:true}).selectOption('bahia');
    await next();
    const name='Ficha fictícia '+scenario;
    const fill=(key,value)=>page.locator(`[name="${key}"]`).fill(value);
    const select=(key,value)=>page.locator(`[name="${key}"]`).selectOption(value);
    await fill('nome',name);await fill('nascimento','1990-01-01');
    await select('sexo','feminino');await select('estado_civil','solteiro');await select('tipo_documento','Cédula');
    await fill('documento','FCT9999');await next();
    await select('escolaridade','Mestrado');await next();
    await select('pais_residencia','BR');await fill('cep','44000-000');
    await fill('logradouro','Rua Fictícia');await fill('numero','25');await next();
    if(candidate) {await select('vinculo_familiar','Mãe');await select('familiar_genesiano','sim');}
    await next();
    await select('como_conheceu','Instagram');await select('batismo_declarado','Não');await next();
    if(candidate){
      assert.equal(await page.locator('.gp-aptid details').count(),6);
      assert.equal(await page.locator('.gp-aptid input[type=checkbox]').count(),44);
    }
    if(withAptitudes){
      await page.getByRole('searchbox',{name:'Buscar aptidão'}).fill('canto');
      await page.getByRole('checkbox',{name:'Canto',exact:true}).check();
      await page.getByRole('searchbox',{name:'Buscar aptidão'}).fill('fotografia');
      await page.getByRole('checkbox',{name:'Fotografia',exact:true}).check();
    }
    await next();await page.locator('[name="sistema"]').check();
    await page.getByRole('button',{name:'Enviar cadastro',exact:true}).click();
    await page.getByText(/sua solicitação foi enviada/i).waitFor();
    assert.ok(sent && sent.data);
    const envelope=structuredClone(sent);
    assert.equal((await runRpc('public','enviar_autocadastro',envelope.args)).data,envelope.data);
    const duplicate=await runRpc('public','enviar_autocadastro',{...envelope.args,op:randomUUID()});
    assert.equal(duplicate.error.code,'23505');
    const no=await runRpc('rio','revisar_autocadastro',{op:randomUUID(),solicitacao:sent.data,campus_alvo:x,aprovar:true});
    assert.equal(no.error.code,'42501');
    const wrongMode=await runRpc('sem-modo','revisar_autocadastro',{op:randomUUID(),solicitacao:sent.data,campus_alvo:x,aprovar:true});
    assert.equal(wrongMode.error.code,'42501');
    assert.equal((await runRpc('rio','listar_autocadastros',{campus_alvo:y})).data.length,0);

    const backoffice=await context.newPage();
    backoffice.on('pageerror',e=>browserErrors.push(e.message));
    await backoffice.goto(origin+'/gestao#solicitacoes');
    const card=backoffice.locator('.gn-request');
    await card.locator('summary').getByText(name,{exact:true}).click();
    assert.equal(await card.count(),1);
    if(withAptitudes) await card.getByText('Canto, Fotografia',{exact:true}).waitFor();
    await card.getByRole('button',{name:'Aprovar cadastro',exact:true}).click();
    await backoffice.getByText('Cadastro aprovado: '+name+'.',{exact:true}).first().waitFor();
    assert.equal(await card.count(),0);
    assert.ok(voted && voted.data===envelope.data);
    assert.equal((await runRpc('secretaria','revisar_autocadastro',voted.args)).data,envelope.data);
    const profile=await val(`select to_jsonb(d)||jsonb_build_object('nome',p.nome)
      from genesis_private.autocadastros a join genesis_private.cadastro_pessoal d using(pessoa_id)
      join public.pessoas p using(pessoa_id) where a.solicitacao_id=$1 and a.estado='aprovado'`,[envelope.data]);
    assert.deepEqual([profile.nome,profile.nascimento,profile.email_contato,profile.logradouro,profile.numero,profile.escolaridade],
      [name,'1990-01-01',email,'Rua Fictícia','25','Mestrado']);
    assert.equal(profile.dados_complementares.documento,'FCT9999');
    assert.equal(profile.dados_complementares.batismo_declarado,'Não');
    assert.deepEqual(profile.dados_complementares.aptidoes_ids,candidate?(withAptitudes?['canto','fotografia']:[]):undefined);
    if(candidate) assert.equal(profile.dados_complementares.familiar_genesiano,'sim');
    assert.equal(await val("select count(*)::int from public.pessoas"),1);
    assert.equal(await val("select count(*)::int from genesis_private.historico_situacao_eclesiastica"),1);
    assert.equal(await val("select count(*)::int from genesis_private.aceites_lgpd"),1);
    assert.equal(await val("select count(*)::int from genesis_private.eventos_auditoria where acao='revisar_autocadastro'"),1);
    assert.deepEqual(browserErrors,[]);
    console.log('OK '+scenario+' — envio, fila única, Aprovar, ficha definitiva e histórico; RPC PostgreSQL local');
  } finally {
    await context.close();
    await new Promise(resolve=>server.close(resolve));
    await db.close();
  }
}
