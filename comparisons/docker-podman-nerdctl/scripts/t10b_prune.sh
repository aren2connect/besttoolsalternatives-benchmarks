#!/bin/bash
# Test 10b, added after test 10: does "system prune" delete a volume that has a name and holds data, but is not in use at that moment?
. "$(dirname "$0")/lib.sh"; clean
for o in "-af" "-af --volumes"; do $E volume create keepme >/dev/null 2>&1; $E run --rm -v keepme:/data $ALPINE sh -c 'echo hi > /data/x'
 $E system prune $o >/dev/null 2>&1 </dev/null; rc=$?; left=$($E volume ls -q | grep -c '^keepme$')
 out 10b-prune.jsonl --arg c "system prune $o" --argjson rc $rc --argjson l $left '{command:$c,rc:$rc,named_volume_still_there:($l==1)}'; done; $E volume rm keepme >/dev/null 2>&1; true
