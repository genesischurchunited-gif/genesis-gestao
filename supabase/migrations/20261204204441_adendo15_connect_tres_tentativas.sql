-- A15-07 · Regra das três tentativas (decisão do responsável em 04/12/2026, DEC-012):
-- tentativas sem resposta consecutivas; uma tentativa a menos de 24 h da anterior contada não conta de novo;
-- um contato efetivo ou a reabertura zera a contagem. Na terceira, o acompanhamento encerra com motivo sem_retorno.

create function genesis_private.connect_ancora(alvo uuid, antes timestamptz) returns timestamptz
language sql stable security definer set search_path='' as $$
  select greatest(c.iniciado_em, coalesce((select max(h.registrado_em) from genesis_private.connect_historico h
    where h.contato_id=alvo and h.tipo='contato' and h.dados->>'resultado'='efetivo' and h.registrado_em<=antes),'-infinity'))
  from genesis_private.connect_contatos c where c.contato_id=alvo
$$;

create function genesis_private.connect_marcar_tentativa() returns trigger
language plpgsql security definer set search_path='' as $$
declare ultima timestamptz;
begin
  if new.tipo='contato' and new.dados->>'resultado'='sem_resposta' then
    select max(h.registrado_em) into ultima from genesis_private.connect_historico h
      where h.contato_id=new.contato_id and h.tipo='contato' and h.dados->>'conta'='true'
        and h.registrado_em>=genesis_private.connect_ancora(new.contato_id,new.registrado_em);
    new.dados:=new.dados||jsonb_build_object('conta', ultima is null or new.registrado_em>=ultima+interval '24 hours');
  end if;
  return new;
end $$;

create function genesis_private.connect_aplicar_tentativas() returns trigger
language plpgsql security definer set search_path='' as $$
declare total integer; c genesis_private.connect_contatos%rowtype;
begin
  if new.tipo<>'contato' or new.dados->>'conta' is distinct from 'true' then return null; end if;
  select * into c from genesis_private.connect_contatos t where t.contato_id=new.contato_id for update;
  if c.encerrado_em is not null then return null; end if;
  select count(*) into total from genesis_private.connect_historico h
    where h.contato_id=new.contato_id and h.tipo='contato' and h.dados->>'conta'='true'
      and h.registrado_em>=genesis_private.connect_ancora(new.contato_id,new.registrado_em);
  if total>=3 then
    update genesis_private.connect_contatos t set encerrado_em=new.registrado_em,motivo='sem_retorno',versao=t.versao+1
      where t.contato_id=new.contato_id;
    insert into genesis_private.connect_historico(contato_id,tipo,autor,dados)
      values(new.contato_id,'encerramento',null,jsonb_build_object('motivo','sem_retorno','automatico',true,'tentativas',total));
  end if;
  return null;
end $$;

create trigger connect_tentativa_marcar before insert on genesis_private.connect_historico
  for each row execute function genesis_private.connect_marcar_tentativa();
create trigger connect_tentativa_aplicar after insert on genesis_private.connect_historico
  for each row execute function genesis_private.connect_aplicar_tentativas();

revoke all on function genesis_private.connect_ancora(uuid,timestamptz),genesis_private.connect_marcar_tentativa(),
  genesis_private.connect_aplicar_tentativas() from public,anon,authenticated,service_role;

-- Painel: contagem atual de tentativas e indicação de encerramento automático para a liderança.
create or replace function public.connect_painel(campus uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare p uuid:=genesis_private.connect_pessoa(); papel text:=genesis_private.connect_papel(campus,p); admin boolean;
begin
  admin:=genesis_private.pessoas_admin(campus);
  if p is null or (papel is null and not admin) or not exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) then
    raise exception 'Connect indisponível para este campus' using errcode='42501';
  end if;
  return jsonb_build_object('papel',papel,'admin',admin,'agora',statement_timestamp(),
    'fuso',(select c.fuso_iana from public.campus c where c.campus_id=campus),
    'equipe',case when admin or papel in ('lider','auxiliar') then (
      select coalesce(jsonb_agg(jsonb_build_object('pessoa',x.pessoa_id,'nome',x.nome,'papel',e.papel) order by x.nome),'[]'::jsonb)
      from genesis_private.connect_equipe e join public.pessoas x using(pessoa_id)
      where e.campus_id=campus and e.fim_em is null and genesis_private.gc_genesiano(x.pessoa_id,campus)
    ) else '[]'::jsonb end,
    'contatos',coalesce((
      select jsonb_agg(to_jsonb(q) order by q.recebido_em desc)
      from (
        select c.contato_id,c.nome,c.telefone,c.cidade,c.bairro,c.classificacao,c.intencao,c.responsavel,c.versao,
          c.recebido_em,c.iniciado_em,c.prazo_em,c.encerrado_em,c.motivo,
          exists(select 1 from genesis_private.connect_historico h where h.contato_id=c.contato_id
            and h.tipo='contato' and h.registrado_em>=c.iniciado_em) as tentativa,
          (select max(h.registrado_em) from genesis_private.connect_historico h
            where h.contato_id=c.contato_id and h.tipo='contato' and h.registrado_em>=c.iniciado_em) as ultimo_contato,
          case when c.encerrado_em is null then (select count(*) from genesis_private.connect_historico h
            where h.contato_id=c.contato_id and h.tipo='contato' and h.dados->>'conta'='true'
              and h.registrado_em>=genesis_private.connect_ancora(c.contato_id,statement_timestamp())) end as tentativas_sem_resposta,
          (c.encerrado_em is not null and exists(select 1 from genesis_private.connect_historico h
            where h.contato_id=c.contato_id and h.tipo='encerramento' and h.dados->>'automatico'='true'
              and h.registrado_em=c.encerrado_em)) as encerrado_automaticamente
        from genesis_private.connect_contatos c
        where c.campus_id=campus and (papel in ('lider','auxiliar') or (papel='integrante' and c.responsavel=p))
      ) q
    ),'[]'::jsonb));
end $$;