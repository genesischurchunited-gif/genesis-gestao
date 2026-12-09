-- Ajuste da 20261209220353: várias mudanças de data/horário na mesma transação mantêm um único aviso de remarcação,
-- agora atualizado com o conteúdo final (data, horário, local e ministrante) no histórico e nos alertas já gerados.
create or replace function genesis_private.batismo_turma_remarcada(p_atividade uuid) returns void
language plpgsql security definer set search_path to '' as $$
declare v_edicao uuid; v_aviso uuid; v_cont jsonb;
begin
  select au.edicao_id into v_edicao from genesis_private.curso_aulas au join genesis_private.curso_edicoes e using(edicao_id)
  where au.atividade_id=p_atividade and au.removida_em is null and e.situacao not in ('cancelada','concluida');
  if v_edicao is null or not genesis_private.batismo_turma(v_edicao) then return; end if;
  select a.aviso_id into v_aviso from genesis_private.batismo_turma_avisos a
  where a.edicao_id=v_edicao and a.tipo='remarcacao' and a.registrado_em>=transaction_timestamp() limit 1;
  if v_aviso is null then perform genesis_private.batismo_turma_avisar(v_edicao,'remarcacao'); return; end if;
  v_cont:=genesis_private.batismo_turma_conteudo(v_edicao);
  update genesis_private.batismo_turma_avisos set conteudo=v_cont where aviso_id=v_aviso;
  update genesis_private.alertas_internos a set
    titulo=left('Escola do Batismo · Turma remarcada · '||coalesce(v_cont->>'data','data a definir')||coalesce(' '||(v_cont->>'horario'),'')||' · '||(v_cont->>'campus'),160),
    dados=a.dados||jsonb_build_object('texto','Turma remarcada: '||(v_cont->>'texto'))
  where a.tipo='batismo_turma' and a.dados->>'aviso'=v_aviso::text;
end $$;
revoke all on function genesis_private.batismo_turma_remarcada(uuid) from public,anon,authenticated;
