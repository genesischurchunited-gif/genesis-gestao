-- Reversão do A16 Z4 · Empréstimos, termo e devoluções (migrações 20261207182252, 20261207182521 e 20261207182800), somente homologação.
-- Executar em transação e conferir antes do COMMIT. Apaga empréstimos, itens, devoluções, termos e marcos (dados fictícios de homologação),
-- os alertas internos de empréstimo e as transferências informacionais geradas por devolução. Restaura a retirada de saldo do Z2. Mantém Z1–Z3.
begin;
-- Contexto da Zeladoria volta à versão do Z1 (sem perfil de entrega).
create or replace function public.zeladoria_contexto(campus uuid) returns jsonb
language plpgsql stable security definer set search_path = '' as $$
declare gestor boolean := genesis_private.zeladoria_gestor(campus);
  contagem boolean := genesis_private.zeladoria_designado(campus, 'contagem');
  supervisor boolean := genesis_private.zeladoria_supervisor(campus);
  hoje date; comp date; dia smallint; dia_efetivo int; conf genesis_private.zeladoria_conferencias%rowtype;
begin
  if not (gestor or contagem or supervisor) then
    return jsonb_build_object('perfil', jsonb_build_object('gestor', false, 'contagem', false, 'supervisor', false));
  end if;
  hoje := genesis_private.zeladoria_hoje(campus);
  comp := date_trunc('month', hoje)::date;
  select x.dia into dia from genesis_private.zeladoria_conferencia_config x where x.campus_id = campus;
  dia_efetivo := case when dia is null then null else least(dia, extract(day from (comp + interval '1 month' - interval '1 day'))::int) end;
  select * into conf from genesis_private.zeladoria_conferencias x where x.campus_id = campus and x.competencia = comp;
  return jsonb_build_object(
    'perfil', jsonb_build_object('gestor', gestor, 'contagem', contagem, 'supervisor', supervisor),
    'hoje', hoje, 'competencia', comp, 'dia_conferencia', dia, 'dia_efetivo', dia_efetivo,
    'conferencia_pendente', dia is not null and extract(day from hoje) >= dia_efetivo and coalesce(conf.estado, '') <> 'concluida',
    'materiais', coalesce((select jsonb_agg(jsonb_build_object('id', m.material_id, 'nome', m.nome, 'descricao', m.descricao,
        'unidade', m.unidade, 'saldo', m.saldo, 'minimo', m.minimo, 'abaixo', m.saldo <= m.minimo) order by lower(m.nome))
      from genesis_private.zeladoria_materiais m where m.campus_id = campus and m.ativo), '[]'::jsonb),
    'conferencia', case when conf.conferencia_id is null then null else jsonb_build_object('id', conf.conferencia_id,
      'estado', conf.estado, 'iniciada_em', conf.iniciada_em, 'concluida_em', conf.concluida_em,
      'itens', coalesce((select jsonb_agg(jsonb_build_object('material', i.material_id, 'nome', m.nome, 'unidade', m.unidade,
          'saldo_sistema', i.saldo_sistema, 'contagem', i.contagem, 'divergencia', i.contagem - i.saldo_sistema) order by lower(m.nome))
        from genesis_private.zeladoria_conferencia_itens i join genesis_private.zeladoria_materiais m using(material_id)
        where i.conferencia_id = conf.conferencia_id), '[]'::jsonb)) end,
    'historico_conferencias', coalesce((select jsonb_agg(jsonb_build_object('id', x.conferencia_id, 'competencia', x.competencia,
        'estado', x.estado, 'concluida_em', x.concluida_em,
        'divergencias', (select count(*) from genesis_private.zeladoria_conferencia_itens i where i.conferencia_id = x.conferencia_id and i.contagem <> i.saldo_sistema))
        order by x.competencia desc) from (select * from genesis_private.zeladoria_conferencias y where y.campus_id = campus
        order by y.competencia desc limit 12) x), '[]'::jsonb),
    'integrantes', case when gestor then coalesce((select jsonb_agg(jsonb_build_object('pessoa', v.pessoa_id, 'nome', p.nome,
        'contagem', exists(select 1 from genesis_private.zeladoria_designacoes d where d.campus_id = campus and d.pessoa_id = v.pessoa_id
          and d.atividade = 'contagem' and d.fim_em is null)) order by p.nome)
      from genesis_private.ministerio_vinculos v join public.pessoas p using(pessoa_id)
      where v.campus_id = campus and v.componente_id = genesis_private.zeladoria_componente() and v.fim_em is null), '[]'::jsonb) else null end
  );
