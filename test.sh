#!/bin/sh
# Provide separate working directories and run the consumer with Moil alone.
set -eu
cli=$(command -v "$1")
case "$cli" in /*|?:/*) ;; *) cli="$PWD/$cli" ;; esac
client=$2
root=$PWD
mode=${3:-vm}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/app/registry" "$work/projects/member/src"
contract() {
    if [ "$mode" = native ]; then "$root/build/$1"
    else "$cli" "$root/$1-test.mlbc" run; fi
}
mpkg() {
    if [ "$mode" = native ]; then MOIL="$cli" "$client" "$@"
    else "$cli" "$client" run "$@"; fi
}
cd "$work/app"
export MOIL_REGISTRY=registry
contract client
unset MOIL_REGISTRY
mpkg fetch --offline --locked
mpkg metadata --format-version 1 --locked --offline >metadata.json
grep -Fq '"id":"demo.base"' metadata.json
grep -Fq '"name":"Extra"' metadata.json
"$cli" check Main.moi
"$cli" build Main.moi -o first.mlbc
"$cli" build Main.moi -o second.mlbc
cmp first.mlbc second.mlbc
status=0
"$cli" run Main.moi || status=$?
test "$status" = 42
cd "$work/projects"
contract project >projects.out
grep -Fq '["build","Main.moi","--opt","speed"]' projects.out
grep -Fq '["run","member/src/Main.moi","two words"]' projects.out
mpkg check --locked --offline --plan >plan.json
grep -Fq '["check","Main.moi"],["check","member/src/Main.moi"]' plan.json
if [ "$mode" = native ]; then
    mpkg check --locked --offline
    mpkg build --release
    status=0
    mpkg run --package other || status=$?
    test "$status" = 42
fi
echo 'mpkg contracts passed'
