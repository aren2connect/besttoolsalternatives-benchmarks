// Extra modes for the additional tests: crash, verify, digest, docs, report, hold.
package main

import (
	"bufio"
	"context"
	"crypto/sha256"
	"database/sql"
	"encoding/hex"
	"fmt"
	"math/rand"
	"os"
	"sort"
	"strings"
	"sync"
	"sync/atomic"
	"time"
)

var stoppedAt atomic.Int64 // set when the -stop file appears

func watchStop(path string) {
	for {
		if _, err := os.Stat(path); err == nil {
			stoppedAt.Store(time.Now().UnixNano())
			return
		}
		time.Sleep(50 * time.Millisecond)
	}
}

func must(d *sql.DB, stmts ...string) {
	for _, s := range stmts {
		_, err := d.Exec(s)
		if err != nil {
			die(fmt.Errorf("%w in %.120s", err, s))
		}
	}
}

func one(d *sql.DB, s string, args ...any) int64 {
	var n sql.NullInt64
	die(d.QueryRow(q(s), args...).Scan(&n))
	return n.Int64
}

// crash: every client saves rows and prints "client seq" only after the commit was confirmed.
func crashInit(d *sql.DB) {
	must(d, "DROP TABLE IF EXISTS crash_rows", "DROP TABLE IF EXISTS crash_count",
		"CREATE TABLE crash_rows (client INT NOT NULL, seq INT NOT NULL, body VARCHAR(200) NOT NULL, PRIMARY KEY (client, seq))",
		"CREATE TABLE crash_count (client INT NOT NULL PRIMARY KEY, n INT NOT NULL)")
	for i := 0; i < *clients; i++ {
		_, err := d.Exec(q("INSERT INTO crash_count VALUES (?, 0)"), i)
		die(err)
	}
}

func crashWrite(d *sql.DB) {
	var wg sync.WaitGroup
	for i := 0; i < *clients; i++ {
		wg.Add(1)
		go func() {
			defer wg.Done()
			c, err := d.Conn(context.Background())
			die(err)
			for seq := 1; ; seq++ {
				tx, err := c.BeginTx(context.Background(), nil)
				if err == nil {
					_, err = tx.Exec(q("INSERT INTO crash_rows VALUES (?, ?, ?)"), i, seq, strings.Repeat("x", 120))
				}
				if err == nil {
					_, err = tx.Exec(q("UPDATE crash_count SET n = n + 1 WHERE client = ?"), i)
				}
				if err == nil {
					err = tx.Commit()
				}
				if err != nil {
					fmt.Fprintln(os.Stderr, "client", i, "stopped:", err)
					return
				}
				os.Stdout.WriteString(fmt.Sprintf("%s %d %d\n", *db, i, seq))
			}
		}()
	}
	wg.Wait()
}

// crashCheck reads the confirmed rows from stdin and compares them with the database.
func crashCheck(d *sql.DB) {
	start := time.Now()
	rows, err := d.Query("SELECT client, seq FROM crash_rows")
	die(err)
	first := time.Since(start).Seconds()
	have := map[[2]int]bool{}
	for rows.Next() {
		var k [2]int
		die(rows.Scan(&k[0], &k[1]))
		have[k] = true
	}
	die(rows.Err())
	confirmed, missing := 0, 0
	sc := bufio.NewScanner(os.Stdin)
	for sc.Scan() {
		var name string
		var k [2]int
		if n, _ := fmt.Sscanf(sc.Text(), "%s %d %d", &name, &k[0], &k[1]); n != 3 || name != *db {
			continue
		}
		confirmed++
		if !have[k] {
			missing++
		}
	}
	counter := one(d, "SELECT SUM(n) FROM crash_count")
	out(map[string]any{"mode": "crashcheck", "confirmed": confirmed, "missing": missing, "rows": len(have),
		"unconfirmed_but_saved": len(have) - confirmed + missing, "counter": counter,
		"consistent": counter == int64(len(have)), "first_query_s": round(first)})
}

// verify: comment_count is updated in the same transaction as the comment, so the totals must match.
func verify(d *sql.DB) {
	c, s := one(d, "SELECT COUNT(*) FROM comments"), one(d, "SELECT SUM(comment_count) FROM posts")
	out(map[string]any{"mode": "verify", "comments": c, "counter": s, "posts_rows": one(d, "SELECT COUNT(*) FROM posts"),
		"users_rows": one(d, "SELECT COUNT(*) FROM users"), "consistent": c == s})
}

