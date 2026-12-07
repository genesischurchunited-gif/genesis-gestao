-- A16-14 · Ajuste: atividade de visibilidade pública também mostra o título na lista de reservas afetadas.
create or replace function genesis_private.zeladoria_reserva_titulo(r genesis_private.agenda_reservas, detalhe boolean) returns text
language sql stable security definer set search_path = '' as $$
  select case when r.fonte = 'agenda' then (select case when a.visibilidade in ('campus', 'publica') or detalhe then a.titulo else 'Atividade reservada à gestão' end
      from genesis_private.agenda_atividades a where a.atividade_id = r.origem_id)
    when r.fonte = 'igrejas' then (select t.nome from genesis_private.tipos_culto t where t.tipo_id = r.origem_id) end
$$;
revoke all on function genesis_private.zeladoria_reserva_titulo(genesis_private.agenda_reservas, boolean) from public, anon, authenticated;
