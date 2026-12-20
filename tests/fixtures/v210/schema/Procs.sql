/* sql-hidden-exception, sql-unused-variable, sql-cursor-not-closed. The last block uses ; inside the body without SET TERM. */
set term ^ ;
create or alter procedure P1 (ID integer) returns (N integer) as
declare variable USED integer = 0;
declare variable IDLE integer; -- FIRE sql-unused-variable
declare IDLE2 varchar(10) = 'a'; -- FIRE sql-unused-variable
declare variable INTOVAR integer;
begin
  select count(*) from PART into :INTOVAR;
  USED = case when INTOVAR > 1 then 1 else 2 end;
  N = USED;
  when any do begin end -- FIRE sql-hidden-exception
end^
create trigger T1 for PART before insert as
begin
  begin
    new.ID = 1;
    when any do exit; -- FIRE sql-hidden-exception
  end
  begin
    new.ID = 2;
    when any do begin /* the row may exist */ end
  end
  begin
    new.ID = 3;
    when any do begin insert into LOG (T) values ('x'); exception; end
  end
  begin
    new.ID = 4;
    when sqlcode -803 do begin end
    when any do new.ID = -1;
  end
end^
create procedure P2 as
declare C1 cursor for (select ID from PART);
declare C2 scroll cursor for (select ID from LOT);
declare variable X integer;
begin
  open C1;
  fetch C1 into :X;
  close C1;
  open C2; -- FIRE sql-cursor-not-closed
  fetch C2 into :X;
  for select ID from PART into :X as cursor C3 do X = 1;
end^
alter trigger T1 inactive^
set term ; ^
execute block as
declare variable LEFTOVER integer; -- FIRE sql-unused-variable
begin
  delete from LOG;
end;
create table AFTERBLOCK (A integer); -- FIRE sql-table-without-primary-key
