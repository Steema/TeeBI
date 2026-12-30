-- SQLite 3.50.1 test/select3.test. Expanded Tcl fixture for n=1..31.
CREATE TABLE t1(n int, log int);
INSERT INTO t1 VALUES
(1,0),(2,1),(3,2),(4,2),(5,3),(6,3),(7,3),(8,3),(9,4),(10,4),(11,4),(12,4),(13,4),(14,4),(15,4),(16,4),(17,5),(18,5),(19,5),(20,5),(21,5),(22,5),(23,5),(24,5),(25,5),(26,5),(27,5),(28,5),(29,5),(30,5),(31,5);

-- SQLite 3.50.1 fixtures from distinct2.test, limit.test, in.test and like.test.
CREATE TABLE t4(a int, b int, c int, d int, e int, f int, g int, h int, i int, j int);
INSERT INTO t4 VALUES
(0,1,2,3,4,5,6,7,8,9), (0,1,2,3,4,5,6,7,8,9), (0,1,2,3,4,5,6,7,8,9), (0,1,2,3,4,5,6,7,8,9);
CREATE TABLE pages(x int, y int);
INSERT INTO pages VALUES
(31,10), (30,9), (29,8), (28,8), (27,7), (26,7), (25,7), (24,7), (23,6), (22,6), (21,6), (20,6), (19,6), (18,6), (17,6), (16,6), (15,5), (14,5), (13,5), (12,5), (11,5), (10,5), (9,5), (8,5), (7,5), (6,5), (5,5), (4,5), (3,5), (2,5), (1,5), (0,5);
CREATE TABLE t6(a int);
INSERT INTO t6 VALUES
(1), (2), (3), (4);
CREATE TABLE powers(a int, b int);
INSERT INTO powers VALUES
(1,2), (2,4), (3,8), (4,16), (5,32), (6,64), (7,128), (8,256), (9,512), (10,1024);
CREATE TABLE words(id int, x text);
INSERT INTO words VALUES
(1,'a'), (2,'ab'), (3,'abc'), (4,'abcd'), (5,'acd'), (6,'abd'), (7,'bc'), (8,'bcd'), (9,'xyz'), (10,'ABC'), (11,'CDE'), (12,'ABC abc xyz');

-- SQLite null.test and func.test fixtures with explicit types and row order.
CREATE TABLE nullable(a int, b int, c int);
INSERT INTO nullable VALUES(1,0,0),(2,0,1),(3,1,0),(4,1,1),(5,NULL,0),(6,NULL,1),(7,NULL,NULL);
CREATE TABLE strings(id int, a text);
INSERT INTO strings VALUES(1,'1'),(2,NULL),(3,'345'),(4,NULL),(5,'67890'),(6,''),(7,'  AbC  ');

CREATE TABLE conversions(id int, s text);
INSERT INTO conversions VALUES(1,'123'),(2,'  -12.75kg'),(3,'1.25e2'),(4,'xyz'),(5,NULL),(6,'+4.5'),(7,'');

-- case select3-1.0
SELECT DISTINCT log FROM t1 ORDER BY log;

-- case select3-1.1
SELECT count(*) FROM t1;

-- case select3-1.2
SELECT min(n),min(log),max(n),max(log),sum(n),sum(log),avg(n),avg(log) FROM t1;

-- case select3-1.3
SELECT max(n)/avg(n), max(log)/avg(log) FROM t1;

-- case select3-2.1
SELECT log, count(*) FROM t1 GROUP BY log ORDER BY log;

-- case select3-2.2
SELECT log, min(n) FROM t1 GROUP BY log ORDER BY log;

-- case select3-2.3.1
SELECT log, avg(n) FROM t1 GROUP BY log ORDER BY log;

-- case select3-2.3.2
SELECT log, avg(n)+1 FROM t1 GROUP BY log ORDER BY log;

-- case select3-2.4
SELECT log, avg(n)-min(n) FROM t1 GROUP BY log ORDER BY log;

-- case select3-2.5
SELECT log*2+1, avg(n)-min(n) FROM t1 GROUP BY log ORDER BY log;

-- case select3-2.6
SELECT log*2+1 as x, count(*) FROM t1 GROUP BY x ORDER BY x;

-- case select3-2.7
SELECT log*2+1 AS x, count(*) AS y FROM t1 GROUP BY x ORDER BY y, x;

-- case select3-2.8
SELECT log*2+1 AS x, count(*) AS y FROM t1 GROUP BY x ORDER BY 10-(x+y);

