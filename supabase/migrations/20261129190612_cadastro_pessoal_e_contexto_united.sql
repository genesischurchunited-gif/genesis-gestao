create table genesis_private.cadastro_pessoal (
 pessoa_id uuid primary key references public.pessoas(pessoa_id),
 nascimento date not null,
 email_contato text check(length(email_contato)<=254),
 whatsapp text check(length(whatsapp)<=40),
 endereco text check(length(endereco)<=400),
 profissao text check(length(profissao)<=120),
 estado_civil text check(estado_civil in ('solteiro','casado','divorciado','viuvo','uniao_estavel','outro','nao_informado')),
 responsavel_pessoa_id uuid references public.pessoas(pessoa_id),
 registrado_por uuid not null references genesis_private.usuarios(usuario_id),
 atualizado_em timestamptz not null default now(),
 check(responsavel_pessoa_id is distinct from pessoa_id)
);
alter table genesis_private.cadastro_pessoal enable row level security;
revoke all on genesis_private.cadastro_pessoal from public,anon,authenticated;

create function public.meu_contexto()
returns jsonb language sql stable security definer set search_path=''
as $$
select jsonb_build_object('nome',p.nome,'campus',coalesce((select jsonb_agg(c.nome order by c.nome) from genesis_private.vinculos_pessoa_campus v join public.campus c using(campus_id) where v.pessoa_id=p.pessoa_id and v.fim_em is null and v.inicio_em<=statement_timestamp()),'[]'::jsonb),'situacao',(select h.situacao_codigo from genesis_private.historico_situacao_eclesiastica h where h.pessoa_id=p.pessoa_id order by h.sequencia desc limit 1))
from genesis_private.usuarios u join public.pessoas p using(pessoa_id)
where u.usuario_id=genesis_private.ator();
$$;

create function public.cadastrar_pessoa_completo(op uuid,campus_alvo uuid,nome_pessoa text,nascimento_pessoa date,email_pessoa text,whatsapp_pessoa text,endereco_pessoa text,profissao_pessoa text,estado_pessoa text,responsavel uuid,confirmacao_admin boolean)
returns uuid language plpgsql security definer set search_path=''
as $$
declare id uuid; menor boolean; dados jsonb:=jsonb_build_array(campus_alvo,nome_pessoa,nascimento_pessoa,email_pessoa,whatsapp_pessoa,endereco_pessoa,profissao_pessoa,estado_pessoa,responsavel,confirmacao_admin);
begin
 if campus_alvo is null or not genesis_private.permite('gestao',campus_alvo) then raise exception 'Operação indisponível' using errcode='42501';end if;
 if confirmacao_admin is distinct from true then raise exception 'Confirme que o cadastro administrativo está autorizado';end if;
 if nascimento_pessoa is null or nascimento_pessoa>current_date or nascimento_pessoa<current_date-interval '130 years' then raise exception 'Data de nascimento inválida';end if;
 if nullif(btrim(email_pessoa),'') is not null and btrim(email_pessoa)!~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$' then raise exception 'E-mail de contato inválido';end if;
 menor:=nascimento_pessoa>current_date-interval '18 years';
 if menor and (responsavel is null or not exists(select 1 from genesis_private.cadastro_pessoal d join genesis_private.vinculos_pessoa_campus v on v.pessoa_id=d.pessoa_id where d.pessoa_id=responsavel and d.nascimento<=current_date-interval '18 years' and v.campus_id=campus_alvo and v.fim_em is null and v.inicio_em<=statement_timestamp())) then raise exception 'Menor exige responsável adulto cadastrado com nascimento e vínculo no campus';end if;
 if not menor and responsavel is not null then raise exception 'Responsável legal nesta etapa somente para menores';end if;
 id:=genesis_private.iniciar('cadastrar_completo',op,dados); if id is not null then return id;end if;
 if exists(select 1 from public.pessoas p join genesis_private.cadastro_pessoal d using(pessoa_id) where lower(btrim(p.nome))=lower(btrim(nome_pessoa)) and d.nascimento=nascimento_pessoa) then raise exception 'Possível duplicidade: mesmo nome e nascimento. Consulte o cadastro existente.' using errcode='23505';end if;
 insert into public.pessoas(nome) values(btrim(nome_pessoa)) returning pessoa_id into id;
 insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(id,campus_alvo,clock_timestamp());
 insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia) values(id,case when menor then 'genesiano' else 'frequentador' end,genesis_private.ator(),campus_alvo,1);
 insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,email_contato,whatsapp,endereco,profissao,estado_civil,responsavel_pessoa_id,registrado_por) values(id,nascimento_pessoa,nullif(btrim(email_pessoa),''),nullif(btrim(whatsapp_pessoa),''),nullif(btrim(endereco_pessoa),''),nullif(btrim(profissao_pessoa),''),estado_pessoa,responsavel,genesis_private.ator());
 perform genesis_private.auditar('cadastrar_completo',op,dados,'pessoa',id,campus_alvo,null);return id;
end $$;

create function public.detalhar_cadastro_pessoal(alvo uuid,campus_alvo uuid)
returns jsonb language sql stable security definer set search_path=''
as $$
select jsonb_build_object('nascimento',d.nascimento,'email_contato',d.email_contato,'whatsapp',d.whatsapp,'endereco',d.endereco,'profissao',d.profissao,'estado_civil',d.estado_civil,'responsavel_pessoa_id',d.responsavel_pessoa_id)
from genesis_private.cadastro_pessoal d where d.pessoa_id=alvo and campus_alvo is not null and genesis_private.permite('gestao',campus_alvo) and exists(select 1 from genesis_private.vinculos_pessoa_campus v where v.pessoa_id=alvo and v.campus_id=campus_alvo and v.fim_em is null and v.inicio_em<=statement_timestamp());
$$;
revoke all on function public.meu_contexto(),public.cadastrar_pessoa_completo(uuid,uuid,text,date,text,text,text,text,text,uuid,boolean),public.detalhar_cadastro_pessoal(uuid,uuid) from public,anon,authenticated;
grant execute on function public.meu_contexto(),public.cadastrar_pessoa_completo(uuid,uuid,text,date,text,text,text,text,text,uuid,boolean),public.detalhar_cadastro_pessoal(uuid,uuid) to authenticated;