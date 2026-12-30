#!/bin/bash
# Switches a test VM off hard while all three databases are writing. Run this OUTSIDE the VM.
#   VM="ssh user@test-vm" OFF="command that cuts the power" ON="command that starts the VM" ./crash-power.sh [repeats]
# The list of confirmed rows stays on this machine, so it survives the crash.
set -uo pipefail
for r in $(seq "${1:-5}"); do
  $VM 'cd ~/bench && exec ./extra.sh power-write' > ack.txt 2>/dev/null & W=$!
  for i in $(seq 60); do [ "$(awk '{print $1}' ack.txt | sort -u | wc -l)" -ge 3 ] && break; sleep 0.5; done
  sleep $((5 + r)); $OFF; sleep 1; kill $W 2>/dev/null; wait $W 2>/dev/null
  $ON; for i in $(seq 60); do $VM true 2>/dev/null && break; sleep 2; done
  $VM "cd ~/bench && ./extra.sh power-check rep$r" < ack.txt; rm -f ack.txt
done
