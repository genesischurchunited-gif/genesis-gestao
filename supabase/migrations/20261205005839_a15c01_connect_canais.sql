-- A15-C01-R003/R004 · O Connect usa o Cadastro Base como fonte única do Instagram e dos canais de WhatsApp com finalidade Connect.
-- Somente leitura de dados ativos; nenhum envio automático. Reserva: valor anterior do Connect enquanto o Cadastro Base não tiver Instagram.
create function genesis_private.base_instagram(campus uuid) returns text
language sql stable security definer set search_path to '' as $$
  select coalesce((select r.url from genesis_private.campus_redes r where r.campus_id=campus and r.plataforma='instagram' and r.ativo
    order by r.atualizado_em desc limit 1),(select x.instagram from genesis_private.connect_publico x where x.campus_id=campus))
$$;
revoke all on function genesis_private.base_instagram(uuid) from public,anon,authenticated;

create or replace function public.connect_modelos(campus uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare p uuid:=genesis_private.connect_pessoa();
begin
  if p is null or genesis_private.connect_papel(campus,p) is null then
    raise exception 'Biblioteca indisponível' using errcode='42501';
  end if;
  return jsonb_build_object('instagram',genesis_private.base_instagram(campus),
    'canais',coalesce((select jsonb_agg(jsonb_build_object('nome',k.nome,'telefone',k.telefone) order by k.nome)
      from genesis_private.campus_canais k where k.campus_id=campus and k.ativo and k.finalidade='connect'),'[]'::jsonb),
    'modelos',coalesce((select jsonb_agg(jsonb_build_object('id',m.modelo_id,'global',m.campus_id is null,'categoria',m.categoria,
      'tipo',m.tipo,'titulo',m.titulo,'conteudo',m.conteudo,'url',m.url,'versao',m.versao) order by m.campus_id nulls first,m.categoria,m.titulo)
    from genesis_private.connect_modelos m where m.ativo and (m.campus_id is null or m.campus_id=campus)),'[]'::jsonb));
end $$;
