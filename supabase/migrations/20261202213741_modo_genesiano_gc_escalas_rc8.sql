create table genesis_private.sessoes_modo_genesiano (
 sessao_id uuid primary key references auth.sessions(id) on delete cascade,
 ativada_em timestamptz not null default statement_timestamp()
);
alter table genesis_private.sessoes_modo_genesiano enable row level security;
revoke all on genesis_private.sessoes_modo_genesiano from public,anon,authenticated,service_role;

create function genesis_private.modo_genesiano_ativo() returns boolean
language sql stable security definer set search_path=''
as $$
 select exists(select 1 from genesis_private.sessoes_modo_genesiano m
 join auth.sessions s on s.id=m.sessao_id
 where s.id::text=auth.jwt()->>'session_id' and s.user_id=auth.uid())
$$;

create function genesis_private.sessao_elegivel_para_modo() returns uuid
language sql stable security definer set search_path=''
as $$
 select s.id from auth.sessions s
 where s.id::text=auth.jwt()->>'session_id' and s.user_id=auth.uid()
  and coalesce(auth.jwt()->>'aal','') in ('aal1','aal2')
  and (s.not_after is null or s.not_after>statement_timestamp())
  and exists(select 1 from genesis_private.atribuicoes_acesso a
   join genesis_private.usuarios u on u.usuario_id=a.usuario_id
   where a.usuario_id=genesis_private.ator() and a.papel='united_gestao' and a.escopo='global'
     and a.inicio_em<=statement_timestamp() and a.revogado_em is null and u.pessoa_id is not null)
$$;

create function public.contexto_modo_sessao() returns jsonb
language sql stable security definer set search_path=''
as $$
 select jsonb_build_object('genesiano',genesis_private.modo_genesiano_ativo(),
   'alternavel',genesis_private.sessao_elegivel_para_modo() is not null)
$$;

create function public.alternar_modo_sessao(op uuid, genesiano boolean) returns jsonb
language plpgsql security definer set search_path=''
as $$
declare sessao uuid:=genesis_private.sessao_elegivel_para_modo(); cmd jsonb;
begin
 if sessao is null or genesiano is null then
   raise exception 'Alternância indisponível para esta sessão' using errcode='42501';
 end if;
 cmd:=jsonb_build_array(sessao,genesiano);
 if genesis_private.iniciar('alternar_modo_sessao',op,cmd) is not null then
   return public.contexto_modo_sessao();
 end if;
 if genesiano then
   insert into genesis_private.sessoes_modo_genesiano(sessao_id) values(sessao) on conflict do nothing;
 else
   delete from genesis_private.sessoes_modo_genesiano m where m.sessao_id=sessao;
 end if;
 perform genesis_private.auditar('alternar_modo_sessao',op,cmd,'sessao',sessao,null,null);
 return public.contexto_modo_sessao();
end;
$$;

revoke all on function genesis_private.modo_genesiano_ativo(),genesis_private.sessao_elegivel_para_modo() from public,anon,authenticated,service_role;
revoke all on function public.contexto_modo_sessao(),public.alternar_modo_sessao(uuid,boolean) from public,anon,authenticated,service_role;
grant execute on function public.contexto_modo_sessao(),public.alternar_modo_sessao(uuid,boolean) to authenticated;

