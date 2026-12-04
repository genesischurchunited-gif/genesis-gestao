create or replace function public.comunicacao_necessidades_agenda(campus uuid)
returns jsonb language plpgsql stable security definer set search_path = ''
as $function$
declare pessoa uuid:=genesis_private.comunicacao_pessoa();
begin
  if pessoa is null or genesis_private.modo_genesiano_ativo()
    or not genesis_private.pode_consultar_mapa(campus)
    or not (coalesce(genesis_private.comunicacao_papel(campus,pessoa)='lider',false)
      or genesis_private.permite('gestao',campus)) then
    raise exception 'Necessidades da Comunicação indisponíveis' using errcode='42501';
  end if;
  return coalesce((
    select jsonb_object_agg(d.ocorrencia_id,d.funcoes) from (
      select n.ocorrencia_id,jsonb_agg(jsonb_build_object('funcao',f.nome,'vagas',n.vagas) order by f.nome) funcoes
      from (
        select distinct on (s.ocorrencia_id,s.funcao_id) s.ocorrencia_id,s.funcao_id,s.vagas
        from genesis_private.escala_necessidades s
        join genesis_private.funcoes_ministeriais f1 using(funcao_id)
        join public.componentes_institucionais m using(componente_id)
        where s.campus_id=campus and m.codigo in ('midia','comunicacao')
        order by s.ocorrencia_id,s.funcao_id,s.versao desc
      ) n join genesis_private.funcoes_ministeriais f using(funcao_id)
      where n.vagas>0 group by n.ocorrencia_id
    ) d
  ),'{}'::jsonb);
end;
$function$;
revoke all on function public.comunicacao_necessidades_agenda(uuid) from public, anon, authenticated, service_role;
grant execute on function public.comunicacao_necessidades_agenda(uuid) to authenticated;
