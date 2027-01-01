#!/bin/bash
# Repeats three surprising pilot results. Removes nothing.
NC="sudo env CNI_PATH=$HOME/nerdctl/libexec/cni PATH=$HOME/nerdctl/bin:/usr/sbin:/usr/bin:/sbin:/bin $HOME/nerdctl/bin/nerdctl"
I=docker.io/library/alpine:3.22; T=$(date +%H%M%S)
one() { local n=$1 e=$2 r
  for r in 1 2 3; do
    $e run -d --name lg-$T-$r --log-driver json-file --log-opt max-size=1m --log-opt max-file=2 $I sh -c 'i=0; while [ $i -lt 100000 ]; do i=$((i+1)); echo "line-$i 01234567890123456789012345678901234567"; done; exec sleep 1000' >/dev/null
  done
  # busy for 5 seconds, then idle
  $e run -d --name cpu-$T $I sh -c 'timeout 5 sh -c "while :; do :; done"; exec sleep 1000' >/dev/null
  sleep 14
  for r in 1 2 3; do
    $e logs lg-$T-$r > /tmp/$n-$T-$r.txt 2>&1
    echo "$n log run $r: kept=$(grep -c line- /tmp/$n-$T-$r.txt) first=$(head -1 /tmp/$n-$T-$r.txt | cut -c1-14) last=$(tail -1 /tmp/$n-$T-$r.txt | cut -c1-14)"
  done
  echo "$n idle container, stats --no-stream: $($e stats --no-stream cpu-$T | tail -1)"
  echo "$n idle container, stats live 4s:     $(timeout 4 $e stats cpu-$T 2>/dev/null | tr '\r' '\n' | grep "cpu-" | tail -1)"
}
one docker docker > /tmp/r1 2>&1 & one podman podman > /tmp/r2 2>&1 & one nerdctl "$NC" > /tmp/r3 2>&1 & wait
cat /tmp/r1 /tmp/r2 /tmp/r3
echo "-- nerdctl log files on disk"
sudo find /var/lib/nerdctl -name '*json.log*' -size +1k -exec ls -la --time-style=+ {} + | awk '{print $5,$NF}' | sed -E 's#/var/lib/nerdctl/.*/##'
echo "-- docker log files on disk"
sudo find /var/lib/docker/containers -name '*json.log*' -size +1k -exec ls -la --time-style=+ {} + | awk '{print $5,$NF}' | sed -E 's#/var/lib/docker/containers/##' | cut -c1-20
echo "-- blocked by AppArmor"
sudo journalctl -k --since -20min | grep 'apparmor="DENIED"' | grep -oE '(operation|profile|name|comm|requested_mask|peer|signal)="?[^" ]+"?' | paste -sd' ' | sed 's/operation=/\noperation=/g' | sort | uniq -c | head
