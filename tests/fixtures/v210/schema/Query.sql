/* sql-random-order, sql-join-without-condition, sql-list-in-column: queries */
select ID from PART order by RAND(); -- FIRE sql-random-order
select ID from PART order by NAME, GEN_UUID(); -- FIRE sql-random-order
select RAND() from PART order by ID;
select ID from PART where exists (select 1 from LOT order by ID) and RANDOM() > 5;

select A.ID, B.ID from PART A, LOT B; -- FIRE sql-join-without-condition
select * from PART, LOT where PART.NAME = 'x' or PART.AGE > 3;
select * from PART P, LOT L, ORD O where P.AGE > 1 and L.PART_ID = O.ID; -- FIRE sql-join-without-condition
select * from PART P join LOT L on P.AGE > 5; -- FIRE sql-join-without-condition
select * from PART P join LOT L on P.ID = P.PARENT_ID order by P.ID; -- FIRE sql-join-without-condition
select (select count(*) from PART A, LOT B where A.AGE > B.AGE) from PART;
create view GOV as select GO.ID from PART P left outer join LOT GO on (P.AGE > 5) order by P.ID; -- FIRE sql-join-without-condition
select * from PART A, LOT B where A.ID = B.PART_ID;
select * from PART A, LOT B where ID = PART_ID;
select * from PART A, CONFIG C where C.ID = 1;
select * from PART A, (select max(ID) M from LOT) B;
select * from PART A, RDB$DATABASE D;
select * from PART A, GET_LOTS(A.ID) G;
select * from PART A cross join LOT B;
select * from PART A natural join LOT B;
select * from PART A join LOT B using (ID);
select * from PART A left join LOT B on B.PART_ID = A.ID, ORD O where O.ID = A.ORD_ID;
with C as (select max(ID) M from LOT) select * from C, PART;
select extract(year from A.BORN) from PART A, LOT B where A.BORN between B.LOW and B.HIGH;
select "Part"."ID" from "Part", LOT where "Part".ID = LOT.PART_ID;
/* select * from PART, LOT; */
insert into LOG (T) values ('select * from PART, LOT');

select ID from PART where TAGS like '%,' || :TAG || ',%'; -- FIRE sql-list-in-column
select ID from PART where ',' || TAGS || ',' like '%,5,%'; -- FIRE sql-list-in-column
select ID from PART where ';' || TAGS || ';' containing ';' || PART.ID || ';'; -- FIRE sql-list-in-column
select ID from PART where NAME like '%' || :TAG || '%';
select ID from PART where NAME like '%, Inc%';
select ID from PART where NAME containing ',';
