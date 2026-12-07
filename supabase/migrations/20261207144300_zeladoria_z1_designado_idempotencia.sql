-- A16 Z1 · correção: o integrante designado para contagem atua na área pessoal (não é elegível ao Modo Gestão), então a
-- designação é verificada com a sessão válida, sem exigir Modo Gestão. A gestão continua exigindo Modo Gestão.
-- Idempotência: configuração e designação passam a registrar o identificador na auditoria, para que a repetição da mesma
-- operação devolva o resultado sem nova gravação. Reversão: supabase/homologacao/reverter-zeladoria-z1.sql.
create or replace function genesis_private.zeladoria_designado(campus uuid, atividade text) returns boolean
language sql stable security definer set search_path = '' as $$
  select genesis_private.curso_pessoa() is not null and exists(
    select 1 from genesis_private.zeladoria_designacoes d
    join genesis_private.ministerio_vinculos v on v.pessoa_id = d.pessoa_id and v.campus_id = d.campus_id
      and v.componente_id = genesis_private.zeladoria_componente() and v.fim_em is null and v.inicio_em <= statement_timestamp()
    where d.campus_id = campus and d.pessoa_id = genesis_private.curso_pessoa() and d.atividade = zeladoria_designado.atividade
      and d.fim_em is null and genesis_private.gc_genesiano(d.pessoa_id, campus))
$$;
revoke all on function genesis_private.zeladoria_designado(uuid,text) from public, anon, authenticated;

create or replace function public.zeladoria_conferencia_configurar(op uuid, campus uuid, dia integer)
returns void language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, dia);
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria define o dia da conferência.' using errcode = '42501';
  end if;
  if dia is null or dia not between 1 and 31 then raise exception 'Informe um dia entre 1 e 31.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_conferencia_configurar', op, cmd);
  if registro is not null then return; end if;
  insert into genesis_private.zeladoria_conferencia_config(campus_id, dia, atualizado_por) values (campus, dia, genesis_private.ator())
    on conflict (campus_id) do update set dia = excluded.dia, atualizado_por = excluded.atualizado_por, atualizado_em = statement_timestamp();
  perform genesis_private.auditar('zeladoria_conferencia_configurar', op, cmd, 'zeladoria_conferencia_config', campus, campus, null);
end $$;

create or replace function public.zeladoria_designar(op uuid, campus uuid, pessoa uuid, atividade text, ativo boolean)
returns void language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, pessoa, atividade, ativo);
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria designa integrantes.' using errcode = '42501';
  end if;
  if atividade not in ('contagem') then raise exception 'Atividade não disponível nesta etapa.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_designar', op, cmd);
  if registro is not null then return; end if;
  if ativo then
    if not exists(select 1 from genesis_private.ministerio_vinculos v where v.pessoa_id = pessoa and v.campus_id = campus
        and v.componente_id = genesis_private.zeladoria_componente() and v.fim_em is null) then
      raise exception 'A pessoa precisa ser integrante da Zeladoria neste campus.' using errcode = '22023';
    end if;
    insert into genesis_private.zeladoria_designacoes(campus_id, pessoa_id, atividade, autor)
      values (campus, pessoa, atividade, genesis_private.ator()) on conflict do nothing returning designacao_id into registro;
    if registro is null then
      select d.designacao_id into registro from genesis_private.zeladoria_designacoes d
        where d.campus_id = campus and d.pessoa_id = pessoa and d.atividade = zeladoria_designar.atividade and d.fim_em is null;
    end if;
  else
    update genesis_private.zeladoria_designacoes d set fim_em = clock_timestamp(), encerrado_por = genesis_private.ator()
      where d.campus_id = campus and d.pessoa_id = pessoa and d.atividade = zeladoria_designar.atividade and d.fim_em is null
      returning d.designacao_id into registro;
    if registro is null then raise exception 'Não há designação vigente para encerrar.' using errcode = '22023'; end if;
  end if;
  perform genesis_private.auditar('zeladoria_designar', op, cmd, 'zeladoria_designacao', registro, campus, null);
end $$;
