-- DIR-CAMPUS-DADOS-JURIDICOS-20261208 · dados institucionais da igreja no cadastro único do Campus (Cadastro Base A15-C01).
-- Reutiliza genesis_private.campus_dados (endereço) e o mesmo RPC cadastro_dados_salvar; nome e país continuam em public.campus.
-- Novos campos: razão social; identificador jurídico (CNPJ obrigatório como tipo no Brasil e com dígitos válidos; no exterior,
-- identificador equivalente com rótulo do país, sem impor CNPJ); e-mail institucional facultativo; canal oficial de atendimento
-- à privacidade fixado na Secretaria da igreja (decisão expressa). Nada é preenchido automaticamente.
-- Edição: pessoas_admin(campus) (Master/Gestor competente no escopo, 2FA conforme regra vigente), como o endereço.
-- Histórico antes/depois com autoria e data em campus_dados_historico; auditoria por hash como os demais comandos.
-- Fonte única para documentos futuros: genesis_private.campus_dados_institucionais(campus), sem exposição a clientes.
-- Reversão: supabase/homologacao/reverter-campus-dados-juridicos.sql.

alter table genesis_private.campus_dados
  add column if not exists razao_social text check (razao_social is null or char_length(razao_social) between 2 and 200),
  add column if not exists identificador_tipo text check (identificador_tipo is null or identificador_tipo in ('cnpj','outro')),
  add column if not exists identificador_rotulo text check (identificador_rotulo is null or char_length(identificador_rotulo) between 2 and 40),
  add column if not exists identificador text check (identificador is null or char_length(identificador) between 3 and 40),
  add column if not exists email_institucional text check (email_institucional is null or (char_length(email_institucional)<=254
    and email_institucional ~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$')),
  add column if not exists privacidade_canal text not null default 'secretaria' check (privacidade_canal='secretaria');
alter table genesis_private.campus_dados
  add constraint campus_dados_identificador_coerente check (
    (identificador is null and identificador_tipo is null and identificador_rotulo is null)
    or (identificador_tipo='cnpj' and identificador ~ '^[0-9]{14}$' and identificador_rotulo is null)
    or (identificador_tipo='outro' and identificador is not null and identificador_rotulo is not null));

comment on column genesis_private.campus_dados.privacidade_canal is
  'Canal oficial de atendimento à privacidade: Secretaria da igreja (DIR-CAMPUS-DADOS-JURIDICOS-20261208).';

create table genesis_private.campus_dados_historico(
  historico_id uuid primary key default gen_random_uuid(),
  campus_id uuid not null references public.campus(campus_id),
  versao integer not null,
  antes jsonb,
  depois jsonb not null,
  autor uuid not null references genesis_private.usuarios(usuario_id),
  registrado_em timestamptz not null default statement_timestamp()
);
create index campus_dados_historico_campus on genesis_private.campus_dados_historico(campus_id,registrado_em desc);
alter table genesis_private.campus_dados_historico enable row level security;
revoke all on genesis_private.campus_dados_historico from public,anon,authenticated,service_role;

-- CNPJ: 14 dígitos, não repetidos, dígitos verificadores válidos.
create function genesis_private.cnpj_valido(valor text) returns boolean
language plpgsql immutable set search_path to '' as $$
declare d text:=regexp_replace(coalesce(valor,''),'[^0-9]','','g'); s int; r int; i int;
  p1 int[]:=array[5,4,3,2,9,8,7,6,5,4,3,2]; p2 int[]:=array[6,5,4,3,2,9,8,7,6,5,4,3,2];
begin
  if char_length(d)<>14 or d ~ '^(.)\1{13}$' then return false; end if;
  s:=0; for i in 1..12 loop s:=s+substr(d,i,1)::int*p1[i]; end loop;
  r:=s%11; if (case when r<2 then 0 else 11-r end)<>substr(d,13,1)::int then return false; end if;
  s:=0; for i in 1..13 loop s:=s+substr(d,i,1)::int*p2[i]; end loop;
  r:=s%11; return (case when r<2 then 0 else 11-r end)=substr(d,14,1)::int;
end $$;

-- Fonte única (sem exposição): dados institucionais do campus para documentos futuros (Termo de Uso e Privacidade).
create function genesis_private.campus_dados_institucionais(campus uuid) returns jsonb
language sql stable security definer set search_path to '' as $$
  select jsonb_build_object('campus_id',c.campus_id,'nome',c.nome,'pais',c.pais,'razao_social',d.razao_social,
    'identificador_tipo',d.identificador_tipo,'identificador_rotulo',case when d.identificador_tipo='cnpj' then 'CNPJ' else d.identificador_rotulo end,
    'identificador',d.identificador,'endereco',d.endereco,'bairro',d.bairro,'cidade',d.cidade,'cep',d.cep,
    'email_institucional',d.email_institucional,'privacidade_canal',coalesce(d.privacidade_canal,'secretaria'))
  from public.campus c left join genesis_private.campus_dados d using(campus_id) where c.campus_id=campus
$$;
revoke all on function genesis_private.cnpj_valido(text), genesis_private.campus_dados_institucionais(uuid) from public,anon,authenticated;

-- Salvar: chaves ausentes em `dados` preservam o valor atual (cliente anterior só envia o endereço).
create or replace function public.cadastro_dados_salvar(op uuid, campus uuid, versao integer, dados jsonb) returns integer
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,versao,dados); atual integer; antes jsonb; pais text;
  v_razao text; v_tipo text; v_rotulo text; v_ident text; v_email text; tem_ident boolean;
  cur genesis_private.campus_dados%rowtype;
begin
  if not genesis_private.pessoas_admin(campus) then raise exception 'Cadastro Base indisponível' using errcode='42501'; end if;
  if genesis_private.iniciar('cadastro_dados_salvar',op,cmd) is not null then return versao+1; end if;
  select c.pais into strict pais from public.campus c where c.campus_id=campus;
  select * into cur from genesis_private.campus_dados d where d.campus_id=campus for update;
  atual:=cur.versao;
  if atual is distinct from versao then raise exception 'Dados alterados por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
  antes:=case when cur.campus_id is null then null else to_jsonb(cur)-'atualizado_por'-'atualizado_em'-'versao'-'campus_id' end;

  v_razao:=case when dados ? 'razao_social' then nullif(btrim(dados->>'razao_social'),'') else cur.razao_social end;
  v_email:=case when dados ? 'email_institucional' then nullif(lower(btrim(dados->>'email_institucional')),'') else cur.email_institucional end;
  tem_ident:=dados ? 'identificador';
  if tem_ident then
    v_ident:=nullif(btrim(dados->>'identificador'),'');
    if v_ident is null then
      v_tipo:=null; v_rotulo:=null;
    elsif pais='BR' then
      if not genesis_private.cnpj_valido(v_ident) then raise exception 'CNPJ inválido. Confira os 14 dígitos.' using errcode='22023'; end if;
      v_tipo:='cnpj'; v_rotulo:=null; v_ident:=regexp_replace(v_ident,'[^0-9]','','g');
    else
      v_rotulo:=nullif(btrim(dados->>'identificador_rotulo'),'');
      if v_rotulo is null then raise exception 'Informe o nome do identificador jurídico do país.' using errcode='22023'; end if;
      if upper(v_rotulo)='CNPJ' then raise exception 'CNPJ se aplica somente a igrejas no Brasil.' using errcode='22023'; end if;
      v_tipo:='outro';
    end if;
  else
    v_ident:=cur.identificador; v_tipo:=cur.identificador_tipo; v_rotulo:=cur.identificador_rotulo;
  end if;
  if v_email is not null and (char_length(v_email)>254 or v_email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$') then
    raise exception 'E-mail institucional inválido.' using errcode='22023';
  end if;

  insert into genesis_private.campus_dados(campus_id,endereco,bairro,cidade,cep,razao_social,identificador_tipo,identificador_rotulo,identificador,
      email_institucional,atualizado_por)
    values(campus,nullif(btrim(dados->>'endereco'),''),nullif(btrim(dados->>'bairro'),''),nullif(btrim(dados->>'cidade'),''),nullif(btrim(dados->>'cep'),''),
      v_razao,v_tipo,v_rotulo,v_ident,v_email,genesis_private.ator())
  on conflict (campus_id) do update set endereco=excluded.endereco,bairro=excluded.bairro,cidade=excluded.cidade,cep=excluded.cep,
    razao_social=excluded.razao_social,identificador_tipo=excluded.identificador_tipo,identificador_rotulo=excluded.identificador_rotulo,
    identificador=excluded.identificador,email_institucional=excluded.email_institucional,
    versao=genesis_private.campus_dados.versao+1,atualizado_em=statement_timestamp(),atualizado_por=excluded.atualizado_por
  returning genesis_private.campus_dados.versao into atual;

  insert into genesis_private.campus_dados_historico(campus_id,versao,antes,depois,autor)
    select campus,atual,antes,to_jsonb(d)-'atualizado_por'-'atualizado_em'-'versao'-'campus_id',genesis_private.ator()
      from genesis_private.campus_dados d where d.campus_id=campus;
  perform genesis_private.auditar('cadastro_dados_salvar',op,cmd,'campus_dados',campus,campus,null);
  return atual;
end $$;

-- Leitura: acrescenta nome/país do cadastro único e o histórico (somente para quem edita os dados), preservando o restante.
create or replace function public.cadastro_base(campus uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare admin boolean:=genesis_private.pessoas_admin(campus); redes boolean:=genesis_private.base_pode_redes(campus);
  fin boolean:=genesis_private.base_pode_financeiro(campus);
begin
  if genesis_private.connect_pessoa() is null or not (redes or fin) then raise exception 'Cadastro Base indisponível' using errcode='42501'; end if;
  return jsonb_build_object('permissoes',jsonb_build_object('admin',admin,'redes',redes,'financeiro',fin),
    'pendencias',genesis_private.cadastro_pendencias(campus),
    'campus',(select jsonb_build_object('nome',c.nome,'pais',c.pais) from public.campus c where c.campus_id=campus),
    'dados',(select to_jsonb(d)-'atualizado_por'-'campus_id' from genesis_private.campus_dados d where d.campus_id=campus),
    'dados_historico',case when admin then coalesce((select jsonb_agg(jsonb_build_object('versao',h.versao,'antes',h.antes,'depois',h.depois,
        'autor',coalesce(p.nome,'—'),'em',h.registrado_em) order by h.registrado_em desc)
      from (select * from genesis_private.campus_dados_historico x where x.campus_id=campus order by x.registrado_em desc limit 20) h
      left join genesis_private.usuarios u on u.usuario_id=h.autor left join public.pessoas p on p.pessoa_id=u.pessoa_id),'[]'::jsonb) else null end,
    'responsaveis',coalesce((select jsonb_agg(jsonb_build_object('pessoa',r.pessoa_id,'nome',p.nome,'funcao',r.funcao) order by r.funcao,p.nome)
      from genesis_private.campus_responsaveis r join public.pessoas p using(pessoa_id) where r.campus_id=campus and r.fim_em is null),'[]'::jsonb),
    'cultos',(select count(*) from genesis_private.tipos_culto t where t.campus_id=campus and t.ativo and t.dia_semana is not null and t.horario is not null),
    'espacos',(select count(*) from genesis_private.igrejas_espacos e where e.campus_id=campus and e.ativo),
    'redes',coalesce((select jsonb_agg(jsonb_build_object('id',r.rede_id,'plataforma',r.plataforma,'rotulo',r.rotulo,'url',r.url,'ativo',r.ativo,'versao',r.versao) order by r.ativo desc,r.plataforma)
      from genesis_private.campus_redes r where r.campus_id=campus),'[]'::jsonb),
    'canais',coalesce((select jsonb_agg(jsonb_build_object('id',c.canal_id,'nome',c.nome,'finalidade',c.finalidade,'telefone',c.telefone,'ativo',c.ativo,'versao',c.versao) order by c.ativo desc,c.nome)
      from genesis_private.campus_canais c where c.campus_id=campus),'[]'::jsonb),
    'contribuicoes',case when fin then coalesce((select jsonb_agg(to_jsonb(c)-'campus_id'-'atualizado_por' order by c.ativo desc,c.finalidade)
      from genesis_private.campus_contribuicoes c where c.campus_id=campus),'[]'::jsonb) else null end);
end $$;
