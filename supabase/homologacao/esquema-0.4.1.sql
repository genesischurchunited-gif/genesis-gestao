create schema if not exists genesis_private;

revoke all on schema genesis_private from public, anon, authenticated, service_role;

create extension if not exists pgcrypto with schema extensions;

set local check_function_bodies = off;

create table "genesis_private"."aceites_lgpd" (
  "aceite_id" uuid default gen_random_uuid() not null,
  "pessoa_id" uuid not null,
  "termo_id" uuid not null,
  "aceito_por_pessoa_id" uuid not null,
  "qualidade_aceitante" text not null,
  "forma" text not null,
  "aceito_em" timestamp with time zone not null,
  "registrado_em" timestamp with time zone default now() not null,
  "registrado_por_usuario_id" uuid not null,
  "revogado_em" timestamp with time zone,
  "revogado_por_pessoa_id" uuid
);

alter table "genesis_private"."aceites_lgpd" enable row level security;

revoke all on table "genesis_private"."aceites_lgpd" from public, anon, authenticated, service_role;

create table "genesis_private"."atribuicoes_acesso" (
  "atribuicao_id" uuid default gen_random_uuid() not null,
  "usuario_id" uuid not null,
  "campus_id" uuid,
  "escopo" text not null,
  "papel" text not null,
  "inicio_em" timestamp with time zone default now() not null,
  "revogado_em" timestamp with time zone,
  "concedido_por_usuario_id" uuid not null,
  "revogado_por_usuario_id" uuid
);

alter table "genesis_private"."atribuicoes_acesso" enable row level security;

revoke all on table "genesis_private"."atribuicoes_acesso" from public, anon, authenticated, service_role;

create table "genesis_private"."autocadastros" (
  "solicitacao_id" uuid default gen_random_uuid() not null,
  "autor_auth_id" uuid,
  "campus_id" uuid not null,
  "operacao_id" uuid not null,
  "dados" jsonb,
  "termo_sistema" uuid not null,
  "termo_genesiano" uuid,
  "responsavel_id" uuid,
  "enviado_em" timestamp with time zone default statement_timestamp() not null,
  "estado" text default 'pendente'::text not null,
  "pessoa_id" uuid,
  "revisado_em" timestamp with time zone
);

alter table "genesis_private"."autocadastros" enable row level security;

revoke all on table "genesis_private"."autocadastros" from public, anon, authenticated, service_role;

create table "genesis_private"."batismos" (
  "batismo_id" uuid default gen_random_uuid() not null,
  "pessoa_id" uuid not null,
  "data_batismo" date not null,
  "igreja" text not null,
  "forma" text not null,
  "reconhecido_por_usuario_id" uuid not null,
  "reconhecido_em" timestamp with time zone default now() not null,
  "campus_contexto_id" uuid
);

alter table "genesis_private"."batismos" enable row level security;

revoke all on table "genesis_private"."batismos" from public, anon, authenticated, service_role;

create table "genesis_private"."cadastro_pessoal" (
  "pessoa_id" uuid not null,
  "nascimento" date not null,
  "email_contato" text,
  "whatsapp" text,
  "endereco" text,
  "profissao" text,
  "estado_civil" text,
  "responsavel_pessoa_id" uuid,
  "registrado_por" uuid not null,
  "atualizado_em" timestamp with time zone default now() not null,
  "apelido" text,
  "sexo" text,
  "naturalidade" text,
  "escolaridade" text,
  "pais_residencia" text,
  "cep" text,
  "logradouro" text,
  "numero" text,
  "complemento" text,
  "bairro" text,
  "cidade" text,
  "estado" text,
  "telefone_alternativo" text,
  "instagram" text,
  "dados_complementares" jsonb default '{}'::jsonb not null
);

alter table "genesis_private"."cadastro_pessoal" enable row level security;

revoke all on table "genesis_private"."cadastro_pessoal" from public, anon, authenticated, service_role;

create table "genesis_private"."cultos_realizados" (
  "culto_id" uuid default gen_random_uuid() not null,
  "campus_id" uuid not null,
  "tipo_id" uuid not null,
  "data_culto" date not null,
  "horario" time without time zone not null,
  "total_pessoas" integer not null,
  "visitantes" integer not null,
  "criancas" jsonb not null,
  "total_criancas" integer not null,
  "registrado_por" uuid not null,
  "registrado_em" timestamp with time zone default now() not null,
  "versao" integer default 1 not null
);

alter table "genesis_private"."cultos_realizados" enable row level security;

revoke all on table "genesis_private"."cultos_realizados" from public, anon, authenticated, service_role;

create table "genesis_private"."eventos_auditoria" (
  "evento_id" uuid default gen_random_uuid() not null,
  "ator_usuario_id" uuid not null,
  "campus_id" uuid,
  "campus_destino_id" uuid,
  "entidade" text not null,
  "registro_id" uuid not null,
  "acao" text not null,
  "ocorrido_em" timestamp with time zone default now() not null,
  "resultado" text default 'sucesso'::text not null,
  "operacao_id" uuid not null,
  "hash_comando" bytea not null,
  "versao_contrato" text default '1'::text not null,
  "detalhes" jsonb
);

alter table "genesis_private"."eventos_auditoria" enable row level security;

revoke all on table "genesis_private"."eventos_auditoria" from public, anon, authenticated, service_role;

create table "genesis_private"."faixas_criancas_culto" (
  "faixa_id" uuid default gen_random_uuid() not null,
  "idade_min" smallint not null,
  "idade_max" smallint not null,
  "nome" text not null
);

alter table "genesis_private"."faixas_criancas_culto" enable row level security;

revoke all on table "genesis_private"."faixas_criancas_culto" from public, anon, authenticated, service_role;

create table "genesis_private"."gcs" (
  "gc_id" uuid default gen_random_uuid() not null,
  "campus_id" uuid not null,
  "nome" text not null,
  "bairro" text not null,
  "endereco" text,
  "latitude" numeric,
  "longitude" numeric,
  "dia_semana" smallint not null,
  "horario" time without time zone not null,
  "lider_pessoa_id" uuid,
  "ativo" boolean default true not null,
  "versao" integer default 1 not null,
  "criado_em" timestamp with time zone default now() not null
);

alter table "genesis_private"."gcs" enable row level security;

revoke all on table "genesis_private"."gcs" from public, anon, authenticated, service_role;

create table "genesis_private"."historico_situacao_eclesiastica" (
  "historico_id" uuid default gen_random_uuid() not null,
  "pessoa_id" uuid not null,
  "situacao_codigo" text not null,
  "registrada_em" timestamp with time zone default now() not null,
  "registrada_por_usuario_id" uuid not null,
  "campus_contexto_id" uuid,
  "sequencia" integer not null
);

alter table "genesis_private"."historico_situacao_eclesiastica" enable row level security;

revoke all on table "genesis_private"."historico_situacao_eclesiastica" from public, anon, authenticated, service_role;

create table "genesis_private"."perfis_funcionais" (
  "codigo" text not null,
  "nome" text not null,
  "ordem" smallint not null
);

alter table "genesis_private"."perfis_funcionais" enable row level security;

revoke all on table "genesis_private"."perfis_funcionais" from public, anon, authenticated, service_role;

create table "genesis_private"."termos_lgpd" (
  "termo_id" uuid default gen_random_uuid() not null,
  "versao" text not null,
  "idioma" text not null,
  "conteudo" text not null,
  "publicado_em" timestamp with time zone,
  "criado_em" timestamp with time zone default now() not null,
  "finalidade" text default 'sistema'::text not null
);

alter table "genesis_private"."termos_lgpd" enable row level security;

revoke all on table "genesis_private"."termos_lgpd" from public, anon, authenticated, service_role;

create table "genesis_private"."tipos_culto" (
  "tipo_id" uuid default gen_random_uuid() not null,
  "campus_id" uuid not null,
  "nome" text not null,
  "dia_semana" smallint,
  "horario" time without time zone,
  "ativo" boolean default true not null,
  "versao" integer default 1 not null
);

alter table "genesis_private"."tipos_culto" enable row level security;

revoke all on table "genesis_private"."tipos_culto" from public, anon, authenticated, service_role;

create table "genesis_private"."usuarios" (
  "usuario_id" uuid default gen_random_uuid() not null,
  "auth_user_id" uuid,
  "pessoa_id" uuid,
  "ativo" boolean default false not null,
  "idioma" text default 'pt'::text not null
);

alter table "genesis_private"."usuarios" enable row level security;

revoke all on table "genesis_private"."usuarios" from public, anon, authenticated, service_role;

create table "genesis_private"."vinculos_pessoa_campus" (
  "vinculo_id" uuid default gen_random_uuid() not null,
  "pessoa_id" uuid not null,
  "campus_id" uuid not null,
  "inicio_em" timestamp with time zone not null,
  "fim_em" timestamp with time zone,
  "encerrado_por_usuario_id" uuid,
  "motivo_encerramento" text,
  "origem_vinculo_id" uuid,
  "autorizacao_simultanea" text
);

alter table "genesis_private"."vinculos_pessoa_campus" enable row level security;

revoke all on table "genesis_private"."vinculos_pessoa_campus" from public, anon, authenticated, service_role;

create table "public"."campus" (
  "campus_id" uuid default gen_random_uuid() not null,
  "organizacao_id" uuid not null,
  "codigo" text not null,
  "nome" text not null,
  "pais" text not null,
  "fuso_iana" text not null,
  "ativo" boolean default true not null
);

alter table "public"."campus" enable row level security;

revoke all on table "public"."campus" from public, anon, authenticated, service_role;

create table "public"."componentes_institucionais" (
  "componente_id" uuid default gen_random_uuid() not null,
  "eixo_id" uuid not null,
  "codigo" text not null,
  "nome" text not null,
  "tipo" text
);

alter table "public"."componentes_institucionais" enable row level security;

revoke all on table "public"."componentes_institucionais" from public, anon, authenticated, service_role;

create table "public"."eixos" (
  "eixo_id" uuid default gen_random_uuid() not null,
  "organizacao_id" uuid not null,
  "codigo" text not null,
  "nome" text not null,
  "ordem" smallint not null
);

alter table "public"."eixos" enable row level security;

revoke all on table "public"."eixos" from public, anon, authenticated, service_role;

create table "public"."organizacoes" (
  "organizacao_id" uuid default gen_random_uuid() not null,
  "codigo" text not null,
  "nome" text not null
);

alter table "public"."organizacoes" enable row level security;

revoke all on table "public"."organizacoes" from public, anon, authenticated, service_role;

create table "public"."pessoas" (
  "pessoa_id" uuid default gen_random_uuid() not null,
  "nome" text not null,
  "created_at" timestamp with time zone default now() not null,
  "versao" integer default 1 not null
);

alter table "public"."pessoas" enable row level security;

revoke all on table "public"."pessoas" from public, anon, authenticated, service_role;

alter table "genesis_private"."aceites_lgpd" add constraint "aceites_lgpd_check" CHECK ((((qualidade_aceitante = 'propria_pessoa'::text) AND (aceito_por_pessoa_id = pessoa_id)) OR ((qualidade_aceitante = 'responsavel_legal'::text) AND (aceito_por_pessoa_id <> pessoa_id))));

alter table "genesis_private"."aceites_lgpd" add constraint "aceites_lgpd_check1" CHECK ((aceito_em <= registrado_em));

alter table "genesis_private"."aceites_lgpd" add constraint "aceites_lgpd_check2" CHECK (((revogado_em IS NULL) = (revogado_por_pessoa_id IS NULL)));

alter table "genesis_private"."aceites_lgpd" add constraint "aceites_lgpd_check3" CHECK (((revogado_em IS NULL) OR (revogado_em >= aceito_em)));

alter table "genesis_private"."aceites_lgpd" add constraint "aceites_lgpd_forma_check" CHECK ((forma = ANY (ARRAY['digital'::text, 'papel'::text])));

