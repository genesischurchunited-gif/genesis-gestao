#!/usr/bin/env bash
# Sobe Supabase Auth e o gateway; fica em primeiro plano até ser encerrado.
D=${ISO:?defina ISO}
. $D/auth.env.sh
( cd $D/authsrc && exec $D/bin/auth serve ) > $D/auth.log 2>&1 &
echo $! > $D/auth.pid
node $D/gateway.mjs > $D/gateway.log 2>&1 &
echo $! > $D/gateway.pid
wait
