-- Shared SQLite and TeeBI smoke test
CREATE TABLE sample (id INTEGER, label TEXT);
INSERT INTO sample VALUES (1,'one;two'),(2,'can''t'),(3,'three');
ALTER TABLE sample ADD COLUMN score REAL;
INSERT INTO sample VALUES (4,'four',4.5),(5,NULL,NULL);
ALTER TABLE sample RENAME TO points;
SELECT id,label,score FROM points ORDER BY id;
DELETE FROM points WHERE id /* ; */ < 3;
SELECT id,label,score FROM points ORDER BY id;
SELECT sum(id) FROM points;
DELETE FROM points WHERE id = 99;
SELECT count(*) FROM points;
DELETE FROM points;
SELECT count(*) FROM points;

-- SQLite 3.50.1 select1.test, select1-1.4 through select1-1.8
CREATE TABLE test1(f1 int, f2 int);
INSERT INTO test1 VALUES(11,22);
SELECT f1 FROM test1;
SELECT f2 FROM test1;
SELECT f2, f1 FROM test1;
SELECT f1, f2 FROM test1;
SELECT * FROM test1;

-- SQL aggregate abbreviations, aliases and a fractional average
INSERT INTO test1 VALUES(12,25);
SELECT MIN(f1) AS lowValue, Max(f2) AS highValue, SUM(f1), AVG(f1), avg(f2) FROM test1;
SELECT MAX(f2)-MIN(f2) AS spread, AVG(f1)+1, SUM(f1), COUNT(*) FROM test1;
SELECT (MAX(f2)-MIN(f2))*2+1, 3*AVG(f1)-MIN(f1), AVG(f2)/COUNT(*) FROM test1;
SELECT MAX(f2)-MIN(f2)-1, COUNT(*)+SUM(f1) FROM test1 WHERE f1 >= 11;

-- SQLite 3.50.1 delete.test, delete-3.1.1 through delete-3.1.3
CREATE TABLE table1(f1 int, f2 int);
INSERT INTO table1 VALUES(1,2),(2,4),(3,8),(4,16);
SELECT * FROM table1 ORDER BY f1;
DELETE FROM table1 WHERE f1=3;
SELECT * FROM table1 ORDER BY f1;

-- Group keys, aggregate aliases and measures used only by HAVING or ORDER BY
CREATE TABLE sales (region INTEGER, amount INTEGER);
INSERT INTO sales VALUES (1,5),(2,6),(1,8),(3,2),(2,12),(2,3);
SELECT region AS area, SUM(amount) AS total FROM sales GROUP BY area HAVING total > 5 ORDER BY total DESC, area;
SELECT region*2+1 AS keyval, COUNT(*) AS n FROM sales GROUP BY keyval HAVING SUM(amount)>10 AND COUNT(*)>=2 ORDER BY n DESC;
SELECT region FROM sales GROUP BY region HAVING COUNT(*)>=2 ORDER BY SUM(amount) DESC;
SELECT region AS area, MAX(amount)-MIN(amount) AS span FROM sales GROUP BY area HAVING span>1 ORDER BY span DESC;
SELECT region AS area, COUNT(*) AS n FROM sales GROUP BY 1 HAVING COUNT(*) != 1 ORDER BY n+area DESC;
SELECT region AS area FROM sales GROUP BY area ORDER BY area DESC;
SELECT region, COUNT(*) AS n FROM sales GROUP BY region HAVING SUM(amount)/COUNT(*)>5 ORDER BY region;
SELECT region, COUNT(*) AS n FROM sales GROUP BY region HAVING n!=1 ORDER BY region;
SELECT region AS area, SUM(amount) AS total FROM sales GROUP BY region ORDER BY total DESC;
SELECT region AS area, SUM(amount) AS total FROM sales GROUP BY area HAVING total > 5 ORDER BY total DESC LIMIT 1;
SELECT region, COUNT(*) AS n FROM sales GROUP BY region HAVING n+1 > 2 ORDER BY region;

