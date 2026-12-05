// REQ-AGENDA-CELEBRACAO-SEM-NULL-20261206: no DOM, append/replaceChildren(null) escreve o texto "null".
// Varre public/ e reprova chamada DOM com null condicional como argumento de topo.
import {readdirSync,readFileSync,statSync} from 'node:fs';
import {join} from 'node:path';
const files=[];
const walk=d=>{for(const f of readdirSync(d)){const p=join(d,f);if(statSync(p).isDirectory())walk(p);else if(f.endsWith('.js')&&!p.includes('vendor'))files.push(p);}};
walk(new URL('../public',import.meta.url).pathname);
const falhas=[];
for(const f of files){
  const src=readFileSync(f,'utf8');const re=/\.(replaceChildren|append|prepend|before|after)\(/g;let m;
  while((m=re.exec(src))){
    let i=m.index+m[0].length,d=1;const s=i;while(d&&i<src.length){const c=src[i];if('([{'.includes(c))d++;else if(')]}'.includes(c))d--;i++;}
    let depth=0,top='';for(const c of src.slice(s,i-1)){if('([{'.includes(c))depth++;else if(')]}'.includes(c))depth--;else if(depth===0)top+=c;}
    if(/(\?|:)\s*null\b/.test(top))falhas.push(f+':'+src.slice(0,m.index).split('\n').length);
  }
}
// O detector reprova o padrão antigo (controle positivo).
const controle="x.replaceChildren(...a.map(f),a.length?null:el('p'))";
if(!/(\?|:)\s*null\b/.test(controle.replace(/\([^()]*\)/g,'')))throw Error('detector inválido');
if(falhas.length){console.error('null passado ao DOM:',falhas.join(', '));process.exit(1);}
console.log('sem-null-dom: OK ('+files.length+' arquivos)');
