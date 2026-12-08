-- A16-19: total exato, independente do limite de 300 registros da listagem.
create or replace function public.zeladoria_manutencoes(campus uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare gestor boolean := genesis_private.zeladoria_gestor(campus);
  supervisor boolean := genesis_private.zeladoria_supervisor(campus);
  solicitante boolean := genesis_private.zeladoria_man_solicitante(campus);
  obreiro boolean := genesis_private.zeladoria_obreiro(campus);
  eu uuid := genesis_private.curso_pessoa();
  amplo boolean := gestor or supervisor or obreiro;
begin
  if not (gestor or supervisor or solicitante or obreiro) then
    return jsonb_build_object('perfil', jsonb_build_object('gestor', false, 'supervisor', false, 'solicitante', false, 'obreiro', false));
  end if;
  perform genesis_private.zeladoria_man_avaliar(campus);
  return jsonb_build_object(
    'perfil', jsonb_build_object('gestor', gestor, 'supervisor', supervisor, 'solicitante', solicitante, 'obreiro', obreiro),
    'hoje', genesis_private.zeladoria_hoje(campus),
    'espacos', coalesce((select jsonb_agg(jsonb_build_object('id', e.espaco_id, 'nome', e.nome) order by lower(e.nome))
      from genesis_private.igrejas_espacos e where e.campus_id = campus and e.ativo), '[]'::jsonb),
    'total_pendentes', case when amplo then (
      select count(*) from genesis_private.zeladoria_manutencoes y
      where y.campus_id = campus and y.estado not in ('concluida','cancelada')
    ) end,
    'manutencoes', coalesce((select jsonb_agg(genesis_private.zeladoria_man_json(x) order by
        (x.estado in ('concluida','cancelada')), case x.prioridade when 'critica' then 0 when 'urgente' then 1 else 2 end, x.criado_em desc)
      from (select y.* from genesis_private.zeladoria_manutencoes y where y.campus_id = campus
          and (amplo or y.solicitante_pessoa_id = eu)
          and (y.estado not in ('concluida','cancelada') or y.encerrado_em > now() - interval '180 days')
        order by y.criado_em desc limit 300) x), '[]'::jsonb),
    'preventivas', case when amplo then coalesce((select jsonb_agg(jsonb_build_object('id', p.preventiva_id, 'servico', p.servico,
        'espaco', p.espaco_id, 'local', coalesce((select e.nome from genesis_private.igrejas_espacos e where e.espaco_id = p.espaco_id), 'Templo'),
        'recorrencia', p.recorrencia, 'inicio', p.inicio, 'proxima_data', p.proxima_data) order by p.proxima_data, lower(p.servico))
      from genesis_private.zeladoria_preventivas p where p.campus_id = campus and p.ativo), '[]'::jsonb) else null end
  );
end $$;
