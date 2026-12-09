import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { PGlite } from '@electric-sql/pglite';

const db = new PGlite();
const sql = name => readFile(new URL(name, import.meta.url), 'utf8');
const run = query => db.exec(query);
const rows = async query => (await db.query(query)).rows;
const val = async query => Object.values((await rows(query))[0])[0];
const setRole = async (role, sub, session_id) => {
  await run('reset role');
  await db.query("select set_config('request.jwt.claims',$1,false)", [JSON.stringify({sub,session_id,role})]);
  await run('set role '+role);
};
try {
  await run(await sql('./aptidoes-fixture.sql'));
  await run(await sql('../../migrations/20261208183733_obrigatorios_autocadastro_publico.sql'));
  await run(`revoke execute on function public.enviar_autocadastro(uuid,text,jsonb,uuid,uuid,text) from public,anon;
    grant execute on function public.enviar_autocadastro(uuid,text,jsonb,uuid,uuid,text) to authenticated;`);
  const tracked = ['public.config_autocadastro(text,text)','genesis_private.validar_dados_pessoa(jsonb)',
    'public.enviar_autocadastro(uuid,text,jsonb,uuid,uuid,text)'];
  const identities = async () => {
    const metadata = [];
    for (const signature of tracked) {
      metadata.push((await db.query(`select oid::text,proowner::text,proacl::text,prosecdef,proconfig
        from pg_proc where oid=to_regprocedure($1)`, [signature])).rows[0]);
    }
    return metadata;
  };
  const original = await identities();
  const u = '00000000-0000-4000-a000-000000000001';
  const v = '00000000-0000-4000-a000-000000000002';
  const s = '00000000-0000-4000-a000-000000000003';
  const t = '00000000-0000-4000-a000-000000000004';
  await run(`
    insert into auth.users values ('${u}','bahia@example.invalid',now()),('${v}','rio@example.invalid',now());
    insert into auth.sessions values ('${s}','${u}',null),('${t}','${v}',null);
    insert into genesis_private.usuarios values ('${s}','${u}','${u}',true),('${t}','${v}','${v}',true);
    insert into genesis_private.cadastro_pessoal values
      ('${u}','1990-01-01','{"aptidoes":"Histórico Bahia","familia":"Dados preservados"}',now()),
      ('${v}','1990-01-01','{"aptidoes":"Histórico Rio"}',now());
    insert into genesis_private.eventos_auditoria values ('${s}','evento_anterior',gen_random_uuid(),'{"antigo":true}','cadastro_pessoal','${u}');
    insert into genesis_private.autocadastros(autor_auth_id,campus_id,operacao_id,dados)
      select '${v}',campus_id,gen_random_uuid(),'{"aptidoes":"Ficha legado"}' from public.campus where codigo='rio';
  `);
  const legacy = await rows("select * from genesis_private.cadastro_pessoal order by pessoa_id");
  const legacyRequests = await rows("select * from genesis_private.autocadastros order by solicitacao_id");
  const oldAudit = await rows("select * from genesis_private.eventos_auditoria");
  const migration = await sql('../../migrations/20261209150000_catalogo_aptidoes_v01.sql');
  await run(migration);
  await run(migration);
  assert.deepEqual(await identities(),original);
  assert.deepEqual(await rows("select * from genesis_private.cadastro_pessoal order by pessoa_id"),legacy);
  assert.deepEqual(await rows("select * from genesis_private.autocadastros order by solicitacao_id"),legacyRequests);
  assert.deepEqual(await rows("select * from genesis_private.eventos_auditoria"),oldAudit);
  assert.equal(await val("select relrowsecurity from pg_class where oid=to_regclass('genesis_private.catalogo_aptidoes')"),true);
  assert.equal(await val("select has_table_privilege('authenticated','genesis_private.catalogo_aptidoes','select')"),false);
  assert.equal(await val("select has_function_privilege('anon','public.minhas_aptidoes()','execute')"),false);
  console.log('OK aplicação repetida, fichas/solicitações/histórico intactos, identidades e grants originais preservados');
  const catalog = await val("select public.catalogo_aptidoes()");
  assert.equal(catalog.length,44);
  assert.equal(new Set(catalog.map(x=>x.categoria)).size,6);
  assert.equal(new Set(catalog.map(x=>x.id)).size,44);
  assert.equal(catalog.some(x=>/espiritual|profecia/i.test(x.nome)),false);
  await run(await sql('../autocadastro_publico_bahia.sql'));
  console.log('OK catálogo 44/6 e regressão versionada de autocadastro Bahia');

  await setRole('authenticated',u,s);
  const term = await val("select public.config_autocadastro('bahia','pt')#>>'{termos,sistema,termo_id}'");
  const ficha = {nome:'Fictícia Bahia',nascimento:'1990-01-01',sexo:'feminino',estado_civil:'solteiro',
    tipo_documento:'DNI',documento:'FCT',pais_residencia:'BR',cep:'44000000',email_contato:'bahia@example.invalid',
    escolaridade:'Superior completo',como_conheceu:'Instagram',batismo_declarado:'Não',familiar_genesiano:'sim',familiar_registro:''};
  const request = async (data,op='00000000-0000-4000-a000-000000000005') =>
    (await db.query("select public.enviar_autocadastro($1,'bahia',$2,$3,null,'pt')",[op,JSON.stringify(data),term])).rows[0].enviar_autocadastro;
  for (const ids of ['canto',['inexistente'],[1]]) {
    await assert.rejects(request({...ficha,aptidoes_ids:ids}), {code:'22023'});
  }
  const id = await request({...ficha,aptidoes_ids:['jardinagem','canto','canto']});
  assert.equal(id,await request({...ficha,aptidoes_ids:['canto','jardinagem']}));
  await request({...ficha,nome:'Ficha opcional',aptidoes_ids:[]},'00000000-0000-4000-a000-000000000006');
  await request({...ficha,nome:'Ficha uma aptidão',aptidoes_ids:['canto']},'00000000-0000-4000-a000-000000000007');
  const ids = async () => (await val('select public.minhas_aptidoes()')).selecionadas;
  const save = async (selection,prior) => db.query('select public.salvar_minhas_aptidoes(gen_random_uuid(),$1,$2)',[JSON.stringify(selection),JSON.stringify(prior)]);
  await save(['fotografia','canto'],[]);
  await save(['canto','fotografia'],[]);
  assert.deepEqual(await ids(),['canto','fotografia']);
  await assert.rejects(save(['canto'],[]),{code:'40001'});
  await setRole('authenticated',v,t);
  assert.deepEqual(await ids(),[]);
  await save(['culinaria'],[]);
  await setRole('authenticated',u,t);
  assert.equal(await val('select public.minhas_aptidoes()'),null);
  await assert.rejects(save([],[]),{code:'42501'});
  await setRole('authenticated',u,s);
  assert.deepEqual(await ids(),['canto','fotografia']);
  await setRole('anon',u,s);
  await assert.rejects(db.query('select public.minhas_aptidoes()'),{code:'42501'});
  assert.deepEqual(await val("select public.config_autocadastro('bahia','pt')->'aptidoes_catalogo'"),catalog);
  await run('reset role');
  assert.deepEqual(await val("select dados->'aptidoes_ids' from genesis_private.autocadastros where solicitacao_id='"+id+"'"),['canto','jardinagem']);
  assert.equal(await val("select dados_complementares->>'aptidoes' from genesis_private.cadastro_pessoal where pessoa_id='"+u+"'"),'Histórico Bahia');
  assert.equal(await val("select dados_complementares->>'familia' from genesis_private.cadastro_pessoal where pessoa_id='"+u+"'"),'Dados preservados');
  assert.equal(Number(await val("select count(*) from genesis_private.eventos_auditoria where acao='salvar_minhas_aptidoes'")),2);
  assert.deepEqual(await rows("select * from genesis_private.eventos_auditoria where acao='evento_anterior'"),oldAudit);
  console.log('OK 0/1/múltiplas, IDs inválidos, reenvio, sessão, edição própria, isolamento e histórico');
  const finalProfiles = await rows('select * from genesis_private.cadastro_pessoal order by pessoa_id');
  const finalRequests = await rows('select * from genesis_private.autocadastros order by solicitacao_id');
  const finalAudit = await rows('select * from genesis_private.eventos_auditoria order by op');
  await run("update genesis_private.catalogo_aptidoes set nome='Rótulo anterior fictício' where id='canto'");
  const finalCatalog = await rows('select * from genesis_private.catalogo_aptidoes order by id');
  await run(await sql('../../homologacao/reverter-catalogo-aptidoes-v01.sql'));
  await run(await sql('../../homologacao/reverter-catalogo-aptidoes-v01.sql'));
  assert.deepEqual(await identities(),original);
  assert.deepEqual(await rows('select * from genesis_private.cadastro_pessoal order by pessoa_id'),finalProfiles);
  assert.deepEqual(await rows('select * from genesis_private.autocadastros order by solicitacao_id'),finalRequests);
  assert.deepEqual(await rows('select * from genesis_private.eventos_auditoria order by op'),finalAudit);
  assert.deepEqual(await rows('select * from genesis_private.catalogo_aptidoes order by id'),finalCatalog);
  assert.equal(await val("select public.config_autocadastro('bahia','pt') ? 'aptidoes_catalogo'"),false);
  assert.equal(await val("select has_function_privilege('authenticated','public.salvar_minhas_aptidoes(uuid,jsonb,jsonb)','execute')"),false);
  assert.equal(await val("select genesis_private.validar_dados_pessoa(dados)::text from genesis_private.autocadastros where solicitacao_id='"+id+"'"),'1990-01-01');
  await run(migration);
  assert.deepEqual(await rows('select * from genesis_private.catalogo_aptidoes order by id'),finalCatalog);
  assert.deepEqual(await identities(),original);
  console.log('OK reversão e reaplicação sem perda: catálogo, fichas, seleções, permissões existentes e histórico preservados');

} finally {
  await db.close();
}
