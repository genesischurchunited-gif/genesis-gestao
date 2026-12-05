-- A15-C01-R003 · Correção: o limite {4,300} excede a repetição máxima de expressões regulares do PostgreSQL (255).
-- Mesma regra (https, sem espaços, 4 a 300 caracteres após o esquema) expressa com comprimento separado.
alter table genesis_private.campus_redes drop constraint campus_redes_url_check;
alter table genesis_private.campus_redes add constraint campus_redes_url_check
  check (url ~ '^https://[^[:space:]]+$' and char_length(url) between 12 and 308);

-- Repete, de forma idempotente, a cópia do Instagram do Connect, que dependia desta restrição.
insert into genesis_private.campus_redes(campus_id,plataforma,url,atualizado_por)
select p.campus_id,'instagram',p.instagram,p.atualizado_por from genesis_private.connect_publico p
where p.instagram is not null and p.atualizado_por is not null and p.instagram ~ '^https://[^[:space:]]+$' and char_length(p.instagram) between 12 and 308
  and not exists(select 1 from genesis_private.campus_redes r where r.campus_id=p.campus_id and r.plataforma='instagram');
