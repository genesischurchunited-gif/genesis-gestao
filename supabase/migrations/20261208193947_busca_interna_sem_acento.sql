-- SOL-ENG01-BUSCA-E-VISTORIA-MASTER-20261208 · busca interna de Gestão sem distinção de acento e de maiúsculas.
-- Achado do Work na RC62: "Joao" não encontrava "João". No servidor, cinco buscas internas por nome comparavam com lower/ilike:
-- candidatos e reposição de Cursos e as buscas de pessoas da Zeladoria (empréstimos, limpeza, Obreiro).
-- Só muda a comparação; autorização, escopo por campus (gc_genesiano), limites, ordenação e nomes armazenados ficam iguais.
-- Sem extensão nova (unaccent): função própria imutável com translate. Busca pública de familiares (Engenheiro 02) não é tocada.
-- Reversão: supabase/homologacao/reverter-busca-interna-sem-acento.sql.

create function genesis_private.busca_normalizar(texto text) returns text
language sql immutable parallel safe set search_path to '' as $$
  select lower(translate(coalesce(texto,''),
    'ÁÀÂÃÄÅáàâãäåÉÈÊËéèêëÍÌÎÏíìîïÓÒÔÕÖóòôõöÚÙÛÜúùûüÇçÑñÝýÿ',
    'AAAAAAaaaaaaEEEEeeeeIIIIiiiiOOOOOoooooUUUUuuuuCcNnYyy'))
$$;
revoke all on function genesis_private.busca_normalizar(text) from public,anon,authenticated;

create or replace function public.curso_candidatos(campus uuid, edicao uuid, busca text)
 returns jsonb language plpgsql stable security definer set search_path to '' as $function$
declare e genesis_private.curso_edicoes; q text:=genesis_private.busca_normalizar(btrim(coalesce(busca,'')));
begin
  select * into e from genesis_private.curso_edicoes k where k.edicao_id=edicao and k.campus_id=campus;
  if e.edicao_id is null or coalesce(genesis_private.curso_papel(edicao),'') not in ('lider','coordenacao') or char_length(q)<3 then return '[]'::jsonb; end if;
  return coalesce((select jsonb_agg(x order by x->>'nome') from (
    (select jsonb_build_object('tipo','pessoa','id',p.pessoa_id,'nome',p.nome,
        'telefone_final',right(regexp_replace(coalesce(cp.whatsapp,''),'[^0-9]','','g'),4)) x
      from public.pessoas p left join genesis_private.cadastro_pessoal cp using(pessoa_id)
      where genesis_private.busca_normalizar(p.nome) like '%'||q||'%' and genesis_private.gc_genesiano(p.pessoa_id,campus) limit 15)
    union all
    (select jsonb_build_object('tipo','contato','id',c.contato_id,'nome',c.nome,'telefone_final',right(c.telefone,4))
      from genesis_private.connect_contatos c
      where e.publico='externo' and c.campus_id=campus and c.pessoa_id is null and c.encerrado_em is null and genesis_private.busca_normalizar(c.nome) like '%'||q||'%' limit 15)
  ) s),'[]'::jsonb);
end $function$;

create or replace function public.curso_reposicao_candidatos(campus uuid, aula uuid, busca text)
 returns jsonb language plpgsql stable security definer set search_path to '' as $function$
declare au genesis_private.curso_aulas; e genesis_private.curso_edicoes; q text:=genesis_private.busca_normalizar(btrim(coalesce(busca,'')));
begin
  select * into au from genesis_private.curso_aulas a where a.aula_id=aula;
  select * into e from genesis_private.curso_edicoes k where k.edicao_id=au.edicao_id and k.campus_id=campus;
  if e.edicao_id is null or genesis_private.curso_papel(e.edicao_id) is null or char_length(q)<3
    or not exists(select 1 from genesis_private.cursos c where c.curso_id=e.curso_id and c.permite_reposicao) then return '[]'::jsonb; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('inscricao_id',i.inscricao_id,'nome',coalesce(p.nome,ct.nome),'turma',o.identificacao) order by coalesce(p.nome,ct.nome))
    from genesis_private.curso_inscricoes i join genesis_private.curso_edicoes o on o.edicao_id=i.edicao_id
    left join public.pessoas p on p.pessoa_id=i.pessoa_id left join genesis_private.connect_contatos ct on ct.contato_id=i.contato_id
    where o.curso_id=e.curso_id and o.campus_id=campus and o.edicao_id<>e.edicao_id and i.situacao='ativa'
      and genesis_private.busca_normalizar(coalesce(p.nome,ct.nome)) like '%'||q||'%'
      and not exists(select 1 from genesis_private.curso_presencas x where x.aula_id=aula and (x.pessoa_id=i.pessoa_id or x.contato_id=i.contato_id))
    limit 20),'[]'::jsonb);
end $function$;

create or replace function public.zeladoria_emp_pessoas(campus uuid, busca text)
 returns jsonb language plpgsql stable security definer set search_path to '' as $function$
begin
  if not genesis_private.zeladoria_emp_pode_entregar(campus) then raise exception 'Operação indisponível' using errcode = '42501'; end if;
  if char_length(btrim(coalesce(busca, ''))) < 2 then return '[]'::jsonb; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('id', x.pessoa_id, 'nome', x.nome) order by x.nome) from (
    select p.pessoa_id, p.nome from public.pessoas p
    where genesis_private.busca_normalizar(p.nome) like '%' || genesis_private.busca_normalizar(btrim(busca)) || '%' and genesis_private.gc_genesiano(p.pessoa_id, campus)
    order by p.nome limit 20) x), '[]'::jsonb);
end $function$;

create or replace function public.zeladoria_limpeza_pessoas(campus uuid, busca text)
 returns jsonb language plpgsql stable security definer set search_path to '' as $function$
begin
  perform genesis_private.zeladoria_limpeza_exigir_gestor(campus);
  if char_length(btrim(coalesce(busca, ''))) < 2 then return '[]'::jsonb; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('id', x.pessoa_id, 'nome', x.nome, 'menor', genesis_private.zeladoria_limpeza_menor(x.pessoa_id)) order by x.nome) from (
    select p.pessoa_id, p.nome from public.pessoas p
    where genesis_private.busca_normalizar(p.nome) like '%' || genesis_private.busca_normalizar(btrim(busca)) || '%' and genesis_private.gc_genesiano(p.pessoa_id, campus)
    order by p.nome limit 20) x), '[]'::jsonb);
end $function$;

create or replace function public.zeladoria_obreiro_pessoas(campus uuid, busca text)
 returns jsonb language plpgsql stable security definer set search_path to '' as $function$
begin
  if not genesis_private.zeladoria_obreiro_designador(campus) then raise exception 'Operação indisponível' using errcode = '42501'; end if;
  if char_length(btrim(coalesce(busca, ''))) < 2 then return '[]'::jsonb; end if;
  return coalesce((select jsonb_agg(jsonb_build_object('id', x.pessoa_id, 'nome', x.nome) order by x.nome) from (
    select p.pessoa_id, p.nome from public.pessoas p
    where genesis_private.busca_normalizar(p.nome) like '%' || genesis_private.busca_normalizar(btrim(busca)) || '%' and genesis_private.gc_genesiano(p.pessoa_id, campus)
    order by p.nome limit 20) x), '[]'::jsonb);
end $function$;
