set local lock_timeout='3s';
alter table genesis_private.cadastro_pessoal
  add column profissoes text[],
  add column profissao_outra text check(char_length(profissao_outra)<=120);

create function public.atualizar_meu_cadastro(op uuid,alteracoes jsonb) returns uuid
language plpgsql security definer set search_path='' as $$
declare uid uuid:=genesis_private.ator(); pid uuid; anterior jsonb; parcial jsonb;
  cargos text[]; outra text; resposta uuid; resultado uuid;
  campos constant text[]:=array['nascimento','email_contato','whatsapp','profissao','estado_civil','apelido',
    'sexo','naturalidade','escolaridade','pais_residencia','cep','logradouro','numero','complemento',
    'bairro','cidade','estado','telefone_alternativo','instagram'];
begin
  select u.pessoa_id into pid from genesis_private.usuarios u where u.usuario_id=uid and u.ativo;
  if pid is null then raise exception 'Conta sem vínculo autorizado' using errcode='42501'; end if;
  if jsonb_typeof(alteracoes) is distinct from 'object' or octet_length(alteracoes::text)>12000
    or exists(select 1 from jsonb_each(alteracoes) e
      where e.key<>'profissoes' and (not (e.key=any(campos||array['profissao_outra'])) or jsonb_typeof(e.value)<>'string'))
  then raise exception 'Confira os campos do cadastro' using errcode='22023'; end if;
  if alteracoes ? 'escolaridade' and not (alteracoes->>'escolaridade'=any(array[
    'Educação infantil','Fundamental incompleto','Fundamental completo','Médio incompleto','Médio completo',
    'Técnico','Superior incompleto','Superior completo','Especialização','Mestrado','Doutorado','Não informado'
  ])) then raise exception 'Selecione a escolaridade na lista' using errcode='22023'; end if;
  perform 1 from public.pessoas p where p.pessoa_id=pid for update;
  resposta:=genesis_private.iniciar('atualizar_meu_cadastro',op,alteracoes);
  if resposta is not null then return resposta; end if;
  select to_jsonb(c),c.profissoes,c.profissao_outra into anterior,cargos,outra
    from genesis_private.cadastro_pessoal c where c.pessoa_id=pid for update;
  select coalesce(jsonb_object_agg(e.key,e.value),'{}') into parcial
    from jsonb_each(coalesce(anterior,'{}') || (alteracoes-'profissoes'-'profissao_outra')) e
    where e.key=any(campos);
  if alteracoes ? 'profissoes' then
    if jsonb_typeof(alteracoes->'profissoes') is distinct from 'array' then
      raise exception 'Confira a lista de profissões' using errcode='22023';
    end if;
    if jsonb_array_length(alteracoes->'profissoes')>25 or exists (
      select 1 from jsonb_array_elements(alteracoes->'profissoes') e
      where jsonb_typeof(e)<>'string' or char_length(btrim(e#>>'{}')) not between 1 and 120
    ) then raise exception 'Confira a lista de profissões' using errcode='22023'; end if;
    select coalesce(array_agg(t.nome order by t.pos),'{}') into cargos from (
      select btrim(e.nome) nome,min(e.pos) pos
      from jsonb_array_elements_text(alteracoes->'profissoes') with ordinality e(nome,pos)
      group by btrim(e.nome)
    ) t;
    outra:=nullif(btrim(alteracoes->>'profissao_outra'),'');
    parcial:=parcial||jsonb_build_object('profissao',left(concat_ws(', ',nullif(array_to_string(cargos,', '),''),outra),120));
  elsif alteracoes ? 'profissao_outra' then
    raise exception 'Selecione a lista de profissões junto com o complemento' using errcode='22023';
  end if;
  resultado:=public.salvar_meu_cadastro(gen_random_uuid(),parcial);
  if alteracoes ? 'profissoes' then
    update genesis_private.cadastro_pessoal c set profissoes=cargos,profissao_outra=outra where c.pessoa_id=pid;
  end if;
  perform genesis_private.auditar('atualizar_meu_cadastro',op,alteracoes,'pessoa',pid,null,null);
  return resultado;
end;
$$;
revoke all on function public.atualizar_meu_cadastro(uuid,jsonb) from public,anon,authenticated,service_role;
grant execute on function public.atualizar_meu_cadastro(uuid,jsonb) to authenticated;

notify pgrst, 'reload schema';