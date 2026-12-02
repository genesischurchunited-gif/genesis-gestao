insert into genesis_private.impactos_processos (
  regra_codigo, processo, alteracao, documento, versao_anterior, nova_versao,
  responsavel_revisao, data_alteracao
) values (
  'jornada-acolhimento', 'Jornada Oficial de Acolhimento',
  'A jornada passou a estar disponível no Mapa Institucional. Verificar a referência e os documentos vinculados antes da publicação institucional.',
  'Fluxograma da Jornada Oficial de Acolhimento', '0.5.0-rc.4', '0.5.0-rc.5', 'A designar', date '2026-12-02'
) on conflict (regra_codigo, processo, nova_versao) do nothing;
