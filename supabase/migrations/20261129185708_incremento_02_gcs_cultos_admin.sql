-- Incremento 02: cadastro administrativo de GCs, cultos e contagens.
-- Não concede permissões de líder ou voluntário antes de sua modelagem.
create table genesis_private.gcs (
 gc_id uuid primary key default gen_random_uuid(),
 campus_id uuid not null references public.campus(campus_id),
 nome text not null check(length(btrim(nome)) between 1 and 120),
 bairro text not null check(length(btrim(bairro)) between 1 and 160),
 endereco text check(length(endereco)<=400),
 latitude numeric check(latitude between -90 and 90),
 longitude numeric check(longitude between -180 and 180),
 dia_semana smallint not null check(dia_semana between 0 and 6),
 horario time not null,
 lider_pessoa_id uuid references public.pessoas(pessoa_id),
 ativo boolean not null default true,
 versao integer not null default 1 check(versao>0),
 criado_em timestamptz not null default now(),
 unique(campus_id,nome),
 check((latitude is null)=(longitude is null))
);
create table genesis_private.tipos_culto (
 tipo_id uuid primary key default gen_random_uuid(),
 campus_id uuid not null references public.campus(campus_id),
 nome text not null check(length(btrim(nome)) between 1 and 120),
 dia_semana smallint check(dia_semana between 0 and 6),
 horario time,
 ativo boolean not null default true,
 versao integer not null default 1 check(versao>0),
 unique(campus_id,nome),
 unique(tipo_id,campus_id)
);
create table genesis_private.faixas_criancas_culto (
 faixa_id uuid primary key default gen_random_uuid(),
 idade_min smallint not null check(idade_min between 0 and 17),
 idade_max smallint not null check(idade_max between 0 and 17 and idade_max>=idade_min),
 nome text not null check(length(btrim(nome)) between 1 and 80),
 unique(idade_min,idade_max),
 exclude using gist(int4range(idade_min::int,idade_max::int,'[]') with &&)
);
create table genesis_private.cultos_realizados (
 culto_id uuid primary key default gen_random_uuid(),
 campus_id uuid not null references public.campus(campus_id),
 tipo_id uuid not null,
 data_culto date not null,
 horario time not null,
 total_pessoas integer not null check(total_pessoas>=0),
 visitantes integer not null check(visitantes between 0 and total_pessoas),
 criancas jsonb not null check(jsonb_typeof(criancas)='object'),
 total_criancas integer not null check(total_criancas between 0 and total_pessoas),
 registrado_por uuid not null references genesis_private.usuarios(usuario_id),
 registrado_em timestamptz not null default now(),
 versao integer not null default 1 check(versao>0),
 foreign key(tipo_id,campus_id) references genesis_private.tipos_culto(tipo_id,campus_id),
 unique(campus_id,tipo_id,data_culto,horario)
);
alter table genesis_private.gcs enable row level security;
alter table genesis_private.tipos_culto enable row level security;
alter table genesis_private.faixas_criancas_culto enable row level security;
alter table genesis_private.cultos_realizados enable row level security;
revoke all on genesis_private.gcs,genesis_private.tipos_culto,genesis_private.faixas_criancas_culto,genesis_private.cultos_realizados from public,anon,authenticated;

create function public.listar_pessoas_campus(campus_alvo uuid)
returns table(pessoa_id uuid,nome text,versao integer,situacao text)
language sql stable security definer set search_path=''
as $$
select p.pessoa_id,p.nome,p.versao,
 (select h.situacao_codigo from genesis_private.historico_situacao_eclesiastica h where h.pessoa_id=p.pessoa_id order by h.sequencia desc limit 1)
from public.pessoas p where genesis_private.permite('gestao',campus_alvo)
 and exists(select 1 from genesis_private.vinculos_pessoa_campus v where v.pessoa_id=p.pessoa_id and v.campus_id=campus_alvo and v.fim_em is null and v.inicio_em<=statement_timestamp())
