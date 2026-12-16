// Ensaio de interface da Intercessão V01 no ambiente ISOLADO (nunca no Homologa): aplicativo real (public/) no Chromium, Supabase Auth real,
// contas e pessoas fictícias. Uso: ISO=<dir do ambiente isolado> node tests/isolado/intercessao-v01-ui.mjs
import {createRequire} from 'node:module';
const {chromium} = createRequire(import.meta.url)('playwright');
import {randomBytes} from 'node:crypto';
import {readFileSync} from 'node:fs';
import {execFileSync} from 'node:child_process';
const ISO = process.env.ISO, GW = 'http://127.0.0.1:54321', OUT = process.env.OUT || ISO + '/';
if (!ISO) throw Error('Defina ISO com o diretório do ambiente isolado (anon.key, service.key; Postgres em 127.0.0.1:54329; gateway em :54321).');
const ANON = readFileSync(ISO + '/anon.key', 'utf8').trim(), SERVICE = readFileSync(ISO + '/service.key', 'utf8').trim();
const PG = ['-X', '-q', '-A', '-t', '-h', '127.0.0.1', '-p', '54329', '-U', 'postgres', '-v', 'ON_ERROR_STOP=1'];
const sql = q => execFileSync('psql', [...PG, '-c', q], {encoding: 'utf8'}).trim();
const res = []; const check = (n, ok, i = '') => { res.push(ok); console.log(`${ok ? 'OK  ' : 'FALHA'} ${n}${i ? ' · ' + i : ''}`); if (!ok) process.exitCode = 1; };
async function http(method, path, {token, body, key = ANON} = {}) { const r = await fetch(GW + path, {method, headers: {apikey: key, 'Content-Type': 'application/json', ...(token ? {Authorization: 'Bearer ' + token} : {})}, body: body ? JSON.stringify(body) : undefined}); const t = await r.text(); try { return {status: r.status, data: JSON.parse(t)}; } catch { return {status: r.status, data: t}; } }
const B = sql(`select campus_id from public.campus where codigo='bahia'`), COMP = sql(`select componente_id from public.componentes_institucionais where codigo='intercessao' and ativo`);
const TERMO = sql(`select termo_id from genesis_private.termos_lgpd where finalidade='genesiano' and publicado_em<=now() order by publicado_em desc limit 1`) ||
  sql(`insert into genesis_private.termos_lgpd(versao,idioma,conteudo,publicado_em,finalidade) values('ui-intercessao','pt','Texto fictício.',now(),'genesiano') returning termo_id`);
