#!/bin/bash
# How many safely flushed 4 KiB writes per second: growing a new file, or overwriting an existing one?
# Usage: ./storage-check.sh [directory]   (about 1 minute; needs fio and jq)
set -euo pipefail
F=${1:-.}/storage-check.tmp; trap 'rm -f "$F"' EXIT
t(){ timeout 30 fio --name=s --filename="$F" --size=64M --bs=4k --rw=write --ioengine=sync --fdatasync=1 \
     --runtime=4 --time_based --output-format=json | jq '.jobs[0].write.iops|round'; }
for i in 1 2 3 4 5; do
  rm -f "$F"; echo "new file: $(t)"
  dd if=/dev/zero of="$F" bs=1M count=64 conv=fsync status=none; echo "overwrite: $(t)"
done
