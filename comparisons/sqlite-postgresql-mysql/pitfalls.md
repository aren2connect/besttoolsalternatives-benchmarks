# Watch out: pitfalls and tips

## We ran into this ourselves

**More cache is not always faster.** We gave every SQLite connection a 64 MB cache. With 64 simultaneous readers that was about six times slower than the default: roughly 6,000 instead of 37,000 page views per second (two short runs each). Change one setting at a time, and measure before and after.

**"database is locked" in SQLite.** SQLite allows one writer at a time. In our first full run, some writes gave up after waiting 10 seconds, almost only with 16 or 64 clients. Use WAL mode, set a busy timeout, keep write transactions short, and let writers take turns inside your app.

**Safe writes depend on your storage, and on how you test it.** Our storage flushed about 126 small writes per second to a new file, but 284 when overwriting an existing one, which is closer to what a database log does. Test your own storage before you blame the database, and do not treat one storage number as a hard limit.

**Short tests mislead.** Some writes took longer than our first 3-second test. Measure longer, repeat it, and show the spread.

**Background updates.** Ubuntu was installing updates just when we wanted to start. Check that nothing else is running before you measure.

**Each command line has its own habits.** The SQL was identical, but we left with `.quit`, `\q` and `exit`. If nothing seems to happen, you may have forgotten the semicolon.

**A copied SQLite file can look healthy and still miss data.** We copied the `.db` file with `cp` while the app was running, ten times. Every copy opened without errors and passed SQLite's integrity check, and every copy missed 9 to 324 confirmed comments. In WAL mode, recent changes can still be in the `-wal` file. Use `.backup` or `VACUUM INTO`.

```bash
sqlite3 app.db ".timeout 10000" ".backup backup.db"
```

**A backup can slow down a small app.** During a proper SQLite backup, our app completed fewer actions for a few seconds, and some writes took about 2 seconds. Run it at a quiet time and give your app a busy timeout.

**After moving to another database, add a row.** Reading worked, and every row was identical. Adding a comment to PostgreSQL still failed, because the ID counter did not know about the imported rows. After a CSV import, this fixed it; repeat it for every table with automatic numbering:

```sql
SELECT setval(pg_get_serial_sequence('comments', 'id'), (SELECT MAX(id) FROM comments));
```

**Do not trust the exit code of a migration.** `psql` and `pgloader` both ended with exit code 0 while rows were missing. Read the output, and compare the number of rows, or better, a checksum. With `psql`, add `-v ON_ERROR_STOP=1`.

**SQLite may contain values that other databases refuse.** Our test table held the text `twelve` in a number column, 30 February, and broken JSON. SQLite stored it all; PostgreSQL and MySQL refused it. Check your data before you move.

**An index only helps if it is used.** MySQL ignored our JSON index, because the connection from our Go program used a different collation than the server: 64 ms instead of 1.1 ms. Check with `EXPLAIN`.

## General advice

**A backup is only good once a restore has been proven to work.** Restore it to a second database and check the contents.

**Do not switch off safety to win a benchmark.** Settings such as `fsync=off` (PostgreSQL), `synchronous=OFF` (SQLite) or `innodb_flush_log_at_trx_commit=0` (MySQL) can be faster, but can cost you data after a power failure.

**Choose deliberately.** Basic SQL is largely the same, but details, administration and tools differ. Switching later is possible, but takes time and testing.
