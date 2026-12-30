# SQLite vs PostgreSQL vs MySQL

**Question:** when is SQLite enough, and when do you need a database server?

> Draft. All measurements are done; the results are being reviewed.

- [hands-on.md](hands-on.md): the exact commands of the hands-on part
- [pitfalls.md](pitfalls.md): what to watch out for
- [plan-extra.md](plan-extra.md): the plan for the additional tests, written beforehand
- [changelog.md](changelog.md): what we changed along the way, and why
- [results/](results/): raw output of every benchmark run

## Test environment

| | |
|---|---|
| VM | Ubuntu Server 26.04.1, 4 CPU cores, 8 GB RAM |
| Host | AMD Ryzen 7 5700X, 125 GB RAM, TrueNAS, shared with other services |
| Storage | SATA SSDs in a ZFS mirror |
| Versions | SQLite 3.46.1, PostgreSQL 18.7, MySQL 8.4.13, all from the Ubuntu repositories |

## Speed test

The test imitates a small web app with 10,000 users, 100,000 posts and 500,000 comments.

- **Read:** open a post page (3 queries).
- **Write:** add a comment and update the counter (2 statements in 1 transaction).
- **Mixes:** 0%, 10% and 100% writes, with 1, 4, 16 and 64 simultaneous clients.
- **Repeats:** 5, with a rotating order. Each run lasts 20 seconds (8 for read-only) after a 5-second warm-up.
- Only the database under test is running. All three are set to confirm a write only after flushing it to storage.
- `sqlite-queue` is the same SQLite database, but the app lets writers take turns.

The program generates the same data for each database, so the data itself is not in this repository.

## Results

From the final run, [`results/2026-12-29-1737-full`](results/2026-12-29-1737-full/): completed actions per second, median of five repeats, with the lowest and highest in brackets, rounded to whole actions.

![Bar charts of completed actions per second. With 1 client, SQLite reads fastest (16,111) and ties with PostgreSQL on only writes (186 each). With 4 and 64 clients, SQLite still reads fastest, but PostgreSQL leads as soon as there are writes: 3,735 against 1,458 for SQLite with 4 clients and 10% writes, and 13,414 against 1,206 with 64 clients.](images/overview.png)

**Read only**

![Line chart of pages read per second with 1 to 64 clients. SQLite is highest at every point and ends at 38,289, PostgreSQL at 15,609 and MySQL at 10,385.](images/read-only.png)

| Clients | SQLite | SQLite with writer queue | PostgreSQL | MySQL |
|---:|---:|---:|---:|---:|
| 1 | 16,111 (15,416–17,064) | 15,323 (14,779–16,341) | 5,166 (4,827–5,350) | 3,145 (3,123–3,185) |
| 4 | 55,554 (54,012–59,694) | 52,953 (50,710–60,119) | 12,549 (11,500–13,669) | 8,199 (8,172–8,448) |
| 16 | 47,405 (39,127–48,171) | 46,712 (45,114–48,416) | 16,796 (16,625–17,888) | 10,479 (9,928–10,913) |
| 64 | 38,289 (38,194–40,933) | 39,643 (34,888–44,174) | 15,609 (15,030–16,512) | 10,385 (9,674–10,985) |

**10% writes**

![Line chart of actions per second with 10% writes. PostgreSQL rises to 13,414 at 64 clients and MySQL to 6,589, while SQLite stays roughly flat and ends at 1,206.](images/mixed-10-percent-writes.png)

| Clients | SQLite | SQLite with writer queue | PostgreSQL | MySQL |
|---:|---:|---:|---:|---:|
| 1 | 1,425 (1,262–1,849) | 1,434 (1,300–2,062) | 1,180 (578–1,227) | 478 (392–499) |
| 4 | 1,458 (1,221–1,624) | 1,647 (1,276–1,916) | 3,735 (3,621–4,834) | 989 (842–1,035) |
| 16 | 1,455 (1,262–1,557) | 1,602 (1,523–2,008) | 11,038 (9,037–11,564) | 2,852 (2,031–3,784) |
| 64 | 1,206 (928–1,364) | 1,685 (1,511–1,905) | 13,414 (12,686–14,563) | 6,589 (5,987–7,085) |

**Only writes**

![Line chart of comments saved per second. At 64 clients PostgreSQL reaches 5,325, MySQL 1,048 and SQLite 161.](images/only-writes.png)

