-- Reversão do A16-14 (Zeladoria · Ambientes) no Homologa. Migrações 20261207211336 e 20261207211912.
-- Executar somente no projeto de homologação, em transação. Remove suspensões, pedidos e avisos do tipo zeladoria_ambiente
-- (dados fictícios de homologação) e devolve agenda_espacos à versão da 0.5.0.
begin;
delete from genesis_private.alertas_internos where tipo = 'zeladoria_ambiente';
alter table genesis_private.alertas_internos drop constraint alertas_internos_tipo_check;
alter table genesis_private.alertas_internos add constraint alertas_internos_tipo_check check (tipo in ('contribuicao_alterada',
  'zeladoria_estoque_minimo','zeladoria_baixa','zeladoria_inventario','zeladoria_emprestimo','zeladoria_manutencao'));

drop function public.zeladoria_espaco_suspender(uuid,uuid,uuid,timestamp,timestamp,text);
drop function public.zeladoria_espaco_liberar(uuid,uuid,uuid,text);
drop function public.zeladoria_suspensao_solicitar(uuid,uuid,uuid,timestamp,timestamp,text);
drop function public.zeladoria_suspensao_decidir(uuid,uuid,uuid,boolean,text);
drop function public.zeladoria_ambientes(uuid);
drop trigger zeladoria_bloquear_reserva_suspensa on genesis_private.agenda_reservas;
drop function genesis_private.zeladoria_bloquear_reserva_suspensa();
drop function genesis_private.zeladoria_suspender(uuid,uuid,tstzrange,text);
drop function genesis_private.zeladoria_periodo_texto(uuid,tstzrange);
drop function genesis_private.zeladoria_ambiente_alertar(genesis_private.zeladoria_suspensoes,uuid[],text,text,jsonb);
drop function genesis_private.zeladoria_reserva_titulo(genesis_private.agenda_reservas,boolean);
drop function genesis_private.zeladoria_suspensao_afetadas(genesis_private.zeladoria_suspensoes);
drop function genesis_private.zeladoria_pastoral_pessoas(uuid);
drop function genesis_private.zeladoria_secretaria_pessoas(uuid);
drop function genesis_private.zeladoria_local_tz(uuid,timestamp);

-- agenda_espacos volta à versão da 0.5.0 (20261203185258).
create or replace function public.agenda_espacos(campus_alvo uuid,de date,ate date) returns jsonb
language plpgsql stable security definer set search_path = ''
as $$
declare fuso text; gerir boolean;
begin
  if not genesis_private.pode_consultar_mapa(campus_alvo) then
    raise exception 'Espaços indisponíveis para este campus' using errcode='42501';
  end if;
  if de is null or ate is null or ate<de or ate-de>70 then
    raise exception 'Período inválido para consulta de espaços' using errcode='22023';
  end if;
  select c.fuso_iana into strict fuso from public.campus c where c.campus_id=campus_alvo;
  gerir:=genesis_private.pode_gerir_agenda(campus_alvo);
  return jsonb_build_object('gerir',gerir,'excepcao',genesis_private.permite('gestao',campus_alvo),
    'espacos',coalesce((select jsonb_agg(jsonb_build_object('id',e.espaco_id,'nome',e.nome,'ativo',e.ativo,
      'compartilhavel',e.compartilhavel) order by e.nome)
      from genesis_private.igrejas_espacos e where e.campus_id=campus_alvo and (gerir or e.ativo)),'[]'::jsonb),
    'ocupacao',coalesce((select jsonb_agg(
      jsonb_build_object('espaco',e.nome,'inicio',lower(r.periodo) at time zone fuso,'fim',upper(r.periodo) at time zone fuso)
      || case when gerir then jsonb_build_object('reserva',r.reserva_id,'ocorrencia',r.ocorrencia_id,
           'excecao',r.usa_excecao,'conflitos',cardinality(r.conflitos)) else '{}'::jsonb end
      order by lower(r.periodo),e.nome)
      from genesis_private.agenda_reservas r join genesis_private.igrejas_espacos e using(campus_id,espaco_id)
      where r.campus_id=campus_alvo and r.liberado_em is null
        and r.periodo && tstzrange(de::timestamp at time zone fuso,(ate+1)::timestamp at time zone fuso,'[)')),'[]'::jsonb));
end;
$$;
revoke all on function public.agenda_espacos(uuid,date,date) from public, anon;
grant execute on function public.agenda_espacos(uuid,date,date) to authenticated;

drop table genesis_private.zeladoria_suspensao_pedidos;
drop trigger zeladoria_suspensao_imutavel on genesis_private.zeladoria_suspensoes;
drop function genesis_private.zeladoria_suspensao_imutavel();
drop table genesis_private.zeladoria_suspensoes;

delete from supabase_migrations.schema_migrations where version in ('20261207211336','20261207211912');
commit;
