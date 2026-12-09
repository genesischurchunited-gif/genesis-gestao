-- DIR-CATALOGO-APTIDOES-V01-20261208. Candidata para revisão.
begin;

create table if not exists genesis_private.catalogo_aptidoes (
  id text primary key,
  categoria text not null,
  nome text not null,
  ordem_categoria integer not null,
  ordem_item integer not null,
  ativo boolean not null default true
);
alter table genesis_private.catalogo_aptidoes enable row level security;
revoke all on genesis_private.catalogo_aptidoes from public, anon, authenticated;

insert into genesis_private.catalogo_aptidoes (id, categoria, nome, ordem_categoria, ordem_item) values
  ('canto', 'Música e expressão artística', 'Canto', 1, 1),
  ('instrumentos_musicais', 'Música e expressão artística', 'Instrumentos musicais', 1, 2),
  ('composicao_musical', 'Música e expressão artística', 'Composição musical', 1, 3),
  ('danca', 'Música e expressão artística', 'Dança', 1, 4),
  ('teatro', 'Música e expressão artística', 'Teatro', 1, 5),
  ('desenho_e_pintura', 'Música e expressão artística', 'Desenho e pintura', 1, 6),
  ('artesanato', 'Música e expressão artística', 'Artesanato', 1, 7),
  ('fotografia', 'Comunicação e tecnologia', 'Fotografia', 2, 1),
  ('filmagem', 'Comunicação e tecnologia', 'Filmagem', 2, 2),
  ('edicao_de_videos', 'Comunicação e tecnologia', 'Edição de vídeos', 2, 3),
  ('design_grafico', 'Comunicação e tecnologia', 'Design gráfico', 2, 4),
  ('redes_sociais', 'Comunicação e tecnologia', 'Redes sociais', 2, 5),
  ('sonorizacao', 'Comunicação e tecnologia', 'Sonorização', 2, 6),
  ('iluminacao', 'Comunicação e tecnologia', 'Iluminação', 2, 7),
  ('informatica', 'Comunicação e tecnologia', 'Informática', 2, 8),
  ('programacao', 'Comunicação e tecnologia', 'Programação', 2, 9),
  ('ensino', 'Ensino e desenvolvimento', 'Ensino', 3, 1),
  ('oratoria', 'Ensino e desenvolvimento', 'Oratória', 3, 2),
  ('escrita', 'Ensino e desenvolvimento', 'Escrita', 3, 3),
  ('mentoria', 'Ensino e desenvolvimento', 'Mentoria', 3, 4),
  ('idiomas', 'Ensino e desenvolvimento', 'Idiomas', 3, 5),
  ('pesquisa', 'Ensino e desenvolvimento', 'Pesquisa', 3, 6),
  ('lideranca', 'Gestão e organização', 'Liderança', 4, 1),
  ('planejamento', 'Gestão e organização', 'Planejamento', 4, 2),
  ('administracao', 'Gestão e organização', 'Administração', 4, 3),
  ('organizacao_de_eventos', 'Gestão e organização', 'Organização de eventos', 4, 4),
  ('gestao_financeira', 'Gestão e organização', 'Gestão financeira', 4, 5),
  ('gestao_de_pessoas', 'Gestão e organização', 'Gestão de pessoas', 4, 6),
  ('logistica', 'Gestão e organização', 'Logística', 4, 7),
  ('acolhimento', 'Cuidado e relacionamento', 'Acolhimento', 5, 1),
  ('escuta', 'Cuidado e relacionamento', 'Escuta', 5, 2),
  ('aconselhamento', 'Cuidado e relacionamento', 'Aconselhamento', 5, 3),
  ('cuidado_infantil', 'Cuidado e relacionamento', 'Cuidado infantil', 5, 4),
  ('cuidado_de_idosos', 'Cuidado e relacionamento', 'Cuidado de idosos', 5, 5),
  ('mediacao_de_conflitos', 'Cuidado e relacionamento', 'Mediação de conflitos', 5, 6),
  ('hospitalidade', 'Cuidado e relacionamento', 'Hospitalidade', 5, 7),
  ('culinaria', 'Serviços e habilidades práticas', 'Culinária', 6, 1),
  ('confeitaria', 'Serviços e habilidades práticas', 'Confeitaria', 6, 2),
  ('decoracao', 'Serviços e habilidades práticas', 'Decoração', 6, 3),
  ('costura', 'Serviços e habilidades práticas', 'Costura', 6, 4),
  ('marcenaria', 'Serviços e habilidades práticas', 'Marcenaria', 6, 5),
  ('eletricidade', 'Serviços e habilidades práticas', 'Eletricidade', 6, 6),
  ('manutencao', 'Serviços e habilidades práticas', 'Manutenção', 6, 7),
  ('jardinagem', 'Serviços e habilidades práticas', 'Jardinagem', 6, 8)
on conflict (id) do nothing;

create or replace function public.catalogo_aptidoes()
returns jsonb language sql stable security definer set search_path to ''
as $$
  select coalesce(jsonb_agg(jsonb_build_object('id',id,'categoria',categoria,'nome',nome)
    order by ordem_categoria,ordem_item,id),'[]'::jsonb)
  from genesis_private.catalogo_aptidoes where ativo;
$$;
revoke execute on function public.catalogo_aptidoes() from public, anon, authenticated;
grant execute on function public.catalogo_aptidoes() to authenticated;