alter table "genesis_private"."aceites_lgpd" add constraint "aceites_lgpd_pkey" PRIMARY KEY (aceite_id);

alter table "genesis_private"."aceites_lgpd" add constraint "aceites_lgpd_qualidade_aceitante_check" CHECK ((qualidade_aceitante = ANY (ARRAY['propria_pessoa'::text, 'responsavel_legal'::text])));

alter table "genesis_private"."atribuicoes_acesso" add constraint "atribuicoes_acesso_check" CHECK ((((escopo = 'global'::text) AND (campus_id IS NULL) AND (papel = ANY (ARRAY['united_gestao'::text, 'united_acessos'::text, 'auditor'::text, 'united_leitura'::text]))) OR ((escopo = 'campus'::text) AND (campus_id IS NOT NULL) AND (papel = ANY (ARRAY['visualizador'::text, 'operador'::text, 'admin_campus'::text, 'auditor'::text])))));

alter table "genesis_private"."atribuicoes_acesso" add constraint "atribuicoes_acesso_check1" CHECK (((revogado_em IS NULL) = (revogado_por_usuario_id IS NULL)));

alter table "genesis_private"."atribuicoes_acesso" add constraint "atribuicoes_acesso_check2" CHECK (((revogado_em IS NULL) OR (revogado_em >= inicio_em)));

alter table "genesis_private"."atribuicoes_acesso" add constraint "atribuicoes_acesso_pkey" PRIMARY KEY (atribuicao_id);

alter table "genesis_private"."autocadastros" add constraint "autocadastros_autor_auth_id_operacao_id_key" UNIQUE (autor_auth_id, operacao_id);

alter table "genesis_private"."autocadastros" add constraint "autocadastros_estado_check" CHECK ((estado = ANY (ARRAY['pendente'::text, 'aprovado'::text, 'recusado'::text])));

alter table "genesis_private"."autocadastros" add constraint "autocadastros_pkey" PRIMARY KEY (solicitacao_id);

alter table "genesis_private"."batismos" add constraint "batismos_check" CHECK ((data_batismo <= ((reconhecido_em AT TIME ZONE 'UTC'::text))::date));

alter table "genesis_private"."batismos" add constraint "batismos_forma_check" CHECK ((forma = ANY (ARRAY['imersao'::text, 'aspersao'::text])));

alter table "genesis_private"."batismos" add constraint "batismos_igreja_check" CHECK ((btrim(igreja) <> ''::text));

alter table "genesis_private"."batismos" add constraint "batismos_pkey" PRIMARY KEY (batismo_id);

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_apelido_check" CHECK ((length(apelido) <= 80));

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_bairro_check" CHECK ((length(bairro) <= 120));

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_cep_check" CHECK ((length(cep) <= 20));

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_check" CHECK ((responsavel_pessoa_id IS DISTINCT FROM pessoa_id));

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_cidade_check" CHECK ((length(cidade) <= 120));

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_complemento_check" CHECK ((length(complemento) <= 120));

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_email_contato_check" CHECK ((length(email_contato) <= 254));

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_endereco_check" CHECK ((length(endereco) <= 400));

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_escolaridade_check" CHECK ((length(escolaridade) <= 80));

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_estado_check" CHECK ((length(estado) <= 120));

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_estado_civil_check" CHECK ((estado_civil = ANY (ARRAY['solteiro'::text, 'casado'::text, 'divorciado'::text, 'viuvo'::text, 'uniao_estavel'::text, 'outro'::text, 'nao_informado'::text])));

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_instagram_check" CHECK ((length(instagram) <= 120));

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_logradouro_check" CHECK ((length(logradouro) <= 160));

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_naturalidade_check" CHECK ((length(naturalidade) <= 120));

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_numero_check" CHECK ((length(numero) <= 30));

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_pais_residencia_check" CHECK ((length(pais_residencia) <= 80));

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_pkey" PRIMARY KEY (pessoa_id);

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_profissao_check" CHECK ((length(profissao) <= 120));

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_sexo_check" CHECK ((sexo = ANY (ARRAY['masculino'::text, 'feminino'::text, 'nao_informado'::text])));

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_telefone_alternativo_check" CHECK ((length(telefone_alternativo) <= 40));

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_whatsapp_check" CHECK ((length(whatsapp) <= 40));

alter table "genesis_private"."cultos_realizados" add constraint "cultos_realizados_campus_id_tipo_id_data_culto_horario_key" UNIQUE (campus_id, tipo_id, data_culto, horario);

alter table "genesis_private"."cultos_realizados" add constraint "cultos_realizados_check" CHECK (((visitantes >= 0) AND (visitantes <= total_pessoas)));

alter table "genesis_private"."cultos_realizados" add constraint "cultos_realizados_check1" CHECK (((total_criancas >= 0) AND (total_criancas <= total_pessoas)));

alter table "genesis_private"."cultos_realizados" add constraint "cultos_realizados_criancas_check" CHECK ((jsonb_typeof(criancas) = 'object'::text));

alter table "genesis_private"."cultos_realizados" add constraint "cultos_realizados_pkey" PRIMARY KEY (culto_id);

alter table "genesis_private"."cultos_realizados" add constraint "cultos_realizados_total_pessoas_check" CHECK ((total_pessoas >= 0));

alter table "genesis_private"."cultos_realizados" add constraint "cultos_realizados_versao_check" CHECK ((versao > 0));

alter table "genesis_private"."eventos_auditoria" add constraint "eventos_auditoria_ator_usuario_id_acao_operacao_id_key" UNIQUE (ator_usuario_id, acao, operacao_id);

alter table "genesis_private"."eventos_auditoria" add constraint "eventos_auditoria_hash_comando_check" CHECK ((octet_length(hash_comando) = 32));

alter table "genesis_private"."eventos_auditoria" add constraint "eventos_auditoria_pkey" PRIMARY KEY (evento_id);

alter table "genesis_private"."eventos_auditoria" add constraint "eventos_auditoria_resultado_check" CHECK ((resultado = 'sucesso'::text));

alter table "genesis_private"."faixas_criancas_culto" add constraint "faixas_criancas_culto_check" CHECK ((((idade_max >= 0) AND (idade_max <= 17)) AND (idade_max >= idade_min)));

alter table "genesis_private"."faixas_criancas_culto" add constraint "faixas_criancas_culto_idade_min_check" CHECK (((idade_min >= 0) AND (idade_min <= 17)));

alter table "genesis_private"."faixas_criancas_culto" add constraint "faixas_criancas_culto_idade_min_idade_max_key" UNIQUE (idade_min, idade_max);

alter table "genesis_private"."faixas_criancas_culto" add constraint "faixas_criancas_culto_int4range_excl" EXCLUDE USING gist (int4range((idade_min)::integer, (idade_max)::integer, '[]'::text) WITH &&);

alter table "genesis_private"."faixas_criancas_culto" add constraint "faixas_criancas_culto_nome_check" CHECK (((length(btrim(nome)) >= 1) AND (length(btrim(nome)) <= 80)));

alter table "genesis_private"."faixas_criancas_culto" add constraint "faixas_criancas_culto_pkey" PRIMARY KEY (faixa_id);

alter table "genesis_private"."gcs" add constraint "gcs_bairro_check" CHECK (((length(btrim(bairro)) >= 1) AND (length(btrim(bairro)) <= 160)));

alter table "genesis_private"."gcs" add constraint "gcs_campus_id_nome_key" UNIQUE (campus_id, nome);

alter table "genesis_private"."gcs" add constraint "gcs_check" CHECK (((latitude IS NULL) = (longitude IS NULL)));

alter table "genesis_private"."gcs" add constraint "gcs_dia_semana_check" CHECK (((dia_semana >= 0) AND (dia_semana <= 6)));

alter table "genesis_private"."gcs" add constraint "gcs_endereco_check" CHECK ((length(endereco) <= 400));

alter table "genesis_private"."gcs" add constraint "gcs_latitude_check" CHECK (((latitude >= ('-90'::integer)::numeric) AND (latitude <= (90)::numeric)));

alter table "genesis_private"."gcs" add constraint "gcs_longitude_check" CHECK (((longitude >= ('-180'::integer)::numeric) AND (longitude <= (180)::numeric)));

alter table "genesis_private"."gcs" add constraint "gcs_nome_check" CHECK (((length(btrim(nome)) >= 1) AND (length(btrim(nome)) <= 120)));

alter table "genesis_private"."gcs" add constraint "gcs_pkey" PRIMARY KEY (gc_id);

alter table "genesis_private"."gcs" add constraint "gcs_versao_check" CHECK ((versao > 0));

alter table "genesis_private"."historico_situacao_eclesiastica" add constraint "historico_situacao_eclesiastica_pessoa_id_sequencia_key" UNIQUE (pessoa_id, sequencia);

alter table "genesis_private"."historico_situacao_eclesiastica" add constraint "historico_situacao_eclesiastica_pkey" PRIMARY KEY (historico_id);

alter table "genesis_private"."historico_situacao_eclesiastica" add constraint "historico_situacao_eclesiastica_sequencia_check" CHECK ((sequencia > 0));

alter table "genesis_private"."historico_situacao_eclesiastica" add constraint "historico_situacao_eclesiastica_situacao_codigo_check" CHECK ((situacao_codigo = ANY (ARRAY['frequentador'::text, 'genesiano'::text, 'genesiano_membro'::text, 'desligado'::text])));

alter table "genesis_private"."perfis_funcionais" add constraint "perfis_funcionais_codigo_check" CHECK ((codigo ~ '^[a-z][a-z_]*$'::text));

alter table "genesis_private"."perfis_funcionais" add constraint "perfis_funcionais_nome_check" CHECK ((btrim(nome) <> ''::text));

alter table "genesis_private"."perfis_funcionais" add constraint "perfis_funcionais_nome_key" UNIQUE (nome);

alter table "genesis_private"."perfis_funcionais" add constraint "perfis_funcionais_ordem_check" CHECK (((ordem >= 1) AND (ordem <= 10)));

alter table "genesis_private"."perfis_funcionais" add constraint "perfis_funcionais_ordem_key" UNIQUE (ordem);

alter table "genesis_private"."perfis_funcionais" add constraint "perfis_funcionais_pkey" PRIMARY KEY (codigo);

alter table "genesis_private"."termos_lgpd" add constraint "termos_lgpd_check" CHECK (((publicado_em IS NULL) OR (publicado_em >= criado_em)));

alter table "genesis_private"."termos_lgpd" add constraint "termos_lgpd_conteudo_check" CHECK ((btrim(conteudo) <> ''::text));

alter table "genesis_private"."termos_lgpd" add constraint "termos_lgpd_finalidade_check" CHECK ((finalidade = ANY (ARRAY['sistema'::text, 'genesiano'::text])));

alter table "genesis_private"."termos_lgpd" add constraint "termos_lgpd_idioma_check" CHECK ((idioma = ANY (ARRAY['pt'::text, 'es'::text, 'en'::text])));

alter table "genesis_private"."termos_lgpd" add constraint "termos_lgpd_pkey" PRIMARY KEY (termo_id);

alter table "genesis_private"."termos_lgpd" add constraint "termos_lgpd_versao_check" CHECK ((btrim(versao) <> ''::text));

alter table "genesis_private"."termos_lgpd" add constraint "termos_lgpd_versao_idioma_key" UNIQUE (versao, idioma);

alter table "genesis_private"."tipos_culto" add constraint "tipos_culto_campus_id_nome_key" UNIQUE (campus_id, nome);

alter table "genesis_private"."tipos_culto" add constraint "tipos_culto_dia_semana_check" CHECK (((dia_semana >= 0) AND (dia_semana <= 6)));

