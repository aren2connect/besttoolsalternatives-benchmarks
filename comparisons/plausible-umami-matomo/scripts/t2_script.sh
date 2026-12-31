# Test 2: what does the tracker add to a page? New browser each time, 5 runs. Compared with the same page without a tracker.
. ~/b/lib.sh; V=(plausible umami matomo)
for r in 1 2 3 4 5; do for k in 0 1 2; do t=${V[$(((k+r-1)%3))]}; only $t; pwrun /t/weight.py $t | sed "s/^{/{\"run\":$r,/" | tee -a $R/2-script.jsonl; done; done