CREATE OR REPLACE FUNCTION genesis_private.permite(acao text, alvo uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
select not genesis_private.modo_genesiano_ativo()
 and exists (select 1 from auth.sessions s where s.id::text=auth.jwt()->>'session_id' and s.user_id=auth.uid()
   and (s.not_after is null or s.not_after>statement_timestamp()))
 and exists (
 select 1 from genesis_private.atribuicoes_acesso a
 where a.usuario_id=genesis_private.ator() and a.revogado_em is null
 and a.inicio_em <= statement_timestamp()
 and (alvo is null or exists(select 1 from public.campus c where c.campus_id=alvo and c.ativo))
 and ((acao='catalogo' and alvo is null) or a.escopo='global' or (alvo=a.campus_id and exists(select 1 from public.campus c where c.campus_id=a.campus_id and c.ativo)))
 and case acao
 when 'catalogo' then alvo is not null or a.escopo='global' or exists(select 1 from public.campus c where c.campus_id=a.campus_id and c.ativo)
 when 'ler' then a.papel in ('visualizador','operador','admin_campus','united_gestao','united_leitura')
 when 'escrever' then a.papel in ('operador','admin_campus','united_gestao')
 when 'gestao' then a.papel='united_gestao'
 when 'acessos' then a.papel='united_acessos'
 when 'auditar' then a.papel='auditor'
 else false end
 and (acao not in ('gestao','acessos','auditar') or (
 coalesce(auth.jwt()->>'aal' in ('aal1','aal2'),false) and exists (
 select 1 from auth.sessions s where s.id::text=auth.jwt()->>'session_id'
 and s.user_id=auth.uid() and (s.not_after is null or s.not_after>statement_timestamp())
 )))
)
$function$;

create table genesis_private.gc_participacoes (
 participacao_id uuid primary key default gen_random_uuid(),
 gc_id uuid not null references genesis_private.gcs(gc_id),
 pessoa_id uuid not null references public.pessoas(pessoa_id),
 principal boolean not null,
 concordancia text not null check(char_length(btrim(concordancia)) between 1 and 500),
 registrada_por uuid not null references genesis_private.usuarios(usuario_id),
 iniciada_em timestamptz not null default statement_timestamp(),
 encerrada_em timestamptz,
 motivo_encerramento text
);
create unique index gc_participacao_aberta on genesis_private.gc_participacoes(gc_id,pessoa_id) where encerrada_em is null;
create unique index gc_referencia_principal on genesis_private.gc_participacoes(pessoa_id) where principal and encerrada_em is null;
alter table genesis_private.gc_participacoes enable row level security;
revoke all on genesis_private.gc_participacoes from public,anon,authenticated,service_role;

create function public.gc_participantes(campus_alvo uuid,grupo uuid) returns jsonb
language plpgsql stable security definer set search_path=''
as $$
begin
 if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then
   raise exception 'Participantes indisponíveis' using errcode='42501';
 end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',v.participacao_id,'nome',p.nome,'principal',v.principal) order by p.nome)
 from genesis_private.gc_participacoes v join public.pessoas p using(pessoa_id) join genesis_private.gcs g using(gc_id)
 where g.campus_id=campus_alvo and g.gc_id=grupo and v.encerrada_em is null
 and exists(select 1 from genesis_private.vinculos_pessoa_campus c where c.pessoa_id=v.pessoa_id and c.campus_id=g.campus_id
  and c.fim_em is null and c.inicio_em<=statement_timestamp())),'[]'::jsonb);
end;
$$;

create function public.gc_vincular(op uuid,campus_alvo uuid,grupo uuid,pessoa uuid,principal boolean,concordancia text)
returns uuid language plpgsql security definer set search_path=''
as $$
declare registro uuid; cmd jsonb:=jsonb_build_array(campus_alvo,grupo,pessoa,principal,btrim(concordancia));
begin
 if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then
   raise exception 'Gestão de participantes indisponível' using errcode='42501';
 end if;
 registro:=genesis_private.iniciar('gc_vincular',op,cmd);
 if registro is not null then return registro; end if;
 if not exists(select 1 from genesis_private.gcs g where g.gc_id=grupo and g.campus_id=campus_alvo and g.ativo)
  or not exists(select 1 from genesis_private.vinculos_pessoa_campus v where v.pessoa_id=pessoa
    and v.campus_id=campus_alvo and v.fim_em is null and v.inicio_em<=statement_timestamp())
  or coalesce((select h.situacao_codigo from genesis_private.historico_situacao_eclesiastica h
    where h.pessoa_id=pessoa order by h.sequencia desc limit 1),'') not in ('genesiano','genesiano_membro') then
   raise exception 'GC ou Genesiano indisponível neste campus' using errcode='22023';
 end if;
 insert into genesis_private.gc_participacoes(gc_id,pessoa_id,principal,concordancia,registrada_por)
 values(grupo,pessoa,principal,btrim(concordancia),genesis_private.ator()) returning participacao_id into registro;
 perform genesis_private.auditar('gc_vincular',op,cmd,'gc_participacao',registro,campus_alvo,null);
 return registro;
end;
$$;

