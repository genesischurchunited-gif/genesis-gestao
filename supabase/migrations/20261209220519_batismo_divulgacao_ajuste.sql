-- Ajuste da 20261209220353: lista de pendências do conteúdo usa array_append (concatenação de texto em text[] falhava).
create or replace function genesis_private.batismo_turma_conteudo(p_edicao uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare e genesis_private.curso_edicoes; v_curso text; v_campus text; v_aula uuid; v_ini timestamp; v_fim timestamp; v_local text; v_min text;
  v_falta text[]:='{}'; v_texto text;
begin
  select * into e from genesis_private.curso_edicoes x where x.edicao_id=p_edicao;
  if e.edicao_id is null then return null; end if;
  select k.titulo into v_curso from genesis_private.cursos k where k.curso_id=e.curso_id;
  select c.nome into v_campus from public.campus c where c.campus_id=e.campus_id;
  select au.aula_id, a.inicio_local, a.fim_local, nullif(btrim(au.local),'') into v_aula, v_ini, v_fim, v_local
  from genesis_private.curso_aulas au join genesis_private.agenda_atividades a on a.atividade_id=au.atividade_id
  where au.edicao_id=p_edicao and au.removida_em is null and a.estado<>'cancelada'
  order by a.inicio_local, au.ordem limit 1;
  select x.nome into v_min from genesis_private.curso_atuacoes t join public.pessoas x using(pessoa_id)
  where t.edicao_id=p_edicao and t.removido_em is null and ((t.aula_id=v_aula and t.funcao='professor') or (t.aula_id is null and t.funcao='coordenador'))
  order by (t.funcao='professor') desc, t.designado_em limit 1;
  if v_ini is null then v_falta:=array_append(v_falta,'data e horário da primeira aula'); end if;
  if v_local is null then v_falta:=array_append(v_falta,'local detalhado da primeira aula'); end if;
  if v_min is null then v_falta:=array_append(v_falta,'ministrante (professor da primeira aula ou coordenação)'); end if;
  v_texto:=v_curso||' · '||e.identificacao||' · Campus '||v_campus
    ||' · '||coalesce(to_char(v_ini,'DD/MM/YYYY')||' às '||to_char(v_ini,'HH24:MI'),'data a definir')
    ||' · Local: '||coalesce(v_local,'a definir')||' · Ministrante: '||coalesce(v_min,'a definir');
  return jsonb_build_object('curso',v_curso,'turma',e.identificacao,'campus',v_campus,'inicio',v_ini,'fim',v_fim,
    'data',to_char(v_ini,'DD/MM/YYYY'),'horario',to_char(v_ini,'HH24:MI'),'local',v_local,'ministrante',v_min,
    'situacao',e.situacao,'faltando',to_jsonb(v_falta),'texto',v_texto);
end $$;
