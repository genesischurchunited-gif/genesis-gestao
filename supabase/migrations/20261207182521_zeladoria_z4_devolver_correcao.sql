-- A16 Z4 · Correção: referência ambígua a "quantidade" na devolução (achado pelo teste integrado antes de qualquer uso).
-- Reversão: supabase/homologacao/reverter-zeladoria-z4.sql (remove todo o Z4).
create or replace function public.zeladoria_emprestimo_devolver(op uuid, campus uuid, item uuid, quantidade integer, estado text, observacao text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, item, quantidade, estado, observacao);
  i genesis_private.zeladoria_emprestimo_itens%rowtype; e genesis_private.zeladoria_emprestimos%rowtype;
begin
  if not genesis_private.zeladoria_emp_pode_entregar(campus) then
    raise exception 'Somente a liderança da Zeladoria, o Master ou o integrante designado confere devoluções.' using errcode = '42501';
  end if;
  if quantidade is null or quantidade <= 0 then raise exception 'Informe uma quantidade válida.' using errcode = '22023'; end if;
  if coalesce(estado, '') not in ('bom','regular','ruim') then raise exception 'Conservação inválida.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_emprestimo_devolver', op, cmd);
  if registro is not null then return registro; end if;
  select x.* into i from genesis_private.zeladoria_emprestimo_itens x where x.item_id = item;
  select x.* into e from genesis_private.zeladoria_emprestimos x where x.emprestimo_id = i.emprestimo_id and x.campus_id = campus;
  if e.emprestimo_id is null or e.estado = 'encerrado' then raise exception 'Empréstimo não encontrado ou encerrado.' using errcode = '22023'; end if;
  perform 1 from genesis_private.zeladoria_bens b where b.bem_id = i.bem_id for update;
  select x.* into i from genesis_private.zeladoria_emprestimo_itens x where x.item_id = item for update;
  if quantidade > i.quantidade - i.devolvido then
    raise exception 'Quantidade maior que a pendente (%).', i.quantidade - i.devolvido using errcode = '22023';
  end if;
  update genesis_private.zeladoria_emprestimo_itens set devolvido = devolvido + zeladoria_emprestimo_devolver.quantidade where item_id = item;
  insert into genesis_private.zeladoria_emprestimo_devolucoes(item_id, quantidade, estado, observacao, conferente)
    values (item, quantidade, estado, nullif(btrim(coalesce(observacao, '')), ''), genesis_private.ator()) returning devolucao_id into registro;
  -- Conservação diferente na volta: transferência informacional no patrimônio (mesmo local, sem baixa).
  if estado <> i.estado then
    perform genesis_private.zeladoria_bem_retirar(i.bem_id, i.espaco_id, i.estado, quantidade);
    perform genesis_private.zeladoria_bem_somar(i.bem_id, i.espaco_id, estado, quantidade);
    insert into genesis_private.zeladoria_bens_movimentos(bem_id, campus_id, tipo, quantidade, espaco_origem, estado_origem, espaco_destino, estado_destino, justificativa, autor)
      values (i.bem_id, campus, 'transferencia', quantidade, i.espaco_id, i.estado, i.espaco_id, estado,
        left('Devolução do empréstimo ' || e.codigo || coalesce(': ' || nullif(btrim(coalesce(observacao, '')), ''), ''), 500), genesis_private.ator());
  end if;
  if not exists(select 1 from genesis_private.zeladoria_emprestimo_itens x where x.emprestimo_id = e.emprestimo_id and x.devolvido < x.quantidade) then
    update genesis_private.zeladoria_emprestimos set estado = 'encerrado', encerrado_em = now() where emprestimo_id = e.emprestimo_id;
  end if;
  perform genesis_private.auditar('zeladoria_emprestimo_devolver', op, cmd, 'zeladoria_emprestimo_devolucao', registro, campus, null);
  return registro;
end $$;
