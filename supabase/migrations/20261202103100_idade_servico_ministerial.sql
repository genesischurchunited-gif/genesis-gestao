-- Adendo de 02/12/2026, seção 19. As idades dizem respeito à atuação nas equipes.
alter table public.componentes_institucionais
  add column idade_minima_servico smallint
  check (idade_minima_servico between 0 and 120);

update public.componentes_institucionais c
set idade_minima_servico = regra.idade
from (values
  ('worship', 12), ('intercessao', 12), ('arte', 10),
  ('voluntarios', 12), ('midia', 12), ('gourmet', 14), ('store', 16),
  ('connect', 14), ('trilha', 18), ('batismo', 18), ('gc', 18),
  ('one', 18), ('homens', 18), ('mulheres', 18), ('kids', 14), ('teens', 16), ('burning', 16),
  ('lucas', 18), ('amor', 14), ('fe', 14), ('escola', 16),
  ('zeladoria', 16), ('secretaria', 18), ('tesouraria', 18)
) as regra(codigo, idade)
join public.eixos e on true
join public.organizacoes o on o.organizacao_id = e.organizacao_id and o.codigo = 'united'
where c.eixo_id = e.eixo_id and c.codigo = regra.codigo;