| Clients | SQLite | SQLite with writer queue | PostgreSQL | MySQL |
|---:|---:|---:|---:|---:|
| 1 | 186 (172–206) | 147 (129–169) | 186 (152–216) | 59 (55–64) |
| 4 | 182 (139–209) | 171 (161–188) | 388 (306–421) | 124 (100–130) |
| 16 | 143 (129–172) | 163 (155–195) | 1,552 (1,313–1,885) | 354 (298–397) |
| 64 | 161 (148–232) | 174 (171–205) | 5,325 (4,804–6,285) | 1,048 (683–1,254) |

**What we take from this**

- **One client:** SQLite read about three times as fast as PostgreSQL. It runs inside the app, while the other two answer over a local network connection. With writes, we call SQLite and PostgreSQL a tie. With 10% writes SQLite was ahead in the final run, but in the earlier full run they were practically equal (1,240 and 1,209), and `sqlite` and `sqlite-queue`, which do the same work with one client, also differed by about 20% on writes. MySQL was slower.
- **From 4 clients that also write:** PostgreSQL was clearly faster (3,735 against 1,458 actions per second with 10% writes). SQLite allows one writer at a time and did not speed up with more clients. Slower does not mean unusable: SQLite still completed over 1,000 actions per second.
- **Only reading:** SQLite was the fastest at every number of clients.
- **Errors:** SQLite returned "database is locked" 284 times in total, only in runs with writes and 4 or more clients. With the writer queue there were none, and PostgreSQL and MySQL had no errors either.
- A client here sends its next action immediately, without pausing. 64 clients is therefore much heavier than 64 people browsing a site.

![Two bar charts for SQLite with 64 clients and 10% writes. A writer queue raises completed actions per second from 1,206 to 1,685 and lowers the time within which 99% of writes finished from 5,681 to 1,904 ms.](images/writer-queue.png)

**Slowest writes**

![Bar chart of the time within which 99% of the writes in a run finished, median of five runs, with 16 clients and 10% writes: PostgreSQL 44 ms, MySQL 262 ms, SQLite with writer queue 457 ms, SQLite 2,150 ms.](images/response-times.png)

These are the p99 values per run, and then the median of the five runs. All response times are in [`summary.txt`](results/2026-12-29-1737-full/summary.txt).

## Loading the data

Loading the 610,000 rows and building the indexes happened once per full run. MySQL took longest in all three full runs. SQLite and PostgreSQL swapped places, so we name no winner between them.

| Full run | SQLite | PostgreSQL | MySQL |
|---|---:|---:|---:|
| First | 4.7 s | 10.6 s | 33.6 s |
| Second | 7.4 s | 5.9 s | 29.8 s |
| Final | 5.4 s | 9.5 s | 24.9 s |

## Storage

Before each repeat we checked how many small writes per second the storage could safely flush: 88 to 129 in the final run. SQLite and PostgreSQL reached 186 saved comments per second with one client, which looks impossible. The difference is the file: that check keeps growing a new file, while databases mostly overwrite log files that already exist. A separate check afterwards ([`storage-check.sh`](storage-check.sh), [results](results/storage-check.txt)) gave a median of 126 per second for a new file and 284 for overwriting. So do not read the first number as a hard limit for a database. With several clients, PostgreSQL and MySQL can also save multiple transactions in one flush.

## Crash and recovery

Eight clients saved rows as fast as they could. We wrote down a row only after the database had confirmed it, and then pulled the plug on the database.

| | SQLite | PostgreSQL | MySQL |
|---|---:|---:|---:|
| Process killed 5 times: confirmed rows | 4,543 | 30,247 | 6,695 |
| VM switched off hard 5 times: confirmed rows | 1,521 | 21,006 | 5,030 |
| Confirmed rows lost | **0** | **0** | **0** |
| Data consistent and integrity check clean | 10 of 10 | 10 of 10 | 10 of 10 |
| Answering again after a killed process, including starting the service | 0.03 s (0.03–1.26) | 2.6 s (2.5–5.1) | 2.2 s (1.7–5.3) |

The numbers of rows differ because the databases write at different speeds; they are not a score. Switching off a VM is not the same as cutting the power of the physical server: the host kept running.

## Backup while the app is running

Four clients, 10% writes, at two loads: calm (200 actions per second) and full speed. A backup passes if it can be restored, is consistent, and contains everything that was confirmed before it started.

