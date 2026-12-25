unit Fixture;

interface

procedure Run;

implementation

procedure A;
var
  U: Integer;
  K: Integer;
begin
  K:= 1;
  {$IFDEF ALT}
  U:= 2;
  Writeln(U);
  {$ENDIF}
  Writeln('a ', K);
end;

procedure B;
var
  {$IFDEF ALT}
  K: string;
  {$ELSE}
  U: Integer;
  K: Integer;
  {$ENDIF}
begin
  K:= {$IFDEF ALT} 'x' {$ELSE} 1 {$ENDIF};
  Writeln('b ', K);
end;

procedure C;
{$IFNDEF ALT}
var
  U: Integer;
{$ENDIF}
begin
  Writeln('c');
end;

procedure D;
var
  {$IFDEF ALT} K: Integer; {$ELSE} U: Integer; {$ENDIF}
begin
  {$IFDEF ALT} K:= 1; Writeln(K); {$ENDIF}
  Writeln('d');
end;

procedure E;
var
  U: {$IFDEF ALT} string {$ELSE} Integer {$ENDIF};
begin
  Writeln('e');
end;

procedure Run;
begin
  A;
  B;
  C;
  D;
  E;
end;

end.
