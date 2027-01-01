#!/bin/bash
# Test 8: the program itself crashes, restarts or is reinstalled. Does a running web server stay up? usage: MODE=... t8_crash.sh
. "$(dirname "$0")/lib.sh"; clean; $E run -d --name web -p 9080:80 --restart always $NGINX >/dev/null
for _ in $(seq 50); do curl -fs -m 1 $IP:9080 >/dev/null && break; sleep .1; done
[ $M = root ] && S="systemctl" || S="systemctl --user"
probe() { local t=$1 a b c d f=/tmp/p8-$MODE; shift
 $S reset-failed docker containerd >/dev/null 2>&1  # the test restarts more often than the limit of systemd (3 per minute) allows
 for _ in $(seq 20); do $E ps >/dev/null 2>&1 && break; sleep .5; done; $E start web >/dev/null 2>&1; for _ in $(seq 50); do curl -fs -m 1 $IP:9080 >/dev/null && break; sleep .1; done; sleep 1
 a=$($E inspect -f '{{.State.Pid}}' web); touch $f.on; ( while [ -f $f.on ]; do curl -fs -m 0.5 -o /dev/null $IP:9080 && echo "$(now) 1" || echo "$(now) 0"; sleep .02; done >$f ) & sleep 1
 "$@" >/dev/null 2>&1; rc=$?; sleep 12; rm $f.on; wait; for _ in 1 2 3 4 5; do b=$($E inspect -f '{{.State.Pid}}' web 2>/dev/null) && break; sleep 1; done
 out 8-crash.jsonl --arg t "$t" --argjson rc $rc --arg same "$([ "$a" = "$b" ] && echo yes || echo no)" --argjson bad $(awk '$2==0' $f | wc -l) --argjson n $(wc -l <$f) --argjson d "$(awk '$2==0{if(!a)a=$1} $2==1&&a&&!e{e=$1} $2==0{e=0;b=$1} END{printf "%.2f", a?(e?e:b)-a:0}' $f)" --arg up "$(tail -1 $f | cut -d' ' -f2)" '{event:$t,rc:$rc,same_process:$same,failed_requests:$bad,requests:$n,web_down_seconds:$d,web_up_at_end:($up=="1")}'; }
case $P in
docker) probe "restart service" $S restart docker; probe "kill dockerd" pkill -9 -x dockerd -u $(id -u); [ $M = root ] && { probe "restart containerd" $S restart containerd; probe "reinstall package" env DEBIAN_FRONTEND=noninteractive apt-get install -y --reinstall docker-ce containerd.io docker-ce-cli; } ;;
nerdctl) probe "restart service" $S restart containerd; probe "kill containerd" pkill -9 -x containerd -u $(id -u);;
podman) probe "kill conmon" pkill -9 -x conmon -u $(id -u); [ $M = root ] && probe "reinstall package" env DEBIAN_FRONTEND=noninteractive apt-get install -y --reinstall podman conmon crun netavark || probe "reinstall package" sudo env DEBIAN_FRONTEND=noninteractive apt-get install -y --reinstall podman conmon crun netavark passt;;
esac; clean