create or replace function genesis_private.validar_aptidoes(selecao jsonb, anteriores jsonb default '[]'::jsonb)
returns jsonb language plpgsql stable set search_path to ''
as $$
begin
  if jsonb_typeof(selecao) is distinct from 'array' then
    raise exception 'Selecione aptidões do catálogo.' using errcode='22023';
  end if;
  if jsonb_array_length(selecao)>256 or exists (
    select from jsonb_array_elements(selecao) as item(valor)
    where jsonb_typeof(valor) <> 'string' or not exists (
      select from genesis_private.catalogo_aptidoes
      where id=valor#>>'{}' and (ativo or anteriores @> jsonb_build_array(valor))
    )
  ) then
    raise exception 'Selecione aptidões ativas do catálogo.' using errcode='22023';
  end if;
  return (select coalesce(jsonb_agg(distinct valor order by valor),'[]'::jsonb)
    from jsonb_array_elements(selecao) as item(valor));
end;
$$;
revoke execute on function genesis_private.validar_aptidoes(jsonb,jsonb) from public, anon, authenticated;

create or replace function public.minhas_aptidoes()
returns jsonb language sql stable security definer set search_path to ''
as $$
  select jsonb_build_object(
    'catalogo', public.catalogo_aptidoes(),
    'selecionadas', coalesce(d.dados_complementares->'aptidoes_ids','[]'::jsonb)
  )
  from genesis_private.cadastro_pessoal d where d.pessoa_id=genesis_private.curso_pessoa();
$$;

create or replace function public.salvar_minhas_aptidoes(op uuid, selecao jsonb, anteriores jsonb)
returns void language plpgsql security definer set search_path to ''
as $$
declare
  titular uuid := genesis_private.curso_pessoa();
  atual jsonb;
  validada jsonb;
begin
  if titular is null or op is null then
    raise exception 'Cadastro pessoal indisponível.' using errcode='42501';
  end if;
  select coalesce(dados_complementares->'aptidoes_ids','[]'::jsonb) into atual
  from genesis_private.cadastro_pessoal where pessoa_id=titular for update;
  if not found then
    raise exception 'Cadastro pessoal indisponível.' using errcode='42501';
  end if;
  validada := genesis_private.validar_aptidoes(selecao,atual);
  if atual=validada then return; end if;
  if atual is distinct from anteriores then
    raise exception 'A seleção mudou. Atualize a página e tente novamente.' using errcode='40001';
  end if;
  update genesis_private.cadastro_pessoal
  set dados_complementares=jsonb_set(dados_complementares,'{aptidoes_ids}',validada),
      atualizado_em=statement_timestamp()
  where pessoa_id=titular;
  perform genesis_private.auditar('salvar_minhas_aptidoes',op,jsonb_build_array(atual,validada),'cadastro_pessoal',titular,null,null);
end;
$$;
revoke execute on function public.minhas_aptidoes(), public.salvar_minhas_aptidoes(uuid,jsonb,jsonb) from public, anon, authenticated;
grant execute on function public.minhas_aptidoes(), public.salvar_minhas_aptidoes(uuid,jsonb,jsonb) to authenticated;

-- Altera apenas os trechos indicados. CREATE OR REPLACE preserva identidade,
-- grants e proprietários das funções existentes. Marca ausente ou ambígua aborta.
do $patch$
declare
  trecho record;
  definicao text;
begin
  for trecho in select * from (values
    ('public.config_autocadastro(text,text)',
     $old$'pais',c.pais,'termos',$old$,
     $new$'pais',c.pais,'aptidoes_catalogo',public.catalogo_aptidoes(),'termos',$new$),
    ('genesis_private.validar_dados_pessoa(jsonb)',
     $old$    if campo='profissoes' then$old$,
     $new$    if campo='aptidoes_ids' then
      perform genesis_private.validar_aptidoes(valor);
    elsif campo='familiar_genesiano' then
      if jsonb_typeof(valor)<>'string' or valor#>>'{}' not in ('','sim','nao') then
        raise exception 'Confira a declaração sobre o familiar.' using errcode='22023';
      end if;
    elsif campo='familiar_registro' then
      if jsonb_typeof(valor)<>'string' or valor#>>'{}' not in ('','nao_registrado','localizado') then
        raise exception 'Confira o registro do familiar.' using errcode='22023';
      end if;
    elsif campo='profissoes' then$new$),
    ('public.enviar_autocadastro(uuid,text,jsonb,uuid,uuid,text)',
     $old$  select * into anterior from genesis_private.autocadastros$old$,
     $new$  if dados ? 'aptidoes_ids' then
    dados := jsonb_set(dados - 'aptidoes','{aptidoes_ids}',genesis_private.validar_aptidoes(dados->'aptidoes_ids'));
  end if;
  select * into anterior from genesis_private.autocadastros$new$)
  ) as v(assinatura, antes, depois) loop
    definicao := pg_get_functiondef(to_regprocedure(trecho.assinatura));
    if definicao is null then
      raise exception 'Função-base ausente: %', trecho.assinatura;
    end if;
    if strpos(definicao,trecho.depois)>0 then continue; end if;
    if length(definicao)-length(replace(definicao,trecho.antes,''))<>length(trecho.antes) then
      raise exception 'Contrato-base não reconhecido: %', trecho.assinatura;
    end if;
    execute replace(definicao,trecho.antes,trecho.depois);
  end loop;
end $patch$;

commit;
