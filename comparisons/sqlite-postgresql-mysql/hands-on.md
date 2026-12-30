# Hands-on: the exact commands

These are the commands Aren was given for the hands-on part, on the command line of an Ubuntu Server 26.04.1 VM. They came from a prepared guide, so this does not show how easy it is to find your way without help.

## The same SQL in all three

```sql
CREATE TABLE customers (id INTEGER PRIMARY KEY, name VARCHAR(100), city VARCHAR(100));
INSERT INTO customers VALUES (1, 'Anna', 'Utrecht'), (2, 'Bram', 'Gent'), (3, 'Chris', 'Breda');
SELECT * FROM customers;
UPDATE customers SET city = 'Antwerpen' WHERE id = 2;
SELECT * FROM customers WHERE id = 2;
```

And one deliberate typo, to compare the error messages:

```sql
SELEC * FROM customers;
```

## Around the SQL

| | SQLite | PostgreSQL | MySQL |
|---|---|---|---|
| Install | `sudo apt install -y sqlite3` | `sudo apt install -y postgresql` | `sudo apt install -y mysql-server` |
| Version | `sqlite3 --version` | `psql --version` | `mysql --version` |
| Create database | not needed | `sudo -u postgres createdb proef` | `sudo mysql -e "CREATE DATABASE proef"` |
| Open | `sqlite3 proef.db` | `sudo -u postgres psql proef` | `sudo mysql proef` |
| Show tables | `.tables` | `\dt` | `SHOW TABLES;` |
| Leave | `.quit` | `\q` | `exit` |

## Backup and restore

SQLite:

```bash
sqlite3 proef.db ".backup proef-backup.db"
sqlite3 proef-backup.db "SELECT * FROM customers;"
```

PostgreSQL:

```bash
sudo -u postgres pg_dump proef > proef-postgres.sql
sudo -u postgres createdb proef2
sudo -u postgres psql proef2 < proef-postgres.sql
sudo -u postgres psql proef2 -c "SELECT * FROM customers;"
```

MySQL:

```bash
sudo mysqldump proef > proef-mysql.sql
sudo mysql -e "CREATE DATABASE proef2"
sudo mysql proef2 < proef-mysql.sql
sudo mysql proef2 -e "SELECT * FROM customers;"
```

Aren tested the restore of all three.

## Screenshots

Made on 30 December 2026, when we repeated the steps in a database called `demo`. These are not screenshots of Aren's own session.

![Terminal with SQLite: create a table, add two customers, show them, a typo with an arrow under the wrong word, a backup, and the same two customers read from the backup.](images/terminal-sqlite.png)

![Terminal with PostgreSQL: the same steps, with an error message that quotes the wrong word and points at it, and a restore into a second database that shows the same two customers.](images/terminal-postgresql.png)

![Terminal with MySQL: the same steps, with a longer error message that refers to the manual, and a restore into a second database that shows the same two customers.](images/terminal-mysql.png)

## What Aren noticed

| | SQLite | PostgreSQL | MySQL |
|---|---|---|---|
| Install time (one run) | 4 s | 23 s | 36 s |
| Error message for the typo | neat, points at the word | slightly clearer, minimal difference | least precise of the three |
