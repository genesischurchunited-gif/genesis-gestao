import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {randomUUID} from 'node:crypto';
import {PGlite} from '@electric-sql/pglite';
import {approvalFunctions} from './approval-source.mjs';
const db=new PGlite();
const read=path=>readFile(new URL(path,import.meta.url),'utf8');
const val=async(q,p=[])=>Object.values((await db.query(q,p)).rows[0])[0];
try {
  await db.exec(await read('./aptidoes-fixture.sql')+await read('../../migrations/20261208183733_obrigatorios_autocadastro_publico.sql')
    +await read('./approval-fixture.sql')+approvalFunctions(await read('../../migrations/20261129210922_pessoas_autocadastro.sql')));
  for(const expected of JSON.parse(await read('./approval-contract.json'))){
    const result=await db.query(`select pg_get_userbyid(p.proowner) owner,p.prosecdef "securityDefiner",p.proconfig config,
      (select jsonb_agg(g order by g) from (select case when a.grantee=0 then 'PUBLIC' else pg_get_userbyid(a.grantee) end g
       from aclexplode(coalesce(p.proacl,acldefault('f',p.proowner))) a where a.privilege_type='EXECUTE') acl) acl
      from pg_proc p where p.oid=to_regprocedure($1)`,[expected.signature]);
    const {signature,...contract}=expected;
    assert.deepEqual(result.rows[0],contract,signature);
  }
  await db.exec(await read('../../migrations/20261209150000_catalogo_aptidoes_v01.sql'));
  const campus=await val("select campus_id from public.campus where codigo='bahia'");
  const rio=await val("select campus_id from public.campus where codigo='rio'");
  const visitor=randomUUID(), request=randomUUID(), operation=randomUUID();
  await db.query("insert into auth.users(id,email,email_confirmed_at) values($1,'visitante@example.invalid',now())",[visitor]);
  const term=await val("select termo_id from genesis_private.termos_lgpd");
  const ficha={nome:'Pessoa fictícia focal',nascimento:'1990-01-01',sexo:'feminino',estado_civil:'solteiro',
    tipo_documento:'Cédula',documento:'FCT5656',pais_residencia:'BR',cep:'44000000',email_contato:'visitante@example.invalid',
    escolaridade:'Mestrado',como_conheceu:'Instagram',batismo_declarado:'Não',aptidoes_ids:['canto']};
  await db.query(`insert into genesis_private.autocadastros(solicitacao_id,autor_auth_id,campus_id,operacao_id,dados,termo_sistema)
    values($1,$2,$3,$4,$5,$6)`,[request,visitor,campus,randomUUID(),JSON.stringify(ficha),term]);
  async function actor(target,{mode=true,expired=false,revoked=false,papel='admin_campus'}={}){
    const sub=randomUUID(), session_id=randomUUID(), id=randomUUID();
    await db.query("insert into auth.users(id,email,email_confirmed_at) values($1,$2,now())",[sub,sub+'@example.invalid']);
    await db.query("insert into auth.sessions values($1,$2,case when $3::boolean then now()-interval '1 minute' end)",[session_id,sub,expired]);
    await db.query("insert into genesis_private.usuarios(usuario_id,auth_user_id,ativo) values($1,$2,true)",[id,sub]);
    await db.query(`insert into genesis_private.atribuicoes_acesso(usuario_id,campus_id,escopo,papel,revogado_em)
      values($1,$2,'campus',$3,case when $4::boolean then now() end)`,[id,target,papel,revoked]);
    if(mode) await db.query("insert into genesis_private.sessoes_modo_gestao values($1)",[session_id]);
    return {sub,session_id,aal:'aal1'};
  }
  const allowed=await actor(campus);
  const denied=[await actor(rio),await actor(campus,{mode:false}),await actor(campus,{revoked:true}),
    await actor(campus,{expired:true}),await actor(campus,{papel:'operador'}),{...allowed,session_id:randomUUID()}];
  async function rpc(claims, approve=true){
    await db.query("select set_config('request.jwt.claims',$1,false)",[JSON.stringify(claims)]);
    await db.exec("set role authenticated");
    try{return await val("select public.revisar_autocadastro($1,$2,$3,$4)",[operation,request,campus,approve]);}
    finally{await db.exec("reset role");}
  }
  for(const identity of denied) await assert.rejects(rpc(identity),{code:'42501'});
  assert.equal(await val("select count(*)::int from genesis_private.eventos_auditoria"),0);
  assert.equal(await rpc(allowed),request);
  assert.equal(await rpc(allowed),request);
  await assert.rejects(rpc(allowed,false),{code:'22023'});
  const audit=await val(`select jsonb_build_object('count',count(*),'hash',bool_and(hash_comando=sha256(convert_to(jsonb_build_array($1::uuid,$2::uuid,true)::text,'UTF8'))),
   'campus',bool_and(campus_id=$2),'registro',bool_and(registro_id=$1),'op',bool_and(operacao_id=$3),'ator',bool_and(ator_usuario_id=(select usuario_id from genesis_private.usuarios where auth_user_id=$4)))
   from genesis_private.eventos_auditoria where acao='revisar_autocadastro'`,[request,campus,operation,allowed.sub]);
  assert.deepEqual(audit,{count:1,hash:true,campus:true,registro:true,op:true,ator:true});
  console.log('PASS: matriz de grants; seis negativas de autorização; sessão AAL1 válida; idempotência, parâmetros divergentes e auditoria SHA-256 com campus/ator.');
} finally {await db.close();}
