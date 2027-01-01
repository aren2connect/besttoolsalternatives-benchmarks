#!/bin/bash
# Test 7 needs an empty server: containers of the OTHER mode would keep port 8080 and come back after the reboot.
# usage: t7_prep.sh <mode>   (as the normal user; ends with that mode switched on)
H=$(dirname "$(readlink -f "$0")"); p=${1%-*}; [ ${1#*-} = root ] && o=$p-rootless || o=$p-root
for m in $o $1; do bash $H/activate.sh $m; MODE=$m bash $H/t7_clean.sh; done
[ $p = podman ] && { sudo systemctl disable podman-restart.service; systemctl --user disable podman-restart.service; } 2>/dev/null
curl -s -m 1 localhost:8080 >/dev/null && { echo "PORT 8080 STILL IN USE"; exit 1; }; exit 0