create function public.gc_encerrar_participacao(op uuid,campus_alvo uuid,alvo uuid,motivo text)
returns uuid language plpgsql security definer set search_path=''
as $$
declare registro uuid; cmd jsonb:=jsonb_build_array(campus_alvo,alvo,btrim(motivo));
begin
 if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then
   raise exception 'Gestão de participantes indisponível' using errcode='42501';
 end if;
 if nullif(btrim(motivo),'') is null or char_length(motivo)>500 then
   raise exception 'Informe o motivo do encerramento' using errcode='22023';
 end if;
 registro:=genesis_private.iniciar('gc_encerrar_participacao',op,cmd);
 if registro is not null then return registro; end if;
 update genesis_private.gc_participacoes v set encerrada_em=statement_timestamp(),motivo_encerramento=btrim(motivo)
 from genesis_private.gcs g where v.participacao_id=alvo and v.gc_id=g.gc_id and g.campus_id=campus_alvo
   and v.encerrada_em is null returning v.participacao_id into registro;
 if not found then raise exception 'Participação indisponível' using errcode='22023'; end if;
 perform genesis_private.auditar('gc_encerrar_participacao',op,cmd,'gc_participacao',registro,campus_alvo,null);
 return registro;
end;
$$;

create function public.meus_gcs() returns jsonb
language sql stable security definer set search_path=''
as $$
 select coalesce(jsonb_agg(jsonb_build_object('nome',g.nome,'campus',c.nome,
 'dia',g.dia_semana,'horario',g.horario,'principal',v.principal) order by v.principal desc,g.nome),'[]'::jsonb)
 from genesis_private.gc_participacoes v join genesis_private.gcs g using(gc_id)
 join public.campus c using(campus_id)
 join genesis_private.usuarios u on u.pessoa_id=v.pessoa_id
 where u.usuario_id=genesis_private.ator() and v.encerrada_em is null and g.ativo and c.ativo
 and exists(select 1 from genesis_private.vinculos_pessoa_campus x where x.pessoa_id=v.pessoa_id and x.campus_id=g.campus_id
   and x.fim_em is null and x.inicio_em<=statement_timestamp())
$$;

revoke all on function public.gc_participantes(uuid,uuid),public.gc_vincular(uuid,uuid,uuid,uuid,boolean,text),
 public.gc_encerrar_participacao(uuid,uuid,uuid,text),public.meus_gcs() from public,anon,authenticated,service_role;
grant execute on function public.gc_participantes(uuid,uuid),public.gc_vincular(uuid,uuid,uuid,uuid,boolean,text),
 public.gc_encerrar_participacao(uuid,uuid,uuid,text),public.meus_gcs() to authenticated;

insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,
 versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values
 ('modo-da-sessao','Usuários e Permissões','Alternância para experiência de Genesiano com restrição na sessão.','Usuários e Permissões','0.5.0-rc.7','0.5.0-rc.8','A designar',date '2026-12-02'),
 ('vinculo-gc','Gestão de GCs','Vínculos pessoais com concordância, referência principal e histórico.','Gestão de GCs','0.5.0-rc.7','0.5.0-rc.8','A designar',date '2026-12-02');

create table genesis_private.funcoes_ministeriais (
 funcao_id uuid primary key default gen_random_uuid(),
 componente_id uuid not null references public.componentes_institucionais(componente_id),
 nome text not null check(length(btrim(nome)) between 1 and 120),
 ativo boolean not null default true
);
create unique index funcoes_ministeriais_nome on genesis_private.funcoes_ministeriais(componente_id,lower(nome));

create table genesis_private.escala_necessidades (
 ocorrencia_id uuid not null,
 campus_id uuid not null references public.campus(campus_id),
 funcao_id uuid not null references genesis_private.funcoes_ministeriais(funcao_id),
 versao integer not null,
 vagas integer not null check (vagas between 0 and 1000),
 observacao text check (length(observacao)<=500),
 autor uuid not null references genesis_private.usuarios(usuario_id),
 registrado_em timestamptz not null default statement_timestamp(),
 primary key(ocorrencia_id,funcao_id,versao)
);
alter table genesis_private.funcoes_ministeriais enable row level security;
alter table genesis_private.escala_necessidades enable row level security;
revoke all on genesis_private.funcoes_ministeriais,genesis_private.escala_necessidades from public,anon,authenticated,service_role;

