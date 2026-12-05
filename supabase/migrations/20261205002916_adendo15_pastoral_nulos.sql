-- Correção (teste da Etapa 03): comparações com NULL liberavam o encaminhamento de contato sem responsável
-- e a atualização de caso sem atendente atribuído. As condições passam a ser estritamente verdadeiras.
create or replace function public.pastoral_cuidado_solicitar(op uuid, campus uuid, contato uuid, motivo text) returns uuid
language plpgsql security definer set search_path to '' as $$
declare p uuid:=genesis_private.connect_pessoa(); papel text:=genesis_private.connect_papel(campus,p); id uuid;
  cmd jsonb:=jsonb_build_array(campus,contato,motivo); alvo genesis_private.connect_contatos;
begin
  if p is null then raise exception 'Encaminhamento indisponível' using errcode='42501'; end if;
  select * into alvo from genesis_private.connect_contatos c where c.contato_id=contato and c.campus_id=campus;
  if not found or not coalesce(papel in ('lider','auxiliar') or (papel='integrante' and alvo.responsavel is not distinct from p)
    or cardinality(genesis_private.pastoral_papeis(campus,p))>0,false) then
    raise exception 'Encaminhamento indisponível' using errcode='42501';
  end if;
  if motivo is null or char_length(btrim(motivo)) not between 3 and 1000 then raise exception 'Descreva o motivo (3 a 1000 caracteres)' using errcode='22023'; end if;
  id:=genesis_private.iniciar('pastoral_cuidado_solicitar',op,cmd);
  if id is not null then return id; end if;
  insert into genesis_private.pastoral_cuidados(campus_id,contato_id,solicitante,motivo)
    values(campus,contato,genesis_private.ator(),btrim(motivo)) returning caso_id into id;
  perform genesis_private.auditar('pastoral_cuidado_solicitar',op,cmd,'pastoral_cuidado',id,campus,null);
  return id;
end $$;

create or replace function public.pastoral_cuidado_atualizar(op uuid, campus uuid, caso uuid, versao integer, acao text, dados jsonb) returns uuid
language plpgsql security definer set search_path to '' as $$
declare p uuid:=genesis_private.connect_pessoa(); papeis text[]:=genesis_private.pastoral_papeis(campus,p);
  k genesis_private.pastoral_cuidados; cmd jsonb:=jsonb_build_array(campus,caso,versao,acao,dados); alvo uuid; texto text:=nullif(btrim(dados->>'texto'),'');
begin
  if p is null or cardinality(papeis)=0 then raise exception 'Cuidado pastoral indisponível' using errcode='42501'; end if;
  select * into k from genesis_private.pastoral_cuidados c where c.caso_id=caso and c.campus_id=campus for update;
  if not found or not ('responsavel'=any(papeis) or k.atribuido is not distinct from p) then raise exception 'Cuidado pastoral indisponível' using errcode='42501'; end if;
  if genesis_private.iniciar('pastoral_cuidado_atualizar',op,cmd) is not null then return caso; end if;
  if k.versao<>versao then raise exception 'O caso foi alterado por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
  if acao='atribuir' then
    alvo:=(dados->>'pessoa')::uuid;
    if not 'responsavel'=any(papeis) then raise exception 'Somente responsáveis atribuem casos' using errcode='42501'; end if;
    if alvo is null or not (genesis_private.pastoral_papeis(campus,alvo) && array['responsavel','pastor','presbitero']) then
      raise exception 'Atribua a um responsável, pastor ou presbítero do campus' using errcode='22023';
    end if;
    update genesis_private.pastoral_cuidados c set atribuido=alvo,estado=case when c.estado='aberto' then 'em_atendimento' else c.estado end,versao=c.versao+1 where c.caso_id=caso;
    insert into genesis_private.pastoral_cuidado_registros(caso_id,autor,tipo,texto) values(caso,genesis_private.ator(),'atribuicao',null);
  elsif acao='nota' then
    if texto is null or char_length(texto)>2000 then raise exception 'Escreva a anotação (até 2000 caracteres)' using errcode='22023'; end if;
    update genesis_private.pastoral_cuidados c set versao=c.versao+1 where c.caso_id=caso;
    insert into genesis_private.pastoral_cuidado_registros(caso_id,autor,tipo,texto) values(caso,genesis_private.ator(),'nota',texto);
  elsif acao='encerrar' then
    if k.estado='encerrado' then raise exception 'Caso já encerrado' using errcode='22023'; end if;
    update genesis_private.pastoral_cuidados c set estado='encerrado',encerrado_em=statement_timestamp(),versao=c.versao+1 where c.caso_id=caso;
    insert into genesis_private.pastoral_cuidado_registros(caso_id,autor,tipo,texto) values(caso,genesis_private.ator(),'encerramento',texto);
  elsif acao='reabrir' then
    if k.estado<>'encerrado' then raise exception 'Caso não está encerrado' using errcode='22023'; end if;
    update genesis_private.pastoral_cuidados c set estado=case when c.atribuido is null then 'aberto' else 'em_atendimento' end,encerrado_em=null,versao=c.versao+1 where c.caso_id=caso;
    insert into genesis_private.pastoral_cuidado_registros(caso_id,autor,tipo,texto) values(caso,genesis_private.ator(),'reabertura',texto);
  else
    raise exception 'Ação inválida' using errcode='22023';
  end if;
  perform genesis_private.auditar('pastoral_cuidado_atualizar',op,cmd,'pastoral_cuidado',caso,campus,null);
  return caso;
end $$;

revoke all on function public.pastoral_cuidado_solicitar(uuid,uuid,uuid,text),public.pastoral_cuidado_atualizar(uuid,uuid,uuid,integer,text,jsonb) from public,anon;
grant execute on function public.pastoral_cuidado_solicitar(uuid,uuid,uuid,text),public.pastoral_cuidado_atualizar(uuid,uuid,uuid,integer,text,jsonb) to authenticated;
