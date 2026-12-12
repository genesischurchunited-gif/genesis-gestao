// Disposable native PostgreSQL via extracted package, no remote DB or TCP.
import {mkdtemp, mkdir, rm, readFile, writeFile} from 'node:fs/promises';
import {tmpdir, userInfo} from 'node:os';
import {join, resolve} from 'node:path';
import {execFileSync} from 'node:child_process';
import {pathToFileURL} from 'node:url';
import {createServer} from 'node:net';
import {randomBytes} from 'node:crypto';
const bin=process.env.PA_PG_BIN, mod=process.env.PA_PG_CLIENT;
if(!bin||!mod)throw Error('PA_PG_BIN and PA_PG_CLIENT required');
const {default:pg}=await import(pathToFileURL(resolve(mod)).href);
const tmp=await mkdtemp(join(tmpdir(),'pa-native-')), db=join(tmp,'db'), socket=join(tmp,'socket');
const cli=(name,args)=>execFileSync(join(bin,name),args,{env:{PATH:process.env.PATH,HOME:tmp,LANG:'C',LC_ALL:'C'},stdio:'pipe'});
const loopback=process.env.PA_LOOPBACK==='1';
const password=loopback?randomBytes(24).toString('hex'):undefined;
const port=loopback?await new Promise((resolve,reject)=>{const s=createServer();s.on('error',reject);s.listen(0,'127.0.0.1',()=>{const p=s.address().port;s.close(()=>resolve(p))})}):5432;
const connect=async()=>{const c=new pg.Client({host:loopback?'127.0.0.1':socket,port,user:'postgres',password,database:'postgres',ssl:false,connectionTimeoutMillis:5000});await c.connect();return c};
const clients=[];
let started=false;
const sql=async(name)=>(await readFile(new URL(name,import.meta.url),'utf8')).replace(/^\\set.*$/mg,'');
const call=(c,actor,target)=>c.query("select pa_v02.mutate($1,true,true,true,6,gen_random_uuid(),'concurrent fixture',jsonb_build_array(jsonb_build_object('verb','revoke','id',$2::text)))",[actor,target]);
try{
 await mkdir(socket,{mode:0o700});
 const pwfile=join(tmp,'ephemeral');if(loopback)await writeFile(pwfile,password+'\n',{mode:0o600});
 cli('initdb',['-U','postgres','-D',db,'-A',loopback?'scram-sha-256':'trust','--no-locale','--encoding=UTF8',...(loopback?['--pwfile='+pwfile]:[])]);if(loopback)await rm(pwfile);
 cli('pg_ctl',['-D',db,'-l',join(tmp,'pg.log'),'-o',loopback?"-c listen_addresses=127.0.0.1 -c unix_socket_directories='' -p "+port:"-c listen_addresses='' -c unix_socket_directories='"+socket+"'",'start']);started=true;
 const a=await connect(), b=await connect();clients.push(a,b);
 console.log('ENGINE',(await a.query('select version()')).rows[0].version);

const assert=(await import('node:assert/strict')).default;
await a.query("-- Test substitutes ONLY: not Supabase Auth, no account or remote DB.\ncreate schema auth;\ncreate schema genesis_private;\ncreate table auth.sessions(id uuid primary key,user_id uuid not null,not_after timestamptz);\ncreate function auth.uid() returns uuid language sql stable as $$ select nullif(current_setting('pa.fixture.actor',true),'')::uuid $$;\ncreate function auth.jwt() returns jsonb language sql stable as $$ select jsonb_build_object('session_id',current_setting('pa.fixture.session',true),'aal',current_setting('pa.fixture.aal',true),'amr',jsonb_build_array(jsonb_build_object('method','totp','timestamp',current_setting('pa.fixture.amr',true)))) $$;\ncreate table genesis_private.usuarios(usuario_id uuid primary key,auth_user_id uuid,ativo boolean);\ninsert into genesis_private.usuarios values ('00000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000001',true);\ninsert into auth.sessions values ('90000000-0000-0000-0000-000000000001','00000000-0000-0000-0000-000000000001',now()+interval '1 day'),('90000000-0000-0000-0000-000000000002','00000000-0000-0000-0000-000000000002',now()+interval '1 day');\ncreate table genesis_private.sessoes_reforcadas(sessao_id uuid primary key,verificada_em timestamptz,atividade_em timestamptz);\ncreate function genesis_private.ator() returns uuid language sql stable as $$ select usuario_id from genesis_private.usuarios where auth_user_id=auth.uid() and ativo $$;\ncreate function genesis_private.sessao_elegivel_para_modo() returns uuid language sql stable as $$ select id from auth.sessions where id::text=auth.jwt()->>'session_id' and user_id=auth.uid() and not_after>statement_timestamp() and auth.jwt()->>'aal' in ('aal1','aal2') $$;\ncreate function genesis_private.modo_genesiano_ativo() returns boolean language sql stable as $$ select coalesce(current_setting('pa.fixture.gestao',true),'')<>'1' $$;\nCREATE OR REPLACE FUNCTION genesis_private.exigir_totp_recente()\n RETURNS void\n LANGUAGE plpgsql\n SECURITY DEFINER\n SET search_path TO ''\nAS $function$\ndeclare\n  sessao uuid;\n  agora timestamptz := statement_timestamp();\n  verificada timestamptz;\nbegin\n  if auth.jwt()->>'aal' = 'aal2' then\n    select s.id into sessao\n    from auth.sessions s\n    where s.id::text = auth.jwt()->>'session_id' and s.user_id = auth.uid()\n      and (s.not_after is null or s.not_after > agora);\n\n    select to_timestamp(max((metodo->>'timestamp')::bigint)) into verificada\n    from jsonb_array_elements(coalesce(auth.jwt()->'amr', '[]'::jsonb)) metodo\n    where metodo->>'method' = 'totp' and metodo->>'timestamp' ~ '^[0-9]{1,12}$';\n  end if;\n\n  if sessao is not null and verificada <= agora\n    and verificada > agora - interval '4 hours' then\n    insert into genesis_private.sessoes_reforcadas as atual (sessao_id, verificada_em, atividade_em)\n    select sessao, verificada, agora\n    where verificada > agora - interval '30 minutes'\n      or exists (select 1 from genesis_private.sessoes_reforcadas r where r.sessao_id = sessao)\n    on conflict (sessao_id) do update\n      set verificada_em = excluded.verificada_em,\n          atividade_em = greatest(atual.atividade_em, excluded.atividade_em)\n      where (excluded.verificada_em > atual.verificada_em\n               and excluded.verificada_em > agora - interval '30 minutes')\n         or (excluded.verificada_em = atual.verificada_em\n               and atual.atividade_em > agora - interval '30 minutes');\n\n    if found then return; end if;\n  end if;\n\n  raise exception 'Confirme o código do autenticador para continuar'\n    using errcode = '42501', detail = 'GENESIS_TOTP_REQUIRED';\nend;\n$function$\n;\n");
await a.query("create table public.campus(campus_id uuid primary key,ativo boolean);create table public.componentes_institucionais(componente_id uuid primary key,ativo boolean)");
// Catálogo focal, SOL f7d281a. Sem reprodução de defaults/constraints não observados.
await a.query(`create role anon; create role authenticated; create role service_role;
create table genesis_private.eventos_auditoria (
 evento_id uuid, ator_usuario_id uuid, campus_id uuid, campus_destino_id uuid,
 registro_id uuid, operacao_id uuid, entidade text, acao text, resultado text,
 versao_contrato text, ocorrido_em timestamptz, hash_comando bytea, detalhes jsonb
);
alter table genesis_private.eventos_auditoria enable row level security;
CREATE OR REPLACE FUNCTION genesis_private.auditar(acao text, op uuid, dados jsonb, entidade text, registro uuid, origem uuid, destino uuid) RETURNS void LANGUAGE sql SECURITY DEFINER SET search_path TO '' AS $function$ insert into genesis_private.eventos_auditoria (ator_usuario_id,acao,operacao_id,hash_comando,entidade,registro_id,campus_id,campus_destino_id) values (genesis_private.ator(),acao,op,sha256(convert_to(dados::text,'UTF8')),entidade,registro,origem,destino) $function$;
revoke all on schema genesis_private from public,anon,authenticated,service_role;
revoke all on function genesis_private.auditar(text,uuid,jsonb,text,uuid,uuid,uuid) from public,anon,authenticated,service_role;
revoke all on genesis_private.eventos_auditoria from public,anon,authenticated,service_role;`);
await a.query(await sql('instalar-inativo.sql'));
const events=async()=> (await a.query('select count(*)::int n from genesis_private.eventos_auditoria')).rows[0].n;
assert.equal(await events(),0);
await a.query(await sql('reverter-sem-uso.sql'));assert.equal(await events(),0);
await a.query(await sql('instalar-inativo.sql'));
const op='00000000-0000-0000-0000-000000000001', target='00000000-0000-0000-0000-000000000002', session='90000000-0000-0000-0000-000000000001';
const actor='10000000-0000-0000-0000-000000000001';
await a.query('update genesis_private.usuarios set usuario_id=$1 where auth_user_id=$2',[actor,op]);
await a.query('insert into genesis_private.usuarios values($1,$1,true)',[target]);
await a.query("insert into pa_v02.scope(id,kind) values('U','united');insert into pa_v02.profile(id,kind,owner_scope) values('M','master','U');update pa_v02.state set enabled=true;create role teste_local;grant usage on schema pa_v02 to teste_local;grant execute on function pa_v02.aplicar_ato_inaugural() to teste_local");
await a.query("insert into pa_v02.mandato_inaugural values('954415a',$1,$2,now()+interval '1 hour',now()-interval '1 minute',$3,'parpcubvauslnoxszdis',sha256('fixture'::bytea),false,false)",[op,target,session]);
await a.query("insert into pa_v02.custodia_inaugural select ato,sha256(convert_to(jsonb_build_array(ato,projeto,operadora,titular,sessao,extract(epoch from inicio),extract(epoch from vence),encode(evidencia,'hex'))::text,'UTF8')) from pa_v02.mandato_inaugural");
await b.query('set role teste_local');
await b.query("select set_config('pa.fixture.actor',$1,false),set_config('pa.fixture.session',$2,false),set_config('pa.fixture.aal','aal2',false),set_config('pa.fixture.amr',$3,false),set_config('pa.fixture.gestao','1',false)",[op,session,String(Math.floor(Date.now()/1000)-2)]);
const run=()=>b.query('select pa_v02.aplicar_ato_inaugural() id');
await a.query("alter table genesis_private.eventos_auditoria add constraint falha_local check(false)");
await assert.rejects(run,e=>e.code==='23514'&&e.constraint==='falha_local');
for(const t of ['assignment','canonical_origin','prova_titular','journal','recibo_inaugural_homologa'])assert.equal((await a.query('select count(*)::int n from pa_v02.'+t)).rows[0].n,0);
assert.equal(await events(),0);
assert.equal((await a.query('select revision from pa_v02.state')).rows[0].revision,'0');
await a.query('alter table genesis_private.eventos_auditoria drop constraint falha_local');
await b.query('begin');await run();await b.query('rollback');assert.equal(await events(),0);
const id=(await run()).rows[0].id;assert.equal((await run()).rows[0].id,id);
assert.equal(await events(),1);
assert.equal((await a.query(`select count(*)::int n from genesis_private.eventos_auditoria e
join pa_v02.journal j on j.op=e.operacao_id and j.actor=e.ator_usuario_id
join pa_v02.recibo_inaugural_homologa r on r.referencia_auditoria=j.op
join pa_v02.assignment x on x.id=e.registro_id
where e.operacao_id=$1 and e.registro_id=$1 and e.ator_usuario_id=$2 and r.operador_auth=$3 and r.sessao_operador=$4 and r.beneficiario_auth=$5 and x.person=$5
and e.acao='master_inaugural' and e.entidade='assignment' and e.campus_id is null and e.campus_destino_id is null
and e.hash_comando=sha256(convert_to(j.command::text,'UTF8'))`,[id,actor,op,session,target])).rows[0].n,1);
console.log('PASS native observed audit: installation/reverse silent; forced audit failure fully atomic; explicit rollback; derived internal actor distinct from auth ID; operation, assignment, session, receipt, hash and single event on retry.');
}catch(e){
 console.error('NATIVE FAIL',e.message,e.code);try{console.error((await readFile(join(tmp,'pg.log'),'utf8')).slice(-2500))}catch{};process.exitCode=1;
}finally{
 for(const c of clients){try{await c.query('rollback');await c.end()}catch{}}
 if(started)try{cli('pg_ctl',['-D',db,'-m','immediate','stop'])}catch{}
 await rm(tmp,{recursive:true,force:true});
}
