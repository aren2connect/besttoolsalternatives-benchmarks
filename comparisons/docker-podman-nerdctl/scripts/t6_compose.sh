#!/bin/bash
# Test 6. Starts existing Compose projects. usage: MODE=... t6_compose.sh <plain|fixed> <project...>
# plain: the makers' file, with only the settings their manual asks for. fixed: with the changes listed in fix().
. "$(dirname "$0")/lib.sh"; V=$1; shift
url() { case $1 in uptime-kuma) echo 3001;; umami) echo 3000/api/heartbeat;; plausible) echo 8000/api/health;; paperless) echo 8000/accounts/login/;; miniflux) echo $W/healthcheck;; n8n) echo 5678/healthz;; nextcloud|nginx-golang|traefik-golang) echo $W/;; prometheus-grafana) echo 3000/api/health;; esac; }
manual() { case $1 in umami) echo APP_SECRET=0123456789abcdef0123456789abcdef > .env;;
 plausible) printf 'BASE_URL=http://localhost:8000\nSECRET_KEY_BASE=%s\nHTTP_PORT=8000\n' "$(head -c48 /dev/zero | tr '\0' a | base64 -w0)" > .env; printf 'services:\n  plausible:\n    ports:\n      - 8000:8000\n' > compose.override.yml;;
 paperless) mv docker-compose.postgres.yml docker-compose.yml; sed -i 's/^PAPERLESS_SECRET_KEY=.*/PAPERLESS_SECRET_KEY=only-for-this-test-0123456789abcdef0123456789/' docker-compose.env;; miniflux) mv basic.yml docker-compose.yml;; esac; }
fix() { # full image names, and for rootless modes port 8088 in place of 80 and the program's own socket
 sed -i -E 's#^(\s+image: )((prom|grafana|louislam|clickhouse|n8nio)/)#\1docker.io/\2#; s#^(\s+image: )([a-z]+:)#\1docker.io/library/\2#; s#\$\{MINIFLUX_IMAGE:-miniflux/#${MINIFLUX_IMAGE:-docker.io/miniflux/#' *.y*ml
 [ -d backend ] && sed -i -E 's#^(FROM (--platform=\S+ )?)(golang)#\1docker.io/library/\3#' backend/Dockerfile
 [ $M = rootless ] && sed -i -E 's#(- "?)80:#\18088:#' *.y*ml
 [ $MODE = podman-rootless ] && { systemctl --user start podman.socket; sed -i "s#- /var/run/docker.sock#- $XDG_RUNTIME_DIR/podman/podman.sock#" *.y*ml; }
 [ $MODE = docker-rootless ] && sed -i "s#- /var/run/docker.sock#- $XDG_RUNTIME_DIR/docker.sock#" *.y*ml; true; }
W=80; [ $V = fixed ] && [ $M = rootless ] && W=8088
for p in "$@"; do d=/tmp/t6-$MODE/$p; mkdir -p /tmp/t6-$MODE; cp -r "$HERE/../projects/$p" $d; cd $d; manual $p; [ $V = fixed ] && fix
  L="$R/6-$MODE-$V-$ROUND-$p.log"; t=$(now); timeout 300 $C up -d >"$L" 2>&1 </dev/null; rc=$?; up=$(since $t); code=000
  for _ in $(seq 75); do code=$(curl -s -L -m 3 -o /dev/null -w '%{http_code}' $IP:$(url $p)); [ "$code" = 200 ] && break; [ $rc != 0 ] && [ "$($E ps -q | wc -l)" = 0 ] && break; sleep 2; done
  { echo "== ps"; $E ps -a; [ "$code" = 200 ] || for c in $($E ps -aq); do echo "== logs $c"; $E logs --tail 8 $c 2>&1; done; } >>"$L" 2>&1
  n=$($E ps -q | wc -l); a=$($E ps -aq | wc -l)
  timeout 200 $C down -v >>"$L" 2>&1; clean; $E volume prune -af >/dev/null 2>&1
  out 6-compose.jsonl --arg p $p --arg v $V --argjson rc $rc --argjson up $up --arg code "$code" --argjson n $n --argjson a $a '{project:$p,file:$v,rc:$rc,up_seconds:$up,http:$code,running:$n,containers:$a}'
  cd /; mv $d /tmp/t6-$MODE/$p.done-$V-$ROUND; done
