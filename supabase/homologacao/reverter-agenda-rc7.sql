-- Restaurar a interface rc.6 antes de executar. Preserva reservas, avisos e histórico.
begin;
revoke execute on function public.agenda_publica(date,date) from anon,authenticated;
create or replace function public.agenda_consultar(campus_alvo uuid, de date, ate date) returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare igreja public.campus%rowtype; gerir boolean;
begin
  if not genesis_private.pode_consultar_mapa(campus_alvo) then
    raise exception 'Agenda indisponível para este campus' using errcode='42501';
  end if;
  if de is null or ate is null or ate<de or ate-de>70 then
    raise exception 'Período inválido para consulta da agenda' using errcode='22023';
  end if;
  select * into strict igreja from public.campus c where c.campus_id=campus_alvo;
  gerir:=genesis_private.pode_gerir_agenda(campus_alvo);
  return jsonb_build_object('campus',igreja.nome,'fuso',igreja.fuso_iana,
    'hoje',(statement_timestamp() at time zone igreja.fuso_iana)::date,'gerir',gerir,
    'tipos',coalesce((select jsonb_agg(jsonb_build_object('id',t.tipo_id,'nome',t.nome,'ativo',t.ativo,
       'disponivel',t.ativo and t.referencia is distinct from 'atendimento') order by t.nome)
       from genesis_private.agenda_tipos t where t.campus_id=campus_alvo and gerir),'[]'::jsonb),
    'ocorrencias',coalesce((
      with dias as (
        select d::date as data from generate_series(de::timestamp,ate::timestamp,interval '1 day') d
      ), candidato as (
        select d.data as dia, a.atividade_id::text as origem, 'agenda'::text as fonte, a.titulo, t.nome as tipo,
          a.descricao,a.modalidade,case when r.cancelada then 'cancelada' else a.estado end as estado,a.fuso,
          coalesce(r.inicio_local,d.data + a.inicio_local::time) as inicio,
          coalesce(r.fim_local,d.data + a.inicio_local::time + (a.fim_local-a.inicio_local)) as fim,
          coalesce(r.revisao,0) as versao
        from genesis_private.agenda_atividades a
        join genesis_private.agenda_tipos t using (tipo_id,campus_id)
        cross join lateral (
          select data from dias
          union select alteracao.data_original from genesis_private.agenda_revisoes_ocorrencia alteracao
            where alteracao.atividade_id=a.atividade_id
              and alteracao.inicio_local>=de::timestamp and alteracao.inicio_local<(ate+1)::timestamp
        ) d
        left join lateral (
          select * from genesis_private.agenda_revisoes_ocorrencia r
          where r.atividade_id=a.atividade_id and r.data_original=d.data order by r.revisao desc limit 1
        ) r on true
        cross join lateral (select genesis_private.agenda_indice(a.inicio_local::date,d.data,a.frequencia,a.intervalo) as i) indice
        where a.campus_id=campus_alvo
          and (gerir or (a.visibilidade='campus' and a.estado in ('planejada','confirmada','realizada','cancelada')))
          and indice.i is not null and (a.limite_dia is null or d.data<=a.limite_dia)
          and genesis_private.agenda_no_limite(a.inicio_local::date,d.data,a.frequencia,indice.i,a.limite_quantidade)
        union all
        select d.data,t.tipo_id::text,'igrejas',t.nome,'Celebrações','','presencial','planejada',
          igreja.fuso_iana,d.data+t.horario,null::timestamp,0
        from genesis_private.tipos_culto t cross join dias d
        where t.campus_id=campus_alvo and t.ativo and t.horario is not null
          and t.dia_semana=extract(dow from d.data)
      )
      select jsonb_agg(jsonb_build_object(
        'id',md5(x.fonte||':'||x.origem||':'||x.dia::text)::uuid,'fonte',x.fonte,'titulo',x.titulo,
        'edicao',case when gerir and x.fonte='agenda' then jsonb_build_object(
          'atividade',x.origem,'data_original',x.dia,'versao',x.versao) end,
        'tipo',x.tipo,'descricao',x.descricao,'modalidade',x.modalidade,'estado',x.estado,
        'inicio_local',x.inicio,'fim_local',x.fim,'inicio_utc',x.inicio at time zone x.fuso,
        'fim_utc',x.fim at time zone x.fuso
      ) order by x.inicio,x.titulo,x.origem)
      from candidato x
      where x.inicio::date between de and ate
        and (x.inicio at time zone x.fuso) at time zone x.fuso=x.inicio
        and (x.fim is null or (x.fim at time zone x.fuso) at time zone x.fuso=x.fim)
    ),'[]'::jsonb));
end;
$$;

commit;
