#!/bin/sh
unset HOL_LEARNING_STARTUP
exec "$HOLDIR/bin/hol" repl --noconfig --holstate="$1"
