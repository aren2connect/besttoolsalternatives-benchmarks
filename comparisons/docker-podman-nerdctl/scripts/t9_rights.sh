#!/bin/bash
# Test 9: who is root in the container on the server, and what can it read in a shared folder. Normal settings only.
. "$(dirname "$0")/lib.sh"; clean; D=/srv/t9; sudo mkdir -p $D; echo root-only | sudo tee $D/root-file >/dev/null; sudo chmod 600 $D/root-file; sudo chmod 777 $D
$E run -d --name r1 -v $D:/m $ALPINE sleep 1000 >/dev/null; pid=$($E inspect -f '{{.State.Pid}}' r1)
user=$(ps -o user= -p $pid | tr -d ' '); [ "$user" = "$(id -un "${SUDO_USER:-$(id -un)}")" ] && user="normal user"
read_=$($E exec r1 cat /m/root-file 2>&1 | grep -v level= | head -1); $E exec r1 touch /m/made; own=$(stat -c %U $D/made)
[ "$own" != root ] && own="normal user"
caps=$($E exec r1 awk '/CapEff/{print $2}' /proc/1/status); sec=$($E exec r1 awk '/^Seccomp:/{print $2}' /proc/1/status); aa=$(sudo cat /proc/$pid/attr/current | tr -d '\0'); nnp=$($E exec r1 awk '/NoNewPrivs/{print $2}' /proc/1/status)
out 9-rights.jsonl --arg u "$user" --arg r "$read_" --arg o "$own" --argjson c $(python3 -c "print(bin(int('$caps',16)).count('1'))") --arg s "$sec" --arg a "$aa" --arg n "$nnp" '{root_in_container_is:$u,reads_root_only_file:$r,new_file_owned_by:$o,capabilities:$c,seccomp:$s,apparmor:$a,no_new_privs:$n}'
clean; sudo rm -r $D