-- case select3-2.12
SELECT log, count(*) FROM t1 GROUP BY 1 ORDER BY log;

-- case select3-3.1
SELECT log, count(*) FROM t1 HAVING log>=4;

-- case select3-3.2
SELECT count(*) FROM t1 HAVING log>=4;

-- case select3-3.3
SELECT count(*) FROM t1 HAVING log!=400;

-- case select3-4.1
SELECT log, count(*) FROM t1 GROUP BY log HAVING log>=4 ORDER BY log;

-- case select3-4.2
SELECT log, count(*) FROM t1 GROUP BY log HAVING count(*)>=4 ORDER BY log;

-- case distinct2-400 DISTINCT
SELECT DISTINCT a,b,c FROM t4 WHERE a=0 AND b=1;

-- case distinct2-410 DISTINCT
SELECT DISTINCT a,b,c,d FROM t4 WHERE a=0 AND b=1;

-- case distinct2-411 DISTINCT
SELECT DISTINCT d,a,b,c FROM t4 WHERE a=0 AND b=1;

-- case distinct2-420 DISTINCT
SELECT DISTINCT a,b,c,d,e FROM t4 WHERE a=0 AND b=1;

-- case local-distinct-desc DISTINCT
SELECT DISTINCT log FROM t1 ORDER BY log DESC;

-- case local-distinct-page DISTINCT
SELECT DISTINCT log FROM t1 ORDER BY log LIMIT 3 OFFSET 1;

-- case limit-1.1 LIMIT
SELECT count(*) FROM pages LIMIT 5;

-- case limit-1.2.1 LIMIT
SELECT x FROM pages ORDER BY x LIMIT 5;

-- case limit-6.5 LIMIT
SELECT * FROM t6 ORDER BY a LIMIT -1;

-- case limit-6.7 LIMIT
SELECT * FROM t6 ORDER BY a LIMIT 0;

-- case local-limit-desc LIMIT
SELECT x FROM pages ORDER BY x DESC LIMIT 3;

-- case local-limit-large LIMIT
SELECT x FROM pages ORDER BY x LIMIT 100;

-- case limit-1.2.2 OFFSET
SELECT x FROM pages ORDER BY x LIMIT 5 OFFSET 2;

-- case limit-1.2.3 OFFSET
SELECT x FROM pages ORDER BY x+1 LIMIT 5 OFFSET -2;

-- case limit-1.2.7 OFFSET
SELECT x FROM pages ORDER BY x LIMIT 2, 5;

-- case limit-1.3 OFFSET
SELECT x FROM pages ORDER BY x LIMIT 5 OFFSET 5;

-- case limit-1.4.1 OFFSET
SELECT x FROM pages ORDER BY x LIMIT 50 OFFSET 30;

-- case limit-1.5 OFFSET
SELECT x FROM pages ORDER BY x LIMIT 50 OFFSET 50;

-- case in-1.1 BETWEEN
SELECT a FROM powers WHERE b BETWEEN 10 AND 50 ORDER BY a;

-- case in-1.2 BETWEEN
SELECT a FROM powers WHERE b NOT BETWEEN 10 AND 50 ORDER BY a;

-- case in-1.3 BETWEEN
SELECT a FROM powers WHERE b BETWEEN a AND a*5 ORDER BY a;

-- case in-1.4 BETWEEN
SELECT a FROM powers WHERE b NOT BETWEEN a AND a*5 ORDER BY a;

-- case in-1.6 BETWEEN
SELECT a FROM powers WHERE b BETWEEN a AND a*5 OR b=512 ORDER BY a;

-- case in-1.7 BETWEEN
SELECT a+ 100*(a BETWEEN 1 and 3) FROM powers ORDER BY b;

-- case in-2.1 IN
SELECT a FROM powers WHERE b IN (8,12,16,24,32) ORDER BY a;

-- case in-2.2 IN
SELECT a FROM powers WHERE b NOT IN (8,12,16,24,32) ORDER BY a;

-- case in-2.3 IN
SELECT a FROM powers WHERE b IN (8,12,16,24,32) OR b=512 ORDER BY a;

-- case in-2.4 IN
SELECT a FROM powers WHERE b NOT IN (8,12,16,24,32) OR b=512 ORDER BY a;

-- case in-2.6 IN
SELECT a FROM powers WHERE b IN (b+8,64);

-- case in-2.8 IN
SELECT a FROM powers WHERE b IN (8*2,64/2) ORDER BY b;

-- case like-1.1 LIKE
SELECT id FROM words WHERE x LIKE 'abc' ORDER BY id;

