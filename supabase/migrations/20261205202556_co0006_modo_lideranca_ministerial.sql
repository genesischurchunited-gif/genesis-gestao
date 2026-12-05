-- CO-0006: liderança ministerial vigente (ministerio_liderancas) com vínculo ativo no campus passa a ser elegível ao Modo Gestão,
-- como já ocorre com liderança de eixo, GC, Comunicação e Connect. Sem isso, agenda_lideranca_campus nunca a reconheceria.
-- A sessão continua iniciando em Modo Genesiano (A14); nenhuma permissão de escrita é concedida por esta alteração.
create or replace function genesis_private.sessao_elegivel_para_modo()
returns uuid language sql stable security definer set search_path to ''
as $function$
 select s.id
 from auth.sessions s join genesis_private.usuarios u on u.usuario_id=genesis_private.ator()
 where s.id::text=auth.jwt()->>'session_id' and s.user_id=auth.uid()
   and coalesce(auth.jwt()->>'aal','') in ('aal1','aal2')
   and (s.not_after is null or s.not_after>statement_timestamp())
   and (
     exists(select 1 from genesis_private.atribuicoes_acesso a
       where a.usuario_id=u.usuario_id and a.inicio_em<=statement_timestamp() and a.revogado_em is null
       and (a.escopo='global' or exists(select 1 from public.campus c where c.ativo and c.campus_id=a.campus_id)))
     or exists(select 1 from genesis_private.liderancas_eixo l
       left join genesis_private.vinculos_pessoa_campus v on v.vinculo_id=l.vinculo_local_id
       left join public.campus c on c.campus_id=v.campus_id
       where l.pessoa_id=u.pessoa_id and l.inicio_em<=statement_timestamp()
       and (l.fim_em is null or l.fim_em>statement_timestamp())
       and (l.vinculo_local_id is null or (c.ativo and v.pessoa_id=u.pessoa_id and v.inicio_em<=statement_timestamp()
         and (v.fim_em is null or v.fim_em>statement_timestamp()))))
     or exists(select 1 from genesis_private.gc_liderancas l join genesis_private.gcs g using(gc_id)
       where l.pessoa_id=u.pessoa_id and l.inicio<=statement_timestamp() and l.fim is null
       and genesis_private.gc_genesiano(u.pessoa_id,g.campus_id))
     or exists(select 1 from genesis_private.gc_coordenacoes c join genesis_private.gc_supervisoes p on p.id=c.supervisao
       where c.coordenador=u.pessoa_id and c.inicio<=statement_timestamp() and c.fim is null and p.fim is null
       and genesis_private.gc_genesiano(u.pessoa_id,c.campus_id))
     or exists(select 1 from genesis_private.gc_supervisoes p
       where u.pessoa_id in (p.pastor,p.supervisor) and p.inicio<=statement_timestamp() and p.fim is null
       and genesis_private.gc_genesiano(u.pessoa_id,p.campus_id))
     or exists(select 1 from genesis_private.comunicacao_equipe e
       where e.pessoa_id=u.pessoa_id and e.papel='lider' and e.fim is null
       and e.inicio<=statement_timestamp() and genesis_private.gc_genesiano(u.pessoa_id,e.campus_id))
     or exists(select 1 from genesis_private.connect_equipe e
       where e.pessoa_id=u.pessoa_id and e.fim_em is null and e.inicio_em<=statement_timestamp()
       and genesis_private.gc_genesiano(u.pessoa_id,e.campus_id))
     or exists(select 1 from genesis_private.ministerio_liderancas l
       where l.pessoa_id=u.pessoa_id and l.fim_em is null and l.inicio_em<=statement_timestamp()
       and genesis_private.gc_genesiano(u.pessoa_id,l.campus_id))
     or exists(select 1 from genesis_private.voluntario_designacoes a
       join genesis_private.voluntario_servicos v using(ocorrencia)
       where v.publicado and a.pessoa=u.pessoa_id
         and genesis_private.voluntario_elegivel(u.pessoa_id,v.campus_id,v.dia))
   )
$function$;