// digest: one checksum per table over all rows in id order.
func digest(d *sql.DB) {
	res := map[string]any{"mode": "digest"}
	for _, t := range [][2]string{{"users", "id, name, email"}, {"posts", "id, user_id, title, body, created_at, comment_count"}, {"comments", "id, post_id, user_id, body, created_at"}} {
		rows, err := d.Query("SELECT " + t[1] + " FROM " + t[0] + " ORDER BY id")
		die(err)
		cols, _ := rows.Columns()
		v, p := make([]sql.NullString, len(cols)), make([]any, len(cols))
		for i := range v {
			p[i] = &v[i]
		}
		h, n := sha256.New(), 0
		for rows.Next() {
			die(rows.Scan(p...))
			for _, x := range v {
				fmt.Fprintf(h, "%t:%d:%s;", x.Valid, len(x.String), x.String)
			}
			n++
		}
		die(rows.Err())
		res["sum_"+t[0]] = fmt.Sprintf("%d %s", n, hex.EncodeToString(h.Sum(nil))[:16])
	}
	out(res)
}

// docs: text and JSON documents for the search and JSON tests.
func word(n int) string {
	const c, v = "bdfgklmnprstvz", "aeiou"
	var b strings.Builder
	for i := 0; i < 3; i++ {
		b.WriteByte(c[n%len(c)])
		n /= len(c)
		b.WriteByte(v[n%len(v)])
		n /= len(v)
	}
	return b.String() + "x" // no stop words, no plurals, all 7 letters
}

func docs(d *sql.DB) {
	js := map[string]string{"sqlite": "BLOB", "postgres": "JSONB", "mysql": "JSON"}[*db]
	val := map[string]string{"sqlite": "(?, ?, jsonb(?))", "postgres": "(?, ?, ?)", "mysql": "(?, ?, ?)"}[*db]
	must(d, "DROP TABLE IF EXISTS docs", "CREATE TABLE docs (id INTEGER PRIMARY KEY, body TEXT NOT NULL, data "+js+" NOT NULL)")
	r := rand.New(rand.NewSource(*seed))
	z := rand.NewZipf(r, 1.1, 10, 19999)
	start := time.Now()
	for i := 0; i < *posts; {
		tx, err := d.Begin()
		die(err)
		for k := 0; k < 50 && i < *posts; k++ {
			var args []any
			n := 0
			for ; n < 100 && i < *posts; n++ {
				i++
				w := make([]string, 60)
				for j := range w {
					w[j] = word(int(z.Uint64()))
				}
				args = append(args, i, strings.Join(w, " "), fmt.Sprintf(`{"country":"c%d","plan":"%s","score":%d,"tags":["t%d","t%d"]}`,
					r.Intn(200), []string{"free", "pro", "team"}[r.Intn(3)], r.Intn(1000), r.Intn(50), r.Intn(50)))
			}
			_, err := tx.Exec(q("INSERT INTO docs VALUES "+strings.TrimSuffix(strings.Repeat(val+",", n), ",")), args...)
			die(err)
		}
		die(tx.Commit())
	}
	must(d, map[string]string{"sqlite": "ANALYZE", "postgres": "VACUUM ANALYZE docs", "mysql": "ANALYZE TABLE docs"}[*db])
	out(map[string]any{"mode": "docs", "rows": *posts, "seconds": round(time.Since(start).Seconds())})
}

func textIndex(d *sql.DB) {
	t := time.Now()
	must(d, map[string][]string{
		"sqlite":   {"DROP TABLE IF EXISTS docs_fts", "CREATE VIRTUAL TABLE docs_fts USING fts5(body, content='docs', content_rowid='id')", "INSERT INTO docs_fts(docs_fts) VALUES('rebuild')"},
		"postgres": {"CREATE INDEX docs_text ON docs USING gin (to_tsvector('simple', body))"},
		"mysql":    {"CREATE FULLTEXT INDEX docs_text ON docs (body)"},
	}[*db]...)
	a := time.Since(t).Seconds()
	t = time.Now()
	must(d, map[string]string{
		"sqlite":   "CREATE INDEX docs_country ON docs (data ->> '$.country')",
		"postgres": "CREATE INDEX docs_country ON docs ((data ->> 'country'))",
		"mysql":    "CREATE INDEX docs_country ON docs ((CAST(data ->> '$.country' AS CHAR(20)) COLLATE utf8mb4_bin))",
	}[*db])
	b := time.Since(t).Seconds()
	must(d, map[string]string{"sqlite": "ANALYZE", "postgres": "VACUUM ANALYZE docs", "mysql": "ANALYZE TABLE docs"}[*db])
	out(map[string]any{"mode": "index", "text_index_s": round(a), "json_index_s": round(b)})
}