-- Pagination after filtering, deduplication, grouping and sorting
SELECT amount FROM sales LIMIT 100 OFFSET 4;
SELECT amount FROM sales LIMIT 1 OFFSET 20;
SELECT amount FROM sales LIMIT -1 OFFSET 4;
SELECT amount FROM sales WHERE amount>4 LIMIT 1,2;
SELECT DISTINCT region FROM sales LIMIT 2 OFFSET 1;
SELECT region, COUNT(*) FROM sales GROUP BY region ORDER BY region LIMIT 1 OFFSET 1;
SELECT region, COUNT(*) FROM sales GROUP BY region ORDER BY region LIMIT 0;
SELECT COUNT(*) FROM sales LIMIT 1 OFFSET 1;
SELECT region, MAX(amount)-MIN(amount) AS span FROM sales GROUP BY region ORDER BY span DESC LIMIT 0;
SELECT amount FROM sales ORDER BY amount LIMIT 0,2;
SELECT amount FROM sales ORDER BY amount LIMIT 2 OFFSET 0;

-- Inclusive ranges, chained predicates, NULL and DELETE
CREATE TABLE ranges (id INTEGER, v INTEGER);
INSERT INTO ranges VALUES (1,-1),(2,0),(3,1),(4,2),(5,3),(6,NULL);
SELECT id FROM ranges WHERE v BETWEEN 0 AND 2 AND id > 2 ORDER BY id;
SELECT id FROM ranges WHERE v NOT BETWEEN 0 AND 2 ORDER BY id;
SELECT id FROM ranges WHERE v BETWEEN 0 AND 1 OR v BETWEEN 3 AND 5 ORDER BY id;
SELECT id FROM ranges WHERE v BETWEEN 2 AND 1 ORDER BY id;
SELECT id, v BETWEEN 0 AND 2 AS inside FROM ranges ORDER BY id;
SELECT id, COUNT(*) FROM ranges GROUP BY id HAVING COUNT(*) BETWEEN 1 AND 2 ORDER BY id;
DELETE FROM ranges WHERE v BETWEEN 0 AND 2;
SELECT id FROM ranges ORDER BY id;

-- Membership lists, NULL, empty sets, predicates and escaped text
CREATE TABLE choices (id INTEGER, val INTEGER, label TEXT);
INSERT INTO choices VALUES (1,5,'one'),(2,6,'two,more'),(3,NULL,'can''t'),(4,8,'four');
SELECT id FROM choices WHERE label IN ('one','two,more','can''t') ORDER BY id;
SELECT id FROM choices WHERE val IN(5) OR val NOT IN (5,8) ORDER BY id;
SELECT id FROM choices WHERE val NOT IN (5,NULL) ORDER BY id;
SELECT id, val IN (6,NULL), val NOT IN (6,NULL) FROM choices ORDER BY id;
SELECT id, val IN (), val NOT IN () FROM choices ORDER BY id;
SELECT id FROM choices WHERE val BETWEEN 5 AND 8 AND id IN (1,4) ORDER BY id;
SELECT id,COUNT(*) FROM choices GROUP BY id HAVING COUNT(*) IN (1,3) ORDER BY id;
DELETE FROM choices WHERE id NOT IN (1,3);
SELECT id FROM choices ORDER BY id;

-- Partial inserts followed by simultaneous assignments and a filtered delete
CREATE TABLE edits(id INT, x INT, y INT, label TEXT);
INSERT INTO edits(y,id,x) VALUES(10,1,2),(20,2,4),(30,3,6);
UPDATE edits SET x=y, y=x, label=CASE WHEN id=1 THEN 'first' ELSE 'next' END WHERE id<=2;
DELETE FROM edits WHERE label IS NULL;
SELECT * FROM edits ORDER BY id;

