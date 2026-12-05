'use strict';
// Gerador de QR Code local (ISO/IEC 18004): modo byte, correção M, versões 1–10, escolha de máscara por penalidade.
// Sem dependências externas nem serviços de terceiros (CSP 'self', custo R$ 0).
(()=>{
  const EC_M=[[10,1],[16,1],[26,1],[18,2],[24,2],[16,4],[18,4],[22,2,2],[22,3,2],[26,4,1]];
  // [ecPorBloco, blocosGrupo1, blocosGrupo2?] e capacidade total de palavras por versão
  const TOTAL=[26,44,70,100,134,172,196,242,292,346];
  const ALIGN=[[],[6,18],[6,22],[6,26],[6,30],[6,34],[6,22,38],[6,24,42],[6,26,46],[6,28,50]];
  const EXP=new Array(512),LOG=new Array(256);
  for(let i=0,x=1;i<255;i++){EXP[i]=x;LOG[x]=i;x<<=1;if(x&256)x^=0x11d;}
  for(let i=255;i<512;i++)EXP[i]=EXP[i-255];
  const mul=(a,b)=>a&&b?EXP[LOG[a]+LOG[b]]:0;
  function generator(n){let g=[1];for(let i=0;i<n;i++){const r=new Array(g.length+1).fill(0);g.forEach((c,j)=>{r[j]^=c;r[j+1]^=mul(c,EXP[i]);});g=r;}return g;}
  function ecc(data,n){const g=generator(n),r=data.concat(new Array(n).fill(0));
    for(let i=0;i<data.length;i++){const f=r[i];if(f)for(let j=0;j<g.length;j++)r[i+j]^=mul(g[j],f);}return r.slice(data.length);}
  function blocks(v){const [ec,g1,g2=0]=EC_M[v-1];const total=TOTAL[v-1],n=g1+g2,dataTotal=total-ec*n;
    const short=Math.floor(dataTotal/n);const list=[];for(let i=0;i<n;i++)list.push(short+(i>=n-(dataTotal%n)?1:0));return {ec,list,dataTotal};}
  function encode(text){
    const bytes=[...new TextEncoder().encode(text)];
    let v=1;for(;v<=10;v++){const cap=blocks(v).dataTotal*8;if(4+(v<10?8:16)+bytes.length*8<=cap)break;}
    if(v>10)throw Error('Endereço longo demais para o QR Code');
    const {ec,list,dataTotal}=blocks(v);
    const bits=[];const put=(val,len)=>{for(let i=len-1;i>=0;i--)bits.push((val>>>i)&1);};
    put(4,4);put(bytes.length,v<10?8:16);bytes.forEach(b=>put(b,8));
    put(0,Math.min(4,dataTotal*8-bits.length));while(bits.length%8)bits.push(0);
    const data=[];for(let i=0;i<bits.length;i+=8)data.push(parseInt(bits.slice(i,i+8).join(''),2));
    for(let pad=0xec;data.length<dataTotal;pad^=0xec^0x11)data.push(pad);
    const dataBlocks=[];let k=0;list.forEach(len=>{dataBlocks.push(data.slice(k,k+len));k+=len;});
    const ecBlocks=dataBlocks.map(b=>ecc(b,ec));
    const out=[];const max=Math.max(...list);
    for(let i=0;i<max;i++)dataBlocks.forEach(b=>{if(i<b.length)out.push(b[i]);});
    for(let i=0;i<ec;i++)ecBlocks.forEach(b=>out.push(b[i]));
    return {v,codewords:out};
  }
  function matrix(text){
    const {v,codewords}=encode(text),size=v*4+17;
    const m=Array.from({length:size},()=>new Array(size).fill(null)),fixed=Array.from({length:size},()=>new Array(size).fill(false));
    const set=(r,c,val)=>{if(r>=0&&c>=0&&r<size&&c<size){m[r][c]=val;fixed[r][c]=true;}};
    const finder=(r,c)=>{for(let i=-1;i<=7;i++)for(let j=-1;j<=7;j++){
      const on=i>=0&&i<=6&&j>=0&&j<=6&&(i===0||i===6||j===0||j===6||(i>=2&&i<=4&&j>=2&&j<=4));set(r+i,c+j,on);}};
    finder(0,0);finder(0,size-7);finder(size-7,0);
    for(let i=8;i<size-8;i++){set(6,i,i%2===0);set(i,6,i%2===0);}
    const al=ALIGN[v-1];
    const last=al.length-1;
    al.forEach((r,ri)=>al.forEach((c,ci)=>{if((ri===0&&ci===0)||(ri===0&&ci===last)||(ri===last&&ci===0))return;for(let i=-2;i<=2;i++)for(let j=-2;j<=2;j++)set(r+i,c+j,Math.max(Math.abs(i),Math.abs(j))!==1);}));
    set(size-8,8,true);
    for(let i=0;i<9;i++){if(!fixed[8][i])fixed[8][i]=true;if(!fixed[i][8])fixed[i][8]=true;}
    for(let i=0;i<8;i++){fixed[8][size-1-i]=true;fixed[size-1-i][8]=true;}
    if(v>=7){for(let i=0;i<6;i++)for(let j=0;j<3;j++){fixed[i][size-11+j]=true;fixed[size-11+j][i]=true;}}
    const bits=[];codewords.forEach(b=>{for(let i=7;i>=0;i--)bits.push((b>>>i)&1);});
    let idx=0;
    for(let right=size-1;right>=1;right-=2){
      if(right===6)right=5;
      for(let vert=0;vert<size;vert++)for(let j=0;j<2;j++){
        const c=right-j,upward=((right+1)&2)===0,r=upward?size-1-vert:vert;
        if(!fixed[r][c]){m[r][c]=idx<bits.length?bits[idx]===1:false;idx++;}
      }
    }
    const masks=[(r,c)=>(r+c)%2===0,(r)=>r%2===0,(r,c)=>c%3===0,(r,c)=>(r+c)%3===0,(r,c)=>(Math.floor(r/2)+Math.floor(c/3))%2===0,
      (r,c)=>(r*c)%2+(r*c)%3===0,(r,c)=>((r*c)%2+(r*c)%3)%2===0,(r,c)=>((r+c)%2+(r*c)%3)%2===0];
    function bch(data,poly,len){let d=data<<len;const top=Math.floor(Math.log2(poly));for(let i=Math.floor(Math.log2(d));i>=top;i--)if(d&(1<<i))d^=poly<<(i-top);return d;}
    function draw(mask){
      const g=m.map((row,r)=>row.map((val,c)=>fixed[r][c]?val:(val!==masks[mask](r,c))));
      const fmt=((0<<3|mask)<<10|bch(0<<3|mask,0x537,10))^0x5412; // nível M = 00
      const bit=i=>((fmt>>>i)&1)===1;
      for(let i=0;i<=5;i++)g[i][8]=bit(i);
      g[7][8]=bit(6);g[8][8]=bit(7);g[8][7]=bit(8);
      for(let i=9;i<15;i++)g[8][14-i]=bit(i);
      for(let i=0;i<8;i++)g[8][size-1-i]=bit(i);
      for(let i=8;i<15;i++)g[size-15+i][8]=bit(i);
      g[size-8][8]=true;
      if(v>=7){const ver=v<<12|bch(v,0x1f25,12);for(let i=0;i<18;i++){const b=((ver>>>i)&1)===1,a=Math.floor(i/3),c=size-11+i%3;g[a][c]=b;g[c][a]=b;}}
      return g;
    }
    function penalty(g){let p=0;const n=size;
      for(let r=0;r<n;r++)for(const line of [g[r],g.map(row=>row[r])]){let run=1;
        for(let c=1;c<n;c++){if(line[c]===line[c-1]){run++;if(run===5)p+=3;else if(run>5)p++;}else run=1;}
        const s=line.map(x=>x?1:0).join('');p+=40*((s.match(/(?=10111010000|00001011101)/g)||[]).length);}
      for(let r=0;r<n-1;r++)for(let c=0;c<n-1;c++){const x=g[r][c];if(x===g[r+1][c]&&x===g[r][c+1]&&x===g[r+1][c+1])p+=3;}
      const dark=g.flat().filter(Boolean).length;p+=Math.floor(Math.abs(dark*20-n*n*10)/(n*n))*10;return p;}
    let best,score=Infinity;for(let k=0;k<8;k++){const g=draw(k),s=penalty(g);if(s<score){score=s;best=g;}}
    return best;
  }
  // SVG com margem de 4 módulos; preto institucional sobre branco para leitura garantida.
  function svg(text,{size=256,title='QR Code'}={}){
    const g=matrix(text),n=g.length,q=4,total=n+q*2;
    let path='';g.forEach((row,r)=>row.forEach((on,c)=>{if(on)path+='M'+(c+q)+' '+(r+q)+'h1v1h-1z';}));
    const ns='http://www.w3.org/2000/svg',el=document.createElementNS(ns,'svg');
    el.setAttribute('viewBox','0 0 '+total+' '+total);el.setAttribute('width',size);el.setAttribute('height',size);
    el.setAttribute('role','img');el.setAttribute('aria-label',title);el.setAttribute('shape-rendering','crispEdges');
    const bg=document.createElementNS(ns,'rect');bg.setAttribute('width',total);bg.setAttribute('height',total);bg.setAttribute('fill','#fff');
    const fg=document.createElementNS(ns,'path');fg.setAttribute('d',path);fg.setAttribute('fill','#111');
    el.append(bg,fg);return el;
  }
  window.genesisQr={matrix,svg};
})();
