unit Fixture;

interface

procedure Alone(X: Integer);
procedure First(X: Integer); procedure Second(X: Integer);
procedure Noted(X: Integer); // a note
/// <summary>A documented one.</summary>
procedure Documented(X: Integer);
{$IFDEF ALT}
procedure Cond(X: Integer);
{$ELSE}
procedure Cond(X: Integer);
{$ENDIF}
procedure {$IFDEF ALT} Other {$ELSE} Another {$ENDIF} (X: Integer);
{$IFNDEF ALT}
procedure Around(X: Integer);
{$ENDIF}
procedure Marked(X: Integer); // dl:ok too-many-parameters -- reviewed
procedure Run;

implementation

procedure Alone(X: Integer);
begin
  Writeln('alone ', X);
end;

procedure First(X: Integer);
begin
  Writeln('first ', X);
end;

procedure Second(X: Integer);
begin
  Writeln('second ', X);
end;

procedure Noted(X: Integer);
begin
  Writeln('noted ', X);
end;

procedure Documented(X: Integer);
begin
  Writeln('documented ', X);
end;

procedure Cond(X: Integer);
begin
  Writeln('cond ', X);
end;

procedure {$IFDEF ALT} Other {$ELSE} Another {$ENDIF} (X: Integer);
begin
  Writeln('other ', X);
end;

{$IFNDEF ALT}
procedure Around(X: Integer);
begin
  Writeln('around ', X);
end;
{$ENDIF}

procedure Marked(X: Integer);
begin
  Writeln('marked ', X);
end;

procedure Run;
begin
  Alone(1);
  First(1);
  Second(1);
  Noted(1);
  Documented(1);
  Cond(1);
  {$IFDEF ALT} Other(1); {$ELSE} Another(1); Around(1); {$ENDIF}
  Marked(1);
end;

end.