func report(d *sql.DB) {
	w1, w2 := word(3000), word(40)
	div := "/"
	if *db == "mysql" {
		div = "DIV"
	}
	country := map[string]string{"sqlite": "data ->> '$.country' = 'c17'", "postgres": "data ->> 'country' = 'c17'", "mysql": "CAST(data ->> '$.country' AS CHAR(20)) COLLATE utf8mb4_bin = 'c17'"}[*db]
	score := map[string]string{"sqlite": "data ->> '$.score' >= 500", "postgres": "(data ->> 'score')::int >= 500", "mysql": "data ->> '$.score' >= 500"}[*db]
	type query struct{ name, sql string }
	qs := []query{
		{"report: comments per day", "SELECT created_at " + div + " 86400 AS day, COUNT(*) AS n FROM comments GROUP BY day ORDER BY day"},
		{"report: top 10 authors", "SELECT u.id, SUM(p.comment_count) AS s, COUNT(*) AS n FROM users u JOIN posts p ON p.user_id = u.id JOIN comments c ON c.post_id = p.id GROUP BY u.id ORDER BY s DESC, u.id LIMIT 10"},
	}
	json := "SELECT COUNT(*), MIN(id), MAX(id) FROM docs WHERE " + country + " AND " + score
	if *label == "index" {
		m := map[string]func(a string) string{
			"sqlite": func(a string) string {
				return "SELECT COUNT(*), MIN(rowid), MAX(rowid) FROM docs_fts WHERE docs_fts MATCH '" + a + "'"
			},
			"postgres": func(a string) string {
				return "SELECT COUNT(*), MIN(id), MAX(id) FROM docs WHERE to_tsvector('simple', body) @@ to_tsquery('simple', '" + strings.ReplaceAll(a, " ", " & ") + "')"
			},
			"mysql": func(a string) string {
				return "SELECT COUNT(*), MIN(id), MAX(id) FROM docs WHERE MATCH(body) AGAINST('+" + strings.ReplaceAll(a, " ", " +") + "' IN BOOLEAN MODE)"
			},
		}[*db]
		qs = []query{{"search: one word, index", m(w1)}, {"search: two words, index", m(w1 + " " + w2)}, {"json filter, index", json}}
	} else {
		qs = append(qs, query{"search: one word, no index", "SELECT COUNT(*), MIN(id), MAX(id) FROM docs WHERE body LIKE '%" + w1 + "%'"},
			query{"search: two words, no index", "SELECT COUNT(*), MIN(id), MAX(id) FROM docs WHERE body LIKE '%" + w1 + "%' AND body LIKE '%" + w2 + "%'"},
			query{"json filter, no index", json})
	}
	for _, x := range qs {
		var ms []float64
		var ans string
		for i := -1; i < 10; i++ { // the first one warms up and is not counted
			t := time.Now()
			a := answer(d, x.sql)
			if i >= 0 {
				ms = append(ms, float64(time.Since(t).Microseconds())/1000)
			}
			if ans != "" && a != ans {
				die(fmt.Errorf("answer changed: %s", x.name))
			}
			ans = a
		}
		sort.Float64s(ms)
		h := sha256.Sum256([]byte(ans))
		out(map[string]any{"mode": "report", "query": x.name, "median_ms": round((ms[4] + ms[5]) / 2), "min_ms": ms[0], "max_ms": ms[9],
			"answer": hex.EncodeToString(h[:])[:12], "answer_start": ans[:min(60, len(ans))]})
	}
}

func answer(d *sql.DB, s string) string {
	rows, err := d.Query(s)
	die(err)
	defer rows.Close()
	cols, _ := rows.Columns()
	v, p := make([]sql.NullString, len(cols)), make([]any, len(cols))
	for i := range v {
		p[i] = &v[i]
	}
	var b strings.Builder
	for rows.Next() {
		die(rows.Scan(p...))
		for _, x := range v {
			b.WriteString(x.String + ",")
		}
		b.WriteString(";")
	}
	die(rows.Err())
	return b.String()
}

// hold: open connections, use each one once, print "ready" and wait for stdin to close.
func hold(d *sql.DB) {
	var cs []*sql.Conn
	for i := 0; i < *clients; i++ {
		c, err := d.Conn(context.Background())
		die(err)
		for k := 0; k < 50; k++ {
			var s string
			die(c.QueryRowContext(context.Background(), q("SELECT body FROM posts WHERE id = ?"), 1+(i*50+k)%*posts).Scan(&s))
		}
		cs = append(cs, c)
	}
	fmt.Println("ready", len(cs))
	bufio.NewReader(os.Stdin).ReadString(0)
}
