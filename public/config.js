'use strict';
// Isolamento de ambientes (Etapa 01; CDX-02 da revisão Codex de 05/12/2026).
// Produção somente nos domínios oficiais expressamente autorizados (lista fechada abaixo).
// Prévias do Cloudflare Pages (*.genesis-gestao.pages.dev) usam somente o projeto de homologação.
// Qualquer outro endereço (desconhecido, cópia, localhost, IP) não recebe configuração e não conecta a banco algum.
// Nenhuma branch precisa editar este arquivo para publicar em homologação.
(()=>{
  const host=location.hostname.toLowerCase();
  const producao=new Set(['genesis-gestao.pages.dev']);
  const homologacao=/^[a-z0-9-]+\.genesis-gestao\.pages\.dev$/.test(host);
  window.genesisConfig=Object.freeze(producao.has(host)
    ?{endpoint:'https://qhofpjdqbirwbpdiffnk.supabase.co',key:'sb_publishable_8ejNEwWkX4Z2Sn8wrB9_bQ_Geco0GbV',ambiente:'producao'}
    :homologacao
      ?{endpoint:'https://parpcubvauslnoxszdis.supabase.co',key:'sb_publishable_mEsVySJOpQZL4g7L7lIZow_s-XefoI7',ambiente:'homologacao'}
      :{endpoint:null,key:null,ambiente:'desconhecido'});
})();
