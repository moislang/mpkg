#!/bin/sh
set -eu
home=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
MOIL=$(command -v "${MOIL:-moil}") || { echo "mpkg: moil is required" >&2; exit 1; }
case "$MOIL" in /*) ;; *) MOIL="$PWD/$MOIL" ;; esac
export MOIL
exec "$home/libexec/mpkg/client" "$@"