alter table "genesis_private"."tipos_culto" add constraint "tipos_culto_nome_check" CHECK (((length(btrim(nome)) >= 1) AND (length(btrim(nome)) <= 120)));

alter table "genesis_private"."tipos_culto" add constraint "tipos_culto_pkey" PRIMARY KEY (tipo_id);

alter table "genesis_private"."tipos_culto" add constraint "tipos_culto_tipo_id_campus_id_key" UNIQUE (tipo_id, campus_id);

alter table "genesis_private"."tipos_culto" add constraint "tipos_culto_versao_check" CHECK ((versao > 0));

alter table "genesis_private"."usuarios" add constraint "usuarios_auth_user_id_key" UNIQUE (auth_user_id);

alter table "genesis_private"."usuarios" add constraint "usuarios_idioma_check" CHECK ((idioma = ANY (ARRAY['pt'::text, 'es'::text, 'en'::text])));

alter table "genesis_private"."usuarios" add constraint "usuarios_pessoa_id_key" UNIQUE (pessoa_id);

alter table "genesis_private"."usuarios" add constraint "usuarios_pkey" PRIMARY KEY (usuario_id);

alter table "genesis_private"."vinculos_pessoa_campus" add constraint "vinculos_pessoa_campus_autorizacao_simultanea_check" CHECK (((length(btrim(autorizacao_simultanea)) >= 1) AND (length(btrim(autorizacao_simultanea)) <= 160)));

alter table "genesis_private"."vinculos_pessoa_campus" add constraint "vinculos_pessoa_campus_check" CHECK ((origem_vinculo_id IS DISTINCT FROM vinculo_id));

alter table "genesis_private"."vinculos_pessoa_campus" add constraint "vinculos_pessoa_campus_check1" CHECK (((fim_em IS NULL) OR (fim_em > inicio_em)));

alter table "genesis_private"."vinculos_pessoa_campus" add constraint "vinculos_pessoa_campus_check2" CHECK (((fim_em IS NULL) = (encerrado_por_usuario_id IS NULL)));

alter table "genesis_private"."vinculos_pessoa_campus" add constraint "vinculos_pessoa_campus_check3" CHECK (((fim_em IS NULL) = (motivo_encerramento IS NULL)));

alter table "genesis_private"."vinculos_pessoa_campus" add constraint "vinculos_pessoa_campus_motivo_encerramento_check" CHECK ((motivo_encerramento = ANY (ARRAY['transferencia'::text, 'encerramento_autorizado'::text])));

alter table "genesis_private"."vinculos_pessoa_campus" add constraint "vinculos_pessoa_campus_origem_vinculo_id_key" UNIQUE (origem_vinculo_id);

alter table "genesis_private"."vinculos_pessoa_campus" add constraint "vinculos_pessoa_campus_pkey" PRIMARY KEY (vinculo_id);

alter table "genesis_private"."vinculos_pessoa_campus" add constraint "vinculos_pessoa_campus_vinculo_id_pessoa_id_key" UNIQUE (vinculo_id, pessoa_id);

alter table "public"."campus" add constraint "campus_codigo_check" CHECK ((btrim(codigo) <> ''::text));

alter table "public"."campus" add constraint "campus_nome_check" CHECK ((btrim(nome) <> ''::text));

alter table "public"."campus" add constraint "campus_organizacao_id_codigo_key" UNIQUE (organizacao_id, codigo);

alter table "public"."campus" add constraint "campus_pais_check" CHECK ((pais ~ '^[A-Z]{2}$'::text));

alter table "public"."campus" add constraint "campus_pkey" PRIMARY KEY (campus_id);

alter table "public"."componentes_institucionais" add constraint "componentes_institucionais_eixo_id_codigo_key" UNIQUE (eixo_id, codigo);

alter table "public"."componentes_institucionais" add constraint "componentes_institucionais_pkey" PRIMARY KEY (componente_id);

alter table "public"."componentes_institucionais" add constraint "componentes_institucionais_tipo_check" CHECK ((tipo = ANY (ARRAY['ministerio'::text, 'programa'::text, 'escola'::text, 'subdivisao'::text, 'atividade'::text, 'estrutura_propria'::text])));

alter table "public"."eixos" add constraint "eixos_ordem_check" CHECK ((ordem > 0));

alter table "public"."eixos" add constraint "eixos_organizacao_id_codigo_key" UNIQUE (organizacao_id, codigo);

alter table "public"."eixos" add constraint "eixos_organizacao_id_ordem_key" UNIQUE (organizacao_id, ordem);

alter table "public"."eixos" add constraint "eixos_pkey" PRIMARY KEY (eixo_id);

alter table "public"."organizacoes" add constraint "organizacoes_codigo_check" CHECK ((codigo = 'united'::text));

alter table "public"."organizacoes" add constraint "organizacoes_codigo_key" UNIQUE (codigo);

alter table "public"."organizacoes" add constraint "organizacoes_nome_check" CHECK ((btrim(nome) <> ''::text));

alter table "public"."organizacoes" add constraint "organizacoes_pkey" PRIMARY KEY (organizacao_id);

alter table "public"."pessoas" add constraint "pessoas_nome_check" CHECK (((length(btrim(nome)) >= 1) AND (length(btrim(nome)) <= 160)));

alter table "public"."pessoas" add constraint "pessoas_pkey" PRIMARY KEY (pessoa_id);

alter table "public"."pessoas" add constraint "pessoas_versao_check" CHECK ((versao > 0));

alter table "genesis_private"."aceites_lgpd" add constraint "aceites_lgpd_aceito_por_pessoa_id_fkey" FOREIGN KEY (aceito_por_pessoa_id) REFERENCES pessoas(pessoa_id);

alter table "genesis_private"."aceites_lgpd" add constraint "aceites_lgpd_pessoa_id_fkey" FOREIGN KEY (pessoa_id) REFERENCES pessoas(pessoa_id);

alter table "genesis_private"."aceites_lgpd" add constraint "aceites_lgpd_registrado_por_usuario_id_fkey" FOREIGN KEY (registrado_por_usuario_id) REFERENCES genesis_private.usuarios(usuario_id);

alter table "genesis_private"."aceites_lgpd" add constraint "aceites_lgpd_revogado_por_pessoa_id_fkey" FOREIGN KEY (revogado_por_pessoa_id) REFERENCES pessoas(pessoa_id);

alter table "genesis_private"."aceites_lgpd" add constraint "aceites_lgpd_termo_id_fkey" FOREIGN KEY (termo_id) REFERENCES genesis_private.termos_lgpd(termo_id);

alter table "genesis_private"."atribuicoes_acesso" add constraint "atribuicoes_acesso_campus_id_fkey" FOREIGN KEY (campus_id) REFERENCES campus(campus_id);

alter table "genesis_private"."atribuicoes_acesso" add constraint "atribuicoes_acesso_concedido_por_usuario_id_fkey" FOREIGN KEY (concedido_por_usuario_id) REFERENCES genesis_private.usuarios(usuario_id);

alter table "genesis_private"."atribuicoes_acesso" add constraint "atribuicoes_acesso_revogado_por_usuario_id_fkey" FOREIGN KEY (revogado_por_usuario_id) REFERENCES genesis_private.usuarios(usuario_id);

alter table "genesis_private"."atribuicoes_acesso" add constraint "atribuicoes_acesso_usuario_id_fkey" FOREIGN KEY (usuario_id) REFERENCES genesis_private.usuarios(usuario_id);

alter table "genesis_private"."autocadastros" add constraint "autocadastros_autor_auth_id_fkey" FOREIGN KEY (autor_auth_id) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table "genesis_private"."autocadastros" add constraint "autocadastros_campus_id_fkey" FOREIGN KEY (campus_id) REFERENCES campus(campus_id);

alter table "genesis_private"."autocadastros" add constraint "autocadastros_pessoa_id_fkey" FOREIGN KEY (pessoa_id) REFERENCES pessoas(pessoa_id);

alter table "genesis_private"."autocadastros" add constraint "autocadastros_responsavel_id_fkey" FOREIGN KEY (responsavel_id) REFERENCES pessoas(pessoa_id);

alter table "genesis_private"."autocadastros" add constraint "autocadastros_termo_genesiano_fkey" FOREIGN KEY (termo_genesiano) REFERENCES genesis_private.termos_lgpd(termo_id);

alter table "genesis_private"."autocadastros" add constraint "autocadastros_termo_sistema_fkey" FOREIGN KEY (termo_sistema) REFERENCES genesis_private.termos_lgpd(termo_id);

alter table "genesis_private"."batismos" add constraint "batismos_campus_contexto_id_fkey" FOREIGN KEY (campus_contexto_id) REFERENCES campus(campus_id);

alter table "genesis_private"."batismos" add constraint "batismos_pessoa_id_fkey" FOREIGN KEY (pessoa_id) REFERENCES pessoas(pessoa_id);

alter table "genesis_private"."batismos" add constraint "batismos_reconhecido_por_usuario_id_fkey" FOREIGN KEY (reconhecido_por_usuario_id) REFERENCES genesis_private.usuarios(usuario_id);

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_pessoa_id_fkey" FOREIGN KEY (pessoa_id) REFERENCES pessoas(pessoa_id);

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_registrado_por_fkey" FOREIGN KEY (registrado_por) REFERENCES genesis_private.usuarios(usuario_id);

alter table "genesis_private"."cadastro_pessoal" add constraint "cadastro_pessoal_responsavel_pessoa_id_fkey" FOREIGN KEY (responsavel_pessoa_id) REFERENCES pessoas(pessoa_id);

alter table "genesis_private"."cultos_realizados" add constraint "cultos_realizados_campus_id_fkey" FOREIGN KEY (campus_id) REFERENCES campus(campus_id);

alter table "genesis_private"."cultos_realizados" add constraint "cultos_realizados_registrado_por_fkey" FOREIGN KEY (registrado_por) REFERENCES genesis_private.usuarios(usuario_id);

alter table "genesis_private"."cultos_realizados" add constraint "cultos_realizados_tipo_id_campus_id_fkey" FOREIGN KEY (tipo_id, campus_id) REFERENCES genesis_private.tipos_culto(tipo_id, campus_id);

alter table "genesis_private"."eventos_auditoria" add constraint "eventos_auditoria_ator_usuario_id_fkey" FOREIGN KEY (ator_usuario_id) REFERENCES genesis_private.usuarios(usuario_id);

alter table "genesis_private"."eventos_auditoria" add constraint "eventos_auditoria_campus_destino_id_fkey" FOREIGN KEY (campus_destino_id) REFERENCES campus(campus_id);

alter table "genesis_private"."eventos_auditoria" add constraint "eventos_auditoria_campus_id_fkey" FOREIGN KEY (campus_id) REFERENCES campus(campus_id);

alter table "genesis_private"."gcs" add constraint "gcs_campus_id_fkey" FOREIGN KEY (campus_id) REFERENCES campus(campus_id);

alter table "genesis_private"."gcs" add constraint "gcs_lider_pessoa_id_fkey" FOREIGN KEY (lider_pessoa_id) REFERENCES pessoas(pessoa_id);

alter table "genesis_private"."historico_situacao_eclesiastica" add constraint "historico_situacao_eclesiastica_campus_contexto_id_fkey" FOREIGN KEY (campus_contexto_id) REFERENCES campus(campus_id);

alter table "genesis_private"."historico_situacao_eclesiastica" add constraint "historico_situacao_eclesiastica_pessoa_id_fkey" FOREIGN KEY (pessoa_id) REFERENCES pessoas(pessoa_id);

alter table "genesis_private"."historico_situacao_eclesiastica" add constraint "historico_situacao_eclesiastica_registrada_por_usuario_id_fkey" FOREIGN KEY (registrada_por_usuario_id) REFERENCES genesis_private.usuarios(usuario_id);

alter table "genesis_private"."tipos_culto" add constraint "tipos_culto_campus_id_fkey" FOREIGN KEY (campus_id) REFERENCES campus(campus_id);

