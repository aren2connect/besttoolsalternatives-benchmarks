#!/bin/bash
# Removes all containers of one mode, and the Quadlet file of test 7. usage: MODE=... t7_clean.sh
. "$(dirname "$0")/lib.sh"; clean
[ $P = podman ] && [ -e ~/.config/containers/systemd/q-web.container ] && { systemctl --user stop q-web; rm -f ~/.config/containers/systemd/q-web.container; systemctl --user daemon-reload; }
echo "$MODE left: $($E ps -aq | wc -l)"