create function public.cadastrar_funcao_ministerial(op uuid,componente uuid,nome text)
returns uuid language plpgsql security definer set search_path=''
as $$
declare registro uuid; cmd jsonb:=jsonb_build_array(componente,btrim(nome));
begin
 if not genesis_private.permite('gestao',null) then raise exception 'Catálogo restrito à United' using errcode='42501'; end if;
 perform genesis_private.exigir_totp_recente();
 registro:=genesis_private.iniciar('cadastrar_funcao_ministerial',op,cmd);
 if registro is not null then return registro; end if;
 insert into genesis_private.funcoes_ministeriais(componente_id,nome) values(componente,btrim(nome)) returning funcao_id into registro;
 perform genesis_private.auditar('cadastrar_funcao_ministerial',op,cmd,'funcao_ministerial',registro,null,null);
 return registro;
end;
$$;

create function public.escala_planejamento(campus_alvo uuid,ocorrencia uuid,dia date) returns jsonb
language plpgsql stable security definer set search_path=''
as $$
declare item jsonb;
begin
 if not genesis_private.pode_gerir_agenda(campus_alvo) then raise exception 'Planejamento indisponível' using errcode='42501'; end if;
 item:=genesis_private.agenda_resolver(campus_alvo,ocorrencia,dia);
 if item is null or item->>'fonte' not in ('agenda','igrejas') then
   raise exception 'Ocorrência indisponível' using errcode='22023';
 end if;
 return jsonb_build_object('editavel',item->>'estado' not in ('cancelada','realizada'),
   'funcoes',coalesce((select jsonb_agg(jsonb_build_object('id',f.funcao_id,'nome',f.nome,'ministerio',m.nome) order by m.nome,f.nome)
     from genesis_private.funcoes_ministeriais f join public.componentes_institucionais m using(componente_id)
     join public.eixos e using(eixo_id) join public.campus c using(organizacao_id)
     where f.ativo and c.campus_id=campus_alvo),'[]'::jsonb),
   'necessidades',coalesce((select jsonb_agg(to_jsonb(n)) from (
     select distinct on(v.funcao_id) v.funcao_id,v.versao,v.vagas,v.observacao
     from genesis_private.escala_necessidades v where v.ocorrencia_id=ocorrencia and v.campus_id=campus_alvo
     order by v.funcao_id,v.versao desc
   ) n),'[]'::jsonb));
end;
$$;

create function public.escala_salvar_necessidade(op uuid,campus_alvo uuid,ocorrencia uuid,dia date,funcao uuid,
 versao_esperada integer,vagas integer,observacao text)
returns uuid language plpgsql security definer set search_path=''
as $$
declare atual integer; registro uuid; escopo jsonb; cmd jsonb:=jsonb_build_array(campus_alvo,ocorrencia,dia,funcao,versao_esperada,vagas,btrim(observacao));
begin
 if not genesis_private.pode_gerir_agenda(campus_alvo) then raise exception 'Planejamento indisponível' using errcode='42501'; end if;
 registro:=genesis_private.iniciar('escala_salvar_necessidade',op,cmd);
 if registro is not null then return registro; end if;
 escopo:=public.escala_planejamento(campus_alvo,ocorrencia,dia);
 if not (escopo->>'editavel')::boolean or not exists(select 1 from jsonb_array_elements(escopo->'funcoes') x where (x->>'id')::uuid=funcao) then
   raise exception 'Ocorrência ou função indisponível' using errcode='22023';
 end if;
 select coalesce(max(n.versao),0) into atual from genesis_private.escala_necessidades n where n.ocorrencia_id=ocorrencia
   and n.campus_id=campus_alvo and n.funcao_id=funcao;
 if atual is distinct from versao_esperada then raise exception 'Atualize a consulta de vagas' using errcode='40001'; end if;
 insert into genesis_private.escala_necessidades(ocorrencia_id,campus_id,funcao_id,versao,vagas,observacao,autor)
 values(ocorrencia,campus_alvo,funcao,atual+1,vagas,nullif(btrim(observacao),''),genesis_private.ator());
 perform genesis_private.auditar('escala_salvar_necessidade',op,cmd,'agenda_ocorrencia',ocorrencia,campus_alvo,null);
 return ocorrencia;
end;
$$;
revoke all on function public.cadastrar_funcao_ministerial(uuid,uuid,text),public.escala_planejamento(uuid,uuid,date),
 public.escala_salvar_necessidade(uuid,uuid,uuid,date,uuid,integer,integer,text) from public,anon,authenticated,service_role;
