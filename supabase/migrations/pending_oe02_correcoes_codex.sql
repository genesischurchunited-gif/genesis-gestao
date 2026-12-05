-- Ordem de Execução nº 02 · correções da revisão técnica do Codex de 05/12/2026.

-- CDX-01 · connect_publico_definir: autorização positiva e explícita. A versão anterior usava
-- "not (connect_papel(...)='lider' or pessoas_admin(...))": sem papel no Connect a expressão resultava em NULL e o IF não recusava.
-- CDX-05 · o Instagram deixa de ser recebido aqui: o Cadastro Base é a única fonte oficial.
drop function public.connect_publico_definir(uuid,uuid,boolean,text);
create function public.connect_publico_definir(op uuid, campus uuid, ativo boolean) returns uuid
language plpgsql security definer set search_path to '' as $$
declare p uuid:=genesis_private.connect_pessoa(); cmd jsonb:=jsonb_build_array(campus,ativo); id uuid; autorizado boolean;
begin
  autorizado:=p is not null and campus is not null
    and exists(select 1 from public.campus c where c.campus_id=campus and c.ativo)
    and (coalesce(genesis_private.connect_papel(campus,p)='lider',false) or coalesce(genesis_private.pessoas_admin(campus),false));
  if autorizado is not true then raise exception 'Configuração indisponível' using errcode='42501'; end if;
  if ativo is null then raise exception 'Informe a situação do formulário' using errcode='22023'; end if;
  id:=genesis_private.iniciar('connect_publico_definir',op,cmd);
  if id is not null then return id; end if;
  if ativo and (genesis_private.connect_aviso(campus)).termo_id is null then
    raise exception 'Publique o aviso de privacidade validado antes de ativar o formulário' using errcode='22023';
  end if;
  insert into genesis_private.connect_publico(campus_id,ativo,atualizado_por)
  values(campus,ativo,genesis_private.ator())
  on conflict (campus_id) do update set ativo=excluded.ativo,atualizado_em=statement_timestamp(),atualizado_por=excluded.atualizado_por;
  perform genesis_private.auditar('connect_publico_definir',op,cmd,'connect_publico',campus,campus,null);
  return campus;
end $$;
revoke all on function public.connect_publico_definir(uuid,uuid,boolean) from public,anon;
grant execute on function public.connect_publico_definir(uuid,uuid,boolean) to authenticated;

-- CDX-05 · fonte única do Instagram: valores válidos ainda guardados no Connect ou na transição (CDX-03) passam ao Cadastro Base
-- quando o campus ainda não tem Instagram lá; valores inválidos ficam na transição para revisão manual (nada é descartado).
insert into genesis_private.migracao_connect_instagram(campus_id,instagram,atualizado_por)
select p.campus_id,p.instagram,p.atualizado_por from genesis_private.connect_publico p where p.instagram is not null
on conflict (campus_id) do nothing;
insert into genesis_private.campus_redes(campus_id,plataforma,url,atualizado_por)
select m.campus_id,'instagram',m.instagram,m.atualizado_por from genesis_private.migracao_connect_instagram m
where m.instagram ~ '^https://([a-z0-9-]+\.)?instagram\.com/[^[:space:]]*$' and char_length(m.instagram) between 12 and 308
  and not exists(select 1 from genesis_private.campus_redes r where r.campus_id=m.campus_id and r.plataforma='instagram');
delete from genesis_private.migracao_connect_instagram m
where exists(select 1 from genesis_private.campus_redes r where r.campus_id=m.campus_id and r.plataforma='instagram');

-- Somente redes ativas do Cadastro Base. A inativação retira o Instagram do formulário público, da biblioteca do Connect,
-- das mensagens ({instagram}) e do painel; não há mais retorno ao valor antigo do Connect.
create or replace function genesis_private.base_instagram(campus uuid) returns text
language sql stable security definer set search_path to '' as $$
  select r.url from genesis_private.campus_redes r where r.campus_id=campus and r.plataforma='instagram' and r.ativo
  order by r.atualizado_em desc limit 1
