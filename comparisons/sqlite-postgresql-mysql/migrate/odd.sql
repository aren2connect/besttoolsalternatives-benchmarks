-- Awkward values that SQLite accepts without complaint.
CREATE TABLE odd (id INTEGER PRIMARY KEY, what TEXT, qty INTEGER, price DECIMAL(10,2), active BOOLEAN, born DATE, note VARCHAR(10), data JSON, big INTEGER);
INSERT INTO odd VALUES (1, 'ordinary row', 5, 9.95, 1, '2026-01-31', 'fine', '{"a":1}', 1);
INSERT INTO odd VALUES (2, 'text in a number column', 'twelve', 9.95, 1, '2026-01-31', 'fine', '{"a":1}', 1);
INSERT INTO odd VALUES (3, 'text longer than VARCHAR(10)', 5, 9.95, 1, '2026-01-31', 'longer than ten', '{"a":1}', 1);
INSERT INTO odd VALUES (4, 'date that does not exist', 5, 9.95, 1, '2026-02-30', 'fine', '{"a":1}', 1);
INSERT INTO odd VALUES (5, 'three decimals', 5, 19.999, 1, '2026-01-31', 'fine', '{"a":1}', 1);
INSERT INTO odd VALUES (6, 'accents and emoji', 5, 9.95, 1, '2026-01-31', 'é ü 🙂', '{"a":1}', 1);
INSERT INTO odd VALUES (7, 'empty text', 5, 9.95, 1, '2026-01-31', '', '{"a":1}', 1);
INSERT INTO odd VALUES (8, 'NULL', 5, 9.95, 1, '2026-01-31', NULL, '{"a":1}', 1);
INSERT INTO odd VALUES (9, 'broken JSON', 5, 9.95, 1, '2026-01-31', 'fine', '{a:1', 1);
INSERT INTO odd VALUES (10, 'very large number', 5, 9.95, 1, '2026-01-31', 'fine', '{"a":1}', 9223372036854775807);
INSERT INTO odd VALUES (11, 'boolean value 2', 5, 9.95, 2, '2026-01-31', 'fine', '{"a":1}', 1);
