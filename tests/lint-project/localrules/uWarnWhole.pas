unit uWarnWhole;

interface

procedure One;
procedure Two;
procedure Three;

implementation

procedure One;
begin
  Writeln('1');
end;

{$PUSHOPT}
{$WARN SYMBOL_DEPRECATED OFF}
procedure Two;
begin
  Writeln('2');
end;
{$POPOPT}

procedure Three;
begin
  Writeln('3');
end;

end.
