unit Fixture;

interface

procedure Run;

implementation

procedure Work(X: Integer);
begin
  {$IFDEF ALT}
  X:= X + 1;
  {$ELSE}
  X:= X;
  {$ENDIF}
  Writeln(X);
  if X > 1 then {$IFDEF ALT} Writeln('alt') {$ELSE} X:= X {$ENDIF};
  Writeln('b');
  if X > 1 then
    {$IFDEF ALT}
    Writeln('alt');
    {$ELSE}
    X:= X;
    {$ENDIF}
  Writeln('c');
  X:= {$IFDEF ALT} X + 1 {$ELSE} X {$ENDIF};
  Writeln(X);
  X:= X {$IFDEF ALT} + 1 {$ENDIF};
  Writeln(X);
end;

procedure Run;
begin
  Work(1);
  Work(2);
end;

end.
