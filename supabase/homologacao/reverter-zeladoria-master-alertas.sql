-- Reversão do alinhamento Master e destinatários da Zeladoria (migração 20261207181257), somente homologação.
-- Restaura as definições de Z1 (gestor, supervisor), Z2 (baixa) e Z3 (destinatários). Executar em transação e conferir antes do COMMIT.
begin;
create or replace function genesis_private.zeladoria_gestor(campus uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select genesis_private.connect_pessoa() is not null and campus is not null and exists(
    select 1 from genesis_private.ministerio_liderancas l
    where l.campus_id = campus and l.componente_id = genesis_private.zeladoria_componente()
      and l.pessoa_id = genesis_private.connect_pessoa() and coalesce(l.classe, 'principal') in ('principal','compartilhada')
      and l.fim_em is null and l.inicio_em <= statement_timestamp()
      and genesis_private.gc_genesiano(l.pessoa_id, campus))
$$;

create or replace function genesis_private.zeladoria_supervisor(campus uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select genesis_private.connect_pessoa() is not null and campus is not null and (
    genesis_private.pessoas_admin(campus)
    or genesis_private.base_funcao(campus, 'pastor_responsavel')
    or exists(select 1 from genesis_private.liderancas_eixo l join public.eixos e using(eixo_id)
      left join genesis_private.vinculos_pessoa_campus v on v.vinculo_id = l.vinculo_local_id
      where e.codigo = 'administracao' and l.pessoa_id = genesis_private.connect_pessoa()
        and l.inicio_em <= statement_timestamp() and (l.fim_em is null or l.fim_em > statement_timestamp())
        and (l.vinculo_local_id is null or (v.campus_id = campus and v.fim_em is null))))
$$;

create or replace function genesis_private.zeladoria_destinatarios(campus uuid) returns setof uuid
language sql stable security definer set search_path = '' as $$
  select l.pessoa_id from genesis_private.ministerio_liderancas l
    where l.campus_id = campus and l.componente_id = genesis_private.zeladoria_componente()
      and coalesce(l.classe, 'principal') in ('principal','compartilhada') and l.fim_em is null and l.inicio_em <= statement_timestamp()
  union
  select r.pessoa_id from genesis_private.campus_responsaveis r
    where r.campus_id = campus and r.funcao = 'pastor_responsavel' and r.fim_em is null and r.inicio_em <= statement_timestamp()
  union
  select l.pessoa_id from genesis_private.liderancas_eixo l join public.eixos e using(eixo_id)
    left join genesis_private.vinculos_pessoa_campus v on v.vinculo_id = l.vinculo_local_id
    where e.codigo = 'administracao' and l.inicio_em <= statement_timestamp() and (l.fim_em is null or l.fim_em > statement_timestamp())
      and (l.vinculo_local_id is null or (v.campus_id = campus and v.fim_em is null))
$$;

create or replace function public.zeladoria_bem_baixar(op uuid, campus uuid, bem uuid, quantidade integer, espaco uuid, estado text, justificativa text)
returns uuid language plpgsql security definer set search_path = '' as $$
declare registro uuid; cmd jsonb := jsonb_build_array(campus, bem, quantidade, espaco, estado, justificativa); b genesis_private.zeladoria_bens%rowtype;
begin
  if not genesis_private.zeladoria_gestor(campus) then
    raise exception 'Somente a liderança da Zeladoria do campus registra baixas.' using errcode = '42501';
  end if;
  if quantidade is null or quantidade <= 0 then raise exception 'Informe uma quantidade válida.' using errcode = '22023'; end if;
  if char_length(coalesce(btrim(justificativa), '')) < 3 then raise exception 'A baixa exige justificativa.' using errcode = '22023'; end if;
  if coalesce(estado, '') not in ('bom','regular','ruim') then raise exception 'Conservação inválida.' using errcode = '22023'; end if;
  registro := genesis_private.iniciar('zeladoria_bem_baixar', op, cmd);
  if registro is not null then return registro; end if;
  select * into b from genesis_private.zeladoria_bens x where x.bem_id = bem and x.campus_id = campus and x.ativo for update;
  if b.bem_id is null then raise exception 'Bem não encontrado neste campus.' using errcode = '22023'; end if;
  perform genesis_private.zeladoria_bem_retirar(bem, espaco, estado, quantidade);
  insert into genesis_private.zeladoria_bens_movimentos(bem_id, campus_id, tipo, quantidade, espaco_origem, estado_origem, justificativa, autor)
    values (bem, campus, 'baixa', quantidade, espaco, estado, btrim(justificativa), genesis_private.ator()) returning movimento_id into registro;
  insert into genesis_private.alertas_internos(campus_id, pessoa_id, tipo, titulo, dados)
  select distinct campus, x.pessoa_id, 'zeladoria_baixa', left('Baixa de patrimônio: ' || b.codigo || ' · ' || b.descricao || ' (' || quantidade || ')', 160),
    jsonb_build_object('bem', b.bem_id, 'movimento', registro, 'quantidade', quantidade)
  from (select r.pessoa_id from genesis_private.campus_responsaveis r
          where r.campus_id = campus and r.funcao = 'pastor_responsavel' and r.fim_em is null and r.inicio_em <= statement_timestamp()
        union
        select l.pessoa_id from genesis_private.liderancas_eixo l join public.eixos e using(eixo_id)
          left join genesis_private.vinculos_pessoa_campus v on v.vinculo_id = l.vinculo_local_id
          where e.codigo = 'administracao' and l.inicio_em <= statement_timestamp() and (l.fim_em is null or l.fim_em > statement_timestamp())
            and (l.vinculo_local_id is null or (v.campus_id = campus and v.fim_em is null))) x;
  perform genesis_private.auditar('zeladoria_bem_baixar', op, cmd, 'zeladoria_bem_movimento', registro, campus, null);
  return registro;
end $$;

drop function if exists genesis_private.zeladoria_supervisao_destinatarios(uuid);
drop function if exists genesis_private.zeladoria_master(uuid);
revoke all on function genesis_private.zeladoria_gestor(uuid) from public, anon, authenticated;
revoke all on function genesis_private.zeladoria_supervisor(uuid) from public, anon, authenticated;
revoke all on function genesis_private.zeladoria_destinatarios(uuid) from public, anon, authenticated;
delete from supabase_migrations.schema_migrations where version = '20261207181257';
-- Conferir: select count(*) from pg_proc where proname = 'zeladoria_master';  -- esperado 0
-- commit;  -- ou rollback;
