-- DIR-FECHAMENTO-ADORACAO-PRESENCA-20261207 §1 e DIR-ARQ-NAVEGACAO-EQUIPES-20261207 §2 · catálogo do eixo Adoração & Presença.
-- O Diretor fechou seis ministérios independentes no eixo: Worship Vocal, Worship Instrumental, Arte Profética, Dança, Teatro e
-- Intercessão. Os quatro primeiros e a Intercessão já existem; Dança e Teatro entram como componentes próprios, com IDs estáveis
-- (para a mesma carga futura em produção, conforme DEC-014), sem subordinação à Arte Profética. Tipo e idade mínima ficam sem
-- valor: nenhuma regra adicional foi aprovada ("regra geral"). Nenhum módulo novo (elenco do Teatro, ensaios por ministério) é
-- criado aqui. Nada é movido, renomeado ou apagado.
-- Reversão: supabase/homologacao/reverter-catalogo-adoracao-danca-teatro.sql.

insert into public.componentes_institucionais(componente_id, eixo_id, codigo, nome, tipo, idade_minima_servico, ativo)
select x.id, e.eixo_id, x.codigo, x.nome, null, null, true
  from public.eixos e
  cross join (values ('8a24f816-dd65-4dbd-b6da-632823fd86d1'::uuid, 'danca', 'Dança'),
                     ('249b3975-e043-4216-a1c3-96edbef06bac'::uuid, 'teatro', 'Teatro')) x(id, codigo, nome)
 where e.codigo = 'adoracao'
on conflict do nothing;

do $$ begin
  if (select count(*) from public.componentes_institucionais c join public.eixos e using (eixo_id)
      where e.codigo = 'adoracao' and c.ativo and c.codigo in ('worship_vocal','worship_instrumental','arte','danca','teatro','intercessao')) <> 6 then
    raise exception 'Catálogo de Adoração & Presença incompleto após a carga.';
  end if;
end $$;
