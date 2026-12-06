-- GC11–GC17 · DIR-GC-ORGANOGRAMA-ESTILO-EIXOS-20261206: o organograma agrupa raízes pela atribuição pastoral (ID), nunca pelo nome.
-- Única mudança: gc_estrutura passa a devolver pastor_id e supervisor_id em cada supervisão (mesmo nível de exposição dos IDs de liderança
-- já devolvidos). Filtros de escopo, competência e demais campos inalterados.
-- Reversão: recriar public.gc_estrutura(uuid) pela definição da migração 20261203185258_promocao_0_5_0.
create or replace function public.gc_estrutura(campus_alvo uuid)
 returns jsonb language sql stable security definer set search_path to '' as $function$
 select jsonb_build_object('admin',genesis_private.permite('gestao',campus_alvo),
   'supervisoes',coalesce((select jsonb_agg(jsonb_build_object('id',s.id,'nome',s.nome,'pastor',p.nome,'supervisor',q.nome,
       'pastor_id',s.pastor,'supervisor_id',s.supervisor))
     from genesis_private.gc_supervisoes s join public.pessoas p on p.pessoa_id=s.pastor
     join public.pessoas q on q.pessoa_id=s.supervisor
     where s.campus_id=campus_alvo and s.fim is null and (genesis_private.permite('gestao',campus_alvo) or exists(
       select 1 from genesis_private.gc_coordenacoes c join genesis_private.gc_estrutura_grupos e on e.coordenacao=c.id
       where c.supervisao=s.id and c.fim is null and e.fim is null and genesis_private.gc_competencia(e.gc_id)>0))),'[]'::jsonb),
   'coordenacoes',coalesce((select jsonb_agg(jsonb_build_object('id',c.id,'nome',c.nome,'supervisao',c.supervisao,'coordenador',p.nome))
     from genesis_private.gc_coordenacoes c join public.pessoas p on p.pessoa_id=c.coordenador
     where c.campus_id=campus_alvo and c.fim is null and (genesis_private.permite('gestao',campus_alvo) or exists(
       select 1 from genesis_private.gc_estrutura_grupos e where e.coordenacao=c.id and e.fim is null and genesis_private.gc_competencia(e.gc_id)>0))),'[]'::jsonb),
   'grupos',coalesce((select jsonb_agg(jsonb_build_object('id',g.gc_id,'nome',g.nome,'ativo',g.ativo,'coordenacao',e.coordenacao,
     'perfil',g.perfil,'endereco_autorizado',g.endereco_autorizado,'data_inicio',g.data_inicio,'capacidade',g.capacidade_referencia,
     'capacidade_contagem',(select count(*) from genesis_private.gc_participacoes v
       join genesis_private.cadastro_pessoal p using(pessoa_id)
       join public.campus c on c.campus_id=g.campus_id
       where v.gc_id=g.gc_id and v.encerrada_em is null and genesis_private.gc_genesiano(v.pessoa_id,g.campus_id)
       and p.nascimento<=((statement_timestamp() at time zone c.fuso_iana)::date-interval '12 years')::date),
     'competencia',genesis_private.gc_competencia(g.gc_id),'vinculados',(select count(*) from genesis_private.gc_participacoes v
       where v.gc_id=g.gc_id and v.encerrada_em is null and genesis_private.gc_genesiano(v.pessoa_id,g.campus_id)),
     'lideres',coalesce((select jsonb_agg(jsonb_build_object('id',p.pessoa_id,'nome',p.nome))
       from genesis_private.gc_liderancas l join public.pessoas p using(pessoa_id) where l.gc_id=g.gc_id and l.fim is null),'[]'::jsonb))
     order by g.nome) from genesis_private.gcs g left join genesis_private.gc_estrutura_grupos e on e.gc_id=g.gc_id and e.fim is null
     where g.campus_id=campus_alvo and genesis_private.gc_competencia(g.gc_id)>0),'[]'::jsonb))
$function$;
