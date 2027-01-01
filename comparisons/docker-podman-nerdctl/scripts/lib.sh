# Shared helpers. Every test gets a mode: docker-root docker-rootless podman-root podman-rootless nerdctl-root nerdctl-rootless
# Root modes run as root, so that the time of sudo is not measured.
MODE=${MODE:?}; P=${MODE%-*}; M=${MODE#*-}; HERE=$(dirname "$(readlink -f "$0")"); R=${R:-$HERE/../r/$M}; mkdir -p "$R"
[ "$M" = root ] && [ "$(id -u)" != 0 ] && exec sudo MODE=$MODE ROUND=$ROUND R=$R bash "$0" "$@"
E=$P; [ $P = podman ] && C=podman-compose || C="$P compose"
[ "$M" = rootless ] && export XDG_RUNTIME_DIR=/run/user/$(id -u) DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u)/bus
[ $MODE = docker-rootless ] && export DOCKER_HOST=unix://$XDG_RUNTIME_DIR/docker.sock
IP=$(ip -4 -o addr show scope global | awk '{print $4}' | head -1 | cut -d/ -f1)
ROUND=${ROUND:-0}
ALPINE=docker.io/library/alpine:3.22; NGINX=docker.io/library/nginx:1.29-alpine; PG=docker.io/library/postgres:17-alpine
now() { date +%s.%N; }
since() { echo "$(now)-$1" | bc | sed 's/^\./0./'; }
out() { # out <file> <jq args...>: adds mode, round and time
  local f=$1; shift; jq -nc --arg mode $MODE --argjson round $ROUND --arg at "$(date -Is)" "${@:1:$#-1}" "{mode:\$mode,round:\$round,at:\$at}+${!#}" | tee -a "$R/$f"; }
clean() { local q; q=$($E ps -aq); [ -z "$q" ] || $E rm -f $q >/dev/null 2>&1; }  # only for a test VM
