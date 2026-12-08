-- Reversão do A16-17 (Zeladoria · Líder funcional e frequência da limpeza) no Homologa. Migração 20261208031024.
-- Executar somente no projeto de homologação, em transação. Remove frequências e designações de líder por ocorrência (dados
-- fictícios de homologação) e os alertas de ausências, e restaura a área Limpeza e a escala pessoal da 0.5.8-rc.50 (A16-15).
begin;
drop function public.zeladoria_limpeza_lider_ocorrencia(uuid,uuid,uuid,uuid,date,uuid);
drop function public.zeladoria_limpeza_frequencia_registrar(uuid,uuid,uuid,uuid,date,jsonb);
drop function public.zeladoria_limpeza_frequencia(uuid,uuid,uuid,date);
drop function public.zeladoria_limpeza_realizadas(uuid);
drop function public.zeladoria_limpeza_lideradas();

create or replace function public.zeladoria_limpeza(campus uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare gestor boolean := genesis_private.zeladoria_gestor(campus);
  supervisor boolean := genesis_private.zeladoria_supervisor(campus);
  obreiro boolean := genesis_private.zeladoria_obreiro(campus);
  fuso text; hoje date;
begin
  if not (gestor or supervisor or obreiro) then
    return jsonb_build_object('perfil', jsonb_build_object('gestor', false, 'supervisor', false, 'obreiro', false));
  end if;
  select c.fuso_iana into fuso from public.campus c where c.campus_id = campus;
  hoje := (statement_timestamp() at time zone fuso)::date;
  return jsonb_build_object(
    'perfil', jsonb_build_object('gestor', gestor, 'supervisor', supervisor, 'obreiro', obreiro),
    'campus', (select c.nome from public.campus c where c.campus_id = campus),
    'agora', to_char(statement_timestamp() at time zone fuso, 'YYYY-MM-DD"T"HH24:MI'),
    'espacos', case when gestor then coalesce((select jsonb_agg(jsonb_build_object('id', e.espaco_id, 'nome', e.nome) order by lower(e.nome))
      from genesis_private.igrejas_espacos e where e.campus_id = campus and e.ativo), '[]'::jsonb) end,
    'equipes', coalesce((select jsonb_agg(jsonb_build_object('id', q.equipe_id, 'nome', q.nome,
        'ambientes', coalesce((select jsonb_agg(jsonb_build_object('id', s.espaco_id, 'nome', s.nome) order by s.nome)
          from genesis_private.zeladoria_limpeza_ambientes x join genesis_private.igrejas_espacos s using (espaco_id) where x.equipe_id = q.equipe_id), '[]'::jsonb),
        'integrantes', coalesce((select jsonb_agg(jsonb_build_object('pessoa', m.pessoa_id, 'nome', p.nome, 'desde', m.inicio_em,
            'lider', exists(select 1 from genesis_private.zeladoria_limpeza_lideres l where l.equipe_id = q.equipe_id and l.pessoa_id = m.pessoa_id and l.fim_em is null),
            'vinculo', genesis_private.gc_genesiano(m.pessoa_id, campus)) order by p.nome)
          from genesis_private.zeladoria_limpeza_membros m join public.pessoas p using (pessoa_id) where m.equipe_id = q.equipe_id and m.fim_em is null), '[]'::jsonb),
        'programacao', (select jsonb_build_object('atividade', a.atividade_id, 'inicio', to_char(a.inicio_local, 'YYYY-MM-DD"T"HH24:MI'),
            'fim', to_char(a.fim_local, 'YYYY-MM-DD"T"HH24:MI'), 'frequencia', a.frequencia, 'intervalo', a.intervalo, 'limite', a.limite_dia)
          from genesis_private.zeladoria_limpeza_series s join genesis_private.agenda_atividades a using (atividade_id)
          where s.equipe_id = q.equipe_id and a.estado <> 'cancelada' order by s.criada_em desc limit 1)) order by lower(q.nome))
      from genesis_private.zeladoria_limpeza_equipes q where q.campus_id = campus and q.encerrada_em is null), '[]'::jsonb),
    'ocorrencias', coalesce((select jsonb_agg(jsonb_build_object('equipe', o.equipe_id, 'nome', q.nome, 'atividade', o.atividade_id,
        'data_original', o.data_original, 'inicio', to_char(o.inicio, 'YYYY-MM-DD"T"HH24:MI'), 'fim', to_char(o.fim, 'YYYY-MM-DD"T"HH24:MI'),
        'cancelada', o.cancelada, 'alterada', o.revisao > 0,
        'ambientes', (select string_agg(s.nome, ', ' order by s.nome) from genesis_private.zeladoria_limpeza_ambientes x
          join genesis_private.igrejas_espacos s using (espaco_id) where x.equipe_id = o.equipe_id))
        || (genesis_private.zeladoria_limpeza_composicao(o.equipe_id, o.inicio at time zone fuso) - 'pessoas' - 'lider_pessoa')
        order by o.inicio, q.nome)
      from genesis_private.zeladoria_limpeza_ocorrencias(campus, hoje, hoje + 41) o
      join genesis_private.zeladoria_limpeza_equipes q on q.equipe_id = o.equipe_id
      where o.inicio >= (statement_timestamp() at time zone fuso) - interval '12 hours'), '[]'::jsonb),
    'encerradas', case when gestor or supervisor then coalesce((select jsonb_agg(jsonb_build_object('id', q.equipe_id, 'nome', q.nome,
        'encerrada_em', q.encerrada_em, 'motivo', q.encerramento_motivo, 'por', genesis_private.zeladoria_man_nome(q.encerrada_por)) order by q.encerrada_em desc)
      from (select * from genesis_private.zeladoria_limpeza_equipes x where x.campus_id = campus and x.encerrada_em is not null
        order by x.encerrada_em desc limit 30) q), '[]'::jsonb) end);
end $$;

-- Área pessoal: as próprias escalas de limpeza (em qualquer modo), nos campus em que a pessoa integra equipe.
create or replace function public.zeladoria_limpeza_minha() returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare eu uuid := genesis_private.curso_pessoa();
begin
  if eu is null then return jsonb_build_object('ocorrencias', '[]'::jsonb); end if;
  return jsonb_build_object('ocorrencias', coalesce((select jsonb_agg(y.item order by y.inicio) from (
    select o.inicio, jsonb_build_object('campus', c.nome, 'equipe', q.nome, 'inicio', to_char(o.inicio, 'YYYY-MM-DD"T"HH24:MI'),
        'fim', to_char(o.fim, 'YYYY-MM-DD"T"HH24:MI'), 'cancelada', o.cancelada,
        'ambientes', (select string_agg(s.nome, ', ' order by s.nome) from genesis_private.zeladoria_limpeza_ambientes x
          join genesis_private.igrejas_espacos s using (espaco_id) where x.equipe_id = o.equipe_id),
        'participantes', k.comp->'participantes', 'lider', k.comp->'lider', 'sou_lider', (k.comp->>'lider_pessoa')::uuid = eu) as item
    from (select distinct m.campus_id from genesis_private.zeladoria_limpeza_membros m where m.pessoa_id = eu
        and (m.fim_em is null or m.fim_em > statement_timestamp() - interval '1 day')) cm
    join public.campus c on c.campus_id = cm.campus_id
    cross join lateral genesis_private.zeladoria_limpeza_ocorrencias(cm.campus_id, (statement_timestamp() at time zone c.fuso_iana)::date,
      (statement_timestamp() at time zone c.fuso_iana)::date + 41) o
    join genesis_private.zeladoria_limpeza_equipes q on q.equipe_id = o.equipe_id
    cross join lateral (select genesis_private.zeladoria_limpeza_composicao(o.equipe_id, o.inicio at time zone c.fuso_iana) as comp) k
    where o.inicio >= (statement_timestamp() at time zone c.fuso_iana) - interval '12 hours'
      and k.comp->'pessoas' @> to_jsonb(array[eu])) y), '[]'::jsonb));
end $$;

drop function genesis_private.zeladoria_limpeza_avaliar_sequencia(uuid,uuid,uuid,uuid,date);
drop function genesis_private.zeladoria_pastor_eixo_pessoas(uuid);
drop function genesis_private.zeladoria_limpeza_composicao(uuid,uuid,date,timestamptz);
drop function genesis_private.zeladoria_limpeza_lider_de(uuid,uuid,date,timestamptz);
drop function genesis_private.zeladoria_limpeza_ocorrencia_de(uuid,uuid,uuid,date);
drop table genesis_private.zeladoria_limpeza_frequencias;
drop table genesis_private.zeladoria_limpeza_lider_ocorrencias;

delete from genesis_private.alertas_internos where tipo = 'zeladoria_limpeza_ausencias';
alter table genesis_private.alertas_internos drop constraint alertas_internos_tipo_check;
alter table genesis_private.alertas_internos add constraint alertas_internos_tipo_check check (tipo in ('contribuicao_alterada',
  'zeladoria_estoque_minimo','zeladoria_baixa','zeladoria_inventario','zeladoria_emprestimo','zeladoria_manutencao','zeladoria_ambiente'));

delete from supabase_migrations.schema_migrations where version = '20261208031024';
commit;
