-- O encerramento automático usa o mesmo horário da tentativa que o provocou.
create or replace function genesis_private.connect_aplicar_tentativas() returns trigger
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
    insert into genesis_private.connect_historico(contato_id,tipo,autor,registrado_em,dados)
      values(new.contato_id,'encerramento',null,new.registrado_em,jsonb_build_object('motivo','sem_retorno','automatico',true,'tentativas',total));
  end if;
  return null;
end $$;
revoke all on function genesis_private.connect_aplicar_tentativas() from public,anon,authenticated,service_role;