alter table "genesis_private"."usuarios" add constraint "usuarios_auth_user_id_fkey" FOREIGN KEY (auth_user_id) REFERENCES auth.users(id) ON DELETE SET NULL;

alter table "genesis_private"."usuarios" add constraint "usuarios_pessoa_id_fkey" FOREIGN KEY (pessoa_id) REFERENCES pessoas(pessoa_id);

alter table "genesis_private"."vinculos_pessoa_campus" add constraint "vinculos_pessoa_campus_campus_id_fkey" FOREIGN KEY (campus_id) REFERENCES campus(campus_id);

alter table "genesis_private"."vinculos_pessoa_campus" add constraint "vinculos_pessoa_campus_encerrado_por_usuario_id_fkey" FOREIGN KEY (encerrado_por_usuario_id) REFERENCES genesis_private.usuarios(usuario_id);

alter table "genesis_private"."vinculos_pessoa_campus" add constraint "vinculos_pessoa_campus_origem_vinculo_id_pessoa_id_fkey" FOREIGN KEY (origem_vinculo_id, pessoa_id) REFERENCES genesis_private.vinculos_pessoa_campus(vinculo_id, pessoa_id);

alter table "genesis_private"."vinculos_pessoa_campus" add constraint "vinculos_pessoa_campus_pessoa_id_fkey" FOREIGN KEY (pessoa_id) REFERENCES pessoas(pessoa_id);

alter table "public"."campus" add constraint "campus_organizacao_id_fkey" FOREIGN KEY (organizacao_id) REFERENCES organizacoes(organizacao_id);

alter table "public"."componentes_institucionais" add constraint "componentes_institucionais_eixo_id_fkey" FOREIGN KEY (eixo_id) REFERENCES eixos(eixo_id);

alter table "public"."eixos" add constraint "eixos_organizacao_id_fkey" FOREIGN KEY (organizacao_id) REFERENCES organizacoes(organizacao_id);

CREATE INDEX batismos_pessoa_idx ON genesis_private.batismos USING btree (pessoa_id);

CREATE INDEX aceites_lgpd_aceitante_idx ON genesis_private.aceites_lgpd USING btree (aceito_por_pessoa_id);

CREATE INDEX aceites_lgpd_pessoa_idx ON genesis_private.aceites_lgpd USING btree (pessoa_id, aceito_em DESC);

CREATE INDEX vinculo_por_campus ON genesis_private.vinculos_pessoa_campus USING btree (campus_id, pessoa_id);

CREATE INDEX aceites_lgpd_termo_idx ON genesis_private.aceites_lgpd USING btree (termo_id);

CREATE INDEX aceites_lgpd_registrador_idx ON genesis_private.aceites_lgpd USING btree (registrado_por_usuario_id);

CREATE INDEX auditoria_por_campus ON genesis_private.eventos_auditoria USING btree (campus_id, ocorrido_em);

CREATE INDEX batismos_campus_idx ON genesis_private.batismos USING btree (campus_contexto_id);

CREATE INDEX batismos_reconhecedor_idx ON genesis_private.batismos USING btree (reconhecido_por_usuario_id);

CREATE INDEX autocadastros_fila ON genesis_private.autocadastros USING btree (campus_id, enviado_em) WHERE (estado = 'pendente'::text);

CREATE UNIQUE INDEX acesso_local_unico ON genesis_private.atribuicoes_acesso USING btree (usuario_id, campus_id, papel) WHERE ((revogado_em IS NULL) AND (campus_id IS NOT NULL));

CREATE INDEX aceites_lgpd_revogador_idx ON genesis_private.aceites_lgpd USING btree (revogado_por_pessoa_id);

CREATE UNIQUE INDEX vinculo_ativo_unico ON genesis_private.vinculos_pessoa_campus USING btree (pessoa_id, campus_id) WHERE (fim_em IS NULL);

CREATE UNIQUE INDEX acesso_global_unico ON genesis_private.atribuicoes_acesso USING btree (usuario_id, papel) WHERE ((revogado_em IS NULL) AND (campus_id IS NULL));

CREATE OR REPLACE FUNCTION genesis_private.aal2()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select coalesce(auth.jwt()->>'aal'='aal2',false) and exists (
    select 1 from auth.sessions where id::text=auth.jwt()->>'session_id' and user_id=auth.uid()
      and (not_after is null or not_after > statement_timestamp())
  )
$function$;

revoke all on function "genesis_private"."aal2"() from public, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION genesis_private.ator()
 RETURNS uuid
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select usuario_id from genesis_private.usuarios where auth_user_id=auth.uid() and ativo
$function$;

revoke all on function "genesis_private"."ator"() from public, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION genesis_private.auditar(acao text, op uuid, dados jsonb, entidade text, registro uuid, origem uuid, destino uuid)
 RETURNS void
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
  insert into genesis_private.eventos_auditoria
    (ator_usuario_id,acao,operacao_id,hash_comando,entidade,registro_id,campus_id,campus_destino_id)
  values (genesis_private.ator(),acao,op,sha256(convert_to(dados::text,'UTF8')),entidade,registro,origem,destino)
$function$;

