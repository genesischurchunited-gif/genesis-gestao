CREATE OR REPLACE FUNCTION public.autocadastro_sugerir_familiar(codigo_campo text, busca text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  solicitante uuid := genesis_private.curso_pessoa();
  campo uuid;
  prefixo text := translate(lower(btrim(coalesce(busca,''))),'áàâãäéèêëíìîïóòôõöúùûüçñ','aaaaaeeeeiiiiooooouuuucn');
  total integer;
  agora timestamptz := clock_timestamp();
begin
  select c.campus_id into campo from public.campus c where c.codigo=codigo_campo and c.ativo;
  if solicitante is null or campo is null or not genesis_private.gc_genesiano(solicitante,campo)
    or not exists (select 1 from auth.users u where u.id=auth.uid() and u.email_confirmed_at is not null) then
    return jsonb_build_object('habilitada',false,'nomes','[]'::jsonb);
  end if;
  if char_length(regexp_replace(prefixo,'[^[:alpha:]]','','g'))<3 or char_length(prefixo)>160 then
    return jsonb_build_object('habilitada',true,'nomes','[]'::jsonb);
  end if;
  insert into genesis_private.autocadastro_busca_familiar_limite as l(auth_id,janela,consultas)
    values(auth.uid(),agora,1)
    on conflict(auth_id) do update
      set janela=case when l.janela<=agora-interval '1 minute' then agora else l.janela end,
          consultas=case when l.janela<=agora-interval '1 minute' then 1 else least(l.consultas+1,21) end
    returning consultas into total;
  if total>20 then
    return jsonb_build_object('habilitada',true,'aguarde',true,'nomes','[]'::jsonb);
  end if;
  return jsonb_build_object('habilitada',true,'nomes',coalesce((
    select jsonb_agg(x.nome order by lower(x.nome), x.nome) from (
      select min(p.nome) nome
      from public.pessoas p
      join genesis_private.cadastro_pessoal d on d.pessoa_id=p.pessoa_id
      where p.pessoa_id<>solicitante
        and strpos(' ' || translate(lower(p.nome),'áàâãäéèêëíìîïóòôõöúùûüçñ','aaaaaeeeeiiiiooooouuuucn'),' ' || prefixo)>0
        and d.nascimento <= current_date - interval '18 years'
        and genesis_private.gc_genesiano(p.pessoa_id,campo)
      group by translate(lower(p.nome),'áàâãäéèêëíìîïóòôõöúùûüçñ','aaaaaeeeeiiiiooooouuuucn') having count(*)=1
      order by translate(lower(p.nome),'áàâãäéèêëíìîïóòôõöúùûüçñ','aaaaaeeeeiiiiooooouuuucn') limit 5
    ) x
  ),'[]'::jsonb));
end
$function$;