-- case like-1.3 LIKE
SELECT id FROM words WHERE x LIKE 'ABC' ORDER BY id;

-- case like-3.5 LIKE
SELECT id FROM words WHERE x LIKE 'a_c' ORDER BY id;

-- case like-3.7 LIKE
SELECT id FROM words WHERE x LIKE 'ab%d' ORDER BY id;

-- case like-3.9 LIKE
SELECT id FROM words WHERE x LIKE 'a_c%' ORDER BY id;

-- case like-3.11 LIKE
SELECT id FROM words WHERE x LIKE '%bcd' ORDER BY id;

-- case null-1.0 NULL
SELECT * FROM nullable ORDER BY a;
-- case null-1.1 NULL
SELECT a, IFNULL(a+b,99) FROM nullable ORDER BY a;
-- case null-1.2 NULL
SELECT a, IFNULL(b*c,99) FROM nullable ORDER BY a;
-- case local-null-literal NULL
SELECT a, NULL AS missingValue FROM nullable ORDER BY a;
-- case local-is-null NULL
SELECT a FROM nullable WHERE b IS NULL ORDER BY a;
-- case local-is-not-null NULL
SELECT a FROM nullable WHERE c IS NOT NULL ORDER BY a;
-- case local-null-filter NULL
SELECT a FROM nullable WHERE b IS NULL AND c IS NOT NULL ORDER BY a;
-- case local-null-project NULL
SELECT a, b IS NULL, c IS NOT NULL FROM nullable ORDER BY a;
-- case local-null-expression NULL
SELECT a FROM nullable WHERE (b+c) IS NULL ORDER BY a;
-- case local-coalesce NULL
SELECT a, COALESCE(b,c,42) FROM nullable ORDER BY a;
-- case local-coalesce-literal NULL
SELECT a, COALESCE(NULL,b,c) FROM nullable ORDER BY a;
-- case local-nullif NULL
SELECT a, NULLIF(b,c) FROM nullable ORDER BY a;
-- case func-6.1 NULL
SELECT id, COALESCE(a,'xyz') FROM strings ORDER BY id;
-- case func-6.2 NULL
SELECT id, COALESCE(UPPER(a),'nil') FROM strings ORDER BY id;
-- case func-1.4 TEXT
SELECT id, COALESCE(LENGTH(a),-1) FROM strings ORDER BY id;
-- case func-5.2 TEXT
SELECT id, LOWER(UPPER(a)) FROM strings ORDER BY id;
-- case func-5.3 TEXT
SELECT id, UPPER(a), LOWER(a) FROM strings ORDER BY id;
-- case local-trim TEXT
SELECT id, TRIM(a), LTRIM(a), RTRIM(a) FROM strings ORDER BY id;
-- case local-length TEXT
SELECT id, LENGTH(TRIM(a)) FROM strings ORDER BY id;
-- case local-abs MATH
SELECT a, ABS(b-1) FROM nullable ORDER BY a;
-- case local-sign MATH
SELECT a, SIGN(a-4) FROM nullable ORDER BY a;
-- case local-round MATH
SELECT a, ROUND(a*0.25) FROM nullable ORDER BY a;
-- case local-power MATH
SELECT a, POWER(b,2) FROM nullable ORDER BY a;
-- case local-sqrt MATH
SELECT a, SQRT(a*a) FROM nullable ORDER BY a;
-- case local-floor MATH
SELECT a, FLOOR(a*0.25), CEILING(a*0.25) FROM nullable ORDER BY a;
-- case local-round-negative MATH
SELECT a, ROUND((a-4)*0.5), ROUND(a*0.125,2) FROM nullable ORDER BY a;
-- case local-null-sum NULL
SELECT SUM(COALESCE(b,0)) FROM nullable;
-- case local-null-where NULL
SELECT a FROM nullable WHERE IFNULL(b,0)>0 ORDER BY a;
-- case local-null-alias NULL
SELECT a, b IS NULL AS missingValue FROM nullable ORDER BY a;
-- case local-null-fraction NULL
SELECT a, COALESCE(b,0.25) FROM nullable ORDER BY a;

