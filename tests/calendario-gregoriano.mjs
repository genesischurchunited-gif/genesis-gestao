// CO-0007 V04 · datas sempre no calendário civil (gregoriano) com algarismos latinos,
// independentemente da preferência de calendário do aparelho (ex.: 01/12/2026 = "21 de Kislev de 5787" no hebraico).
import assert from 'node:assert/strict';
import {readdir,readFile} from 'node:fs/promises';
import {join} from 'node:path';

async function files(dir){
  const out=[];
  for(const entry of await readdir(dir,{withFileTypes:true})){
    const path=join(dir,entry.name);
    if(entry.isDirectory()){if(entry.name!=='vendor')out.push(...await files(path));}
    else if(entry.name.endsWith('.js'))out.push(path);
  }
  return out;
}
const calls=[];
for(const file of await files('public')){
  const text=await readFile(file,'utf8');
  for(const match of text.matchAll(/(Intl\.DateTimeFormat|toLocaleDateString|toLocaleTimeString|toLocaleString)\(([^,)]*)/g)){
    if(match[1]==='toLocaleString'&&!/^\s*'/.test(match[2])&&match[2].trim()==='')continue;
    calls.push([file,match[1],match[2].trim()]);
  }
}
assert.ok(calls.length>=20,'chamadas de data encontradas: '+calls.length);
const fora=calls.filter(([, ,locale])=>!/^'[a-z]{2}-[A-Z]{2}-u-ca-gregory-nu-latn'$/.test(locale));
assert.deepEqual(fora,[],'toda data formatada explicitamente no calendário gregoriano');
const data=new Date('2026-12-01T12:00:00Z');
assert.equal(new Intl.DateTimeFormat('pt-BR-u-ca-gregory-nu-latn',{timeZone:'UTC',dateStyle:'long'}).format(data),'1 de dezembro de 2026');
assert.match(new Intl.DateTimeFormat('pt-BR-u-ca-hebrew',{timeZone:'UTC',dateStyle:'long'}).format(data),/Kislev/,'referência: o hebraico produz Kislev');
console.log('CO-0007 V04 · '+calls.length+' formatações de data no calendário gregoriano, sem calendário hebraico: OK');
