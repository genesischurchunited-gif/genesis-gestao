-- Reversão do quarto perfil de Nomeações (Secretaria com permissão específica, migração 20261207161939), somente homologação.
-- Executar em transação e conferir antes do COMMIT. Restaura lideranca_nomeador e nomeacoes_contexto da rc.38 (20261207124310),
-- retira a Secretaria da elegibilidade ao Modo Gestão e remove a tabela de permissões (concessões de teste; a auditoria em
-- eventos_auditoria é preservada). Nomeações feitas pela Secretaria permanecem no histórico de ministerio_liderancas.
begin;
create or replace function genesis_private.lideranca_nomeador(campus uuid) returns boolean
language sql stable security definer set search_path='' as $$
  select campus is not null and genesis_private.connect_pessoa() is not null
    and exists(select 1 from public.campus c where c.campus_id=campus and c.ativo) and (
    genesis_private.pessoas_admin(campus)
    or (genesis_private.base_funcao(campus,'pastor_responsavel')
      and not genesis_private.modo_genesiano_ativo()
      and coalesce(auth.jwt()->>'aal' in ('aal1','aal2'),false)
      and exists(select 1 from auth.sessions s where s.user_id=auth.uid() and s.id::text=auth.jwt()->>'session_id'
        and (s.not_after is null or s.not_after>statement_timestamp()))))
$$;
create or replace function public.nomeacoes_contexto(eixo uuid, campus uuid) returns jsonb
language plpgsql stable security definer set search_path='' as $function$
declare eu uuid:=genesis_private.connect_pessoa(); global boolean; local boolean;
begin
  if eu is null or eixo is null or not exists(select 1 from public.eixos e where e.eixo_id=eixo) then return jsonb_build_object('pode_nomear',false); end if;
  global:=genesis_private.permite('gestao',null);
  local:=campus is not null and genesis_private.lideranca_nomeador(campus);
  if not (local or (campus is null and global)) then return jsonb_build_object('pode_nomear',false); end if;
  return jsonb_build_object('pode_nomear',true,'pode_global',global,'campus',campus,
    'pastores',coalesce((select jsonb_agg(jsonb_build_object('pessoa_id',l.pessoa_id,'nome',p.nome,'global',l.vinculo_local_id is null,'desde',l.inicio_em)
        order by l.vinculo_local_id is not null, p.nome)
      from genesis_private.liderancas_eixo l join public.pessoas p using(pessoa_id)
      left join genesis_private.vinculos_pessoa_campus v on v.vinculo_id=l.vinculo_local_id
      where l.eixo_id=eixo and l.fim_em is null and l.inicio_em<=statement_timestamp()
        and (l.vinculo_local_id is null or (campus is not null and v.campus_id=campus))),'[]'::jsonb),
    'componentes',case when campus is null then '[]'::jsonb else coalesce((select jsonb_agg(jsonb_build_object('componente_id',m.componente_id,'nome',m.nome,
        'liderancas',coalesce((select jsonb_agg(jsonb_build_object('pessoa_id',l.pessoa_id,'nome',p.nome,'classe',l.classe,'desde',l.inicio_em)
            order by case l.classe when 'principal' then 0 when 'compartilhada' then 1 else 2 end, p.nome)
          from genesis_private.ministerio_liderancas l join public.pessoas p using(pessoa_id)
          where l.campus_id=campus and l.componente_id=m.componente_id and l.fim_em is null),'[]'::jsonb)) order by m.nome)
      from public.componentes_institucionais m where m.eixo_id=eixo and m.ativo),'[]'::jsonb) end,
    'candidatos',coalesce((select jsonb_agg(jsonb_build_object('pessoa_id',p.pessoa_id,'nome',p.nome) order by p.nome)
      from public.pessoas p where p.pessoa_id<>eu and (
        (campus is not null and genesis_private.gc_genesiano(p.pessoa_id,campus))
        or (campus is null and exists(select 1 from public.campus c where c.ativo and genesis_private.gc_genesiano(p.pessoa_id,c.campus_id))))),'[]'::jsonb));
end $function$;
do $$ declare def text; ini int; fim int; begin
  def:=pg_get_functiondef('genesis_private.sessao_elegivel_para_modo'::regproc);
  ini:=position('     or exists(select 1 from genesis_private.nomeacao_permissoes' in def);
  if ini>0 then
    fim:=position('     or exists(select 1 from genesis_private.campus_responsaveis' in def);
    def:=substr(def,1,ini-1)||substr(def,fim);
    execute def;
  end if;
end $$;
drop function if exists public.secretaria_nomeacao_definir(uuid,uuid,uuid,boolean);
drop function if exists genesis_private.secretaria_permissao_gestor(uuid);
drop function if exists genesis_private.secretaria_nomeadora(uuid,uuid);
drop function if exists genesis_private.secretaria_do_campus(uuid,uuid);
drop table if exists genesis_private.nomeacao_permissoes;
delete from supabase_migrations.schema_migrations where version = '20261207161939';
-- Conferir: select count(*) from pg_proc where proname like 'secretaria_%';  -- esperado 0
-- commit;  -- ou rollback;
