# Runs test 4 on a 2 GB and then a 1 GB server without anyone watching: small_boot.sh start [try]; afterwards the server boots normally again.
S=/home/tester/b/small.state; G=/etc/default/grub.d/zz-mem.cfg
next(){ if [ -n "$1" ]; then echo "GRUB_CMDLINE_LINUX_DEFAULT=\"\$GRUB_CMDLINE_LINUX_DEFAULT mem=$1 crashkernel=0M\"" | sudo tee $G >/dev/null; else sudo rm -f $G; fi; sudo update-grub >/dev/null 2>&1; }
if [ "$1" = start ]; then echo "2G $2" > $S; printf '[Unit]\nAfter=docker.service network-online.target\nWants=network-online.target\n[Service]\nType=exec\nUser=tester\nEnvironment=HOME=/home/tester\nExecStart=/bin/bash /home/tester/b/small_boot.sh\n[Install]\nWantedBy=multi-user.target\n' | sudo tee /etc/systemd/system/smallboot.service >/dev/null; sudo systemctl daemon-reload; sudo systemctl enable -q smallboot; next 2G; sudo reboot; exit; fi
read p m < $S; L=/home/tester/b/r; cd ~/b; echo "small phase $p start $(date +%FT%T) $(awk '/MemTotal/{print int($2/1024)}' /proc/meminfo) MB" >> $L/times.log
# the next step is set first, so that a reset after a hang continues with it
case $p in 2G) echo "1G $m" > $S; next 1G;; 1G) echo "end $m" > $S; next "";; end) sudo systemctl disable -q smallboot; echo "small phase end, normal again" >> $L/times.log; [ -f after_small.sh ] && sudo systemd-run -q --unit=m11 --uid=tester --gid=tester --setenv=HOME=/home/tester bash /home/tester/b/after_small.sh; exit;; esac
sleep 15; [ "$m" = try ] && free -m >> $L/try-small.log || bash t4_small.sh > $L/t4-$p.log 2>&1
echo "small phase $p done $(date +%FT%T)" >> $L/times.log; sudo reboot
