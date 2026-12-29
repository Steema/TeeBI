-- LIKE matches ASCII case-insensitively and treats _ as one Unicode character.
CREATE TABLE patterns (id INTEGER, valueText TEXT, patternText TEXT);
INSERT INTO patterns VALUES (1,'Abc','a%'),(2,'a_c','a!_c'),(3,'a%c','a!%c'),(4,'','%'),(5,NULL,'a%'),(6,'a😀c','a_c'),(7,'É','é'),(8,'axaxc','%axc'),(9,'abc',NULL);
SELECT id FROM patterns WHERE valueText NOT LIKE 'a_c' ORDER BY id;
SELECT id FROM patterns WHERE valueText LIKE 'a!_c' ESCAPE '!' OR valueText LIKE 'a!%c' ESCAPE '!' ORDER BY id;
SELECT id, valueText LIKE patternText ESCAPE '!', valueText NOT LIKE patternText ESCAPE '!' FROM patterns ORDER BY id;
SELECT id FROM patterns WHERE valueText LIKE 'a%%c' AND id > 2 ORDER BY id;
SELECT id FROM patterns WHERE valueText LIKE '' ORDER BY id;
DELETE FROM patterns WHERE valueText LIKE '%axc';
SELECT id FROM patterns ORDER BY id;
