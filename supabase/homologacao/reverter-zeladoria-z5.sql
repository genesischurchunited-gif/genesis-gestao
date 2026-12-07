-- Reversão do A16 Z5 · Inspeções, solicitações e manutenção preventiva (migração 20261207200536), somente homologação.
-- Executar em transação e conferir antes do COMMIT. Apaga manutenções, histórico e recorrências (dados fictícios de homologação) e os
-- alertas internos de manutenção. Restaura o contexto da Zeladoria do Z4 (sem perfil de solicitante). Mantém Z1–Z4.
begin;
create or replace function public.zeladoria_contexto(campus uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare gestor boolean := genesis_private.zeladoria_gestor(campus);
  contagem boolean := genesis_private.zeladoria_designado(campus, 'contagem');
  entrega boolean := genesis_private.zeladoria_designado(campus, 'entrega');
  supervisor boolean := genesis_private.zeladoria_supervisor(campus);
  hoje date; comp date; dia smallint; dia_efetivo int; conf genesis_private.zeladoria_conferencias%rowtype;
begin
  if not (gestor or contagem or entrega or supervisor) then
    return jsonb_build_object('perfil', jsonb_build_object('gestor', false, 'contagem', false, 'entrega', false, 'supervisor', false));
  end if;
  hoje := genesis_private.zeladoria_hoje(campus);
  comp := date_trunc('month', hoje)::date;
  select x.dia into dia from genesis_private.zeladoria_conferencia_config x where x.campus_id = campus;
  dia_efetivo := case when dia is null then null else least(dia, extract(day from (comp + interval '1 month' - interval '1 day'))::int) end;
  select * into conf from genesis_private.zeladoria_conferencias x where x.campus_id = campus and x.competencia = comp;
  return jsonb_build_object(
    'perfil', jsonb_build_object('gestor', gestor, 'contagem', contagem, 'entrega', entrega, 'supervisor', supervisor),
    'hoje', hoje, 'competencia', comp, 'dia_conferencia', dia, 'dia_efetivo', dia_efetivo,
    'conferencia_pendente', dia is not null and extract(day from hoje) >= dia_efetivo and coalesce(conf.estado, '') <> 'concluida',
    'materiais', coalesce((select jsonb_agg(jsonb_build_object('id', m.material_id, 'nome', m.nome, 'descricao', m.descricao,
        'unidade', m.unidade, 'saldo', m.saldo, 'minimo', m.minimo, 'abaixo', m.saldo <= m.minimo) order by lower(m.nome))
      from genesis_private.zeladoria_materiais m where m.campus_id = campus and m.ativo), '[]'::jsonb),
    'conferencia', case when conf.conferencia_id is null then null else jsonb_build_object('id', conf.conferencia_id,
      'estado', conf.estado, 'iniciada_em', conf.iniciada_em, 'concluida_em', conf.concluida_em,
      'itens', coalesce((select jsonb_agg(jsonb_build_object('material', i.material_id, 'nome', m.nome, 'unidade', m.unidade,
          'saldo_sistema', i.saldo_sistema, 'contagem', i.contagem, 'divergencia', i.contagem - i.saldo_sistema) order by lower(m.nome))
        from genesis_private.zeladoria_conferencia_itens i join genesis_private.zeladoria_materiais m using(material_id)
        where i.conferencia_id = conf.conferencia_id), '[]'::jsonb)) end,
    'historico_conferencias', coalesce((select jsonb_agg(jsonb_build_object('id', x.conferencia_id, 'competencia', x.competencia,
        'estado', x.estado, 'concluida_em', x.concluida_em,
        'divergencias', (select count(*) from genesis_private.zeladoria_conferencia_itens i where i.conferencia_id = x.conferencia_id and i.contagem <> i.saldo_sistema))
        order by x.competencia desc) from (select * from genesis_private.zeladoria_conferencias y where y.campus_id = campus
        order by y.competencia desc limit 12) x), '[]'::jsonb),
    'integrantes', case when gestor then coalesce((select jsonb_agg(jsonb_build_object('pessoa', v.pessoa_id, 'nome', p.nome,
        'contagem', exists(select 1 from genesis_private.zeladoria_designacoes d where d.campus_id = campus and d.pessoa_id = v.pessoa_id
          and d.atividade = 'contagem' and d.fim_em is null),
        'entrega', exists(select 1 from genesis_private.zeladoria_designacoes d where d.campus_id = campus and d.pessoa_id = v.pessoa_id
          and d.atividade = 'entrega' and d.fim_em is null)) order by p.nome)
      from genesis_private.ministerio_vinculos v join public.pessoas p using(pessoa_id)
      where v.campus_id = campus and v.componente_id = genesis_private.zeladoria_componente() and v.fim_em is null), '[]'::jsonb) else null end
  );
end $$;
drop function public.zeladoria_preventiva_encerrar(uuid,uuid,uuid);
drop function public.zeladoria_preventiva_salvar(uuid,uuid,uuid,text,uuid,text,date);
drop function public.zeladoria_manutencao_atualizar(uuid,uuid,uuid,text,text,text,text);
drop function public.zeladoria_manutencao_registrar(uuid,uuid,uuid,text,text,text,text);
drop function public.zeladoria_manutencoes(uuid);
drop function genesis_private.zeladoria_man_json(genesis_private.zeladoria_manutencoes);
drop function genesis_private.zeladoria_man_nome(uuid);
drop function genesis_private.zeladoria_man_avaliar(uuid);
drop function genesis_private.zeladoria_prev_proxima(date,text,date);
drop function genesis_private.zeladoria_man_alertar(genesis_private.zeladoria_manutencoes,uuid[],text,text);
drop function genesis_private.zeladoria_man_solicitante(uuid);
delete from genesis_private.alertas_internos where tipo = 'zeladoria_manutencao';
alter table genesis_private.alertas_internos drop constraint alertas_internos_tipo_check;
alter table genesis_private.alertas_internos add constraint alertas_internos_tipo_check
  check (tipo = any (array['contribuicao_alterada'::text, 'zeladoria_estoque_minimo'::text, 'zeladoria_baixa'::text, 'zeladoria_inventario'::text, 'zeladoria_emprestimo'::text]));
drop trigger zeladoria_man_evento_imutavel on genesis_private.zeladoria_manutencao_eventos;
drop function genesis_private.zeladoria_man_evento_imutavel();
drop table genesis_private.zeladoria_manutencao_eventos;
drop table genesis_private.zeladoria_manutencoes;
drop table genesis_private.zeladoria_preventivas;
drop sequence genesis_private.zeladoria_manutencoes_codigo_seq;
delete from supabase_migrations.schema_migrations where version = '20261207200536';
-- Conferir e então: commit;
