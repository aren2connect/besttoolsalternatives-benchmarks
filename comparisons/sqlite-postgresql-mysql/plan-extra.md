# Plan for the additional tests

Written on 29 December 2026, before the first measurement of these tests. Changes made afterwards are in the [changelog](changelog.md).

All tests use the same VM, versions and safe settings as the speed test. We report every repeat, including failures.

## 1. Crash and recovery

Eight clients save rows as fast as they can. The test program records a row only after the database has confirmed it.

- **Process killed:** 5 times per database. For PostgreSQL and MySQL we kill the server with `SIGKILL`. SQLite has no server, so there we kill the app.
- **VM switched off hard:** 5 times, with all three databases writing at the same moment. The list of confirmed rows is kept outside the VM.
- **Pass:** no confirmed row is missing, the row count matches the counter that is updated in the same transaction, and the database's own integrity check is clean.
- **Also reported:** time until the database answers again.
- **Limit:** switching off a VM is not the same as cutting the power of the physical server. The host keeps running and can still finish writes it had already accepted.

## 2. Backup under load

Four clients, 10% writes, 100,000 posts. Two loads: **calm** (200 actions per second) and **full speed**. Five repeats.

| Database | Method |
|---|---|
| SQLite | `.backup`, and `VACUUM INTO` |
| SQLite | copying only the `.db` file with `cp`, as an example of what not to do |
| PostgreSQL | `pg_dump -Fc` |
| MySQL | `mysqldump --single-transaction` |

- **Pass:** the backup finishes within 120 seconds, can be restored, passes the integrity check, contains everything confirmed before the backup started, and is consistent (the comment counters add up to the number of comments).
- **Also reported:** duration, size, restore time, and the effect on the running app compared with the same load without a backup.

## 3. Migration from SQLite

To PostgreSQL and to MySQL, with the same 610,000 rows plus a small table of awkward values.

- Feeding the output of `.dump` straight into the other database.
- PostgreSQL only: `pgloader`.
- Creating the tables first, then importing CSV files.
- **Pass:** a checksum over all rows is the same on both sides, and the app can add a new row afterwards.
- **Also reported:** errors, manual steps, and what happens to each awkward value.

## 4. Reports, search and JSON

100,000 posts, 500,000 comments, and 100,000 documents with text and JSON. Five rounds with a rotating order and 10 measurements per query per round.

- Two reports, text search with and without a full-text index, and a JSON filter with and without an index.
- **Pass:** all three return the same answer. If not, we do not compare the times.

## 5. Dataset larger than memory

5,000,000 posts and 25,000,000 comments, on a VM with 8 GB of memory. Read only and 10% writes, with 1, 4 and 64 clients, five repeats.

- Only one database fits on the disk at a time, so the order cannot rotate.
- The storage server's own data cache is switched off for this VM during the test, so reads really come from the SSDs.
- Posts are picked evenly at random. That is the worst case for a cache; real sites have popular pages.

## 6. Memory

Memory used by the database processes with 0 and with 64 open connections.
