'use strict';
// Isolamento de ambientes (Etapa 01): o domínio oficial usa somente o projeto de produção;
// prévias do Cloudflare Pages (*.genesis-gestao.pages.dev) usam somente o projeto de homologação.
// Nenhuma branch precisa editar este arquivo para publicar em homologação.
(()=>{
  const host=location.hostname;
  const homologacao=host.endsWith('.genesis-gestao.pages.dev');
  window.genesisConfig=Object.freeze(homologacao
    ?{endpoint:'https://parpcubvauslnoxszdis.supabase.co',key:'sb_publishable_mEsVySJOpQZL4g7L7lIZow_s-XefoI7',ambiente:'homologacao'}
    :{endpoint:'https://qhofpjdqbirwbpdiffnk.supabase.co',key:'sb_publishable_8ejNEwWkX4Z2Sn8wrB9_bQ_Geco0GbV',ambiente:'producao'});
})();
