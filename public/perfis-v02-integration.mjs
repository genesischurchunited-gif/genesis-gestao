// Adapter for future authenticated RPC boundary. NOT loaded by product.
// Transport must be authenticated server RPC; never send actor, session_ok, mode or TOTP flags.
export function createPerfisAdapter(rpc, {newId=()=>crypto.randomUUID()}={}) {
  let revision=null, pending=null, generation=0;
  const invalidate=()=>{revision=null;pending=null;generation++};
  async function context(){
    invalidate();const g=generation;
    const v=await rpc('perfis_v02_contexto',{});
    if(g!==generation)throw Error('Contexto alterado');
    if(v?.allowed!==true||!Number.isSafeInteger(v.revision)||!Array.isArray(v.profiles)||!Array.isArray(v.groups)||!Array.isArray(v.people)){invalidate();throw Error('Contexto indisponível')}
    revision=v.revision;return v;
  }
  async function preview(commands,reason){
    if(revision===null||!Array.isArray(commands)||!commands.length||!reason?.trim())throw Error('Revisão e justificativa necessárias');
    pending=null;const g=++generation;
    // Only immutable operation IDs, targets and draft; no authority boolean from browser.
    const op=newId(), draft=JSON.parse(JSON.stringify(commands)), expected=revision;
    const p=await rpc('perfis_v02_previa',{operation:op,expected,reason:reason.trim(),commands:draft});
    if(g!==generation||p?.operation!==op||p?.expected_revision!==expected||p?.allowed!==true||typeof p.token!=='string'||!p.token)throw Error('Prévia inválida');
    pending={op,token:p.token,expected,reason:reason.trim(),commands:draft,g};return p;
  }
  async function commit(){
    if(!pending)throw Error('Prévia necessária');
    const p=pending;pending=null;
    try {
      const result=await rpc('perfis_v02_confirmar',{operation:p.op,expected:p.expected,reason:p.reason,commands:p.commands,token:p.token});
      if(p.g!==generation||result?.operation!==p.op||result?.committed!==true)throw Error('Confirmação não comprovada');
      invalidate();return result;
    } catch(e){invalidate();throw e}
  }
  return {context,preview,commit,invalidate,cancel:()=>{pending=null;generation++}};
}

// Candidate-only entry point. No route or script registration in the product.
// A fresh context is mandatory before the pre-existing visual component mounts.
export async function mountIntegratedPerfis(root, transport, opts) {
 const adapter=createPerfisAdapter(transport,opts);
 try {
  const view=await adapter.context();
  window.mountPerfisPermissoes(root,view,adapter);
  return {invalidate:()=>{adapter.invalidate();root.replaceChildren()}};
 } catch(e) {
  adapter.invalidate();
  const p=document.createElement('p');p.textContent='Perfis e permissões indisponível neste contexto.';root.replaceChildren(p);
  return {invalidate:()=>root.replaceChildren()};
 }
}
