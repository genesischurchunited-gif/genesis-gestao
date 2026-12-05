-- A15-03: a origem do acolhimento é o canal da primeira chegada; retornos permanecem no histórico.
create or replace function genesis_private.connect_situacao(c genesis_private.connect_contatos) returns jsonb
language sql stable security definer set search_path='' as $$
  with h as (
    select max(x.registrado_em) filter (where x.tipo='contato' and x.registrado_em>=c.iniciado_em) ultimo,
      bool_or(x.tipo='contato' and x.registrado_em>=c.iniciado_em) algum,
      max(x.registrado_em) filter (where x.tipo='encerramento') encerramento,
      max(x.registrado_em) filter (where x.tipo='ciencia') ciencia,
      (array_agg(x.dados->>'canal' order by x.registrado_em) filter (where x.tipo='acolhimento'))[1] origem,
      bool_or(x.tipo='acolhimento' and x.dados->>'menor'='true') menor
    from genesis_private.connect_historico x where x.contato_id=c.contato_id
  )
  select jsonb_build_object(
    'ultimo_contato',h.ultimo,'tentativa',coalesce(h.algum,false),'origem',h.origem,'menor',coalesce(h.menor,false),
    'primeiro_contato_atrasado',c.encerrado_em is null and not coalesce(h.algum,false) and statement_timestamp()>=c.iniciado_em+interval '24 hours',
    'contato_semanal_atrasado',c.encerrado_em is null and coalesce(h.algum,false) and statement_timestamp()>=h.ultimo+interval '7 days',
    'avaliar',c.encerrado_em is null and statement_timestamp()>=c.prazo_em,
    'ciencia_pendente',c.encerrado_em is not null and (h.ciencia is null or h.ciencia<h.encerramento),
    'tentativas_sem_resposta',case when c.encerrado_em is null then (select count(*) from genesis_private.connect_historico x
      where x.contato_id=c.contato_id and x.tipo='contato' and x.dados->>'conta'='true'
        and x.registrado_em>=genesis_private.connect_ancora(c.contato_id,statement_timestamp())) end,
    'encerrado_automaticamente',c.encerrado_em is not null and exists(select 1 from genesis_private.connect_historico x
      where x.contato_id=c.contato_id and x.tipo='encerramento' and x.dados->>'automatico'='true' and x.registrado_em=c.encerrado_em),
    'detalhe_motivo',case when c.encerrado_em is not null then (select x.dados->>'detalhe' from genesis_private.connect_historico x
      where x.contato_id=c.contato_id and x.tipo='encerramento' order by x.registrado_em desc limit 1) end)
  from h
$$;
revoke all on function genesis_private.connect_situacao(genesis_private.connect_contatos) from public,anon,authenticated,service_role;
