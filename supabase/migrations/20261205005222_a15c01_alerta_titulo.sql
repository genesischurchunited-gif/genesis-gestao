-- A15-C01-R006 · Correção: precedência entre || e ->> no título do alerta interno (o teste em homologação acusou erro).
create or replace function public.cadastro_contribuicao_salvar(op uuid, campus uuid, contribuicao uuid, versao integer, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,contribuicao,versao,dados); id uuid; antes jsonb; depois jsonb; acao text;
  atual genesis_private.campus_contribuicoes; m text:=dados->>'modalidade';
  sensiveis text[]:=array['modalidade','pix_tipo','pix_chave','banco','agencia','conta','tipo_conta','titular','ativo'];
begin
  if not genesis_private.base_pode_financeiro(campus) then raise exception 'Contribuições indisponíveis' using errcode='42501'; end if;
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
      jsonb_build_object('contribuicao',id,'acao',acao,'modalidade',depois->>'modalidade')
    from genesis_private.campus_responsaveis r
    where r.campus_id=campus and r.fim_em is null and r.funcao in ('pastor_responsavel','tesouraria')
      and r.pessoa_id is distinct from genesis_private.base_pessoa();
  end if;
  perform genesis_private.auditar('cadastro_contribuicao_salvar',op,cmd,'campus_contribuicao',id,campus,null);
  return id;
end $$;