-- Integer filters in projections, summaries and writes, including 64-bit values
CREATE TABLE thresholds(id INT, x INT);
INSERT INTO thresholds VALUES(1,-2),(2,0),(3,2),(4,4294967297),(5,4294967298);
SELECT id FROM thresholds WHERE x<2 ORDER BY id;
SELECT id FROM thresholds WHERE x<>2 ORDER BY id;
SELECT count(*) FROM thresholds WHERE x=4294967297;
SELECT sum(id) FROM thresholds WHERE x>=2 AND x<=4294967297;
SELECT id FROM thresholds WHERE x>0 AND id<=4 ORDER BY id;
UPDATE thresholds SET x=5 WHERE x>0 AND x<4294967297;
DELETE FROM thresholds WHERE x>=4294967298;
SELECT id,x FROM thresholds ORDER BY id;

-- Inclusive integer bounds, missing values, reversed limits and writes
CREATE TABLE intervals(id INT, x INT);
INSERT INTO intervals VALUES(1,NULL),(2,0),(3,1),(4,4294967297),(5,4294967298);
SELECT id FROM intervals WHERE x BETWEEN 1 AND 4294967297 ORDER BY id;
SELECT id FROM intervals WHERE x NOT BETWEEN 1 AND 4294967297 ORDER BY id;
SELECT count(*) FROM intervals WHERE x BETWEEN 1 AND 1;
SELECT count(*) FROM intervals WHERE x BETWEEN 3 AND 1;
SELECT count(*) FROM intervals WHERE x NOT BETWEEN 3 AND 1;
UPDATE intervals SET x=8 WHERE x BETWEEN 1 AND 4294967297;
DELETE FROM intervals WHERE x NOT BETWEEN 0 AND 8;
SELECT id,x IS NULL FROM intervals ORDER BY id;
SELECT sum(x) FROM intervals;

-- Indexed lookups retain input order and follow writes and row renumbering.
CREATE TABLE indexed_rows(id INTEGER PRIMARY KEY, b INT, v INT);
CREATE INDEX secondary_b ON indexed_rows(b);
SELECT count(*) FROM indexed_rows WHERE b=9;
INSERT INTO indexed_rows VALUES(8,3,7),(2,5,9),(3,3,2),(4,NULL,8),(5,7,3),(6,2,4),(7,8,6),(1,9,5),(9,10,7),(10,11,8);
SELECT id FROM indexed_rows WHERE b=3 ORDER BY id;
SELECT count(*) FROM indexed_rows WHERE b=0;
SELECT count(*) FROM indexed_rows WHERE id=1234;
SELECT count(*) FROM indexed_rows WHERE b BETWEEN 9 AND 2;
SELECT id FROM indexed_rows WHERE b>=9 AND b<=10 ORDER BY id;
SELECT id FROM indexed_rows WHERE b<=10 AND b>=9 ORDER BY id;
SELECT sum(v) FROM indexed_rows WHERE id BETWEEN 1 AND 2;
UPDATE indexed_rows SET b=12 WHERE id=8;
SELECT count(*),sum(v) FROM indexed_rows WHERE b=3;
UPDATE indexed_rows SET v=99 WHERE b=12;
SELECT v FROM indexed_rows WHERE id=8;
DELETE FROM indexed_rows WHERE b=5;
SELECT count(*) FROM indexed_rows WHERE b=5;
SELECT id FROM indexed_rows WHERE b=3;
REPLACE INTO indexed_rows VALUES(3,10,13);
SELECT count(*),sum(v) FROM indexed_rows WHERE b=10;
INSERT INTO indexed_rows VALUES(12,10,15);
SELECT count(*) FROM indexed_rows WHERE b=10;
DELETE FROM indexed_rows;
SELECT count(*) FROM indexed_rows WHERE b=10;

-- Function calls, nested expressions and qualified fields share expression resolution.
CREATE TABLE formula_test(id INTEGER, label TEXT);
INSERT INTO formula_test VALUES(1,' abc '),(2,'def'),(3,NULL);
SELECT sum(length(label)),sum(abs(id)),sum(id+1),count(length(trim(label))) FROM formula_test;
SELECT length(label),abs(id-3) FROM formula_test ORDER BY id;
SELECT sum(length(formula_test.label)) FROM formula_test WHERE id=2;
SELECT sum(length(label)) FROM formula_test WHERE id=999;
