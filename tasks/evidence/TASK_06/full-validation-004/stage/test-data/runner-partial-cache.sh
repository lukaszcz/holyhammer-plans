#!/bin/sh
if [ "$1" = "--version" ]; then
  printf '%s\n' test
  exit 0
fi
marker=$1
if [ ! -e "$marker" ]; then
  : > "$marker"
  head -n 28 "${0%/*}/e-theorem-chatter.out"
  kill -TERM "$$"
fi
exec cat "${0%/*}/e-theorem-chatter.out"