revoke all on function "genesis_private"."auditar"(acao text, op uuid, dados jsonb, entidade text, registro uuid, origem uuid, destino uuid) from public, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION genesis_private.criar_pessoa_ficha(cid uuid, d jsonb, responsavel uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare pid uuid; nasc date; menor boolean;
begin
  perform pg_advisory_xact_lock(19472026,1);
  nasc:=genesis_private.validar_dados_pessoa(d);
  menor:=nasc>current_date-interval '18 years';
  if (menor and not genesis_private.responsavel_valido(responsavel,cid)) or (not menor and responsavel is not null) then
    raise exception 'Confira o responsável legal do campus' using errcode='22023';
  end if;
  if genesis_private.pessoa_candidata(d,nasc) then
    raise exception 'Possível duplicidade. Encaminhe à gestão para conferência.' using errcode='23505';
  end if;
  insert into public.pessoas(nome) values(btrim(d->>'nome')) returning pessoa_id into pid;
  insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em) values(pid,cid,statement_timestamp());
  insert into genesis_private.historico_situacao_eclesiastica
    (pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
    values(pid,case when menor then 'genesiano' else 'frequentador' end,genesis_private.ator(),cid,1);
  perform genesis_private.salvar_ficha_pessoa(pid,d,nasc,responsavel);
  return pid;
end $function$;

revoke all on function "genesis_private"."criar_pessoa_ficha"(cid uuid, d jsonb, responsavel uuid) from public, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION genesis_private.iniciar(acao text, op uuid, dados jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare ator_id uuid; anterior genesis_private.eventos_auditoria%rowtype;
begin
  perform pg_advisory_xact_lock(19472026,1);
  ator_id := genesis_private.ator();
  if ator_id is null or op is null then raise exception 'Operação indisponível' using errcode='42501'; end if;
  select * into anterior from genesis_private.eventos_auditoria
    where ator_usuario_id=ator_id and operacao_id=op and eventos_auditoria.acao=iniciar.acao;
  if found then
    if anterior.hash_comando<>sha256(convert_to(dados::text,'UTF8')) then
      raise exception 'Operação reutilizada com parâmetros diferentes' using errcode='22023';
    end if;
    return anterior.registro_id;
  end if;
  return null;
end $function$;

revoke all on function "genesis_private"."iniciar"(acao text, op uuid, dados jsonb) from public, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION genesis_private.ler_pessoa(alvo uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select genesis_private.permite('ler',null) or exists (
    select 1 from genesis_private.vinculos_pessoa_campus v
    where v.pessoa_id=alvo and v.fim_em is null and v.inicio_em<=statement_timestamp()
      and genesis_private.permite('ler',v.campus_id)
  )
$function$;

revoke all on function "genesis_private"."ler_pessoa"(alvo uuid) from public, anon, authenticated, service_role;

grant execute on function "genesis_private"."ler_pessoa"(alvo uuid) to authenticated;

CREATE OR REPLACE FUNCTION genesis_private.permite(acao text, alvo uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
select exists (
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

revoke all on function "genesis_private"."permite"(acao text, alvo uuid) from public, anon, authenticated, service_role;

grant execute on function "genesis_private"."permite"(acao text, alvo uuid) to authenticated;

CREATE OR REPLACE FUNCTION genesis_private.pessoa_candidata(d jsonb, nascimento date, exceto uuid DEFAULT NULL::uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select exists (select 1 from public.pessoas p join genesis_private.cadastro_pessoal c using(pessoa_id)
    where p.pessoa_id is distinct from exceto and (
      (lower(regexp_replace(btrim(p.nome),'[[:space:]]+',' ','g'))=lower(regexp_replace(btrim(d->>'nome'),'[[:space:]]+',' ','g'))
       and c.nascimento=$2)
      or (length(regexp_replace(coalesce(d->>'documento',''),'[^[:alnum:]]','','g'))>=4
        and lower(c.dados_complementares->>'tipo_documento')=lower(d->>'tipo_documento')
        and lower(regexp_replace(c.dados_complementares->>'documento','[^[:alnum:]]','','g'))=
            lower(regexp_replace(d->>'documento','[^[:alnum:]]','','g')))
    ))
$function$;

revoke all on function "genesis_private"."pessoa_candidata"(d jsonb, nascimento date, exceto uuid) from public, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION genesis_private.pessoas_admin(cid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select cid is not null and (genesis_private.permite('gestao',cid) or (
    genesis_private.permite('escrever',cid)
    and coalesce(auth.jwt()->>'aal' in ('aal1','aal2'),false)
    and exists (select 1 from auth.sessions s where s.user_id=auth.uid()
      and s.id::text=auth.jwt()->>'session_id' and (s.not_after is null or s.not_after>statement_timestamp()))
    and exists (select 1 from genesis_private.atribuicoes_acesso a where a.usuario_id=genesis_private.ator()
      and a.campus_id=cid and a.escopo='campus' and a.papel='admin_campus'
      and a.inicio_em<=statement_timestamp() and a.revogado_em is null)
  ))
$function$;

revoke all on function "genesis_private"."pessoas_admin"(cid uuid) from public, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION genesis_private.responsavel_valido(pid uuid, cid uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select exists(select 1 from genesis_private.cadastro_pessoal d
    join genesis_private.vinculos_pessoa_campus v using(pessoa_id)
    where d.pessoa_id=pid and d.nascimento<=current_date-interval '18 years'
      and v.campus_id=cid and v.fim_em is null and v.inicio_em<=statement_timestamp())
$function$;

revoke all on function "genesis_private"."responsavel_valido"(pid uuid, cid uuid) from public, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION genesis_private.salvar_ficha_pessoa(pid uuid, d jsonb, nascimento date, responsavel uuid)
 RETURNS void
 LANGUAGE sql
 SET search_path TO ''
AS $function$
  insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,responsavel_pessoa_id,registrado_por,
    apelido,sexo,naturalidade,estado_civil,escolaridade,email_contato,whatsapp,instagram,
    pais_residencia,cep,logradouro,numero,complemento,bairro,cidade,estado,profissao,endereco,dados_complementares)
  values(pid,nascimento,responsavel,genesis_private.ator(),nullif(d->>'apelido',''),nullif(d->>'sexo',''),
    nullif(d->>'naturalidade',''),nullif(d->>'estado_civil',''),nullif(d->>'escolaridade',''),
    nullif(d->>'email_contato',''),nullif(d->>'whatsapp',''),nullif(d->>'instagram',''),
    nullif(d->>'pais_residencia',''),nullif(d->>'cep',''),nullif(d->>'logradouro',''),nullif(d->>'numero',''),
    nullif(d->>'complemento',''),nullif(d->>'bairro',''),nullif(d->>'cidade',''),nullif(d->>'estado',''),
    left(nullif(concat_ws(', ',(select string_agg(x,', ') from jsonb_array_elements_text(d->'profissoes') x),nullif(d->>'profissao_outra','')),''),120),
    left(nullif(concat_ws(', ',nullif(d->>'logradouro',''),nullif(d->>'numero',''),nullif(d->>'bairro',''),nullif(d->>'cidade',''),nullif(d->>'estado','')),''),400),
    d - array['nome','nascimento','apelido','sexo','naturalidade','estado_civil','escolaridade','email_contato',
      'whatsapp','instagram','pais_residencia','cep','logradouro','numero','complemento','bairro','cidade','estado'])
$function$;

revoke all on function "genesis_private"."salvar_ficha_pessoa"(pid uuid, d jsonb, nascimento date, responsavel uuid) from public, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION genesis_private.validar_dados_pessoa(d jsonb)
 RETURNS date
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
declare nascimento date; limites constant jsonb := '{
  "nome":160,"nascimento":10,"apelido":80,"sexo":20,"naturalidade":120,
  "estado_civil":20,"tipo_documento":30,"documento":40,"tipo_sanguineo":4,
  "escolaridade":80,"profissao_outra":120,"email_contato":254,"whatsapp":40,"instagram":120,
  "pais_residencia":80,"cep":20,"logradouro":160,"numero":30,"complemento":120,
  "bairro":120,"cidade":120,"estado":120,"familiar":160,"vinculo_familiar":40,
  "como_conheceu":80,"origem_detalhe":160,"batismo_declarado":30,"igreja_batismo":160,"data_batismo":10,
  "aptidoes":500,"interesses":500,"trilha":40
}'; campo text; valor jsonb;
begin
  if jsonb_typeof(d) is distinct from 'object' or octet_length(d::text)>12000 then
    raise exception 'Dados do cadastro inválidos' using errcode='22023';
  end if;
  for campo,valor in select key,value from jsonb_each(d) loop
    if campo='profissoes' then
      if jsonb_typeof(valor)<>'array' then raise exception 'Profissões inválidas' using errcode='22023'; end if;
      if jsonb_array_length(valor)>25 or exists(select 1 from jsonb_array_elements(valor) e
         where jsonb_typeof(e)<>'string' or length(e#>>'{}') not between 1 and 80) then
        raise exception 'Profissões inválidas' using errcode='22023';
      end if;
    elsif not limites ? campo or jsonb_typeof(valor)<>'string' or length(valor#>>'{}')>(limites->>campo)::int then
      raise exception 'Campo de cadastro inválido' using errcode='22023';
    end if;
  end loop;
  if length(btrim(coalesce(d->>'nome',''))) not between 2 and 160 or coalesce(d->>'nascimento','') !~ '^[0-9]{4}-[0-9]{2}-[0-9]{2}$' then
    raise exception 'Informe nome completo e nascimento' using errcode='22023';
  end if;
  nascimento:=(d->>'nascimento')::date;
  if nascimento>current_date or nascimento<current_date-interval '130 years'
    or nullif(d->>'sexo','') not in ('masculino','feminino','nao_informado')
    or nullif(d->>'estado_civil','') not in ('solteiro','casado','divorciado','viuvo','outro','nao_informado')
    or coalesce(d->>'email_contato','') !~ '^([^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+)?$'
    or (d->>'instagram' is not null and d->>'instagram' !~ '^(@?[A-Za-z0-9._]{1,30})?$') then
    raise exception 'Confira nascimento, estado civil e contatos' using errcode='22023';
  end if;
  return nascimento;
end $function$;

revoke all on function "genesis_private"."validar_dados_pessoa"(d jsonb) from public, anon, authenticated, service_role;

CREATE OR REPLACE FUNCTION public.autorizar_vinculo_simultaneo(op uuid, alvo uuid, destino uuid, referencia text, versao_esperada integer)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; dados jsonb := jsonb_build_array(alvo,destino,btrim(referencia),versao_esperada);
begin
  id := genesis_private.iniciar('vinculo_simultaneo',op,dados);
  if destino is null or not genesis_private.permite('gestao',destino) then
    raise exception 'Operação indisponível' using errcode='42501';
  end if;
  if id is not null then return id; end if;
  if referencia is null or length(btrim(referencia)) not between 1 and 160 or not exists(
    select 1 from genesis_private.vinculos_pessoa_campus where pessoa_id=alvo and campus_id<>destino and fim_em is null
  ) then raise exception 'Autorização ou vínculo de origem ausente' using errcode='22023'; end if;
  update public.pessoas set versao=versao+1 where pessoa_id=alvo and versao=versao_esperada;
  if not found then raise exception 'Versão incompatível' using errcode='40001'; end if;
  insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em,autorizacao_simultanea)
    values(alvo,destino,clock_timestamp(),btrim(referencia)) returning vinculo_id into id;
  perform genesis_private.auditar('vinculo_simultaneo',op,dados,'vinculo',id,destino,null);
  return id;
end $function$;

revoke all on function "public"."autorizar_vinculo_simultaneo"(op uuid, alvo uuid, destino uuid, referencia text, versao_esperada integer) from public, anon, authenticated, service_role;

grant execute on function "public"."autorizar_vinculo_simultaneo"(op uuid, alvo uuid, destino uuid, referencia text, versao_esperada integer) to authenticated;

CREATE OR REPLACE FUNCTION public.cadastrar_ficha_pessoa(op uuid, campus_alvo uuid, dados jsonb, responsavel uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare pid uuid; comando jsonb:=jsonb_build_array(campus_alvo,dados,responsavel);
begin
  if not genesis_private.pessoas_admin(campus_alvo) then raise exception 'Operação indisponível' using errcode='42501';end if;
  pid:=genesis_private.iniciar('cadastrar_ficha',op,comando);
  if pid is not null then return pid;end if;
  pid:=genesis_private.criar_pessoa_ficha(campus_alvo,dados,responsavel);
  perform genesis_private.auditar('cadastrar_ficha',op,comando,'pessoa',pid,campus_alvo,null);
  return pid;
end $function$;

revoke all on function "public"."cadastrar_ficha_pessoa"(op uuid, campus_alvo uuid, dados jsonb, responsavel uuid) from public, anon, authenticated, service_role;

grant execute on function "public"."cadastrar_ficha_pessoa"(op uuid, campus_alvo uuid, dados jsonb, responsavel uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.cadastrar_pessoa(op uuid, nome_pessoa text, campus_alvo uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; dados jsonb := jsonb_build_array(btrim(nome_pessoa),campus_alvo);
begin
  id := genesis_private.iniciar('cadastrar',op,dados);
  if campus_alvo is null or not genesis_private.permite('escrever',campus_alvo) then
    raise exception 'Operação indisponível' using errcode='42501';
  end if;
  if id is not null then
    if not genesis_private.ler_pessoa(id) then raise exception 'Operação indisponível' using errcode='42501'; end if;
    return id;
  end if;
  insert into public.pessoas(nome) values (btrim(nome_pessoa)) returning pessoa_id into id;
  insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em)
    values(id,campus_alvo,clock_timestamp());
  insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,campus_contexto_id,sequencia)
    values(id,'frequentador',genesis_private.ator(),campus_alvo,1);
  perform genesis_private.auditar('cadastrar',op,dados,'pessoa',id,campus_alvo,null);
  return id;
end $function$;

revoke all on function "public"."cadastrar_pessoa"(op uuid, nome_pessoa text, campus_alvo uuid) from public, anon, authenticated, service_role;

grant execute on function "public"."cadastrar_pessoa"(op uuid, nome_pessoa text, campus_alvo uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.cadastrar_pessoa_completo(op uuid, campus_alvo uuid, nome_pessoa text, nascimento_pessoa date, email_pessoa text, whatsapp_pessoa text, endereco_pessoa text, profissao_pessoa text, estado_pessoa text, responsavel uuid, confirmacao_admin boolean)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
end $function$;

revoke all on function "public"."cadastrar_pessoa_completo"(op uuid, campus_alvo uuid, nome_pessoa text, nascimento_pessoa date, email_pessoa text, whatsapp_pessoa text, endereco_pessoa text, profissao_pessoa text, estado_pessoa text, responsavel uuid, confirmacao_admin boolean) from public, anon, authenticated, service_role;

grant execute on function "public"."cadastrar_pessoa_completo"(op uuid, campus_alvo uuid, nome_pessoa text, nascimento_pessoa date, email_pessoa text, whatsapp_pessoa text, endereco_pessoa text, profissao_pessoa text, estado_pessoa text, responsavel uuid, confirmacao_admin boolean) to authenticated;

CREATE OR REPLACE FUNCTION public.conceder_acesso(op uuid, usuario_alvo uuid, campus_alvo uuid, novo_papel text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; dados jsonb := jsonb_build_array(usuario_alvo,campus_alvo,novo_papel);
begin
  id := genesis_private.iniciar('conceder',op,dados);
  -- Papéis globais usam processo administrativo nominal fora desta RPC.
  if campus_alvo is null or usuario_alvo=genesis_private.ator()
     or not genesis_private.permite('acessos',campus_alvo) then raise exception 'Operação indisponível' using errcode='42501'; end if;
  if id is not null then return id; end if;
  insert into genesis_private.atribuicoes_acesso(usuario_id,campus_id,escopo,papel,concedido_por_usuario_id)
    values(usuario_alvo,campus_alvo,'campus',novo_papel,genesis_private.ator()) returning atribuicao_id into id;
  perform genesis_private.auditar('conceder',op,dados,'atribuicao',id,campus_alvo,null);
  return id;
end $function$;

revoke all on function "public"."conceder_acesso"(op uuid, usuario_alvo uuid, campus_alvo uuid, novo_papel text) from public, anon, authenticated, service_role;

grant execute on function "public"."conceder_acesso"(op uuid, usuario_alvo uuid, campus_alvo uuid, novo_papel text) to authenticated;

CREATE OR REPLACE FUNCTION public.config_autocadastro(codigo_campus text, idioma_escolhido text)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select jsonb_build_object('nome',c.nome,'pais',c.pais,'termos',
    coalesce((select jsonb_object_agg(t.finalidade,to_jsonb(t)-'criado_em'-'publicado_em'-'idioma')
      from (select distinct on (l.finalidade) l.* from genesis_private.termos_lgpd l
        where l.publicado_em<=statement_timestamp() and l.idioma=idioma_escolhido
        order by l.finalidade,l.publicado_em desc,l.termo_id) t),'{}'::jsonb))
  from public.campus c where c.codigo=codigo_campus and c.ativo
$function$;

revoke all on function "public"."config_autocadastro"(codigo_campus text, idioma_escolhido text) from public, anon, authenticated, service_role;

grant execute on function "public"."config_autocadastro"(codigo_campus text, idioma_escolhido text) to anon, authenticated;

CREATE OR REPLACE FUNCTION public.consultar_auditoria(campus_alvo uuid DEFAULT NULL::uuid)
 RETURNS TABLE(evento_id uuid, acao text, ocorrido_em timestamp with time zone, resultado text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select e.evento_id,e.acao,e.ocorrido_em,e.resultado from genesis_private.eventos_auditoria e
  where genesis_private.permite('auditar',campus_alvo)
    and (campus_alvo is null or e.campus_id=campus_alvo or e.campus_destino_id=campus_alvo)
  order by e.ocorrido_em desc,e.evento_id limit 100
$function$;

revoke all on function "public"."consultar_auditoria"(campus_alvo uuid) from public, anon, authenticated, service_role;

grant execute on function "public"."consultar_auditoria"(campus_alvo uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.contexto_ficha_pessoas()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select jsonb_build_object('admin',coalesce((select jsonb_agg(c.campus_id)
    from public.campus c where genesis_private.pessoas_admin(c.campus_id)),'[]'::jsonb),
    'pessoa', genesis_private.ator() is not null)
$function$;

revoke all on function "public"."contexto_ficha_pessoas"() from public, anon, authenticated, service_role;

grant execute on function "public"."contexto_ficha_pessoas"() to authenticated;

CREATE OR REPLACE FUNCTION public.contexto_pessoas()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select jsonb_build_object(
    'gestao',genesis_private.permite('gestao',null),
    'tem_gestao',genesis_private.permite('ler',null) and exists (
      select 1 from genesis_private.atribuicoes_acesso a
      where a.usuario_id=genesis_private.ator() and a.escopo='global'
        and a.papel='united_gestao' and a.revogado_em is null and a.inicio_em<=statement_timestamp()
    ),
    'campus',coalesce((
      select jsonb_agg(jsonb_build_object('campus_id',c.campus_id,'nome',c.nome,
        'escrever',genesis_private.permite('escrever',c.campus_id),
        'ler',genesis_private.permite('ler',c.campus_id)) order by c.nome)
      from public.campus c where genesis_private.permite('catalogo',c.campus_id)
    ),'[]'::jsonb)
  )
$function$;

revoke all on function "public"."contexto_pessoas"() from public, anon, authenticated, service_role;

grant execute on function "public"."contexto_pessoas"() to authenticated;

CREATE OR REPLACE FUNCTION public.corrigir_cadastro_minimo(op uuid, alvo uuid, nome_pessoa text, versao_esperada integer, campus_alvo uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; dados jsonb := jsonb_build_array(alvo,btrim(nome_pessoa),versao_esperada,campus_alvo);
begin
  id := genesis_private.iniciar('corrigir',op,dados);
  if not genesis_private.permite('gestao',null) and (
    campus_alvo is null or not genesis_private.permite('escrever',campus_alvo) or not exists(
      select 1 from genesis_private.vinculos_pessoa_campus where pessoa_id=alvo and campus_id=campus_alvo and fim_em is null)
    or exists(select 1 from genesis_private.vinculos_pessoa_campus where pessoa_id=alvo and campus_id<>campus_alvo and fim_em is null)
  ) then raise exception 'Operação indisponível' using errcode='42501'; end if;
  if id is not null then return id; end if;
  update public.pessoas set nome=btrim(nome_pessoa),versao=versao+1 where pessoa_id=alvo and versao=versao_esperada;
  if not found then raise exception 'Versão incompatível' using errcode='40001'; end if;
  perform genesis_private.auditar('corrigir',op,dados,'pessoa',alvo,null,null);
  return alvo;
end $function$;

revoke all on function "public"."corrigir_cadastro_minimo"(op uuid, alvo uuid, nome_pessoa text, versao_esperada integer, campus_alvo uuid) from public, anon, authenticated, service_role;

grant execute on function "public"."corrigir_cadastro_minimo"(op uuid, alvo uuid, nome_pessoa text, versao_esperada integer, campus_alvo uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.corrigir_nascimento_pessoa(op uuid, alvo uuid, campus_alvo uuid, versao_esperada integer, nascimento_novo date, motivo text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare anterior date; d jsonb; nome_atual text;
begin
  if not genesis_private.pessoas_admin(campus_alvo) then raise exception 'Operação indisponível' using errcode='42501';end if;
  if genesis_private.iniciar('corrigir_nascimento',op,jsonb_build_array(alvo,campus_alvo,versao_esperada,nascimento_novo,motivo)) is not null then return alvo; end if;
  d:=public.ficha_pessoa(alvo,campus_alvo);
  if d is null then raise exception 'Operação indisponível' using errcode='42501';end if;
  select p.nome into nome_atual from public.pessoas p where p.pessoa_id=alvo and p.versao=versao_esperada for update;
  if not found then raise exception 'Reabra a ficha para obter a versão atual' using errcode='40001';end if;
  anterior:=(d->>'nascimento')::date;
  if nascimento_novo is null or nascimento_novo>current_date or nascimento_novo<current_date-interval '130 years'
    or coalesce(length(btrim(motivo)),0) not between 5 and 250 then
    raise exception 'Informe a nova data e o motivo da correção' using errcode='22023';
  end if;
  if (anterior>current_date-interval '18 years') is distinct from (nascimento_novo>current_date-interval '18 years') then
    raise exception 'Mudança da faixa de responsabilidade requer conferência da gestão' using errcode='22023';
  end if;
  if genesis_private.pessoa_candidata(d || jsonb_build_object('nome',nome_atual),nascimento_novo,alvo) then
    raise exception 'Possível duplicidade. Confira o cadastro.' using errcode='23505';
  end if;
  update public.pessoas set versao=versao+1 where pessoa_id=alvo;
  update genesis_private.cadastro_pessoal set nascimento=nascimento_novo,atualizado_em=clock_timestamp() where pessoa_id=alvo;
  perform genesis_private.auditar('corrigir_nascimento',op,jsonb_build_array(alvo,campus_alvo,versao_esperada,nascimento_novo,motivo),'pessoa',alvo,campus_alvo,null);
  return alvo;
end $function$;

revoke all on function "public"."corrigir_nascimento_pessoa"(op uuid, alvo uuid, campus_alvo uuid, versao_esperada integer, nascimento_novo date, motivo text) from public, anon, authenticated, service_role;

grant execute on function "public"."corrigir_nascimento_pessoa"(op uuid, alvo uuid, campus_alvo uuid, versao_esperada integer, nascimento_novo date, motivo text) to authenticated;

CREATE OR REPLACE FUNCTION public.criar_faixa_culto(op uuid, idade_de smallint, idade_ate smallint, nome_faixa text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; dados jsonb:=jsonb_build_array(idade_de,idade_ate,nome_faixa);
begin
 if not genesis_private.permite('gestao',null) then raise exception 'Operação indisponível' using errcode='42501'; end if;
 id:=genesis_private.iniciar('criar_faixa_culto',op,dados);if id is not null then return id;end if;
 if exists(select 1 from genesis_private.cultos_realizados) then raise exception 'Faixas já utilizadas; revisão exige versionamento';end if;
 insert into genesis_private.faixas_criancas_culto(idade_min,idade_max,nome) values(idade_de,idade_ate,btrim(nome_faixa)) returning faixa_id into id;
 perform genesis_private.auditar('criar_faixa_culto',op,dados,'faixa_culto',id,null,null);return id;
end $function$;

revoke all on function "public"."criar_faixa_culto"(op uuid, idade_de smallint, idade_ate smallint, nome_faixa text) from public, anon, authenticated, service_role;

grant execute on function "public"."criar_faixa_culto"(op uuid, idade_de smallint, idade_ate smallint, nome_faixa text) to authenticated;

CREATE OR REPLACE FUNCTION public.detalhar_cadastro_pessoal(alvo uuid, campus_alvo uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
select jsonb_build_object('nascimento',d.nascimento,'email_contato',d.email_contato,'whatsapp',d.whatsapp,'endereco',d.endereco,'profissao',d.profissao,'estado_civil',d.estado_civil,'responsavel_pessoa_id',d.responsavel_pessoa_id)
from genesis_private.cadastro_pessoal d where d.pessoa_id=alvo and campus_alvo is not null and genesis_private.permite('gestao',campus_alvo) and exists(select 1 from genesis_private.vinculos_pessoa_campus v where v.pessoa_id=alvo and v.campus_id=campus_alvo and v.fim_em is null and v.inicio_em<=statement_timestamp());
$function$;

revoke all on function "public"."detalhar_cadastro_pessoal"(alvo uuid, campus_alvo uuid) from public, anon, authenticated, service_role;

grant execute on function "public"."detalhar_cadastro_pessoal"(alvo uuid, campus_alvo uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.detalhar_pessoa(alvo uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select jsonb_build_object(
    'pessoa_id',p.pessoa_id,'nome',p.nome,'versao',p.versao,
    'vinculos',coalesce((
      select jsonb_agg(jsonb_build_object('campus_id',v.campus_id,'nome',c.nome,
        'inicio_em',v.inicio_em,'fim_em',v.fim_em,'motivo',v.motivo_encerramento)
        order by v.inicio_em desc,v.vinculo_id)
      from genesis_private.vinculos_pessoa_campus v join public.campus c using(campus_id)
      where v.pessoa_id=p.pessoa_id and (
        genesis_private.permite('gestao',null) or
        (v.fim_em is null and v.inicio_em<=statement_timestamp() and genesis_private.permite('ler',v.campus_id))
      )
    ),'[]'::jsonb),
    'historico',case when genesis_private.permite('gestao',null) then coalesce((
      select jsonb_agg(jsonb_build_object('situacao_codigo',h.situacao_codigo,'registrada_em',h.registrada_em,
        'campus_contexto',c.nome) order by h.sequencia desc)
      from genesis_private.historico_situacao_eclesiastica h left join public.campus c on c.campus_id=h.campus_contexto_id
      where h.pessoa_id=p.pessoa_id
    ),'[]'::jsonb) end
  )
  from public.pessoas p where p.pessoa_id=alvo and genesis_private.ler_pessoa(p.pessoa_id)
$function$;

revoke all on function "public"."detalhar_pessoa"(alvo uuid) from public, anon, authenticated, service_role;

grant execute on function "public"."detalhar_pessoa"(alvo uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.enviar_autocadastro(op uuid, codigo_campus text, dados jsonb, sistema uuid, genesiano uuid, idioma_escolhido text)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare uid uuid:=auth.uid(); cid uuid; pid uuid; nasc date; cfg jsonb; id uuid; email_confirmado text; anterior genesis_private.autocadastros%rowtype;
begin
  if uid is null or op is null or not exists(select 1 from auth.users u where u.id=uid and u.email_confirmed_at is not null) then
    raise exception 'Confirme seu e-mail para enviar' using errcode='42501';
  end if;
  perform pg_advisory_xact_lock(hashtextextended(uid::text,7301));
  select campus_id into cid from public.campus where codigo=codigo_campus and ativo;
  select * into anterior from genesis_private.autocadastros where autor_auth_id=uid and operacao_id=op;
  if found then
    if anterior.campus_id is distinct from cid or anterior.termo_sistema is distinct from sistema
      or anterior.termo_genesiano is distinct from genesiano
      or (anterior.dados is not null and anterior.dados<>dados) then
      raise exception 'Operação reutilizada com parâmetros diferentes' using errcode='22023';
    end if;
    return anterior.solicitacao_id;
  end if;
  cfg:=public.config_autocadastro(codigo_campus,idioma_escolhido);
  if cid is null or sistema is null or genesiano is not null
    or cfg#>>'{termos,sistema,termo_id}' is distinct from sistema::text then
    raise exception 'Autocadastro indisponível para este campus e idioma' using errcode='22023';
  end if;
  nasc:=genesis_private.validar_dados_pessoa(dados);
  if nasc>current_date-interval '18 years' then
    select pessoa_id into pid from genesis_private.usuarios where usuario_id=genesis_private.ator();
    if not genesis_private.responsavel_valido(pid,cid) then
      raise exception 'O responsável adulto precisa ter cadastro aprovado neste campus' using errcode='22023';
    end if;
  end if;
  select u.email into email_confirmado from auth.users u where u.id=uid;
  if nullif(btrim(dados->>'email_contato'),'') is null then
    raise exception 'Informe um e-mail de contato' using errcode='22023';
  end if;
  if nasc<=current_date-interval '18 years'
    and lower(btrim(dados->>'email_contato')) is distinct from lower(email_confirmado) then
    raise exception 'Use o e-mail confirmado da sua conta' using errcode='22023';
  end if;
  if nullif(btrim(dados->>'escolaridade'),'') is null
    or coalesce(dados->>'como_conheceu','') not in ('Convite de familiar','Convite de amigo','Grupo de Crescimento',
      'Instagram','Outras redes sociais','Evento da Gênesis','Passou em frente à igreja','Indicação de outra igreja','Outro motivo')
    or (dados->>'como_conheceu'='Outro motivo' and nullif(btrim(dados->>'origem_detalhe'),'') is null)
    or coalesce(dados->>'batismo_declarado','') not in ('Sim','Não') then
    raise exception 'Confira escolaridade, como conheceu a Gênesis e batismo' using errcode='22023';
  end if;
  if nullif(btrim(dados->>'whatsapp'),'') is not null
    and length(regexp_replace(dados->>'whatsapp','[^0-9]','','g')) not between 8 and 15 then
    raise exception 'Confira o número de WhatsApp informado' using errcode='22023';
  end if;
  if (select count(*) from genesis_private.autocadastros where autor_auth_id=uid
       and (estado='pendente' or enviado_em>statement_timestamp()-interval '1 day'))>=5 then
    raise exception 'Limite de solicitações atingido. Procure a secretaria do campus.' using errcode='22023';
  end if;
  if exists(select 1 from genesis_private.autocadastros a where a.autor_auth_id=uid and a.estado='pendente'
      and lower(btrim(a.dados->>'nome'))=lower(btrim(enviar_autocadastro.dados->>'nome')) and a.dados->>'nascimento'=enviar_autocadastro.dados->>'nascimento') then
    raise exception 'Já há uma solicitação em análise para esta pessoa' using errcode='23505';
  end if;
  insert into genesis_private.autocadastros(autor_auth_id,campus_id,operacao_id,dados,termo_sistema,termo_genesiano,responsavel_id)
    values(uid,cid,op,dados,sistema,genesiano,pid) returning solicitacao_id into id;
  return id;
end $function$;

revoke all on function "public"."enviar_autocadastro"(op uuid, codigo_campus text, dados jsonb, sistema uuid, genesiano uuid, idioma_escolhido text) from public, anon, authenticated, service_role;

grant execute on function "public"."enviar_autocadastro"(op uuid, codigo_campus text, dados jsonb, sistema uuid, genesiano uuid, idioma_escolhido text) to authenticated;

CREATE OR REPLACE FUNCTION public.extrato_campus(campus_alvo uuid)
 RETURNS TABLE(vinculo_id uuid, inicio_em timestamp with time zone, fim_em timestamp with time zone, motivo text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select v.vinculo_id,v.inicio_em,v.fim_em,v.motivo_encerramento from genesis_private.vinculos_pessoa_campus v
  where campus_alvo is not null and v.campus_id=campus_alvo and v.fim_em is not null
    and genesis_private.permite('ler',campus_alvo)
  order by v.fim_em desc,v.vinculo_id limit 100
$function$;

revoke all on function "public"."extrato_campus"(campus_alvo uuid) from public, anon, authenticated, service_role;

grant execute on function "public"."extrato_campus"(campus_alvo uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.ficha_pessoa(alvo uuid, campus_alvo uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select (to_jsonb(d)-'registrado_por'-'telefone_alternativo'-'dados_complementares') || d.dados_complementares
    from genesis_private.cadastro_pessoal d where d.pessoa_id=alvo and genesis_private.pessoas_admin(campus_alvo)
    and exists (select 1 from genesis_private.vinculos_pessoa_campus v where v.pessoa_id=alvo
      and v.campus_id=campus_alvo and v.fim_em is null and v.inicio_em<=statement_timestamp())
$function$;

revoke all on function "public"."ficha_pessoa"(alvo uuid, campus_alvo uuid) from public, anon, authenticated, service_role;

grant execute on function "public"."ficha_pessoa"(alvo uuid, campus_alvo uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.listar_autocadastros(campus_alvo uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
  if not genesis_private.pessoas_admin(campus_alvo) then raise exception 'Operação indisponível' using errcode='42501';end if;
  return coalesce((select jsonb_agg(to_jsonb(a) order by a.enviado_em) from (
    select solicitacao_id,enviado_em,dados,responsavel_id
    from genesis_private.autocadastros where campus_id=campus_alvo and estado='pendente'
    order by enviado_em,solicitacao_id limit 100) a),'[]'::jsonb);
end $function$;

revoke all on function "public"."listar_autocadastros"(campus_alvo uuid) from public, anon, authenticated, service_role;

grant execute on function "public"."listar_autocadastros"(campus_alvo uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.listar_cultos(campus_alvo uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
select coalesce(jsonb_agg(to_jsonb(x) order by x.data_culto desc,x.horario desc),'[]'::jsonb)
from (select c.culto_id,c.tipo_id,t.nome as tipo_nome,c.data_culto,c.horario,c.total_pessoas,c.visitantes,c.total_criancas,c.criancas,c.versao from genesis_private.cultos_realizados c join genesis_private.tipos_culto t using(tipo_id,campus_id) where c.campus_id=campus_alvo and genesis_private.permite('gestao',campus_alvo) order by c.data_culto desc,c.horario desc limit 500) x;
$function$;

revoke all on function "public"."listar_cultos"(campus_alvo uuid) from public, anon, authenticated, service_role;

grant execute on function "public"."listar_cultos"(campus_alvo uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.listar_faixas_culto()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
select coalesce(jsonb_agg(to_jsonb(f) order by f.idade_min),'[]'::jsonb) from genesis_private.faixas_criancas_culto f where genesis_private.permite('gestao',null);
$function$;

revoke all on function "public"."listar_faixas_culto"() from public, anon, authenticated, service_role;

grant execute on function "public"."listar_faixas_culto"() to authenticated;

CREATE OR REPLACE FUNCTION public.listar_gcs(campus_alvo uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
select coalesce(jsonb_agg(to_jsonb(g)||jsonb_build_object('lider_nome',p.nome) order by g.nome),'[]'::jsonb)
from genesis_private.gcs g left join public.pessoas p on p.pessoa_id=g.lider_pessoa_id
where g.campus_id=campus_alvo and genesis_private.permite('gestao',campus_alvo);
$function$;

revoke all on function "public"."listar_gcs"(campus_alvo uuid) from public, anon, authenticated, service_role;

grant execute on function "public"."listar_gcs"(campus_alvo uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.listar_pessoas_campus(campus_alvo uuid)
 RETURNS TABLE(pessoa_id uuid, nome text, versao integer, situacao text)
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
select p.pessoa_id,p.nome,p.versao,
 (select h.situacao_codigo from genesis_private.historico_situacao_eclesiastica h where h.pessoa_id=p.pessoa_id order by h.sequencia desc limit 1)
from public.pessoas p where genesis_private.permite('gestao',campus_alvo)
 and exists(select 1 from genesis_private.vinculos_pessoa_campus v where v.pessoa_id=p.pessoa_id and v.campus_id=campus_alvo and v.fim_em is null and v.inicio_em<=statement_timestamp())
order by p.nome,p.pessoa_id;
$function$;

revoke all on function "public"."listar_pessoas_campus"(campus_alvo uuid) from public, anon, authenticated, service_role;

grant execute on function "public"."listar_pessoas_campus"(campus_alvo uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.listar_tipos_culto(campus_alvo uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
select coalesce(jsonb_agg(to_jsonb(t) order by t.nome),'[]'::jsonb) from genesis_private.tipos_culto t where t.campus_id=campus_alvo and genesis_private.permite('gestao',campus_alvo);
$function$;

revoke all on function "public"."listar_tipos_culto"(campus_alvo uuid) from public, anon, authenticated, service_role;

grant execute on function "public"."listar_tipos_culto"(campus_alvo uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.meu_cadastro_pessoal()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
select jsonb_build_object('nome',p.nome,'dados',to_jsonb(d)-'registrado_por'-'responsavel_pessoa_id') from genesis_private.usuarios u join public.pessoas p using(pessoa_id) left join genesis_private.cadastro_pessoal d using(pessoa_id) where u.usuario_id=genesis_private.ator();
$function$;

revoke all on function "public"."meu_cadastro_pessoal"() from public, anon, authenticated, service_role;

grant execute on function "public"."meu_cadastro_pessoal"() to authenticated;

CREATE OR REPLACE FUNCTION public.meu_contexto()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
select jsonb_build_object('nome',p.nome,'campus',coalesce((select jsonb_agg(c.nome order by c.nome) from genesis_private.vinculos_pessoa_campus v join public.campus c using(campus_id) where v.pessoa_id=p.pessoa_id and v.fim_em is null and v.inicio_em<=statement_timestamp()),'[]'::jsonb),'situacao',(select h.situacao_codigo from genesis_private.historico_situacao_eclesiastica h where h.pessoa_id=p.pessoa_id order by h.sequencia desc limit 1))
from genesis_private.usuarios u join public.pessoas p using(pessoa_id)
where u.usuario_id=genesis_private.ator();
$function$;

revoke all on function "public"."meu_contexto"() from public, anon, authenticated, service_role;

grant execute on function "public"."meu_contexto"() to authenticated;

CREATE OR REPLACE FUNCTION public.meus_autocadastros(codigo_campus text)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  select coalesce(jsonb_agg(to_jsonb(a) order by a.enviado_em desc),'[]'::jsonb)
    from (select s.solicitacao_id,s.estado,s.enviado_em from genesis_private.autocadastros s
      join public.campus c using(campus_id)
      where s.autor_auth_id=auth.uid() and c.codigo=codigo_campus order by s.enviado_em desc limit 20) a
$function$;

revoke all on function "public"."meus_autocadastros"(codigo_campus text) from public, anon, authenticated, service_role;

grant execute on function "public"."meus_autocadastros"(codigo_campus text) to authenticated;

CREATE OR REPLACE FUNCTION public.registrar_culto(op uuid, campus_alvo uuid, alvo uuid, versao_esperada integer, tipo uuid, data_real date, hora time without time zone, total integer, visitas integer, contagens jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
end $function$;

revoke all on function "public"."registrar_culto"(op uuid, campus_alvo uuid, alvo uuid, versao_esperada integer, tipo uuid, data_real date, hora time without time zone, total integer, visitas integer, contagens jsonb) from public, anon, authenticated, service_role;

grant execute on function "public"."registrar_culto"(op uuid, campus_alvo uuid, alvo uuid, versao_esperada integer, tipo uuid, data_real date, hora time without time zone, total integer, visitas integer, contagens jsonb) to authenticated;

CREATE OR REPLACE FUNCTION public.registrar_situacao(op uuid, alvo uuid, situacao text, versao_esperada integer)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; seq integer; dados jsonb := jsonb_build_array(alvo,situacao,versao_esperada);
begin
  id := genesis_private.iniciar('situacao',op,dados);
  if not genesis_private.permite('gestao',null) then raise exception 'Operação indisponível' using errcode='42501'; end if;
  if id is not null then return id; end if;
  update public.pessoas set versao=versao+1 where pessoa_id=alvo and versao=versao_esperada;
  if not found then raise exception 'Versão incompatível' using errcode='40001'; end if;
  select coalesce(max(sequencia),0)+1 into seq from genesis_private.historico_situacao_eclesiastica where pessoa_id=alvo;
  insert into genesis_private.historico_situacao_eclesiastica(pessoa_id,situacao_codigo,registrada_por_usuario_id,sequencia)
    values(alvo,situacao,genesis_private.ator(),seq) returning historico_id into id;
  perform genesis_private.auditar('situacao',op,dados,'historico_situacao',id,null,null);
  return id;
end $function$;

revoke all on function "public"."registrar_situacao"(op uuid, alvo uuid, situacao text, versao_esperada integer) from public, anon, authenticated, service_role;

grant execute on function "public"."registrar_situacao"(op uuid, alvo uuid, situacao text, versao_esperada integer) to authenticated;

CREATE OR REPLACE FUNCTION public.revisar_autocadastro(op uuid, solicitacao uuid, campus_alvo uuid, aprovar boolean)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare a genesis_private.autocadastros%rowtype; pid uuid; resposta uuid;
  cmd jsonb:=jsonb_build_array(solicitacao,campus_alvo,aprovar);
begin
  if not genesis_private.pessoas_admin(campus_alvo) or aprovar is null then raise exception 'Operação indisponível' using errcode='42501';end if;
  resposta:=genesis_private.iniciar('revisar_autocadastro',op,cmd);
  if resposta is not null then return resposta;end if;
  select * into a from genesis_private.autocadastros where solicitacao_id=solicitacao and campus_id=campus_alvo for update;
  if not found or a.estado<>'pendente' then raise exception 'Solicitação indisponível' using errcode='22023';end if;
  if aprovar then
    if a.autor_auth_id is null then raise exception 'Conta do solicitante indisponível' using errcode='22023';end if;
    if a.responsavel_id is null and exists(select 1 from genesis_private.usuarios where auth_user_id=a.autor_auth_id) then
      raise exception 'A conta já possui cadastro. Conferência administrativa necessária.' using errcode='23505';
    end if;
    pid:=genesis_private.criar_pessoa_ficha(campus_alvo,a.dados,a.responsavel_id);
    if a.responsavel_id is null then
      insert into genesis_private.usuarios(auth_user_id,pessoa_id,ativo) values(a.autor_auth_id,pid,true);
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

revoke all on function "public"."revisar_autocadastro"(op uuid, solicitacao uuid, campus_alvo uuid, aprovar boolean) from public, anon, authenticated, service_role;

grant execute on function "public"."revisar_autocadastro"(op uuid, solicitacao uuid, campus_alvo uuid, aprovar boolean) to authenticated;

CREATE OR REPLACE FUNCTION public.revogar_acesso(op uuid, alvo uuid)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; campus_alvo uuid; dados jsonb := jsonb_build_array(alvo);
begin
  id := genesis_private.iniciar('revogar',op,dados);
  if not genesis_private.permite('acessos',null) then raise exception 'Operação indisponível' using errcode='42501'; end if;
  if id is not null then return id; end if;
  update genesis_private.atribuicoes_acesso set revogado_em=clock_timestamp(),revogado_por_usuario_id=genesis_private.ator()
    where atribuicao_id=alvo and revogado_em is null returning campus_id into campus_alvo;
  if not found then raise exception 'Atribuição indisponível' using errcode='22023'; end if;
  perform genesis_private.auditar('revogar',op,dados,'atribuicao',alvo,campus_alvo,null);
  return alvo;
end $function$;

revoke all on function "public"."revogar_acesso"(op uuid, alvo uuid) from public, anon, authenticated, service_role;

grant execute on function "public"."revogar_acesso"(op uuid, alvo uuid) to authenticated;

CREATE OR REPLACE FUNCTION public.salvar_gc(op uuid, campus_alvo uuid, alvo uuid, versao_esperada integer, nome_gc text, bairro_gc text, endereco_gc text, lat numeric, lon numeric, dia smallint, hora time without time zone, lider uuid, esta_ativo boolean)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
end $function$;

revoke all on function "public"."salvar_gc"(op uuid, campus_alvo uuid, alvo uuid, versao_esperada integer, nome_gc text, bairro_gc text, endereco_gc text, lat numeric, lon numeric, dia smallint, hora time without time zone, lider uuid, esta_ativo boolean) from public, anon, authenticated, service_role;

grant execute on function "public"."salvar_gc"(op uuid, campus_alvo uuid, alvo uuid, versao_esperada integer, nome_gc text, bairro_gc text, endereco_gc text, lat numeric, lon numeric, dia smallint, hora time without time zone, lider uuid, esta_ativo boolean) to authenticated;

CREATE OR REPLACE FUNCTION public.salvar_meu_cadastro(op uuid, dados jsonb)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare uid uuid:=genesis_private.ator(); pid uuid; cid uuid; old_birth date; birth date; previous uuid; 
begin
 if uid is null then raise exception 'Conta sem vínculo autorizado' using errcode='42501';end if;
 select pessoa_id into pid from genesis_private.usuarios where usuario_id=uid and ativo;
 select campus_id into cid from genesis_private.vinculos_pessoa_campus where pessoa_id=pid and fim_em is null and inicio_em<=statement_timestamp() order by inicio_em limit 1;
 if pid is null or cid is null then raise exception 'Vínculo não localizado';end if;
 if jsonb_typeof(dados) is distinct from 'object' or octet_length(dados::text)>12000 then raise exception 'Dados inválidos';end if;
 if exists(select 1 from jsonb_object_keys(dados) k where k not in ('nascimento','email_contato','whatsapp','profissao','estado_civil','apelido','sexo','naturalidade','escolaridade','pais_residencia','cep','logradouro','numero','complemento','bairro','cidade','estado','telefone_alternativo','instagram')) then raise exception 'Campo não permitido';end if;
 previous:=genesis_private.iniciar('salvar_meu_cadastro',op,dados);if previous is not null then return previous;end if;
 select nascimento into old_birth from genesis_private.cadastro_pessoal where pessoa_id=pid for update;
 birth:=coalesce(old_birth,nullif(dados->>'nascimento','')::date);
 if birth is null or birth>current_date-interval '18 years' or birth<current_date-interval '130 years' then raise exception 'Cadastro individual adulto: confira o nascimento';end if;
 if old_birth is not null and nullif(dados->>'nascimento','')::date is distinct from old_birth then raise exception 'Alteração de nascimento requer validação administrativa';end if;
 if nullif(btrim(dados->>'email_contato'),'') is not null and btrim(dados->>'email_contato')!~ '^[^[:space:]@]+@[^[:space:]@]+[.][^[:space:]@]+$' then raise exception 'E-mail inválido';end if;
 insert into genesis_private.cadastro_pessoal(pessoa_id,nascimento,email_contato,whatsapp,profissao,estado_civil,apelido,sexo,naturalidade,escolaridade,pais_residencia,cep,logradouro,numero,complemento,bairro,cidade,estado,telefone_alternativo,instagram,registrado_por)
 values(pid,birth,nullif(btrim(dados->>'email_contato'),''),nullif(btrim(dados->>'whatsapp'),''),nullif(btrim(dados->>'profissao'),''),nullif(dados->>'estado_civil',''),nullif(btrim(dados->>'apelido'),''),nullif(dados->>'sexo',''),nullif(btrim(dados->>'naturalidade'),''),nullif(btrim(dados->>'escolaridade'),''),nullif(btrim(dados->>'pais_residencia'),''),nullif(btrim(dados->>'cep'),''),nullif(btrim(dados->>'logradouro'),''),nullif(btrim(dados->>'numero'),''),nullif(btrim(dados->>'complemento'),''),nullif(btrim(dados->>'bairro'),''),nullif(btrim(dados->>'cidade'),''),nullif(btrim(dados->>'estado'),''),nullif(btrim(dados->>'telefone_alternativo'),''),nullif(btrim(dados->>'instagram'),''),uid)
 on conflict(pessoa_id) do update set email_contato=excluded.email_contato,whatsapp=excluded.whatsapp,profissao=excluded.profissao,estado_civil=excluded.estado_civil,apelido=excluded.apelido,sexo=excluded.sexo,naturalidade=excluded.naturalidade,escolaridade=excluded.escolaridade,pais_residencia=excluded.pais_residencia,cep=excluded.cep,logradouro=excluded.logradouro,numero=excluded.numero,complemento=excluded.complemento,bairro=excluded.bairro,cidade=excluded.cidade,estado=excluded.estado,telefone_alternativo=excluded.telefone_alternativo,instagram=excluded.instagram,atualizado_em=clock_timestamp();
 perform genesis_private.auditar('salvar_meu_cadastro',op,dados,'pessoa',pid,cid,null);return pid;
end $function$;

revoke all on function "public"."salvar_meu_cadastro"(op uuid, dados jsonb) from public, anon, authenticated, service_role;

grant execute on function "public"."salvar_meu_cadastro"(op uuid, dados jsonb) to authenticated;

CREATE OR REPLACE FUNCTION public.salvar_tipo_culto(op uuid, campus_alvo uuid, alvo uuid, versao_esperada integer, nome_tipo text, dia smallint, hora time without time zone, esta_ativo boolean)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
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
end $function$;

revoke all on function "public"."salvar_tipo_culto"(op uuid, campus_alvo uuid, alvo uuid, versao_esperada integer, nome_tipo text, dia smallint, hora time without time zone, esta_ativo boolean) from public, anon, authenticated, service_role;

grant execute on function "public"."salvar_tipo_culto"(op uuid, campus_alvo uuid, alvo uuid, versao_esperada integer, nome_tipo text, dia smallint, hora time without time zone, esta_ativo boolean) to authenticated;

CREATE OR REPLACE FUNCTION public.transferir_vinculo(op uuid, alvo uuid, origem uuid, destino uuid, versao_esperada integer)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare id uuid; anterior uuid; instante timestamptz; dados jsonb := jsonb_build_array(alvo,origem,destino,versao_esperada);
begin
  id := genesis_private.iniciar('transferir',op,dados);
  if origem is null or destino is null or origem=destino or not genesis_private.permite('gestao',origem)
     or not genesis_private.permite('gestao',destino) then raise exception 'Operação indisponível' using errcode='42501'; end if;
  if id is not null then return id; end if;
  if exists(select 1 from genesis_private.vinculos_pessoa_campus where pessoa_id=alvo and campus_id=destino and fim_em is null) then
    raise exception 'Destino já possui vínculo vigente' using errcode='23505';
  end if;
  update public.pessoas set versao=versao+1 where pessoa_id=alvo and versao=versao_esperada;
  if not found then raise exception 'Versão incompatível' using errcode='40001'; end if;
  instante := clock_timestamp();
  update genesis_private.vinculos_pessoa_campus set fim_em=instante,
    encerrado_por_usuario_id=genesis_private.ator(),motivo_encerramento='transferencia'
    where pessoa_id=alvo and campus_id=origem and fim_em is null and inicio_em<instante
    returning vinculo_id into anterior;
  if not found then raise exception 'Origem sem vínculo vigente' using errcode='22023'; end if;
  insert into genesis_private.vinculos_pessoa_campus(pessoa_id,campus_id,inicio_em,origem_vinculo_id,autorizacao_simultanea)
    select alvo,destino,instante,anterior,autorizacao_simultanea
    from genesis_private.vinculos_pessoa_campus where vinculo_id=anterior returning vinculo_id into id;
  perform genesis_private.auditar('transferir',op,dados,'vinculo',id,origem,destino);
  return id;
end $function$;

revoke all on function "public"."transferir_vinculo"(op uuid, alvo uuid, origem uuid, destino uuid, versao_esperada integer) from public, anon, authenticated, service_role;

grant execute on function "public"."transferir_vinculo"(op uuid, alvo uuid, origem uuid, destino uuid, versao_esperada integer) to authenticated;

grant SELECT on table "public"."campus" to authenticated;

grant SELECT on table "public"."componentes_institucionais" to authenticated;

grant SELECT on table "public"."eixos" to authenticated;

grant SELECT on table "public"."organizacoes" to authenticated;

grant SELECT on table "public"."pessoas" to authenticated;

create policy "ler_campus" on "public"."campus" for SELECT to authenticated using (genesis_private.permite('catalogo'::text, campus_id));

create policy "ler_componentes" on "public"."componentes_institucionais" for SELECT to authenticated using (genesis_private.permite('catalogo'::text, NULL::uuid));

create policy "ler_eixos" on "public"."eixos" for SELECT to authenticated using (genesis_private.permite('catalogo'::text, NULL::uuid));

create policy "ler_organizacao" on "public"."organizacoes" for SELECT to authenticated using (genesis_private.permite('catalogo'::text, NULL::uuid));

create policy "ler_pessoas" on "public"."pessoas" for SELECT to authenticated using (genesis_private.ler_pessoa(pessoa_id));
