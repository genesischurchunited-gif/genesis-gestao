-- DIR-FECHAMENTO-ADORACAO-PRESENCA-20261207 §1 e DIR-DANCA-TEATRO-IDADE-20261208 · natureza e idade no catálogo. Somente leitura, rollback.
begin;
set local plpgsql.check_asserts=on;
do $test$ begin
  assert (select array_agg(c.codigo order by c.codigo) from public.componentes_institucionais c join public.eixos e using(eixo_id)
    where e.codigo='adoracao' and c.ativo and c.tipo='ministerio')
    = array['arte','danca','intercessao','teatro','worship_instrumental','worship_vocal'], 'seis ministérios com natureza ministerio';
  assert (select count(*) from public.componentes_institucionais where codigo in ('danca','teatro') and ativo and idade_minima_servico is null)=2,
    'Dança e Teatro sem idade mínima própria';
  assert (select idade_minima_servico from public.componentes_institucionais where codigo='arte')=10, 'Arte Profética mantém 10';
  assert (select idade_minima_servico from public.componentes_institucionais where codigo='intercessao')=12, 'Intercessão mantém 12';
  assert (select count(*) from public.componentes_institucionais where codigo='worship' and not ativo and tipo is null)=1, 'legado intocado';
  assert (select count(*) from public.componentes_institucionais where tipo='ministerio')=
         (select count(*) from public.componentes_institucionais where codigo in ('batismo','homens','mulheres','lucas'))+6, 'demais tipos intocados';
  raise notice 'TESTE_OK';
end $test$;
rollback;