grant execute on function public.cadastrar_funcao_ministerial(uuid,uuid,text),public.escala_planejamento(uuid,uuid,date),
 public.escala_salvar_necessidade(uuid,uuid,uuid,date,uuid,integer,integer,text) to authenticated;

insert into genesis_private.impactos_processos(regra_codigo,processo,alteracao,documento,
 versao_anterior,nova_versao,responsavel_revisao,data_alteracao)
values ('vagas-escala','Escalas de Serviço','Planejamento de necessidades por função e ocorrência.','Planejamento ministerial e Escalas','0.5.0-rc.7','0.5.0-rc.8','A designar',date '2026-12-02');

create table genesis_private.gc_encontros_registros (
 encontro_id uuid primary key,
 gc_id uuid not null references genesis_private.gcs(gc_id),
 dia date not null,
 tema text not null check(length(btrim(tema)) between 1 and 200),
 visitantes integer not null check(visitantes>=0),
 autor uuid not null references genesis_private.usuarios(usuario_id),
 registrado_em timestamptz not null default statement_timestamp()
);
alter table genesis_private.gc_encontros_registros enable row level security;
revoke all on genesis_private.gc_encontros_registros from public,anon,authenticated,service_role;

create function public.gc_registrar_encontro(op uuid,campus_alvo uuid,grupo uuid,dia date,tema text,visitantes integer)
returns uuid language plpgsql security definer set search_path=''
as $$
declare id uuid; anterior uuid; item jsonb; cmd jsonb:=jsonb_build_array(campus_alvo,grupo,dia,btrim(tema),visitantes);
begin
 if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then
   raise exception 'Registro de encontro indisponível' using errcode='42501';
 end if;
 anterior:=genesis_private.iniciar('gc_registrar_encontro',op,cmd);
 if anterior is not null then return anterior; end if;
 if not exists(select 1 from genesis_private.gcs g where g.gc_id=grupo and g.campus_id=campus_alvo) or dia is null then
   raise exception 'GC ou data indisponível' using errcode='22023';
 end if;
 id:=md5('gcs:'||grupo||':'||dia)::uuid;
 item:=genesis_private.agenda_resolver(campus_alvo,id,dia);
 if item is null or (item->>'inicio_utc')::timestamptz>statement_timestamp() or item->>'estado'='cancelada' then
   raise exception 'Escolha um encontro já iniciado e existente na Agenda' using errcode='22023';
 end if;
 insert into genesis_private.gc_encontros_registros(encontro_id,gc_id,dia,tema,visitantes,autor)
 values(id,grupo,dia,btrim(tema),visitantes,genesis_private.ator());
 perform genesis_private.auditar('gc_registrar_encontro',op,cmd,'agenda_ocorrencia',id,campus_alvo,null);
 return id;
end;
$$;

create function public.gc_acompanhamento(campus_alvo uuid,grupo uuid) returns jsonb
language sql stable security definer set search_path=''
as $$
 select jsonb_build_object('ultimo',max(e.dia),'encontros',count(e.encontro_id),'visitantes',coalesce(sum(e.visitantes),0),
   'revisar',g.ativo and coalesce(max(e.dia),g.criado_em::date) <= current_date-30)
 from genesis_private.gcs g left join genesis_private.gc_encontros_registros e using(gc_id)
 where g.gc_id=grupo and g.campus_id=campus_alvo and genesis_private.permite('gestao',campus_alvo)
 group by g.gc_id
$$;
revoke all on function public.gc_registrar_encontro(uuid,uuid,uuid,date,text,integer),public.gc_acompanhamento(uuid,uuid)
 from public,anon,authenticated,service_role;
grant execute on function public.gc_registrar_encontro(uuid,uuid,uuid,date,text,integer),public.gc_acompanhamento(uuid,uuid) to authenticated;

