-- Reversão da entrada. Preserva mandato, custódia, recibo, journal e atribuições.
BEGIN;
DROP FUNCTION pa_v02.aplicar_ato_inaugural() RESTRICT;
COMMIT;
