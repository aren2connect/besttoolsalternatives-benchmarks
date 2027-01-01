#!/bin/bash
# Test 10: the 40 commands of commands.txt, one by one. usage: MODE=... t10_commands.sh <short|full>   (full: with docker.io/library/ in front of image names)
. "$(dirname "$0")/lib.sh"; V=$1; clean; $E system prune -af >/dev/null 2>&1; sudo rm -f /tmp/nginx.conf /tmp/mine.tar; $E network rm n1 >/dev/null 2>&1; $E volume rm v1 >/dev/null 2>&1; cd "$HERE/.."; L="$R/10-$MODE-$V-$ROUND.log"; : >"$L"; n=0
grep ^X "$HERE/commands.txt" | while read -r l; do n=$((n+1)); c=$E${l#X}
 [ $V = full ] && c=$(sed -E 's#(^| )(nginx:1|alpine:3)#\1docker.io/library/\2#' <<<"$c")
 case $n in 3) sleep 1;; 11) sleep 2;; esac
 o=$(timeout 60 bash -c "$c" 2>&1 </dev/null); rc=$?; printf '\n#%s rc=%s $ %s\n%s\n' $n $rc "$c" "$(head -c 2500 <<<"$o")" >>"$L"
 out 10-commands.jsonl --argjson n $n --arg c "${l#X }" --arg v $V --argjson rc $rc --arg o "$(tail -c 220 <<<"$o")" '{names:$v,n:$n,command:$c,rc:$rc,output_end:$o}' >/dev/null
done; clean; echo "$MODE $V failed:"; jq -r "select(.mode==\"$MODE\" and .names==\"$V\" and .round==$ROUND and .rc!=0)|\"  \(.n) \(.command) -> \(.output_end|gsub(\"\n\";\" \")|.[-150:])\"" "$R/10-commands.jsonl"
