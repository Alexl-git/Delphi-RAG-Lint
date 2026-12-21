unit Rp2Unit;

{ refactor-preview/1 second fixture (2.1 F01B): a routine with no interface declaration, an include use, a literal to
  extract, a routine to change the signature of. }

interface

procedure Rp2Run;
procedure Rp2Mark;
function Rp2Add(pA: Integer): Integer;

implementation

procedure Rp2Hidden;
begin
  Writeln('never called, never declared');
end;

procedure Rp2Mark;
begin
  Writeln('marked');
end;

function Rp2Add(pA: Integer): Integer;
begin
  Result:= pA + 1;
end;

procedure Rp2Run;
var
  Total: Integer;
begin
  Total:= 0;
  Total:= Total + 1;
  Total:= Total + 2;
  Writeln(Rp2Add(Total) + 4096);
  {$I Rp2Inc.inc}
end;

procedure Rp2Cond(pFlag: Boolean);
var
  Counter: Integer;
begin
  Counter:= 0;
  if pFlag then Counter:= 5;
  Writeln(Counter);
end;

end.