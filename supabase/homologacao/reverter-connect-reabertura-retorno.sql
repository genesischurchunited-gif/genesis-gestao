-- Reversão de DIR-CONNECT-FECHAMENTO-20261209 (reabertura automática por retorno).
-- Remove apenas o gatilho e a função; os eventos 'reabertura' já gravados permanecem no histórico.
drop trigger if exists connect_retorno_reabrir on genesis_private.connect_historico;
drop function if exists genesis_private.connect_reabrir_retorno();
