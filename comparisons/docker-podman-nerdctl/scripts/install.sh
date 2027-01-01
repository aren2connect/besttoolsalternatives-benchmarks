#!/bin/bash
# Installs one program on a clean Ubuntu 26.04 VM and times it. usage: install.sh docker|podman|nerdctl root|rootless
# "rootless" is the extra work after "root". Podman needs none. Appends one JSON line to ~/b/r/1-install.jsonl
set -eo pipefail; P=$1; M=$2; mkdir -p ~/b/r; L=~/b/r/install-$P-$M.log; NV=2.4.5
export DEBIAN_FRONTEND=noninteractive
used() { sync; df -B1 --output=used / | tail -1; }
steps() { case $P-$M in
docker-root)
  sudo apt-get update
  sudo install -m 0755 -d /etc/apt/keyrings
  sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  sudo chmod a+r /etc/apt/keyrings/docker.asc
  printf 'Types: deb\nURIs: https://download.docker.com/linux/ubuntu\nSuites: %s\nComponents: stable\nArchitectures: amd64\nSigned-By: /etc/apt/keyrings/docker.asc\n' "$(. /etc/os-release && echo "$VERSION_CODENAME")" | sudo tee /etc/apt/sources.list.d/docker.sources
  sudo apt-get update
  sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin;;
docker-rootless)
  sudo apt-get install -y uidmap
  sudo systemctl disable --now docker.service docker.socket
  sudo rm -f /var/run/docker.sock
  sudo modprobe nf_tables
  echo nf_tables | sudo tee /etc/modules-load.d/nf_tables.conf
  dockerd-rootless-setuptool.sh install
  sudo loginctl enable-linger "$USER";;
podman-root)
  sudo apt-get update
  sudo apt-get install -y podman podman-compose;;
nerdctl-root)
  cd ~
  curl -fsSLO https://github.com/containerd/nerdctl/releases/download/v$NV/nerdctl-full-$NV-linux-amd64.tar.gz
  curl -fsSLO https://github.com/containerd/nerdctl/releases/download/v$NV/SHA256SUMS
  sha256sum -c --ignore-missing SHA256SUMS
  sudo tar Cxzf /usr/local nerdctl-full-$NV-linux-amd64.tar.gz
  sudo systemctl daemon-reload
  sudo systemctl enable --now containerd buildkit;;
nerdctl-rootless)
  sudo apt-get install -y uidmap
  printf 'abi <abi/4.0>,\ninclude <tunables/global>\n\n/usr/local/bin/rootlesskit flags=(unconfined) {\n  userns,\n  include if exists <local/usr.local.bin.rootlesskit>\n}\n' | sudo tee /etc/apparmor.d/usr.local.bin.rootlesskit
  sudo systemctl restart apparmor.service
  sudo systemctl disable --now containerd buildkit
  containerd-rootless-setuptool.sh install
  containerd-rootless-setuptool.sh install-buildkit
  sudo loginctl enable-linger "$USER";;
*) echo "no such step"; return 1;; esac; }
for _ in $(seq 60); do sudo fuser /var/lib/dpkg/lock-frontend >/dev/null 2>&1 || break; sleep 1; done
U0=$(used); T0=$(date +%s.%N); rc=0; set +e; ( set -ex; steps ) >"$L" 2>&1; rc=$?; T1=$(date +%s.%N)
D=$(( $(used) - U0 )); rm -f ~/nerdctl-full-*.tar.gz ~/SHA256SUMS; sudo apt-get clean
jq -nc --arg p $P --arg m $M --argjson rc $rc --argjson s $(echo "$T1-$T0" | bc | sed 's/^\./0./') --argjson raw $D --argjson net $(( $(used) - U0 )) --arg at "$(date -Is)" '{program:$p,mode:$m,rc:$rc,seconds:$s,disk_bytes_with_download:$raw,disk_bytes:$net,at:$at}' | tee -a ~/b/r/1-install.jsonl
