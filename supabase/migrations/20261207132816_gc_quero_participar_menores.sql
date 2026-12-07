-- DIR-DELIBERACOES-MENORES-ZELADORIA-ALERTAS-20261206, item 3 · Quero participar v1.0, recorte de menores.
-- A manifestação de interesse em GC deixa de exigir representação legal ou autorização do responsável. Continuam: conta própria
-- vinculada à ficha e sessão válida, Genesiano do campus do GC, um único vínculo principal, GC com liderança habilitada (e o autor
-- não pode ser o próprio líder), data de nascimento registrada, nenhuma candidatura ministerial, nenhum vínculo automático e nenhum
-- acompanhamento pelo autor. A autorização do responsável segue exigida para serviço ministerial (item 2), fora deste recorte.
-- Reversão: reaplicar a definição de public.gc_interesse_enviar da migração 20261206122523.
create or replace function public.gc_interesse_enviar(op uuid, grupo uuid)
returns jsonb language plpgsql security definer set search_path to '' as $$
declare eu genesis_private.usuarios%rowtype; g genesis_private.gcs%rowtype; nasc date; registro uuid;
  cmd jsonb:=jsonb_build_array(grupo);
begin
  select * into eu from genesis_private.usuarios where usuario_id=genesis_private.ator();
  if eu.usuario_id is null or eu.pessoa_id is null or not exists(select 1 from auth.sessions s where s.id::text=auth.jwt()->>'session_id'
     and s.user_id=auth.uid() and (s.not_after is null or s.not_after>statement_timestamp())) then
    raise exception 'Seu cadastro ainda não está vinculado a esta conta. Procure a Secretaria do campus.' using errcode='42501';
  end if;
  select * into g from genesis_private.gcs where gc_id=grupo and ativo;
  if g.gc_id is null or not genesis_private.gc_genesiano(eu.pessoa_id,g.campus_id) then
    raise exception 'GC indisponível para o seu cadastro.' using errcode='42501';
  end if;
  registro:=genesis_private.iniciar('gc_interesse_enviar',op,cmd);
  if registro is not null then return jsonb_build_object('recebido',true); end if;
  perform pg_advisory_xact_lock(19472026,hashtext(eu.pessoa_id::text||grupo::text));
  if exists(select 1 from genesis_private.gc_participacoes v join genesis_private.gcs x using(gc_id)
     where v.pessoa_id=eu.pessoa_id and v.principal and v.encerrada_em is null and x.ativo) then
    raise exception 'Você já tem vínculo com um GC. Para conhecer outro, faça uma visita; mudanças seguem a transferência.' using errcode='22023';
  end if;
  if not genesis_private.gc_lider_habilitado(grupo) or genesis_private.gc_lider_habilitado(grupo,eu.pessoa_id) then
    raise exception 'Este GC ainda não tem liderança habilitada para receber interesse.' using errcode='22023';
  end if;
  select c.nascimento into nasc from genesis_private.cadastro_pessoal c where c.pessoa_id=eu.pessoa_id;
  if nasc is null then
    raise exception 'Registre sua data de nascimento com a Secretaria do campus antes de enviar.' using errcode='22023';
  end if;
  select id into registro from genesis_private.gc_interesses where pessoa_id=eu.pessoa_id and gc_id=grupo and estado<>'encerrado';
  if registro is null then
    insert into genesis_private.gc_interesses(gc_id,campus_id,pessoa_id,autor_usuario_id)
      values(grupo,g.campus_id,eu.pessoa_id,eu.usuario_id) returning id into registro;
  end if;
  perform genesis_private.auditar('gc_interesse_enviar',op,cmd,'gc_interesse',registro,g.campus_id,null);
  return jsonb_build_object('recebido',true);
end $$;