| Method | Passed | Duration, calm / full | Size | Restore, calm / full |
|---|---:|---:|---:|---:|
| SQLite `.backup` | 10 of 10 | 3.2 s / 10.5 s | 171 MB | none needed |
| SQLite `VACUUM INTO` | 10 of 10 | 2.3 s / 2.2 s | 170 MB | none needed |
| SQLite, `cp` of only the `.db` file | **0 of 10** | 0.06 s / 0.06 s | 172 MB | none needed |
| PostgreSQL `pg_dump -Fc` | 10 of 10 | 5.5 s / 5.6 s | 30 MB, compressed | 5.4 s / 7.3 s |
| MySQL `mysqldump --single-transaction` | 10 of 10 | 1.0 s / 1.0 s | 147 MB | 22 s / 24 s |

![Bar chart of confirmed comments missing from ten SQLite copies made with cp: between 9 and 324 were missing every time. The four proper backup methods missed none.](images/backup-missing.png)

- **The copied files looked fine.** `cp` gave no error, SQLite's own integrity check said `ok`, and the counters added up. Still, 9 to 324 confirmed comments were missing each time. In WAL mode the newest changes can still be in a second file next to the database.
- **A proper SQLite backup slowed the app down for a few seconds.** At the calm load, it completed 131 (`.backup`) or 122 (`VACUUM INTO`) actions per second instead of 200, and the slowest 1% of writes took about 2 seconds or more.
- **At the calm load, PostgreSQL and MySQL kept completing about 200 actions per second.** At full speed, our "with" and "without" measurements varied too much to say what a backup costs them.

## Moving from SQLite to a server

The same 610,000 rows, plus a small table with awkward values.

| Route | PostgreSQL | MySQL |
|---|---|---|
| Feed the output of `.dump` straight in | failed | failed; ignoring errors was not finished after 120 s |
| `pgloader` | 5.7 s (5.2–6.7), all rows identical | not applicable |
| Create the tables first, then import CSV | 5.2 s (4.2–5.6), all rows identical | 23 s (22–28), all rows identical |
| Adding a new row afterwards | **failed after both routes** | worked |

The failed dumps were tried once, the other routes five times. "Identical" means that a checksum over all rows was the same on both sides.

- **Test adding a row, not just reading.** After the CSV import, PostgreSQL's ID counter still started at 1, so the first new comment failed with a duplicate key. Updating the counter with `setval` fixed it. After `pgloader`, the `id` column had no automatic numbering at all.
- **Exit code 0 does not mean success.** `psql` reported 0 after the failed dump. `pgloader` reported 0 while only 1 of the 11 awkward rows had arrived; its summary did show the errors.

SQLite accepted every awkward value, because it does not enforce column types by default. (`STRICT` tables do enforce them; we did not test those.)

| Value that SQLite had stored | PostgreSQL | MySQL |
|---|---|---|
| The text `twelve` in a number column | rejected | rejected |
| Text longer than `VARCHAR(10)` | rejected | rejected |
| 30 February | rejected | rejected |
| Broken JSON | rejected | rejected |
| 19.999 in a column with two decimals | rounded to 20.00 | rounded to 20.00 |
| 2 in a boolean column | rejected | stored as 2 |
| Accents, emoji, empty text, NULL, a very large number | fine | fine |

## Reports, search and JSON

One query at a time, on 100,000 posts, 500,000 comments and 100,000 documents. Median of five rounds in milliseconds, lower is better. All three returned the same answers.

![Bar charts of two reports. Comments per day: PostgreSQL 50 ms, SQLite 101 ms, MySQL 104 ms. Top 10 authors: PostgreSQL 74 ms, SQLite 331 ms, MySQL 440 ms.](images/reports.png)

| | SQLite | PostgreSQL | MySQL |
|---|---:|---:|---:|
| Report: comments per day | 101 (99–105) | 50 (48–59) | 104 (97–108) |
| Report: top 10 authors | 331 (314–341) | 74 (73–78) | 440 (424–491) |
| Search one word, no index | 35 (34–35) | 74 (71–80) | 221 (217–234) |
| Search one word, full-text index | 0.04 (0.04–0.05) | 0.15 (0.13–0.18) | 0.64 (0.57–0.73) |
| Search two words, full-text index | 0.25 (0.23–0.27) | 0.23 (0.21–0.26) | 3.3 (3.1–3.8) |
| JSON filter, no index | 26 (25–27) | 15 (14–16) | 54 (52–54) |
| JSON filter, index | 0.75 (0.71–0.95) | 0.36 (0.33–0.47) | 1.1 (1.0–1.3) |