order by p.nome,p.pessoa_id;
$$;
create function public.listar_gcs(campus_alvo uuid)
returns jsonb language sql stable security definer set search_path=''
as $$
select coalesce(jsonb_agg(to_jsonb(g)||jsonb_build_object('lider_nome',p.nome) order by g.nome),'[]'::jsonb)
from genesis_private.gcs g left join public.pessoas p on p.pessoa_id=g.lider_pessoa_id
where g.campus_id=campus_alvo and genesis_private.permite('gestao',campus_alvo);
$$;
create function public.salvar_gc(op uuid,campus_alvo uuid,alvo uuid,versao_esperada int,nome_gc text,bairro_gc text,endereco_gc text,lat numeric,lon numeric,dia smallint,hora time,lider uuid,esta_ativo boolean)
returns uuid language plpgsql security definer set search_path=''
as $$
declare id uuid; dados jsonb:=jsonb_build_array(campus_alvo,alvo,versao_esperada,nome_gc,bairro_gc,endereco_gc,lat,lon,dia,hora,lider,esta_ativo);
begin
 if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then raise exception 'Operação indisponível' using errcode='42501'; end if;
 if lider is not null and not exists(select 1 from genesis_private.vinculos_pessoa_campus v where v.pessoa_id=lider and v.campus_id=campus_alvo and v.fim_em is null and v.inicio_em<=statement_timestamp()) then raise exception 'Líder sem vínculo ativo no campus'; end if;
 id:=genesis_private.iniciar('salvar_gc',op,dados); if id is not null then return id; end if;
 if alvo is null then
 insert into genesis_private.gcs(campus_id,nome,bairro,endereco,latitude,longitude,dia_semana,horario,lider_pessoa_id,ativo) values(campus_alvo,btrim(nome_gc),btrim(bairro_gc),nullif(btrim(endereco_gc),''),lat,lon,dia,hora,lider,esta_ativo) returning gc_id into id;
 else
 update genesis_private.gcs set nome=btrim(nome_gc),bairro=btrim(bairro_gc),endereco=nullif(btrim(endereco_gc),''),latitude=lat,longitude=lon,dia_semana=dia,horario=hora,lider_pessoa_id=lider,ativo=esta_ativo,versao=versao+1 where gc_id=alvo and campus_id=campus_alvo and versao=versao_esperada returning gc_id into id;
 if not found then raise exception 'GC inexistente ou versão incompatível' using errcode='40001'; end if;
 end if;
 perform genesis_private.auditar('salvar_gc',op,dados,'gc',id,campus_alvo,null); return id;
end $$;
create function public.listar_tipos_culto(campus_alvo uuid)
returns jsonb language sql stable security definer set search_path=''
as $$
select coalesce(jsonb_agg(to_jsonb(t) order by t.nome),'[]'::jsonb) from genesis_private.tipos_culto t where t.campus_id=campus_alvo and genesis_private.permite('gestao',campus_alvo);
$$;
create function public.salvar_tipo_culto(op uuid,campus_alvo uuid,alvo uuid,versao_esperada int,nome_tipo text,dia smallint,hora time,esta_ativo boolean)
returns uuid language plpgsql security definer set search_path=''
as $$
declare id uuid; dados jsonb:=jsonb_build_array(campus_alvo,alvo,versao_esperada,nome_tipo,dia,hora,esta_ativo);
begin
 if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then raise exception 'Operação indisponível' using errcode='42501'; end if;
 id:=genesis_private.iniciar('salvar_tipo_culto',op,dados); if id is not null then return id; end if;
 if alvo is null then
 insert into genesis_private.tipos_culto(campus_id,nome,dia_semana,horario,ativo) values(campus_alvo,btrim(nome_tipo),dia,hora,esta_ativo) returning tipo_id into id;
 else
 update genesis_private.tipos_culto set nome=btrim(nome_tipo),dia_semana=dia,horario=hora,ativo=esta_ativo,versao=versao+1 where tipo_id=alvo and campus_id=campus_alvo and versao=versao_esperada returning tipo_id into id;
 if not found then raise exception 'Tipo inexistente ou versão incompatível' using errcode='40001'; end if;
 end if;
 perform genesis_private.auditar('salvar_tipo_culto',op,dados,'tipo_culto',id,campus_alvo,null);return id;
end $$;
create function public.listar_faixas_culto()
returns jsonb language sql stable security definer set search_path=''
as $$
select coalesce(jsonb_agg(to_jsonb(f) order by f.idade_min),'[]'::jsonb) from genesis_private.faixas_criancas_culto f where genesis_private.permite('gestao',null);
$$;
create function public.criar_faixa_culto(op uuid,idade_de smallint,idade_ate smallint,nome_faixa text)
returns uuid language plpgsql security definer set search_path=''
as $$
declare id uuid; dados jsonb:=jsonb_build_array(idade_de,idade_ate,nome_faixa);
begin
 if not genesis_private.permite('gestao',null) then raise exception 'Operação indisponível' using errcode='42501'; end if;
 id:=genesis_private.iniciar('criar_faixa_culto',op,dados);if id is not null then return id;end if;
 if exists(select 1 from genesis_private.cultos_realizados) then raise exception 'Faixas já utilizadas; revisão exige versionamento';end if;
 insert into genesis_private.faixas_criancas_culto(idade_min,idade_max,nome) values(idade_de,idade_ate,btrim(nome_faixa)) returning faixa_id into id;
 perform genesis_private.auditar('criar_faixa_culto',op,dados,'faixa_culto',id,null,null);return id;
