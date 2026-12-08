-- Reversão de DIR-CAMPUS-DADOS-JURIDICOS-20261208 (migração 20261208190605), somente no Homologa, em transação.
-- Restaura cadastro_base e cadastro_dados_salvar da A15-C01, remove histórico, funções e colunas novas (os dados jurídicos digitados se perdem;
-- exporte antes, se necessário). Endereço preservado.
begin;
create or replace function public.cadastro_base(campus uuid) returns jsonb
language plpgsql stable security definer set search_path to '' as $$
declare admin boolean:=genesis_private.pessoas_admin(campus); redes boolean:=genesis_private.base_pode_redes(campus);
  fin boolean:=genesis_private.base_pode_financeiro(campus);
begin
  if genesis_private.connect_pessoa() is null or not (redes or fin) then raise exception 'Cadastro Base indisponível' using errcode='42501'; end if;
  return jsonb_build_object('permissoes',jsonb_build_object('admin',admin,'redes',redes,'financeiro',fin),
    'pendencias',genesis_private.cadastro_pendencias(campus),
    'dados',(select to_jsonb(d)-'atualizado_por'-'campus_id' from genesis_private.campus_dados d where d.campus_id=campus),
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

create or replace function public.cadastro_dados_salvar(op uuid, campus uuid, versao integer, dados jsonb) returns integer
language plpgsql security definer set search_path to '' as $$
declare cmd jsonb:=jsonb_build_array(campus,versao,dados); atual integer;
begin
  if not genesis_private.pessoas_admin(campus) then raise exception 'Cadastro Base indisponível' using errcode='42501'; end if;
  if genesis_private.iniciar('cadastro_dados_salvar',op,cmd) is not null then return versao+1; end if;
  select d.versao into atual from genesis_private.campus_dados d where d.campus_id=campus for update;
  if atual is distinct from versao then raise exception 'Dados alterados por outra pessoa. Atualize a tela.' using errcode='40001'; end if;
  insert into genesis_private.campus_dados(campus_id,endereco,bairro,cidade,cep,atualizado_por)
    values(campus,nullif(btrim(dados->>'endereco'),''),nullif(btrim(dados->>'bairro'),''),nullif(btrim(dados->>'cidade'),''),nullif(btrim(dados->>'cep'),''),genesis_private.ator())
  on conflict (campus_id) do update set endereco=excluded.endereco,bairro=excluded.bairro,cidade=excluded.cidade,cep=excluded.cep,
    versao=genesis_private.campus_dados.versao+1,atualizado_em=statement_timestamp(),atualizado_por=excluded.atualizado_por
  returning genesis_private.campus_dados.versao into atual;
  perform genesis_private.auditar('cadastro_dados_salvar',op,cmd,'campus_dados',campus,campus,null);
  return atual;
end $$;

drop table genesis_private.campus_dados_historico;
drop function genesis_private.campus_dados_institucionais(uuid);
drop function genesis_private.cnpj_valido(text);
alter table genesis_private.campus_dados drop constraint campus_dados_identificador_coerente;
alter table genesis_private.campus_dados drop column razao_social, drop column identificador_tipo, drop column identificador_rotulo,
  drop column identificador, drop column email_institucional, drop column privacidade_canal;
delete from supabase_migrations.schema_migrations where version = '20261208190605';
commit;
