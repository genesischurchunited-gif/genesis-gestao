-- Etapa 08 do A15 · A15-09: visão consolidada (United) dos indicadores do Connect.
-- Regra: "Liderança global vê indicadores dos campus respeitando permissões institucionais, sem ampliar
-- automaticamente acesso nominal/confidencial." A consulta soma somente os campus ativos em que a própria
-- connect_indicadores já autoriza o usuário (liderança do Connect no campus ou administração de pessoas do campus,
-- inclusive united_gestao). Não cria permissão nova e não devolve o detalhamento por integrante (nominal).
-- Reversão: drop function public.connect_indicadores_consolidado(date,date);

create function public.connect_indicadores_consolidado(de date, ate date) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare p uuid:=genesis_private.connect_pessoa(); c record; k jsonb; linhas jsonb:='[]'; soma jsonb:='{}';
  campos text[]:=array['total','em_acompanhamento','sem_responsavel','atrasados','gc_encaminhados','gc_conectados','vinculados_cadastro'];
  campo text;
begin
  if p is null then raise exception 'Indicadores indisponíveis' using errcode='42501'; end if;
  if de is null or ate is null or ate<de or ate-de>731 then raise exception 'Informe um período de até dois anos' using errcode='22023'; end if;
  foreach campo in array campos loop soma:=soma||jsonb_build_object(campo,0); end loop;
  for c in select x.campus_id,x.nome from public.campus x where x.ativo order by x.nome loop
    -- Mesma guarda de connect_indicadores, campus a campus.
    continue when not (coalesce(genesis_private.connect_papel(c.campus_id,p),'') in ('lider','auxiliar')
      or genesis_private.pessoas_admin(c.campus_id));
    k:=public.connect_indicadores(c.campus_id,de,ate)-'por_responsavel';
    linhas:=linhas||jsonb_build_array(jsonb_build_object('campus_id',c.campus_id,'campus',c.nome)||k);
    foreach campo in array campos loop
      soma:=jsonb_set(soma,array[campo],to_jsonb((soma->>campo)::bigint+coalesce((k->>campo)::bigint,0)));
    end loop;
  end loop;
  if jsonb_array_length(linhas)=0 then raise exception 'Indicadores indisponíveis' using errcode='42501'; end if;
  return jsonb_build_object('campi',linhas,'total',soma);
end $$;

revoke all on function public.connect_indicadores_consolidado(date,date) from public,anon,authenticated,service_role;
grant execute on function public.connect_indicadores_consolidado(date,date) to authenticated;
