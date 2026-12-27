unit uDebug;

interface

procedure Before;
procedure OnlyComment;
procedure OnlyStore;
procedure After;

implementation

function Calc: Integer;
begin
  Result:= Random(5);
end;

procedure Before;
var
  X: Integer;
begin
  X:= Calc;
  {$IFDEF TRACE_ALL}
  Writeln(X);
  {$ENDIF}
  Writeln(X);
  X:= Calc; // HIT overwrite-before-read
end;

procedure OnlyComment;
var
  X: Integer;
begin
  X:= Calc;
  Writeln(X);
  X:= Calc; // HIT overwrite-before-read
  {$IFDEF TRACE_ALL}
  Writeln('done'); // x is old here
  {$ENDIF}
end;

procedure OnlyStore;
var
  X: Integer;
begin
  X:= Calc;
  Writeln(X);
  X:= Calc; // HIT overwrite-before-read
  {$IFDEF TRACE_ALL}
  X:= 5;
  {$ENDIF}
end;

procedure After;
var
  X: Integer;
begin
  X:= Calc;
  Writeln(X);
  X:= Calc; // OK overwrite-before-read
  {$IFDEF TRACE_ALL}
  Writeln(X);
  {$ENDIF}
end;

end.
