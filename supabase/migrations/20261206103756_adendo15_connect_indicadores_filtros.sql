-- Etapa 08 do A15 · A15-09: filtros dos indicadores do Connect por categoria e por celebração.
-- Categoria = classificação do contato. Celebração = texto informado no primeiro acolhimento do contato
-- (mesma regra da origem: primeira chegada). Filtros opcionais; sem filtro, o resultado é o mesmo da versão anterior.
-- Integração, GC, Café e Trilha aguardam definição da Arquitetura e não são filtrados aqui.
-- Guardas, período e detalhamento por integrante preservados.
-- Reversão: recriar connect_indicadores(uuid,date,date) e connect_indicadores_consolidado(date,date) a partir das
-- migrações 20261204231851 e 20261206101339 e remover as versões com filtros.

drop function public.connect_indicadores_consolidado(date,date);
drop function public.connect_indicadores(uuid,date,date);

create function public.connect_indicadores(campus uuid, de date, ate date, categoria text default null, celebracao text default null)
returns jsonb language plpgsql stable security definer set search_path='' as $function$
declare p uuid:=genesis_private.connect_pessoa(); papel text:=genesis_private.connect_papel(campus,p); fuso text;
  filtro_celebracao text:=nullif(btrim(coalesce(celebracao,'')),'');
begin
  if p is null or not (coalesce(papel,'') in ('lider','auxiliar') or genesis_private.pessoas_admin(campus)) then
    raise exception 'Indicadores indisponíveis' using errcode='42501';
  end if;
  if de is null or ate is null or ate<de or ate-de>731 then raise exception 'Informe um período de até dois anos' using errcode='22023'; end if;
  if categoria is not null and categoria not in ('novo_convertido','filho_prodigo','visitante','nao_enturmado') then
    raise exception 'Categoria inválida' using errcode='22023';
  end if;
  if char_length(coalesce(filtro_celebracao,''))>80 then raise exception 'Celebração inválida' using errcode='22023'; end if;
  select c.fuso_iana into fuso from public.campus c where c.campus_id=campus;
  return (
    with periodo as (
      select c.*, genesis_private.connect_situacao(c) s,
        (select (array_agg(h.dados->>'celebracao' order by h.registrado_em) filter (where h.tipo='acolhimento'))[1]
           from genesis_private.connect_historico h where h.contato_id=c.contato_id) cel
      from genesis_private.connect_contatos c
      where c.campus_id=campus and (c.recebido_em at time zone fuso)::date between de and ate
    ), base as (
      select * from periodo where (categoria is null or classificacao=categoria) and (filtro_celebracao is null or cel=filtro_celebracao)
    ), enc as (
      select e.resultado,e.concluido_em,e.recebido_em from genesis_private.connect_encaminhamentos_gc e join base b using(contato_id)
    )
    select jsonb_build_object(
      'total',(select count(*) from base),
      'por_categoria',(select coalesce(jsonb_object_agg(k,v),'{}') from (select classificacao k,count(*) v from base group by 1) x),
      'por_intencao',(select coalesce(jsonb_object_agg(k,v),'{}') from (select intencao k,count(*) v from base group by 1) x),
      'por_origem',(select coalesce(jsonb_object_agg(coalesce(k,'sem_origem'),v),'{}') from (select s->>'origem' k,count(*) v from base group by 1) x),
      'por_motivo',(select coalesce(jsonb_object_agg(k,v),'{}') from (select motivo k,count(*) v from base where motivo is not null group by 1) x),
      'em_acompanhamento',(select count(*) from base where encerrado_em is null),
      'sem_responsavel',(select count(*) from base where encerrado_em is null and responsavel is null),
      'atrasados',(select count(*) from base where (s->>'primeiro_contato_atrasado')::boolean or (s->>'contato_semanal_atrasado')::boolean),
      'gc_encaminhados',(select count(*) from enc),'gc_conectados',(select count(*) from enc where resultado='conectado'),
      'vinculados_cadastro',(select count(*) from base where pessoa_id is not null),
      'celebracoes',(select coalesce(jsonb_agg(x.cel order by x.cel),'[]') from (select distinct cel from periodo where cel is not null) x),
      'filtros',jsonb_build_object('categoria',categoria,'celebracao',filtro_celebracao),
      'por_responsavel',case when papel in ('lider','auxiliar') then (select coalesce(jsonb_agg(jsonb_build_object('nome',x.nome,
          'contatos',r.total,'abertos',r.abertos,'pendencias',r.pendencias) order by x.nome),'[]')
        from (select responsavel,count(*) total,count(*) filter (where encerrado_em is null) abertos,
            count(*) filter (where (s->>'primeiro_contato_atrasado')::boolean or (s->>'contato_semanal_atrasado')::boolean) pendencias
          from base where responsavel is not null group by 1) r join public.pessoas x on x.pessoa_id=r.responsavel) else '[]' end)
  );
end $function$;

create function public.connect_indicadores_consolidado(de date, ate date, categoria text default null, celebracao text default null) returns jsonb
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
    k:=public.connect_indicadores(c.campus_id,de,ate,categoria,celebracao)-'por_responsavel'-'celebracoes'-'filtros';
    linhas:=linhas||jsonb_build_array(jsonb_build_object('campus_id',c.campus_id,'campus',c.nome)||k);
    foreach campo in array campos loop
      soma:=jsonb_set(soma,array[campo],to_jsonb((soma->>campo)::bigint+coalesce((k->>campo)::bigint,0)));
    end loop;
  end loop;
  if jsonb_array_length(linhas)=0 then raise exception 'Indicadores indisponíveis' using errcode='42501'; end if;
  return jsonb_build_object('campi',linhas,'total',soma);
end $$;

revoke all on function public.connect_indicadores(uuid,date,date,text,text),public.connect_indicadores_consolidado(date,date,text,text)
  from public,anon,authenticated,service_role;
grant execute on function public.connect_indicadores(uuid,date,date,text,text),public.connect_indicadores_consolidado(date,date,text,text)
  to authenticated;