end $$;
drop function if exists public.zeladoria_termo_contestar(uuid,uuid,text);
drop function if exists public.zeladoria_termo_aceitar(uuid,uuid);
drop function if exists public.zeladoria_meus_emprestimos();
drop function if exists public.zeladoria_emprestimo_corrigir(uuid,uuid,uuid,uuid,text);
drop function if exists public.zeladoria_emprestimo_devolver(uuid,uuid,uuid,integer,text,text);
drop function if exists public.zeladoria_emprestimo_registrar(uuid,uuid,uuid,text,uuid,uuid,text,text,date,date,jsonb);
drop function if exists public.zeladoria_emp_pessoas(uuid,text);
drop function if exists public.zeladoria_emprestimos(uuid);
drop function if exists genesis_private.zeladoria_emp_json(genesis_private.zeladoria_emprestimos);
drop function if exists genesis_private.zeladoria_emp_avaliar(uuid);
drop function if exists genesis_private.zeladoria_emp_alertar(genesis_private.zeladoria_emprestimos,uuid[],text,text);
drop function if exists genesis_private.zeladoria_emp_termo_texto(uuid,uuid);
drop function if exists genesis_private.zeladoria_emp_destino(genesis_private.zeladoria_emprestimos);
drop function if exists genesis_private.zeladoria_emp_lideranca(uuid);
drop function if exists genesis_private.zeladoria_emp_pode_entregar(uuid);
create or replace function genesis_private.zeladoria_bem_retirar(bem uuid, espaco uuid, estado text, quantidade integer) returns void
language plpgsql security definer set search_path = '' as $$
declare atual integer;
begin
  select s.quantidade into atual from genesis_private.zeladoria_bens_saldos s
    where s.bem_id = bem and s.espaco_id is not distinct from espaco and s.estado = zeladoria_bem_retirar.estado;
  if coalesce(atual, 0) < quantidade then
    raise exception 'Quantidade maior que a disponível neste local e conservação (%).', coalesce(atual, 0) using errcode = '22023';
  end if;
  update genesis_private.zeladoria_bens_saldos s set quantidade = s.quantidade - zeladoria_bem_retirar.quantidade
    where s.bem_id = bem and s.espaco_id is not distinct from espaco and s.estado = zeladoria_bem_retirar.estado;
end $$;
revoke all on function genesis_private.zeladoria_bem_retirar(uuid,uuid,text,integer) from public, anon, authenticated;
drop function if exists genesis_private.zeladoria_emprestado(uuid,uuid,text);
delete from genesis_private.zeladoria_bens_movimentos where tipo = 'transferencia' and justificativa like 'Devolução do empréstimo EMP-%';
drop table if exists genesis_private.zeladoria_emprestimo_alertas, genesis_private.zeladoria_emprestimo_termos,
  genesis_private.zeladoria_emprestimo_devolucoes, genesis_private.zeladoria_emprestimo_itens, genesis_private.zeladoria_emprestimos;
drop function if exists genesis_private.zeladoria_termo_imutavel();
drop sequence if exists genesis_private.zeladoria_emprestimos_codigo_seq;
delete from genesis_private.alertas_internos where tipo = 'zeladoria_emprestimo';
alter table genesis_private.alertas_internos drop constraint alertas_internos_tipo_check;
alter table genesis_private.alertas_internos add constraint alertas_internos_tipo_check
  check (tipo = any (array['contribuicao_alterada'::text, 'zeladoria_estoque_minimo'::text, 'zeladoria_baixa'::text, 'zeladoria_inventario'::text]));
delete from supabase_migrations.schema_migrations where version in ('20261207182252', '20261207182521', '20261207182800');
-- Conferir: select count(*) from pg_proc where proname like 'zeladoria_emp%';  -- esperado 0
-- commit;  -- ou rollback;
