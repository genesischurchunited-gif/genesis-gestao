alter table genesis_private.impactos_processos
  add column versao_revisao integer not null default 1,
  add column revisado_por_usuario_id uuid references genesis_private.usuarios(usuario_id);

create function public.registrar_revisao_processo(
  op uuid, alvo uuid, versao_esperada integer, responsavel text, concluida boolean, evidencia text
) returns uuid
language plpgsql security definer set search_path = ''
as $$
declare
  responsavel_limpo text := nullif(btrim(responsavel), '');
  evidencia_limpa text := nullif(btrim(evidencia), '');
  comando jsonb;
  registro uuid;
begin
  if not genesis_private.permite('gestao', null) then
    raise exception 'Operação indisponível' using errcode = '42501';
  end if;
  if responsavel_limpo is null or char_length(responsavel_limpo) > 150
    or lower(responsavel_limpo) = 'a designar' or concluida is null
    or (concluida and evidencia_limpa is null)
    or (not concluida and evidencia_limpa is not null)
    or char_length(evidencia_limpa) > 2000 then
    raise exception 'Confira o responsável e a evidência da revisão' using errcode = '22023';
  end if;

  comando := jsonb_build_array(alvo, versao_esperada, responsavel_limpo, concluida, evidencia_limpa);
  registro := genesis_private.iniciar('registrar_revisao_processo', op, comando);
  if registro is not null then return registro; end if;

  update genesis_private.impactos_processos i
  set responsavel_revisao = responsavel_limpo,
      situacao = case when concluida then 'atualizado_apos_alteracao' else 'em_revisao' end,
      versao_revisao = i.versao_revisao + 1,
      revisado_em = case when concluida then statement_timestamp() end,
      evidencia_revisao = evidencia_limpa,
      revisado_por_usuario_id = case when concluida then genesis_private.ator() end
  where i.impacto_id = alvo and i.versao_revisao = versao_esperada
    and i.situacao in ('necessita_revisao', 'em_revisao')
  returning i.impacto_id into registro;

  if not found then
    raise exception 'A revisão mudou ou foi concluída. Recarregue a lista.' using errcode = '40001';
  end if;
  perform genesis_private.auditar('registrar_revisao_processo', op, comando, 'impacto_processo', registro, null, null);
  return registro;
end;
$$;
revoke all on function public.registrar_revisao_processo(uuid, uuid, integer, text, boolean, text)
  from public, anon, authenticated, service_role;
grant execute on function public.registrar_revisao_processo(uuid, uuid, integer, text, boolean, text)
  to authenticated;

create or replace function public.impactos_processos() returns jsonb
language sql stable security definer set search_path = ''
as $$
  select coalesce(jsonb_agg(to_jsonb(i) order by
    (i.situacao not in ('necessita_revisao', 'em_revisao')), i.data_alteracao desc, i.processo, i.impacto_id), '[]'::jsonb)
  from (
    select impacto_id, regra_codigo, processo, alteracao, documento, versao_anterior, nova_versao,
      responsavel_revisao, data_alteracao, situacao, revisado_em, evidencia_revisao, versao_revisao
    from genesis_private.impactos_processos
    where genesis_private.permite('gestao', null)
  ) i
$$;
