# Changelog

On 29 December 2026, unless stated otherwise.

1. **Pilot** (`results/2026-12-29-1039-pilot`): 3-second runs. Writes varied too much, and actions that finished after the window were not counted. Do not use these numbers.
2. **First full run** (`results/2026-12-29-1048-full`): longer runs, slow actions now counted. SQLite had a 64 MB cache per connection, which slowed it down with many readers. Superseded.
3. **Cache check** (`results/sqlite-cache-check.txt`): confirmed the cache problem. We went back to the default.
4. **Writer queue** (`results/sqlite-queue-check.txt`): added `sqlite-queue`, in which the app lets writers take turns.
5. **Second full run** (`results/2026-12-29-1552-full`): default SQLite cache, `sqlite-queue` added, started after the hands-on part on the same VM. All 240 measurements completed. During repeats 4 and 5, other services on the same host (mainly media processing) used clearly more CPU, and all databases became slower, even when only reading. We kept all five repeats. Superseded by the third run.
6. **Third full run:** the same test, with two background services on the host (Tdarr and NZBGet) paused; other services, including Plex, kept running. Every measurement now has a time stamp. We decided before the start that this is the final run, with all five repeats included, whatever the outcome. **Final run** (`results/2026-12-29-1737-full`): all 240 measurements completed, and the load on the host stayed steady. The medians lead to the same conclusions as the second run.
7. **After a review:** no measurements were changed or repeated.
   - `summary.txt` of the final run was rebuilt from `runs.jsonl`. It now rounds to whole actions instead of cutting off decimals, like the tables and charts. Older summaries still cut off.
   - We replaced the home folder name in the `fio` files with `~`, and removed file listings and memory output from `sqlite-cache-check.txt`.
   - We added a storage check, because our first one seemed to contradict the database results.

8. **Additional tests** (`results/2026-12-29-extra`): crash, backup, migration, reports, memory and a large dataset, following [plan-extra.md](plan-extra.md), which was written before the first measurement.
   - Switching off the VM damaged two of our own result files, `crash.jsonl` and `power-check.jsonl`, because they had just been written by ordinary scripts. The databases were fine. We restored both files completely from the output that had also been saved on another computer.
   - Right after such a restart, the clock of the VM was one hour ahead. Time stamps in `power-check.jsonl` are therefore an hour late.
9. **Corrections on 30 December 2026.**
   - *JSON index:* MySQL did not use its index, because our Go program connected with a different collation than the server. We repeated the index queries five times with both settings (`json-mysql.jsonl`). The original numbers are still in `report.jsonl`.
   - *Large dataset:* MySQL had a 2 GB cache of its own, while SQLite and PostgreSQL could also use the free memory of the operating system. We repeated the MySQL part with 5 GB (`large-mysql.jsonl`). The original numbers are in `large.jsonl`.
   - *Memory:* our first count for PostgreSQL also included our own test program. We measured all three again (`memory.jsonl`); the first count is in `memory-first.jsonl`.
   - After a second review: we explained the tie between SQLite and PostgreSQL better, and replaced an incomplete copy of `memory.jsonl` with the full file of five rounds. The memory chart had been drawn from the incomplete copy.

The folders ending in `-smoke` are runs of a few seconds that only check whether everything works.