$$;

create or replace function public.connect_publico_config(codigo_campus text) returns jsonb
language sql stable security definer set search_path to '' as $$
  select jsonb_build_object('nome',c.nome,'idioma',genesis_private.connect_idioma(c.campus_id),
    'ativo',coalesce(p.ativo,false) and a.termo_id is not null,
    'instagram',genesis_private.base_instagram(c.campus_id),
    'aviso',case when a.termo_id is null then null else jsonb_build_object('id',a.termo_id,'versao',a.versao,'conteudo',a.conteudo) end)
  from public.campus c
  left join genesis_private.connect_publico p on p.campus_id=c.campus_id
  left join lateral (select * from genesis_private.connect_aviso(c.campus_id)) a on true
  where c.codigo=codigo_campus and c.ativo
$$;

create or replace function public.connect_painel(campus uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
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
end $$;

-- A coluna duplicada deixa de existir; nenhuma função a lê depois das substituições acima.
alter table genesis_private.connect_publico drop column instagram;

-- CDX-06 · alerta de contribuição a todo pastor responsável e a toda Tesouraria ativos do campus, inclusive quando
-- um deles é o autor da alteração (antes o autor era excluído).
create or replace function public.cadastro_contribuicao_salvar(op uuid, campus uuid, contribuicao uuid, versao integer, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,contribuicao,versao,dados); id uuid; antes jsonb; depois jsonb; acao text;
  atual genesis_private.campus_contribuicoes; m text:=dados->>'modalidade';
  sensiveis text[]:=array['modalidade','pix_tipo','pix_chave','banco','agencia','conta','tipo_conta','titular','ativo'];
begin
  if coalesce(genesis_private.base_pode_financeiro(campus),false) is not true then raise exception 'Contribuições indisponíveis' using errcode='42501'; end if;
  if m is null or m not in ('pix','conta') then raise exception 'Escolha Pix ou conta' using errcode='22023'; end if;
  id:=genesis_private.iniciar('cadastro_contribuicao_salvar',op,cmd);
  if id is not null then return id; end if;
  if contribuicao is null then
    insert into genesis_private.campus_contribuicoes(campus_id,modalidade,finalidade,titular,pix_tipo,pix_chave,banco,agencia,conta,tipo_conta,divulgar,ativo,atualizado_por)
    values(campus,m,btrim(dados->>'finalidade'),btrim(dados->>'titular'),
      case when m='pix' then dados->>'pix_tipo' end,case when m='pix' then btrim(dados->>'pix_chave') end,
      case when m='conta' then btrim(dados->>'banco') end,case when m='conta' then btrim(dados->>'agencia') end,
      case when m='conta' then btrim(dados->>'conta') end,case when m='conta' then dados->>'tipo_conta' end,
      coalesce((dados->>'divulgar')::boolean,true),true,genesis_private.ator()) returning contribuicao_id into id;
    acao:='criacao';
  else
    select * into atual from genesis_private.campus_contribuicoes c where c.contribuicao_id=contribuicao and c.campus_id=campus for update;
    if not found then raise exception 'Contribuição não encontrada' using errcode='22023'; end if;
    if atual.versao<>versao then raise exception 'Registro alterado por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
    antes:=to_jsonb(atual)-'campus_id'-'atualizado_por'-'atualizado_em'-'versao';
    update genesis_private.campus_contribuicoes c set modalidade=m,finalidade=btrim(dados->>'finalidade'),titular=btrim(dados->>'titular'),
      pix_tipo=case when m='pix' then dados->>'pix_tipo' end,pix_chave=case when m='pix' then btrim(dados->>'pix_chave') end,
      banco=case when m='conta' then btrim(dados->>'banco') end,agencia=case when m='conta' then btrim(dados->>'agencia') end,
      conta=case when m='conta' then btrim(dados->>'conta') end,tipo_conta=case when m='conta' then dados->>'tipo_conta' end,
      divulgar=coalesce((dados->>'divulgar')::boolean,c.divulgar),ativo=coalesce((dados->>'ativo')::boolean,c.ativo),
      versao=c.versao+1,atualizado_em=statement_timestamp(),atualizado_por=genesis_private.ator()
      where c.contribuicao_id=contribuicao returning contribuicao_id into id;
    acao:=case when atual.ativo and not coalesce((dados->>'ativo')::boolean,true) then 'inativacao'
      when not atual.ativo and coalesce((dados->>'ativo')::boolean,false) then 'reativacao' else 'alteracao' end;
  end if;
  select to_jsonb(c)-'campus_id'-'atualizado_por'-'atualizado_em'-'versao' into depois from genesis_private.campus_contribuicoes c where c.contribuicao_id=id;
  insert into genesis_private.campus_contribuicoes_historico(contribuicao_id,campus_id,ator,acao,antes,depois)
    values(id,campus,genesis_private.ator(),acao,antes,depois);
  if antes is null or exists(select 1 from unnest(sensiveis) k where antes->k is distinct from depois->k) then
    insert into genesis_private.alertas_internos(campus_id,pessoa_id,tipo,titulo,dados)
    select distinct campus,r.pessoa_id,'contribuicao_alterada',
      case acao when 'criacao' then 'Nova forma de contribuição' when 'inativacao' then 'Forma de contribuição inativada'
        when 'reativacao' then 'Forma de contribuição reativada' else 'Dados de contribuição alterados' end||' · '||(depois->>'finalidade'),
      jsonb_build_object('contribuicao',id,'acao',acao,'modalidade',depois->>'modalidade','autor_destinatario',r.pessoa_id is not distinct from genesis_private.base_pessoa())
    from genesis_private.campus_responsaveis r
    where r.campus_id=campus and r.fim_em is null and r.funcao in ('pastor_responsavel','tesouraria');
  end if;
  perform genesis_private.auditar('cadastro_contribuicao_salvar',op,cmd,'campus_contribuicao',id,campus,null);
  return id;
end $$;

-- Mesma classe de defeito de CDX-01, encontrada na varredura: inscrição de contato do Connect (pessoa_id nulo) deixava a
-- condição de cancelamento em NULL para quem não é gestor da turma. Autorização positiva e explícita.
create or replace function public.curso_inscricao_cancelar(op uuid, campus uuid, inscricao uuid) returns uuid
language plpgsql security definer set search_path to '' as $$
declare i genesis_private.curso_inscricoes; e genesis_private.curso_edicoes; cmd jsonb:=jsonb_build_array(campus,inscricao); previa uuid; autorizado boolean;
begin
  select * into i from genesis_private.curso_inscricoes k where k.inscricao_id=inscricao for update;
  select * into e from genesis_private.curso_edicoes k where k.edicao_id=i.edicao_id and k.campus_id=campus;
  autorizado:=e.edicao_id is not null and (coalesce(i.pessoa_id=genesis_private.curso_pessoa(),false)
    or coalesce(genesis_private.curso_papel(e.edicao_id),'') in ('lider','coordenacao'));
  if autorizado is not true then raise exception 'Inscrição indisponível' using errcode='42501'; end if;
  previa:=genesis_private.iniciar('curso_inscricao_cancelar',op,cmd);
  if previa is not null then return previa; end if;
  if i.situacao<>'ativa' then raise exception 'Inscrição já cancelada' using errcode='22023'; end if;
  update genesis_private.curso_inscricoes k set situacao='cancelada',cancelado_em=statement_timestamp(),cancelado_por=genesis_private.ator() where k.inscricao_id=inscricao;
  perform genesis_private.auditar('curso_inscricao_cancelar',op,cmd,'curso_inscricao',inscricao,campus,null);
  return inscricao;
end $$;
