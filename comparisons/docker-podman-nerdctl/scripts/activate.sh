#!/bin/bash
# Turns on one mode and turns off the other mode of the same program. usage: activate.sh <mode>   (run as the normal user)
export XDG_RUNTIME_DIR=/run/user/$(id -u) DBUS_SESSION_BUS_ADDRESS=unix:path=/run/user/$(id -u)/bus
U="systemctl --user"; S="sudo systemctl"; q() { "$@" >/dev/null 2>&1; }
case $1 in
docker-root) q $U disable --now docker; $S enable --now containerd docker.socket docker 2>/dev/null;;
docker-rootless) q $S disable --now docker.service docker.socket containerd; $U enable --now docker 2>/dev/null;;
nerdctl-root) q $U disable --now buildkit containerd; $S enable --now containerd buildkit 2>/dev/null;;
nerdctl-rootless) q $S disable --now buildkit containerd; $U enable --now containerd buildkit 2>/dev/null;;
podman-*) ;;
esac; sleep 2
