#!/bin/bash
# Fetches the images once and builds the tool image, so that later tests do not use the network. usage: MODE=... prep.sh
. "$(dirname "$0")/lib.sh"
for i in $ALPINE $NGINX $PG docker.io/library/golang:1.25-alpine; do $E pull $i >/dev/null 2>&1; echo "$MODE $i rc=$? $($E image inspect $i --format '{{index .RepoDigests 0}}' 2>/dev/null)"; done
$E network create bn >/dev/null 2>&1
if ! $E image inspect tools:1 >/dev/null 2>&1; then
  if [ -f "$HERE/../tools.tar" ]; then $E load -i "$HERE/../tools.tar" >/dev/null 2>&1; $E tag localhost/tools:1 tools:1 >/dev/null 2>&1
  else printf 'FROM %s\nRUN apk add --no-cache iperf3 fio\n' $ALPINE | $E build -t tools:1 - >/dev/null 2>&1; fi; fi
$E run --rm tools:1 sh -c 'iperf3 --version | head -1; fio --version'
$E build -t app:1 "$HERE/../build" >/dev/null 2>&1; echo "warm-up build rc=$?"
