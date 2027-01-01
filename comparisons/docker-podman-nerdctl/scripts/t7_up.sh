#!/bin/bash
# Test 7, first half: starts the Compose project with a restart policy. usage: MODE=... t7_up.sh unless-stopped|always|quadlet
. "$(dirname "$0")/lib.sh"; clean; sleep 3; d=$HERE/../t7; sudo rm -rf "$d"; cp -r "$HERE/../pilot/project" "$d"; cd "$d"; printf 'WEB_PORT=8080\nDB_PASSWORD=test-only\n' > .env
if [ $1 = quadlet ]; then
  mkdir -p ~/.config/containers/systemd
  printf '[Container]\nImage=%s\nContainerName=q-web\nPublishPort=8080:80\n\n[Service]\nRestart=always\n\n[Install]\nWantedBy=default.target\n' $NGINX > ~/.config/containers/systemd/q-web.container
  systemctl --user daemon-reload; systemctl --user start q-web
else
  sed -i "s/restart: unless-stopped/restart: $1/" compose.yml
  $C up -d >>~/t7-up.log 2>&1 </dev/null
fi
for _ in $(seq 100); do curl -fs -m 1 $IP:8080 >/dev/null && break; sleep .2; done; sleep 2; sync; [ $1 = quadlet ] && E=podman; [ $1 = quadlet ] || grep -q "restart: $1" compose.yml || echo WRONG-POLICY; echo "$($E ps -q | wc -l) running"
