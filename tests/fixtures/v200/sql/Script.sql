/* A comment: where X = null */
insert into LOG values (1, 'a'); -- FIRE sql-insert-without-columns
insert into LOG values (2, 'b');
insert into LOG (ID, NAME) values (3, 'c');
insert into LOCALT values (1);
create table LOCALT (A integer);
update LOG set NAME = null where ID = 3;
delete from LOG where NAME = null; -- FIRE sql-null-comparison
select ID from LOG where NAME is not distinct from null;
select ID from LOG where NAME like '%b'; -- FIRE sql-like-leading-wildcard

set term ^;
create procedure LASTSTOP (ID integer not null, XROWS integer not null = 1) as
begin
  ID = null;
end^
create trigger LOG_BI for LOG before insert as
declare variable X integer = null;
begin
  X = null;
  new.NAME = null;
  if (new.ID is null) then new.ID = null;
  if (new.ID = null) then -- FIRE sql-null-comparison
    X = 1;
  else X = null;
end^
set term ;^
