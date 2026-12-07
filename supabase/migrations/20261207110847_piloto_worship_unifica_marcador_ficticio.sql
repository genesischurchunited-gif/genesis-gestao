-- Unificação do marcador TESTE/FICTÍCIO (DIR-PILOTO-WORSHIP-DADOS-TESTE-E-MIGRACAO-20261206). Somente homologação.
-- A migração 20261207051706 (rc.37) já criou o marcador oficial genesis_private.registros_ficticios, lido pelo selo da interface.
-- A 20261207110523 criou, em paralelo, um segundo marcador (dados_ficticios) e um cenário com Termo fictício não publicado e
-- excepcionalidades de Trilha/Gabinete. A elegibilidade do cenário aguarda decisão da Arquitetura (SOL 07/12 06h). Esta migração
-- remove esse cenário e a estrutura duplicada. O cenário passa a ser o roteiro oficial supabase/homologacao/cenario-worship-ficticio-bahia.sql.
select genesis_private.cenario_ficticio_remover('worship_bahia');
drop function genesis_private.cenario_ficticio_remover(text);
drop function genesis_private.cenario_worship_bahia_aplicar();
drop view genesis_private.dados_ficticios_derivados;
drop function genesis_private.pessoa_ficticia(uuid);
drop table genesis_private.dados_ficticios;