- **An index matters more than the choice of database here.** With the right index, the median of every search and JSON filter was below 4 ms in all three.
- **MySQL first ignored our JSON index.** The connection from our Go program used a different collation (rules for comparing text) than the server, and the filter took 64 ms (63–65). With the server's own collation it took 1.1 ms. The table shows the repeat with the right setting; both are in [`json-mysql.jsonl`](results/2026-12-29-extra/json-mysql.jsonl).

## Memory

![Bar chart of memory in use with 64 open connections: SQLite 22 MB, PostgreSQL 183 MB, MySQL 701 MB.](images/memory.png)

| Open connections | SQLite (inside the app) | PostgreSQL | MySQL |
|---:|---:|---:|---:|
| 0 | 7 MB (7–7) | 82 MB (82–82) | 666 MB (662–833) |
| 64 | 22 MB (22–23) | 183 MB (182–183) | 701 MB (698–866) |

Median of five rounds, measured right after starting, with the settings of our test (PostgreSQL and MySQL may both use 2 GB for their own cache). In use, that grows. For SQLite this is the whole test program, including the database.

## A database larger than memory

5 million posts and 25 million comments: 8 to 10 GB of data, on a VM with 8 GB of memory. The cache of the storage server was switched off for this VM. Completed actions per second, median of five repeats, with the lowest and highest in brackets.

![Bar charts of completed actions per second with 10% writes on a large database. 1 client: SQLite 550, PostgreSQL 284, MySQL 188. 4 clients: SQLite 928, PostgreSQL 632, MySQL 429. 64 clients: SQLite 620, PostgreSQL 1,443, MySQL 1,460.](images/large-database.png)

| Clients | SQLite | PostgreSQL | MySQL |
|---|---:|---:|---:|
| Read only, 1 | 194 (167–198) | 157 (156–165) | 164 (99–173) |
| Read only, 4 | 1,011 (983–1,065) | 965 (769–987) | 1,244 (1,028–1,339) |
| Read only, 64 | 6,740 (6,525–7,002) | 2,782 (2,234–3,099) | 3,521 (3,396–3,704) |
| 10% writes, 1 | 550 (516–597) | 284 (281–302) | 188 (158–206) |
| 10% writes, 4 | 928 (743–950) | 632 (559–692) | 429 (193–509) |
| 10% writes, 64 | 620 (531–756) | 1,443 (1,238–1,602) | 1,460 (1,254–1,528) |

With a writer queue, SQLite completed 1,190 (1,083–1,408) actions per second at 64 clients and 10% writes, against 620 without. Loading the data once took 279 s for SQLite, 529 s for PostgreSQL and 976 s for MySQL.

- **Everything became much slower.** With 64 clients that only read, PostgreSQL went from 15,609 to 2,782 actions per second.
- **SQLite did better here than we expected.** With 10% writes, it was ahead with 1 and 4 clients. Its database was also the smallest, 8.3 GB, so the largest part could stay in memory.
- **With 64 clients and 10% writes, PostgreSQL and MySQL were equally fast.** SQLite without a queue was clearly slower and returned "database is locked" 28 times.
- **Treat this as an indication.** We did this test once, with five repeats, and one database after the other. Memory was still filling up during each repeat, and we ran read-only first. So compare the databases within a row, not the rows with each other.
- **Memory settings matter.** MySQL first had 2 GB for its own cache and could hardly use the rest. This table shows the repeat with 5 GB; the first results were lower in every row and are in [`large.jsonl`](results/2026-12-29-extra/large.jsonl). SQLite and PostgreSQL could also use the free memory of the operating system.

## Run it yourself

Use a disposable Ubuntu 26.04 VM. The script installs packages, restarts PostgreSQL and MySQL, and replaces any database and user called `bench`.

```bash
./run.sh smoke   # quick check that everything works
./run.sh full    # roughly an hour and a half

./extra.sh crash        # also: backup, migrate, report, json-mysql, memory
POSTS=5000000 ./extra.sh large
POSTS=5000000 ./extra.sh large-mysql
```

The power-off test needs a second computer that can switch the VM off and on; see [`crash-power.sh`](crash-power.sh).

The charts are made from the raw results with `python3 make-charts.py <path to Chrome or Edge>`.

## Limits

- The test program and the database run on the same machine, so network delay to a separate database server is not included.
- In the speed test, the dataset fits in memory. The large dataset was tested separately, and less extensively.
- We did not test replication, managed cloud databases, or a power cut of the physical server.
- We did not tune each database to its limit. A specialist could get more out of all three.