-- case func-2.0 SUBSTR
SELECT id, SUBSTR(a,1,2) FROM strings ORDER BY id;
-- case func-2.1 SUBSTR
SELECT id, SUBSTR(a,2,1) FROM strings ORDER BY id;
-- case func-2.3 SUBSTR
SELECT id, SUBSTR(a,-1,1) FROM strings ORDER BY id;
-- case func-2.7 SUBSTR
SELECT id, SUBSTR(a,-4,2) FROM strings ORDER BY id;
-- case local-substr-zero SUBSTR
SELECT id, SUBSTR(a,0,3) FROM strings ORDER BY id;
-- case local-substr-back SUBSTR
SELECT id, SUBSTR(a,4,-2) FROM strings ORDER BY id;
-- case local-substr-tail SUBSTR
SELECT id, SUBSTR(a,-3) FROM strings ORDER BY id;
-- case local-replace-case REPLACE
SELECT id, REPLACE(x,'a','xy') FROM words ORDER BY id;
-- case local-replace-empty REPLACE
SELECT id, REPLACE(a,'','abc') FROM strings ORDER BY id;
-- case local-replace-delete REPLACE
SELECT id, REPLACE(a,' ','') FROM strings ORDER BY id;
-- case local-replace-nested REPLACE
SELECT id, REPLACE(UPPER(x),'AB','x') FROM words ORDER BY id;
-- case local-instr-position INSTR
SELECT id, INSTR(x,'bc') FROM words ORDER BY id;
-- case local-instr-empty INSTR
SELECT id, INSTR(a,'') FROM strings ORDER BY id;
-- case local-instr-filter INSTR
SELECT id FROM words WHERE INSTR(x,'a')>0 ORDER BY id;
-- case local-instr-nested INSTR
SELECT id, INSTR(LOWER(x),'ab') FROM words ORDER BY id;
-- case local-concat-null CONCAT
SELECT id, 'prefix-' || a FROM strings ORDER BY id;
-- case local-concat-chain CONCAT
SELECT id, x || '-' || id FROM words ORDER BY id;
-- case local-concat-nested CONCAT
SELECT id, UPPER(SUBSTR(x,1,2) || 'x') FROM words ORDER BY id;
-- case local-concat-filter CONCAT
SELECT id FROM words WHERE x || '!' = 'abc!' ORDER BY id;
-- case local-cast-int CAST
SELECT id, CAST(s AS INTEGER) FROM conversions ORDER BY id;
-- case local-cast-real CAST
SELECT id, CAST(s AS REAL) FROM conversions ORDER BY id;
-- case local-cast-numeric CAST
SELECT id, CAST(s AS NUMERIC) FROM conversions ORDER BY id;
-- case local-cast-text CAST
SELECT id, 'id=' || CAST(id AS TEXT) FROM conversions ORDER BY id;
-- case local-cast-truncate CAST
SELECT id, CAST((id-4)*1.5 AS INT) FROM conversions ORDER BY id;
-- case local-cast-nested CAST
SELECT id, CAST(SUBSTR(s,1,3) AS INTEGER) AS n FROM conversions ORDER BY id;
-- case local-cast-real-text CAST
SELECT id, 'v=' || CAST(CAST(s AS REAL) AS TEXT) FROM conversions ORDER BY id;
-- case local-cast-sum CAST
SELECT SUM(CAST(s AS INTEGER)) FROM conversions;
-- case local-cast-count CAST
SELECT COUNT(CAST(s AS INTEGER)) FROM conversions;
-- case local-cast-minmax CAST
SELECT MIN(CAST(s AS INTEGER)), MAX(CAST(s AS INTEGER)) FROM conversions;
-- case local-cast-filter CAST
SELECT id FROM conversions WHERE CAST(s AS REAL)>10 ORDER BY id;
-- case null-2.1 CASE
SELECT a, ifnull(case when b<>0 then 1 else 0 end, 99) FROM nullable ORDER BY a;
-- case null-2.2 CASE
SELECT a, ifnull(case when not b<>0 then 1 else 0 end, 99) FROM nullable ORDER BY a;
-- case null-2.3 CASE
SELECT a, ifnull(case when b<>0 and c<>0 then 1 else 0 end, 99) FROM nullable ORDER BY a;
-- case null-2.4 CASE
SELECT a, ifnull(case when not (b<>0 and c<>0) then 1 else 0 end, 99) FROM nullable ORDER BY a;
-- case null-2.5 CASE
SELECT a, ifnull(case when b<>0 or c<>0 then 1 else 0 end, 99) FROM nullable ORDER BY a;
-- case null-2.6 CASE
SELECT a, ifnull(case when not (b<>0 or c<>0) then 1 else 0 end, 99) FROM nullable ORDER BY a;
-- case null-2.7 CASE
SELECT a, ifnull(case b when c then 1 else 0 end, 99) FROM nullable ORDER BY a;
-- case null-2.8 CASE
SELECT a, ifnull(case c when b then 1 else 0 end, 99) FROM nullable ORDER BY a;
-- case local-case-simple CASE
SELECT CASE b WHEN 0 THEN 'zero' WHEN 1 THEN 'one' ELSE 'other' END FROM nullable ORDER BY a;
-- case local-case-missing CASE
SELECT CASE WHEN a>4 THEN a END FROM nullable ORDER BY a;
-- case local-case-null CASE
SELECT CASE b WHEN NULL THEN 0 ELSE 1 END FROM nullable ORDER BY a;
-- case local-case-nested CASE
SELECT CASE WHEN b IS NULL THEN CASE c WHEN 0 THEN 10 ELSE 20 END ELSE b END FROM nullable ORDER BY a;
-- case local-case-lazy CASE
SELECT CASE WHEN a>0 THEN a ELSE 1/0 END FROM nullable ORDER BY a;
-- case local-case-literal CASE
SELECT CASE WHEN a=1 THEN 'CASE WHEN THEN END' ELSE 'ELSE' END FROM nullable ORDER BY a;
-- case local-case-first CASE
SELECT CASE WHEN a<4 THEN 1 WHEN a<6 THEN 2 ELSE 3 END FROM nullable ORDER BY a;
-- case local-case-sum CASE
SELECT SUM(CASE WHEN b=1 THEN a ELSE 0 END) FROM nullable;
-- case local-case-count CASE
SELECT COUNT(CASE WHEN b=0 THEN 1 END) FROM nullable;
-- case local-case-avg CASE
SELECT AVG(CASE WHEN b IS NOT NULL THEN a END) FROM nullable;
-- case local-case-filter CASE
SELECT a FROM nullable WHERE CASE WHEN b=1 THEN 1 ELSE 0 END=1 ORDER BY a;
-- case local-case-group CASE
SELECT CASE WHEN a>3 THEN 1 ELSE 0 END AS bucket, COUNT(*) FROM nullable GROUP BY bucket ORDER BY bucket;
-- case local-case-order CASE
SELECT a FROM nullable ORDER BY CASE WHEN a>3 THEN 0 ELSE 1 END, a;
-- case local-case-having CASE
SELECT c, SUM(a) FROM nullable GROUP BY c HAVING CASE WHEN SUM(a)>8 THEN 1 ELSE 0 END=1 ORDER BY c;
-- case local-case-total CASE
SELECT CASE WHEN SUM(a)>20 THEN MAX(a) ELSE MIN(a) END FROM nullable;
-- case local-case-real CASE
SELECT CASE WHEN a<3 THEN a ELSE 1.5 END FROM nullable ORDER BY a;
-- case local-case-between CASE
SELECT CASE WHEN a BETWEEN 2 AND 4 THEN 1 ELSE 0 END FROM nullable ORDER BY a;
-- case update-3.5 UPDATE
CREATE TABLE test1(f1 INT,f2 INT);
INSERT INTO test1 VALUES (1,2),(2,4),(3,8),(4,16),(5,32),(6,64),(7,128),(8,256),(9,512),(10,1024);
UPDATE test1 SET f2=f2*3;
SELECT f1,f2 FROM test1 ORDER BY f1;
-- case update-3.7 UPDATE
CREATE TABLE test1(f1 INT,f2 INT);
INSERT INTO test1 VALUES (1,2),(2,4),(3,8),(4,16),(5,32),(6,64),(7,128),(8,256),(9,512),(10,1024);
UPDATE test1 SET f2=f2*3;
UPDATE test1 SET f2=f2/3 WHERE f1<=5;
SELECT f1,f2 FROM test1 ORDER BY f1;
-- case update-3.9 UPDATE
CREATE TABLE test1(f1 INT,f2 INT);
INSERT INTO test1 VALUES (1,2),(2,4),(3,8),(4,16),(5,32),(6,64),(7,128),(8,256),(9,512),(10,1024);
UPDATE test1 SET f2=f2*3;
UPDATE test1 SET f2=f2/3 WHERE f1<=5;
UPDATE test1 SET f2=f2/3 WHERE f1>5;
SELECT f1,f2 FROM test1 ORDER BY f1;
-- case update-3.11 UPDATE
CREATE TABLE test1(f1 INT,f2 INT);
INSERT INTO test1 VALUES (1,2),(2,4),(3,8),(4,16),(5,32),(6,64),(7,128),(8,256),(9,512),(10,1024);
UPDATE test1 SET f2=f2*3;
UPDATE test1 SET f2=f2/3 WHERE f1<=5;
UPDATE test1 SET f2=f2/3 WHERE f1>5;
UPDATE test1 SET F2=f1, F1=f2;
SELECT f1,f2 FROM test1 ORDER BY f1;
-- case update-3.13 UPDATE
CREATE TABLE test1(f1 INT,f2 INT);
INSERT INTO test1 VALUES (1,2),(2,4),(3,8),(4,16),(5,32),(6,64),(7,128),(8,256),(9,512),(10,1024);
UPDATE test1 SET f2=f2*3;
UPDATE test1 SET f2=f2/3 WHERE f1<=5;
UPDATE test1 SET f2=f2/3 WHERE f1>5;
UPDATE test1 SET F2=f1, F1=f2;
UPDATE test1 SET F2=f1, F1=f2;
SELECT f1,f2 FROM test1 ORDER BY f1;
-- case local-update-none UPDATE
UPDATE nullable SET b=9 WHERE a>10;
SELECT a,b,c FROM nullable ORDER BY a;
-- case local-update-null UPDATE
UPDATE nullable SET b=NULL WHERE a=1;
SELECT a,b,c FROM nullable ORDER BY a;
-- case local-update-fill UPDATE
UPDATE nullable SET b=9 WHERE b IS NULL;
SELECT a,b,c FROM nullable ORDER BY a;
-- case local-update-swap UPDATE
UPDATE nullable SET b=c,c=b;
SELECT a,b,c FROM nullable ORDER BY a;
-- case local-update-case UPDATE
UPDATE nullable SET b=CASE WHEN a<3 THEN 10 ELSE 20 END WHERE a BETWEEN 2 AND 5;
SELECT a,b,c FROM nullable ORDER BY a;
-- case local-update-list UPDATE
UPDATE nullable SET b=a*2 WHERE a IN (1,3,7);
SELECT a,b,c FROM nullable ORDER BY a;
-- case local-update-function UPDATE
UPDATE nullable SET b=ifnull(c,5);
SELECT a,b,c FROM nullable ORDER BY a;
-- case local-update-math UPDATE
UPDATE nullable SET b=a+2*3;
SELECT a,b,c FROM nullable ORDER BY a;
-- case local-update-chain UPDATE
UPDATE nullable SET b=a WHERE a=2; UPDATE nullable SET c=b+1 WHERE b=2; DELETE FROM nullable WHERE c=3;
SELECT a,b,c FROM nullable ORDER BY a;
-- case local-update-comment UPDATE
UPDATE nullable SET b /* comment */ = a+1, c=0 WHERE a=3;
SELECT a,b,c FROM nullable ORDER BY a;
-- case local-update-text UPDATE
CREATE TABLE edits(id INT,s TEXT,v REAL);
INSERT INTO edits VALUES (1,'abc',2.5),(2,'def',4.0);
UPDATE edits SET s='WHERE, it''s; ok' WHERE id=1;
SELECT * FROM edits ORDER BY id;
-- case local-update-concat UPDATE
CREATE TABLE edits(id INT,s TEXT,v REAL);
INSERT INTO edits VALUES (1,'abc',2.5),(2,'def',4.0);
UPDATE edits SET s=s||'!';
SELECT * FROM edits ORDER BY id;
-- case local-update-real UPDATE
CREATE TABLE edits(id INT,s TEXT,v REAL);
INSERT INTO edits VALUES (1,'abc',2.5),(2,'def',4.0);
UPDATE edits SET v=v*1.5;
SELECT * FROM edits ORDER BY id;
-- case local-update-like UPDATE
CREATE TABLE edits(id INT,s TEXT,v REAL);
INSERT INTO edits VALUES (1,'abc',2.5),(2,'def',4.0);
UPDATE edits SET s=substr(s,1,2) WHERE s LIKE 'a%';
SELECT * FROM edits ORDER BY id;
-- case local-update-alter UPDATE
CREATE TABLE edits(id INT,s TEXT,v REAL);
INSERT INTO edits VALUES (1,'abc',2.5),(2,'def',4.0);
UPDATE edits SET s=NULL; ALTER TABLE edits ADD n INT; UPDATE edits SET n=id*2;
SELECT * FROM edits ORDER BY id;
-- case insert-1.6 INSERT
CREATE TABLE test1(one INT,two INT,three INT);
INSERT INTO test1(one,two) VALUES(1,2);
SELECT * FROM test1 ORDER BY one;
-- case insert-1.6b INSERT
CREATE TABLE test1(one INT,two INT,three INT);
INSERT INTO test1(one,two) VALUES(1,2);
INSERT INTO test1(two,three) VALUES(5,6);
SELECT * FROM test1 ORDER BY one;
-- case insert-1.6c INSERT
CREATE TABLE test1(one INT,two INT,three INT);
INSERT INTO test1(one,two) VALUES(1,2);
INSERT INTO test1(two,three) VALUES(5,6);
INSERT INTO test1(three,one) VALUES(7,8);
SELECT * FROM test1 ORDER BY one;
-- case local-insert-multiple INSERT
CREATE TABLE edits(id INT,s TEXT,v REAL);
INSERT INTO edits(V,ID) VALUES(2.5,1),(NULL,2),(-3.5,3);
SELECT * FROM edits ORDER BY id;
-- case local-insert-update INSERT
CREATE TABLE edits(id INT,s TEXT,v REAL);
INSERT INTO edits(s,id) VALUES('a',1),(NULL,2),('c',3);
UPDATE edits SET v=id*1.5,s=ifnull(s,'b');
SELECT * FROM edits ORDER BY id;
-- case local-gc-default GROUP_CONCAT
SELECT group_concat(a) FROM nullable;
-- case local-gc-separator GROUP_CONCAT
SELECT group_concat(a,' / ') FROM nullable;
-- case local-gc-group GROUP_CONCAT
SELECT b,group_concat(a,':') AS ids FROM nullable GROUP BY b ORDER BY b;
-- case local-gc-null GROUP_CONCAT
SELECT group_concat(b) FROM nullable WHERE a>=5;
-- case local-gc-empty GROUP_CONCAT
SELECT group_concat(a) FROM nullable WHERE a>10;
-- case local-gc-text GROUP_CONCAT
CREATE TABLE labels(x TEXT);
INSERT INTO labels VALUES(''),('one'),(NULL),(''),('two');
SELECT group_concat(x),group_concat(x,''),group_concat(x,' - ') FROM labels;
-- case local-gc-expression GROUP_CONCAT
SELECT group_concat(CASE WHEN a<4 THEN a END,', ') FROM nullable;
-- case local-gc-mixed GROUP_CONCAT
SELECT count(*),sum(a),group_concat(c) FROM nullable;
-- case local-select-copy INSERT_SELECT
CREATE TABLE copied(x INT,y INT);
INSERT INTO copied SELECT a,b FROM nullable;
SELECT * FROM copied ORDER BY x;
-- case local-select-columns INSERT_SELECT
CREATE TABLE copied(x INT,y INT,z INT);
INSERT INTO copied(y,x) SELECT a,b FROM nullable WHERE a>2 ORDER BY a LIMIT 3;
SELECT * FROM copied ORDER BY y;
-- case local-select-self INSERT_SELECT
INSERT INTO nullable SELECT a+10,b,c FROM nullable WHERE a<=3;
SELECT * FROM nullable ORDER BY a;
-- case local-select-summary INSERT_SELECT
CREATE TABLE copied(x INT,y INT);
INSERT INTO copied SELECT b,count(*) FROM nullable GROUP BY b;
SELECT * FROM copied ORDER BY x;
-- case local-select-empty INSERT_SELECT
CREATE TABLE copied(x INT);
INSERT INTO copied SELECT a FROM nullable WHERE a>100;
SELECT count(*) FROM copied;
-- case local-replace-int REPLACE_INTO
CREATE TABLE keyed(k INTEGER PRIMARY KEY,s TEXT);
INSERT INTO keyed VALUES(1,'old'),(2,'two');
REPLACE INTO keyed VALUES(1,'new'),(3,'three');
SELECT * FROM keyed ORDER BY k;
-- case local-replace-text REPLACE_INTO
CREATE TABLE keyed(k TEXT PRIMARY KEY,s TEXT);
REPLACE INTO keyed VALUES('A','one'),('a','two'),('A','three');
SELECT * FROM keyed ORDER BY s;
-- case local-replace-omitted REPLACE_INTO
CREATE TABLE keyed(k INTEGER PRIMARY KEY,s TEXT);
INSERT INTO keyed VALUES(1,'old');
INSERT OR REPLACE INTO keyed(k) VALUES(1);
SELECT * FROM keyed;
-- case local-replace-select REPLACE_INTO
CREATE TABLE keyed(k INT PRIMARY KEY,v INT);
REPLACE INTO keyed SELECT b,a FROM nullable WHERE a<5 ORDER BY a;
SELECT * FROM keyed ORDER BY k;
-- case local-replace-after-delete REPLACE_INTO
CREATE TABLE keyed(k INT PRIMARY KEY,v INT);
INSERT INTO keyed VALUES(1,1),(2,2),(3,3);
DELETE FROM keyed WHERE k=1;
REPLACE INTO keyed VALUES(3,4),(1,5);
SELECT * FROM keyed ORDER BY k;
-- case local-replace-no-key REPLACE_INTO
CREATE TABLE plain(k INT);
REPLACE INTO plain VALUES(1),(1);
SELECT count(*) FROM plain;
-- case local-replace-repeat REPLACE_INTO
CREATE TABLE keyed(k INT PRIMARY KEY,v INT);
REPLACE INTO keyed VALUES(1,1),(2,2),(1,3),(2,4),(1,5);
SELECT * FROM keyed ORDER BY k;

