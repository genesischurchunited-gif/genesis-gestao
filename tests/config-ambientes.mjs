// CDX-02 · Seleção de ambientes: produção só nos domínios oficiais autorizados; desconhecidos não conectam.
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import vm from 'node:vm';
const source=await readFile(new URL('../public/config.js',import.meta.url),'utf8');
const resolve=hostname=>{const window={};vm.runInNewContext(source,{window,location:{hostname}});return window.genesisConfig;};
const casos=[
  ['genesis-gestao.pages.dev','producao'],
  ['GENESIS-GESTAO.pages.dev','producao'],
  ['homologacao-adendo-15.genesis-gestao.pages.dev','homologacao'],
  ['abc123.genesis-gestao.pages.dev','homologacao'],
  ['genesis-gestao.pages.dev.exemplo.com','desconhecido'],
  ['falso-genesis-gestao.pages.dev','desconhecido'],
  ['a.b.genesis-gestao.pages.dev','desconhecido'],
  ['localhost','desconhecido'],
  ['127.0.0.1','desconhecido'],
  ['outro-projeto.pages.dev','desconhecido'],
  ['','desconhecido']
];
for(const [host,ambiente] of casos){
  const c=resolve(host);
  assert.equal(c.ambiente,ambiente,host);
  assert.ok(Object.isFrozen(c));
  if(ambiente==='producao')assert.match(c.endpoint,/qhofpjdqbirwbpdiffnk/);
  else assert.doesNotMatch(String(c.endpoint),/qhofpjdqbirwbpdiffnk/,'produção nunca fora do domínio oficial: '+host);
  if(ambiente==='homologacao')assert.match(c.endpoint,/parpcubvauslnoxszdis/);
  if(ambiente==='desconhecido')assert.equal(c.endpoint,null);
}
console.log('CDX-02 · ambientes: produção só no domínio oficial; prévias em homologação; '+casos.filter(c=>c[1]==='desconhecido').length+' endereços desconhecidos sem conexão: OK');
