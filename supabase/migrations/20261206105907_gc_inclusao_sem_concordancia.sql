-- DIR-GC-SEM-CAMPO-CONCORDANCIA-20261206 (pacote Menu/GC/Autocadastro v1, commit 3d67560).
-- Inclusão inicial em GC sem campo textual obrigatório de concordância (A06 §6 não determina campo textual).
-- Sem fabricar aceite: sem texto, grava NULL. Com texto, mantém o limite de 1 a 500 caracteres.
-- Preservados: único vínculo formal ativo (índices gc_vinculo_formal_unico, gc_referencia_principal), ator, data,
-- auditoria, campus, genesiano ativo no campus, autorização de gestão. Transferência e multiplicação inalteradas.
-- Reversão: preencher nulos com texto de reversão explícito, recriar a checagem anterior e o NOT NULL, e
-- restaurar gc_vincular de 20261203185258_promocao_0_5_0.sql.

alter table genesis_private.gc_participacoes alter column concordancia drop not null;
alter table genesis_private.gc_participacoes drop constraint gc_participacoes_concordancia_check;
alter table genesis_private.gc_participacoes add constraint gc_participacoes_concordancia_check
  check (concordancia is null or char_length(btrim(concordancia)) between 1 and 500);

create or replace function public.gc_vincular(op uuid, campus_alvo uuid, grupo uuid, pessoa uuid, principal boolean, concordancia text)
 returns uuid language plpgsql security definer set search_path to '' as $function$
declare registro uuid; texto text:=nullif(btrim(coalesce(concordancia,'')),'');
  cmd jsonb:=jsonb_build_array(campus_alvo,grupo,pessoa,principal,texto);
begin
 if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then
   raise exception 'Gestão de participantes indisponível' using errcode='42501';
 end if;
 registro:=genesis_private.iniciar('gc_vincular',op,cmd);
 if registro is not null then return registro; end if;
 if principal is distinct from true then
   raise exception 'Visitas são registradas na frequência do encontro. O vínculo formal é único.' using errcode='22023';
 end if;
 if char_length(coalesce(texto,''))>500 then raise exception 'Observação acima de 500 caracteres' using errcode='22023'; end if;
 if not exists(select 1 from genesis_private.gcs g where g.gc_id=grupo and g.campus_id=campus_alvo and g.ativo)
  or not exists(select 1 from genesis_private.vinculos_pessoa_campus v where v.pessoa_id=pessoa
    and v.campus_id=campus_alvo and v.fim_em is null and v.inicio_em<=statement_timestamp())
  or coalesce((select h.situacao_codigo from genesis_private.historico_situacao_eclesiastica h
    where h.pessoa_id=pessoa order by h.sequencia desc limit 1),'') not in ('genesiano','genesiano_membro') then
   raise exception 'GC ou Genesiano indisponível neste campus' using errcode='22023';
 end if;
 insert into genesis_private.gc_participacoes(gc_id,pessoa_id,principal,concordancia,registrada_por)
 values(grupo,pessoa,principal,texto,genesis_private.ator()) returning participacao_id into registro;
 perform genesis_private.auditar('gc_vincular',op,cmd,'gc_participacao',registro,campus_alvo,null);
 return registro;
end;
$function$;
