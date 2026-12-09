export function approvalFunctions(source) {
  const find = signature => {
    const prefix = 'create function ' + signature + '(';
    const start = source.indexOf(prefix);
    const end = source.indexOf('$$;', source.indexOf('$$',start)+2);
    if (start < 0 || end < 0) throw Error('Função-base ausente: '+signature);
    return source.slice(start,end+3);
  };
  // Ajustes posteriores da RC65, recuperados das definições anexadas à ordem.
  const create = find('genesis_private.criar_pessoa_ficha')
    .replace("case when menor then 'genesiano' else 'frequentador' end","'genesiano'");
  const review = find('public.revisar_autocadastro')
    .replace('pid uuid; resposta uuid;','pid uuid; resposta uuid; conta genesis_private.usuarios%rowtype;')
    .replace(
      `if a.responsavel_id is null and exists(select 1 from genesis_private.usuarios where auth_user_id=a.autor_auth_id) then
      raise exception 'A conta já possui cadastro. Conferência administrativa necessária.' using errcode='23505';
    end if;`,
      `if a.responsavel_id is null then
      select * into conta from genesis_private.usuarios where auth_user_id=a.autor_auth_id for update;
      if found and conta.pessoa_id is not null then
        raise exception 'A conta já possui cadastro. Conferência administrativa necessária.' using errcode='23505';
      end if;
    end if;`)
    .replace("campus_alvo,a.dados,a.responsavel_id","campus_alvo,a.dados-'trilha',a.responsavel_id")
    .replace(
      'insert into genesis_private.usuarios(auth_user_id,pessoa_id,ativo) values(a.autor_auth_id,pid,true);',
      `if conta.usuario_id is not null then
        update genesis_private.usuarios set pessoa_id=pid where usuario_id=conta.usuario_id and pessoa_id is null;
        if not found then raise exception 'A conta já possui cadastro. Conferência administrativa necessária.' using errcode='23505';end if;
      else
        insert into genesis_private.usuarios(auth_user_id,pessoa_id,ativo) values(a.autor_auth_id,pid,true);
      end if;`)
    .replace('a.termo_genesiano]) t;','a.termo_genesiano]) t where t is not null;');
  if (!review.includes('conta.usuario_id is not null') || !review.includes('where t is not null'))
    throw Error('Contrato de aprovação não reconhecido');
  return [
    find('genesis_private.pessoa_candidata'),
    find('genesis_private.salvar_ficha_pessoa'),
    create,
    find('public.listar_autocadastros'),
    review,
    'revoke execute on function genesis_private.pessoa_candidata(jsonb,date,uuid), genesis_private.salvar_ficha_pessoa(uuid,jsonb,date,uuid), genesis_private.criar_pessoa_ficha(uuid,jsonb,uuid) from public,anon,authenticated,service_role;',
    'revoke execute on function public.listar_autocadastros(uuid), public.revisar_autocadastro(uuid,uuid,uuid,boolean) from public,anon;',
    'grant execute on function public.listar_autocadastros(uuid), public.revisar_autocadastro(uuid,uuid,uuid,boolean) to authenticated;'
  ].join('\n');
}