-- case local-types-date TYPES
CREATE TABLE events(d DATE);
INSERT INTO events VALUES('2024-02-29'),('2000-01-01'),(NULL);
SELECT d FROM events ORDER BY d;
-- case local-types-datetime TYPES
CREATE TABLE events(d DATETIME);
INSERT INTO events VALUES('2024-02-29 12:34:56'),('2026-03-01 08:09:10');
SELECT d FROM events ORDER BY d;
-- case local-types-timestamp TYPES
CREATE TABLE events(d TIMESTAMP);
INSERT INTO events VALUES('2024-02-29 12:34:56.123');
SELECT d FROM events;
-- case local-types-time TYPES
CREATE TABLE events(t TIME);
INSERT INTO events VALUES('12:34:56.125'),('00:00:00'),('23:59:59');
SELECT t FROM events ORDER BY t;
-- case local-types-boolean TYPES
CREATE TABLE flags(id INT,enabled BOOLEAN);
INSERT INTO flags VALUES(1,TRUE),(2,FALSE),(3,NULL),(4,1),(5,0);
SELECT * FROM flags ORDER BY id;
-- case local-types-bool-filter TYPES
CREATE TABLE flags(id INT,enabled BOOL);
INSERT INTO flags VALUES(1,TRUE),(2,FALSE),(3,TRUE);
SELECT id FROM flags WHERE enabled=TRUE ORDER BY id;
-- case local-types-char TYPES
CREATE TABLE labels(a CHAR(2),b VARCHAR(3),c VARCHAR);
INSERT INTO labels VALUES('a','longer','text');
SELECT * FROM labels;
-- case local-types-decimal TYPES
CREATE TABLE amounts(a DECIMAL(8,2),b NUMERIC(10,3),c NUMERIC,d DECIMAL);
INSERT INTO amounts VALUES(-12.50,0.125,7,9.25);
SELECT * FROM amounts;
-- case local-types-alter TYPES
CREATE TABLE events(id INT);
INSERT INTO events VALUES(1),(2);
ALTER TABLE events ADD COLUMN d DATE;
ALTER TABLE events ADD COLUMN active BOOLEAN;
UPDATE events SET d='2024-02-29',active=TRUE WHERE id=2;
SELECT * FROM events ORDER BY id;
-- case local-types-copy TYPES
CREATE TABLE events(d DATE,active BOOLEAN);
INSERT INTO events VALUES('2024-02-29',TRUE),(NULL,NULL);
CREATE TABLE copy_events(d DATETIME,active BOOL);
INSERT INTO copy_events SELECT * FROM events;
SELECT * FROM copy_events ORDER BY d;
-- case local-types-filter TYPES
CREATE TABLE events(id INT,d DATE);
INSERT INTO events VALUES(1,'2024-02-29'),(2,'2025-01-01');
SELECT id FROM events WHERE d>='2025-01-01' ORDER BY id;
-- case local-types-native TYPES
CREATE TABLE nums(i INT32,j INT64,x SINGLE,y EXTENDED);
INSERT INTO nums VALUES(-5,4294967297,2.25,4.125);
UPDATE nums SET i=i+1,x=x+1,y=y+1;
SELECT * FROM nums;
-- case local-types-aliases TYPES
CREATE TABLE nums(id BIGINT, amount FLOAT);
INSERT INTO nums VALUES(4294967297,0.125);
SELECT * FROM nums;
-- case local-types-update TYPES
CREATE TABLE events(t TIME, d TIMESTAMP, active BOOLEAN);
INSERT INTO events VALUES(NULL,NULL,FALSE);
UPDATE events SET t='15:00:01',d='2024-03-02 16:15:00',active=TRUE;
SELECT * FROM events;
-- case local-types-minmax TYPES
CREATE TABLE events(d DATE);
INSERT INTO events VALUES('2024-12-31'),('2024-01-01'),(NULL);
SELECT MIN(d),MAX(d) FROM events;
