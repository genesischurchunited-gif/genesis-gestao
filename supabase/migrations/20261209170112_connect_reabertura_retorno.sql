-- DIR-CONNECT-FECHAMENTO-20261209 · decisão (3) · A15-07/A15-08.
-- Novo acolhimento da própria pessoa (mesma chave de identidade: campus, nome, nascimento e telefone,
-- já usada por connect_acolher e connect_publico_enviar) reabre automaticamente o acompanhamento
-- encerrado sem resposta. Não cria identidade nem ciclo novo, preserva o histórico, zera a contagem
-- (nova âncora = iniciado_em) e não altera o responsável: a atribuição continua manual.
create or replace function genesis_private.connect_reabrir_retorno()
returns trigger language plpgsql security definer set search_path to '' as $$
declare c genesis_private.connect_contatos%rowtype; agora timestamptz:=statement_timestamp();
begin
  if new.tipo<>'acolhimento' then return null; end if;
  select * into c from genesis_private.connect_contatos t where t.contato_id=new.contato_id for update;
  if not found or c.encerrado_em is null or c.motivo is distinct from 'sem_retorno' then return null; end if;
  update genesis_private.connect_contatos t
     set iniciado_em=agora,prazo_em=agora+interval '21 days',encerrado_em=null,motivo=null,versao=t.versao+1
   where t.contato_id=new.contato_id;
  insert into genesis_private.connect_historico(contato_id,tipo,autor,registrado_em,dados)
  values(new.contato_id,'reabertura',null,agora,jsonb_build_object('automatico',true,'origem','retorno',
    'encerrado_em',c.encerrado_em,'motivo_anterior',c.motivo));
  return null;
end $$;
revoke all on function genesis_private.connect_reabrir_retorno() from public, anon, authenticated;

drop trigger if exists connect_retorno_reabrir on genesis_private.connect_historico;
create trigger connect_retorno_reabrir after insert on genesis_private.connect_historico
  for each row when (new.tipo='acolhimento') execute function genesis_private.connect_reabrir_retorno();
