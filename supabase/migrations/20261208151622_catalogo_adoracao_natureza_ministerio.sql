-- DIR-FECHAMENTO-ADORACAO-PRESENCA-20261207 §1 e DIR-DANCA-TEATRO-IDADE-20261208 · natureza dos seis ministérios de Adoração & Presença.
-- O Diretor fechou seis ministérios independentes no eixo. O campo `tipo` recebe 'ministerio' (mesmo valor de Homens, Mulheres e Lucas)
-- somente nos componentes ativos do eixo que estão sem tipo. Idade mínima não muda: Dança e Teatro ficam nulos por decisão expressa
-- (sem idade mínima própria; a liderança avalia; menor só com autorização do responsável). Legado `worship` (inativo) intocado.
-- Reversão: supabase/homologacao/reverter-catalogo-adoracao-natureza.sql.
update public.componentes_institucionais c
   set tipo = 'ministerio'
  from public.eixos e
 where e.eixo_id = c.eixo_id and e.codigo = 'adoracao' and c.ativo and c.tipo is null
   and c.codigo in ('worship_vocal','worship_instrumental','arte','danca','teatro','intercessao');

do $$ begin
  if (select count(*) from public.componentes_institucionais c join public.eixos e using (eixo_id)
      where e.codigo = 'adoracao' and c.ativo and c.tipo = 'ministerio') <> 6 then
    raise exception 'Natureza dos seis ministérios de Adoração & Presença incompleta.';
  end if;
  if (select count(*) from public.componentes_institucionais where codigo in ('danca','teatro') and idade_minima_servico is not null) <> 0 then
    raise exception 'Dança e Teatro não têm idade mínima própria (DIR-DANCA-TEATRO-IDADE-20261208).';
  end if;
end $$;