end $$;
create function public.listar_cultos(campus_alvo uuid)
returns jsonb language sql stable security definer set search_path=''
as $$
select coalesce(jsonb_agg(to_jsonb(x) order by x.data_culto desc,x.horario desc),'[]'::jsonb)
from (select c.culto_id,c.tipo_id,t.nome as tipo_nome,c.data_culto,c.horario,c.total_pessoas,c.visitantes,c.total_criancas,c.criancas,c.versao from genesis_private.cultos_realizados c join genesis_private.tipos_culto t using(tipo_id,campus_id) where c.campus_id=campus_alvo and genesis_private.permite('gestao',campus_alvo) order by c.data_culto desc,c.horario desc limit 500) x;
$$;
create function public.registrar_culto(op uuid,campus_alvo uuid,alvo uuid,versao_esperada int,tipo uuid,data_real date,hora time,total int,visitas int,contagens jsonb)
returns uuid language plpgsql security definer set search_path=''
as $$
declare id uuid; n int; dados jsonb:=jsonb_build_array(campus_alvo,alvo,versao_esperada,tipo,data_real,hora,total,visitas,contagens);
begin
 if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then raise exception 'Operação indisponível' using errcode='42501'; end if;
 if not exists(select 1 from genesis_private.tipos_culto t where t.tipo_id=tipo and t.campus_id=campus_alvo and (t.ativo or alvo is not null)) then raise exception 'Tipo de culto indisponível';end if;
 if jsonb_typeof(contagens) is distinct from 'object' or not exists(select 1 from genesis_private.faixas_criancas_culto) then raise exception 'Configure as faixas etárias antes do lançamento';end if;
 if (select count(*) from jsonb_each(contagens))<>(select count(*) from genesis_private.faixas_criancas_culto) or exists(select 1 from jsonb_each(contagens) e where not exists(select 1 from genesis_private.faixas_criancas_culto f where f.faixa_id::text=e.key) or jsonb_typeof(e.value)<>'number' or e.value::text !~ '^[0-9]{1,9}$') then raise exception 'Informe contagens inteiras não negativas para todas as faixas';end if;
 select coalesce(sum(value::text::int),0)::int into n from jsonb_each(contagens);
 if total is null or visitas is null or total<0 or visitas<0 or visitas>total or n>total then raise exception 'Visitantes e crianças integram o total de pessoas';end if;
 id:=genesis_private.iniciar('registrar_culto',op,dados);if id is not null then return id;end if;
 if alvo is null then
 insert into genesis_private.cultos_realizados(campus_id,tipo_id,data_culto,horario,total_pessoas,visitantes,criancas,total_criancas,registrado_por) values(campus_alvo,tipo,data_real,hora,total,visitas,contagens,n,genesis_private.ator()) returning culto_id into id;
 else
 update genesis_private.cultos_realizados set tipo_id=tipo,data_culto=data_real,horario=hora,total_pessoas=total,visitantes=visitas,criancas=contagens,total_criancas=n,versao=versao+1 where culto_id=alvo and campus_id=campus_alvo and versao=versao_esperada returning culto_id into id;
 if not found then raise exception 'Culto inexistente ou versão incompatível' using errcode='40001';end if;
 end if;
 perform genesis_private.auditar('registrar_culto',op,dados,'culto',id,campus_alvo,null);return id;
end $$;
revoke all on function public.listar_pessoas_campus(uuid),public.listar_gcs(uuid),public.salvar_gc(uuid,uuid,uuid,int,text,text,text,numeric,numeric,smallint,time,uuid,boolean),public.listar_tipos_culto(uuid),public.salvar_tipo_culto(uuid,uuid,uuid,int,text,smallint,time,boolean),public.listar_faixas_culto(),public.criar_faixa_culto(uuid,smallint,smallint,text),public.listar_cultos(uuid),public.registrar_culto(uuid,uuid,uuid,int,uuid,date,time,int,int,jsonb) from public,anon,authenticated;
grant execute on function public.listar_pessoas_campus(uuid),public.listar_gcs(uuid),public.salvar_gc(uuid,uuid,uuid,int,text,text,text,numeric,numeric,smallint,time,uuid,boolean),public.listar_tipos_culto(uuid),public.salvar_tipo_culto(uuid,uuid,uuid,int,text,smallint,time,boolean),public.listar_faixas_culto(),public.criar_faixa_culto(uuid,smallint,smallint,text),public.listar_cultos(uuid),public.registrar_culto(uuid,uuid,uuid,int,uuid,date,time,int,int,jsonb) to authenticated;
insert into genesis_private.tipos_culto(campus_id,nome,dia_semana)
select c.campus_id,t.nome,t.dia from public.campus c cross join (values ('Culto de Celebração',0),('Manhã na Presença',0),('Terça de Crescimento',2),('Quinta de Oração',4),('Burning',null),('Mulheres',null),('Homens',null)) t(nome,dia) where c.codigo='bahia';