-- Reversão de 20261209225646_connect_secretaria_consulta (DIR-CONNECT-SECRETARIA-CONSULTA-20261209).
-- Restaura connect_contexto, connect_painel e connect_detalhes como estavam antes (vigentes em 20261204204441 e 20261204202802).
-- Nenhum dado é alterado: a consulta da Secretaria é só leitura e não grava registros.
begin;
create or replace function public.connect_contexto()
 returns jsonb language sql stable security definer set search_path to ''
as $function$
  select coalesce(jsonb_agg(c.campus_id order by c.nome),'[]'::jsonb)
  from public.campus c
  where c.ativo and genesis_private.connect_pessoa() is not null
    and (genesis_private.connect_papel(c.campus_id,genesis_private.connect_pessoa()) is not null
      or genesis_private.pessoas_admin(c.campus_id))
$function$;

create or replace function public.connect_painel(campus uuid)
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare p uuid:=genesis_private.connect_pessoa(); papel text:=genesis_private.connect_papel(campus,p); admin boolean;
begin
  admin:=coalesce(genesis_private.pessoas_admin(campus),false);
  if p is null or (papel is null and not admin) or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) then
    raise exception 'Connect indisponível para este campus' using errcode='42501';
  end if;
  return jsonb_build_object('papel',papel,'admin',admin,'agora',statement_timestamp(),
    'pessoa',p,'codigo',(select c.codigo from public.campus c where c.campus_id=campus),
    'fuso',(select c.fuso_iana from public.campus c where c.campus_id=campus),
    'publico',(select jsonb_build_object('ativo',x.ativo and (genesis_private.connect_aviso(campus)).termo_id is not null,
        'configurado',x.ativo,'instagram',genesis_private.base_instagram(campus)) from genesis_private.connect_publico x where x.campus_id=campus),
    'aviso_publicado',(genesis_private.connect_aviso(campus)).termo_id is not null,
    'equipe',case when admin or papel in ('lider','auxiliar') then (
      select coalesce(jsonb_agg(jsonb_build_object('pessoa',x.pessoa_id,'nome',x.nome,'papel',e.papel) order by x.nome),'[]'::jsonb)
      from genesis_private.connect_equipe e join public.pessoas x using(pessoa_id)
      where e.campus_id=campus and e.fim_em is null and genesis_private.gc_genesiano(x.pessoa_id,campus)
    ) else '[]'::jsonb end,
    'contatos',coalesce((
      select jsonb_agg(jsonb_build_object('contato_id',c.contato_id,'nome',c.nome,'telefone',c.telefone,'cidade',c.cidade,
          'bairro',c.bairro,'classificacao',c.classificacao,'intencao',c.intencao,'responsavel',c.responsavel,'versao',c.versao,
          'recebido_em',c.recebido_em,'iniciado_em',c.iniciado_em,'prazo_em',c.prazo_em,'encerrado_em',c.encerrado_em,
          'motivo',c.motivo,'vinculado',c.pessoa_id is not null)||genesis_private.connect_situacao(c) order by c.recebido_em desc)
      from genesis_private.connect_contatos c
      where c.campus_id=campus and (papel in ('lider','auxiliar') or (papel='integrante' and c.responsavel=p))
    ),'[]'::jsonb));
end $function$;

create or replace function public.connect_detalhes(campus uuid, alvo uuid)
 returns jsonb language plpgsql stable security definer set search_path to ''
as $function$
declare p uuid:=genesis_private.connect_pessoa(); papel text:=genesis_private.connect_papel(campus,p);
begin
  if p is null or papel is null or not exists (
    select 1 from genesis_private.connect_contatos c where c.campus_id=campus and c.contato_id=alvo
    and (papel in ('lider','auxiliar') or c.responsavel=p)
  ) then raise exception 'Contato indisponível' using errcode='42501'; end if;
  return coalesce((
    select jsonb_agg(jsonb_build_object('tipo',h.tipo,'data',h.registrado_em,'dados',h.dados,'autor',pessoa.nome) order by h.registrado_em desc,h.evento_id)
    from genesis_private.connect_historico h left join genesis_private.usuarios u on u.usuario_id=h.autor
    left join public.pessoas pessoa on pessoa.pessoa_id=u.pessoa_id where h.contato_id=alvo
  ),'[]'::jsonb);
end $function$;

delete from supabase_migrations.schema_migrations where version='20261209225646';
commit;
-- Interface: reverter public/connect.js ao commit anterior ao rc.72 (a interface sem o campo 'secretaria' volta ao comportamento anterior).
