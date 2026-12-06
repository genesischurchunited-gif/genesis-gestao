-- DIR-AUTOCADASTRO-CONTA-GESTAO-SEM-FICHA-20261206 / DIR-AUTOCADASTRO-RETORNO-APROVACAO-20261206.
-- A aprovação recusava todo autocadastro próprio cuja conta já existia em usuarios, mesmo sem ficha (pessoa_id nulo),
-- com mensagem de duplicidade. Agora: conta sem ficha é reaproveitada (mesma identidade autenticada, campus do pedido,
-- aprovação pela Secretaria), preservando atribuições e o estado ativo; conta que já tem ficha continua recusada (duplicidade
-- real), sem sobrescrever nada. Ficha, vínculo, conta e estado aprovado gravam na mesma transação. Competência inalterada.
-- Reversão: recriar public.revisar_autocadastro(uuid,uuid,uuid,boolean) pela definição anterior (registrada em
-- docs/homologacao-rc28-autocadastro-aprovacao.md).
create or replace function public.revisar_autocadastro(op uuid, solicitacao uuid, campus_alvo uuid, aprovar boolean)
 returns uuid language plpgsql security definer set search_path to '' as $function$
declare a genesis_private.autocadastros%rowtype; pid uuid; resposta uuid; conta genesis_private.usuarios%rowtype;
  cmd jsonb:=jsonb_build_array(solicitacao,campus_alvo,aprovar);
begin
  if not genesis_private.pessoas_admin(campus_alvo) or aprovar is null then raise exception 'Operação indisponível' using errcode='42501';end if;
  resposta:=genesis_private.iniciar('revisar_autocadastro',op,cmd);
  if resposta is not null then return resposta;end if;
  select * into a from genesis_private.autocadastros where solicitacao_id=solicitacao and campus_id=campus_alvo for update;
  if not found or a.estado<>'pendente' then raise exception 'Solicitação indisponível' using errcode='22023';end if;
  if aprovar then
    if a.autor_auth_id is null then raise exception 'Conta do solicitante indisponível' using errcode='22023';end if;
    if a.responsavel_id is null then
      select * into conta from genesis_private.usuarios where auth_user_id=a.autor_auth_id for update;
      if found and conta.pessoa_id is not null then
        raise exception 'A conta já possui cadastro. Conferência administrativa necessária.' using errcode='23505';
      end if;
    end if;
    pid:=genesis_private.criar_pessoa_ficha(campus_alvo,a.dados-'trilha',a.responsavel_id);
    if a.responsavel_id is null then
      if conta.usuario_id is not null then
        update genesis_private.usuarios set pessoa_id=pid where usuario_id=conta.usuario_id and pessoa_id is null;
        if not found then raise exception 'A conta já possui cadastro. Conferência administrativa necessária.' using errcode='23505';end if;
      else
        insert into genesis_private.usuarios(auth_user_id,pessoa_id,ativo) values(a.autor_auth_id,pid,true);
      end if;
    end if;
    insert into genesis_private.aceites_lgpd(pessoa_id,termo_id,aceito_por_pessoa_id,qualidade_aceitante,
        forma,aceito_em,registrado_em,registrado_por_usuario_id)
      select pid,t,coalesce(a.responsavel_id,pid),case when a.responsavel_id is null then 'propria_pessoa' else 'responsavel_legal' end,
        'digital',a.enviado_em,clock_timestamp(),genesis_private.ator() from unnest(array[a.termo_sistema,a.termo_genesiano]) t where t is not null;
  end if;
  update genesis_private.autocadastros set estado=case when aprovar then 'aprovado' else 'recusado' end,
    dados=null,pessoa_id=pid,revisado_em=statement_timestamp() where solicitacao_id=solicitacao;
  perform genesis_private.auditar('revisar_autocadastro',op,cmd,'autocadastro',solicitacao,campus_alvo,null);
  return solicitacao;
end $function$;
