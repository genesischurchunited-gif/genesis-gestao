insert into genesis_private.impactos_processos(
  regra_codigo,processo,alteracao,documento,versao_anterior,nova_versao,responsavel_revisao,data_alteracao
)
select valores.codigo,valores.processo,valores.alteracao,'Adendo 14 · Revisão visual', '0.5.5','0.5.6','A designar',date '2026-12-03'
from (values
  ('agenda-institucional','Fluxo da Agenda institucional','Revisar o calendário mensal, o dia selecionado e a classificação de visibilidade.'),
  ('mapa-institucional','Mapa Institucional','Revisar organograma, acesso aos detalhes dos componentes e exportação completa do campus.'),
  ('comunicacao','Comunicação','Revisar a navegação por área, a consulta de necessidades e os detalhes de demandas.')
) valores(codigo,processo,alteracao)
where not exists(
  select 1 from genesis_private.impactos_processos i where i.regra_codigo=valores.codigo and i.nova_versao='0.5.6'
);