create table genesis_private.disponibilidade_ministerial (
 disponibilidade_id uuid primary key default gen_random_uuid(),
 pessoa_id uuid not null references public.pessoas(pessoa_id),
 campus_id uuid not null references public.campus(campus_id),
 tipo text not null check(tipo in ('habitual','indisponivel','preferencia')),
 dia smallint,
 hora_inicio time,
 hora_fim time,
 inicio timestamp,
 fim timestamp,
 frequencia integer,
 observacao text check(length(observacao)<=500),
 ativa boolean not null default true,
 check (
   (tipo='habitual' and dia between 0 and 6 and hora_inicio<hora_fim and inicio is null and fim is null and frequencia is null
    and dia is not null and hora_inicio is not null and hora_fim is not null)
   or (tipo='indisponivel' and inicio<fim and inicio is not null and fim is not null and dia is null and hora_inicio is null and hora_fim is null and frequencia is null)
   or (tipo='preferencia' and frequencia>=0 and frequencia is not null and dia is null and hora_inicio is null and hora_fim is null
    and inicio is null and fim is null)
 )
);
create unique index disponibilidade_preferencia on genesis_private.disponibilidade_ministerial(pessoa_id,campus_id)
 where ativa and tipo='preferencia';
alter table genesis_private.disponibilidade_ministerial enable row level security;
revoke all on genesis_private.disponibilidade_ministerial from public,anon,authenticated,service_role;
create function genesis_private.disponibilidade_titular(campus_alvo uuid) returns uuid
language sql stable security definer set search_path=''
as $$
 select u.pessoa_id from genesis_private.usuarios u
 where u.usuario_id=genesis_private.ator() and exists (
  select 1 from genesis_private.vinculos_pessoa_campus v join public.campus c using(campus_id)
  where v.pessoa_id=u.pessoa_id and c.ativo and v.campus_id=campus_alvo
    and v.fim_em is null and v.inicio_em<=statement_timestamp()
 )
$$;

create function public.minha_disponibilidade(campus_alvo uuid) returns jsonb
language sql stable security definer set search_path=''
as $$
 select coalesce(jsonb_agg(to_jsonb(d)-'pessoa_id'-'campus_id' order by d.tipo,d.dia,d.inicio),'[]'::jsonb)
 from genesis_private.disponibilidade_ministerial d
 where d.campus_id=campus_alvo and d.pessoa_id=genesis_private.disponibilidade_titular(campus_alvo) and d.ativa
$$;

create function public.salvar_disponibilidade(op uuid,campus_alvo uuid,alvo uuid,dados jsonb)
returns uuid language plpgsql security definer set search_path=''
as $$
declare pessoa uuid:=genesis_private.disponibilidade_titular(campus_alvo); registro uuid;
 categoria text:=dados->>'tipo'; cmd jsonb:=jsonb_build_array(campus_alvo,alvo,dados);
begin
 if pessoa is null then raise exception 'Disponibilidade indisponível neste campus' using errcode='42501'; end if;
 registro:=genesis_private.iniciar('salvar_disponibilidade',op,cmd);
 if registro is not null then return registro; end if;
 if alvo is not null then
   update genesis_private.disponibilidade_ministerial d set ativa=false
   where d.disponibilidade_id=alvo and d.campus_id=campus_alvo and d.pessoa_id=pessoa and d.ativa
   returning d.disponibilidade_id into registro;
   if not found then raise exception 'Disponibilidade indisponível' using errcode='22023'; end if;
 else
   if categoria='preferencia' then
     update genesis_private.disponibilidade_ministerial d set ativa=false
     where d.campus_id=campus_alvo and d.pessoa_id=pessoa and d.tipo='preferencia' and d.ativa;
   end if;
   insert into genesis_private.disponibilidade_ministerial(pessoa_id,campus_id,tipo,dia,hora_inicio,hora_fim,inicio,fim,frequencia,observacao)
   values(pessoa,campus_alvo,categoria,(dados->>'dia')::smallint,(dados->>'hora_inicio')::time,(dados->>'hora_fim')::time,
     (dados->>'inicio')::timestamp,(dados->>'fim')::timestamp,(dados->>'frequencia')::integer,nullif(btrim(dados->>'observacao'),''))
     returning disponibilidade_id into registro;
 end if;
 perform genesis_private.auditar('salvar_disponibilidade',op,cmd,'disponibilidade',registro,campus_alvo,null);
 return registro;
end;
$$;
revoke all on function genesis_private.disponibilidade_titular(uuid),public.minha_disponibilidade(uuid),public.salvar_disponibilidade(uuid,uuid,uuid,jsonb)
 from public,anon,authenticated,service_role;
grant execute on function public.minha_disponibilidade(uuid),public.salvar_disponibilidade(uuid,uuid,uuid,jsonb) to authenticated;