async function conta(rotulo, nome) {
  const email = `${rotulo}.${randomBytes(3).toString('hex')}@exemplo.invalid`, senha = randomBytes(12).toString('base64url');
  const u = await http('POST', '/auth/v1/admin/users', {key: SERVICE, token: SERVICE, body: {email, password: senha, email_confirm: true}});
  const [pessoa, usuario] = sql(`with p as (insert into public.pessoas(nome) values('${nome}') returning pessoa_id),
    us as (insert into genesis_private.usuarios(auth_user_id,pessoa_id,ativo) select '${u.data.id}',pessoa_id,true from p returning usuario_id,pessoa_id)
    select pessoa_id||'|'||usuario_id from us`).split('|');
  sql(`insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values('${pessoa}','${B}',now()-interval '30 days');
    insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia) values('${pessoa}','genesiano','${usuario}','${B}',1);
    insert into genesis_private.aceites_lgpd(pessoa_id,termo_id,aceito_por_pessoa_id,qualidade_aceitante,forma,aceito_em,registrado_por_usuario_id) values('${pessoa}','${TERMO}','${pessoa}','propria_pessoa','digital',now()-interval '1 minute','${usuario}')`);
  return {email, senha, pessoa, usuario};
}
async function entrar(page, c, hash = '') {
  await page.goto(GW + '/' + hash); await page.fill('#email', c.email); await page.fill('#password', c.senha); await page.click('#enter');
  await page.waitForSelector('.gn-shell, .gn-gen-hero, #app nav', {timeout: 20000}).catch(() => {});
}
const browser = await chromium.launch();
const erros = [];
try {
  const autor = await conta('autor', 'Joana Fictícia Batista'), inter = await conta('intercessor', 'Pessoa fictícia Intercessora'), lider = await conta('lider', 'Pessoa fictícia Líder');
  sql(`update genesis_private.ministerio_liderancas set fim_em=statement_timestamp() where componente_id='${COMP}' and campus_id='${B}' and fim_em is null;
    insert into genesis_private.ministerio_liderancas(campus_id,componente_id,pessoa_id,autor,classe) values('${B}','${COMP}','${lider.pessoa}','${lider.usuario}','principal');
    insert into genesis_private.ministerio_vinculos(campus_id,componente_id,pessoa_id,inicio_em,autor,concordancia_registrada,alinhamento_pastoral) values('${B}','${COMP}','${inter.pessoa}',now()-interval '1 day','${lider.usuario}',true,true)`);
  check('contas fictícias criadas (autor, intercessora, líder)', true);

  // Autor, celular: atalho, envio identificado e anônimo.
  const ctxA = await browser.newContext({viewport: {width: 390, height: 844}}); const A = await ctxA.newPage();
  A.on('pageerror', e => erros.push('A: ' + e.message));
  await entrar(A, autor);
  const tile = A.getByRole('button', {name: 'Pedido de oração'});
  await tile.waitFor({timeout: 20000}).catch(() => {});
  check('Início Genesiano mostra o atalho "Pedido de oração"', await tile.isVisible().catch(() => false));
  await tile.click();
  await A.getByRole('heading', {name: 'Como podemos orar por você?'}).waitFor({timeout: 15000});
  check('formulário "Como podemos orar por você?"', true);
  const abas = await A.locator('.gn-module-tabs button').allInnerTexts();
  check('autor sem papel vê só Enviar e Meus pedidos', abas.length === 2, abas.join(' | '));
  await A.selectOption('select[name=categoria]', 'saude_fisica');
  await A.fill('textarea[name=descricao]', 'Pedido fictício pela recuperação da cirurgia.');
  await A.locator('.gn-intercessao form button[type=submit]').click();
  await A.getByRole('heading', {name: 'Pedido recebido'}).waitFor({timeout: 10000});
  check('confirmação acolhedora do pedido identificado', await A.getByText('Recebemos seu pedido.').isVisible());
  await A.getByRole('button', {name: 'Enviar outro'}).click();
  await A.selectOption('select[name=identificacao]', 'anonimo');
  await A.selectOption('select[name=categoria]', 'financas_trabalho');
  await A.fill('textarea[name=descricao]', 'Pedido anônimo fictício por emprego.');
  await A.locator('.gn-intercessao form button[type=submit]').click();
  await A.getByRole('heading', {name: 'Pedido recebido'}).waitFor({timeout: 10000});
  await A.getByRole('button', {name: 'Enviar outro'}).click();
  await A.selectOption('select[name=tipo]', 'gratidao');
  check('categoria some em Gratidão/testemunho', !(await A.locator('select[name=categoria]').isVisible()));
  await A.fill('textarea[name=descricao]', 'Testemunho fictício de gratidão.');
  await A.locator('.gn-intercessao form button[type=submit]').click();
  await A.getByRole('heading', {name: 'Testemunho recebido'}).waitFor({timeout: 10000});
  const anon = sql(`select count(*)||'|'||count(pessoa_id) from genesis_private.intercessao_pedidos where descricao='Pedido anônimo fictício por emprego.'`);
  check('pedido anônimo gravado sem autor', anon === '1|0', anon);
  const audAnon = sql(`select count(*) from genesis_private.eventos_auditoria e join genesis_private.intercessao_pedidos p on p.pedido_id::text=e.registro_id::text where p.identificacao='anonimo'`);
  check('nenhum evento de auditoria ligado ao pedido anônimo', audAnon === '0', audAnon);
  await A.screenshot({path: OUT + 'ui-intercessao-autor.png', fullPage: true});

  // Intercessora: caixa sem autor; registrar.
  const ctxI = await browser.newContext({viewport: {width: 390, height: 844}}); const I = await ctxI.newPage();
  I.on('pageerror', e => erros.push('I: ' + e.message));
  await entrar(I, inter, '#intercessao');
  await I.goto(GW + '/#intercessao'); await I.waitForSelector('.gn-intercessao', {timeout: 20000});
  await I.getByRole('button', {name: 'Caixa de oração'}).click();
  await I.getByRole('heading', {name: /Caixa de oração/}).waitFor({timeout: 10000});
  const caixaTxt = await I.locator('.gn-intercessao').innerText();
  check('caixa mostra pedidos e não mostra o autor', caixaTxt.includes('Pedido fictício pela recuperação') && caixaTxt.includes('Pedido anônimo fictício') && !caixaTxt.includes('Joana'));
  check('caixa não mostra testemunho', !caixaTxt.includes('Testemunho fictício'));
  const antes = await I.getByRole('button', {name: 'Orei por este pedido'}).count();
  await I.getByRole('button', {name: 'Orei por este pedido'}).first().click();
  await I.waitForFunction(n => document.querySelectorAll('.gn-intercessao button').length && [...document.querySelectorAll('.gn-intercessao button')].filter(b => b.textContent.includes('Orei por este pedido')).length === n - 1, antes, {timeout: 10000});
  check('registro "Orei por este pedido" retira o pedido da caixa', true, `${antes}→${antes - 1}`);
  await I.screenshot({path: OUT + 'ui-intercessao-caixa.png', fullPage: true});

  // Líder: painel, histórico, extrato, encorajamento.
  const ctxL = await browser.newContext({viewport: {width: 1280, height: 900}}); const L = await ctxL.newPage();
  L.on('pageerror', e => erros.push('L: ' + e.message));
  await entrar(L, lider);
  await L.locator('.gn-user summary').click();
  await L.getByRole('button', {name: 'Retornar ao Modo Gestão'}).click();
  await L.waitForTimeout(2500);
  await L.goto(GW + '/#intercessao'); await L.waitForSelector('.gn-intercessao', {timeout: 20000});
  const abasL = await L.locator('.gn-module-tabs button').allInnerTexts();
  check('liderança vê Painel, Testemunhos e Histórico', ['Painel', 'Testemunhos', 'Histórico'].every(x => abasL.some(a => a.includes(x))), abasL.join(' | '));
  await L.getByRole('button', {name: 'Painel'}).click();
  await L.getByText('Participação individual, sem ranking.').waitFor({timeout: 10000});
  const painel = await L.locator('.gn-intercessao').innerText();
  check('painel: 2 recebidos, 1 com registro, 50%', /Recebidos\s*2/.test(painel) && /Com registro\s*1/.test(painel) && /50%/.test(painel));
  check('painel não mostra o autor', !painel.includes('Joana'));
  await L.screenshot({path: OUT + 'ui-intercessao-painel.png', fullPage: true});
  await L.getByRole('button', {name: 'Testemunhos'}).click();
  await L.getByText('Testemunho fictício de gratidão.').waitFor({timeout: 10000});
  check('testemunho visível só na aba Testemunhos', true);
  await L.getByRole('button', {name: 'Histórico'}).click();
  await L.getByRole('heading', {name: 'Histórico de pedidos'}).waitFor({timeout: 10000});
  const hist = await L.locator('.gn-intercessao').innerText();
  check('histórico sem autor; anônimo sem botão de encorajamento', !hist.includes('Joana') && (await L.getByRole('button', {name: 'Enviar encorajamento'}).count()) === 1);
  const cardId = L.locator('article', {hasText: 'Pedido fictício pela recuperação'});
  await cardId.getByRole('button', {name: 'Preparar extrato anônimo'}).click();
  await cardId.locator('textarea[name=texto]').fill('Joana pede oração pela recuperação após cirurgia.');
  await cardId.getByRole('button', {name: 'Gerar extrato'}).click();
  await L.waitForTimeout(800);
  check('extrato com nome do autor é recusado', (await cardId.getByRole('heading', {name: 'Extrato pronto'}).count()) === 0);
  await cardId.locator('textarea[name=texto]').fill('Uma irmã pede oração pela recuperação após cirurgia.');
  await cardId.getByRole('button', {name: 'Gerar extrato'}).click();
  await cardId.getByRole('heading', {name: 'Extrato pronto'}).waitFor({timeout: 10000});
  const ext = await cardId.locator('textarea[readonly]').inputValue();
  check('extrato com aviso literal', ext.startsWith('Pedido de oração · Saúde física') && ext.endsWith('Favor não compartilhar.'));
  await cardId.getByRole('button', {name: 'Enviar encorajamento'}).click();
  await cardId.locator('textarea[name=texto]').fill('Estamos orando por você. Deus está no controle.');
  await cardId.locator('input[name=versiculo]').fill('Isaías 41:10');
  await cardId.getByRole('button', {name: 'Enviar', exact: true}).click();
  await L.getByText('encorajamentos: 1').waitFor({timeout: 10000});
  check('encorajamento enviado ao autor identificado', true);
  await L.screenshot({path: OUT + 'ui-intercessao-historico.png', fullPage: true});

  // Autor vê registro e encorajamento.
  await A.goto(GW + '/#intercessao'); await A.waitForSelector('.gn-intercessao', {timeout: 20000});
  const abaMeus = A.locator('.gn-module-tabs button', {hasText: 'Meus pedidos'});
  check('aba Meus pedidos indica 1 encorajamento novo', (await abaMeus.innerText()).includes('(1)'), await abaMeus.innerText());
  await abaMeus.click();
  await A.getByText('Isaías 41:10', {exact: false}).waitFor({timeout: 10000});
  const meus = await A.locator('.gn-intercessao').innerText();
  check('autor vê o registro (sem nome) e o encorajamento; anônimo fora da lista', meus.includes('registraram oração 1 vez') && !meus.includes('Pessoa fictícia Intercessora') && !meus.includes('Pedido anônimo fictício'));
  await A.screenshot({path: OUT + 'ui-intercessao-meus.png', fullPage: true});
  const largura = await A.evaluate(() => document.documentElement.scrollWidth <= window.innerWidth);
  check('sem rolagem horizontal no celular (390px)', largura);
  check('sem erro de JavaScript nas páginas', erros.length === 0, erros.join(' ; '));
} catch (e) { console.log('FALHA execução · ' + e.message); process.exitCode = 1; }
finally { await browser.close(); }
console.log(`${res.filter(Boolean).length}/${res.length}`);
