unit Fixture;

interface

procedure Run;

implementation

type
  TBase = class
  end;

  TBox = class(TBase)
  end;

procedure A(Box: TBox);
begin
  if Assigned(Box) then
    Writeln('a');
  if Assigned(Box) then Writeln('b'); Writeln('two on a line');
  if Assigned(Box) then // a note
    Writeln('c');
  if Assigned(Box) then
    Writeln('d')
  else
    Writeln('not d');
  if Assigned(Box) then
    {$IFDEF ALT}
    Writeln('alt');
    {$ELSE}
    Writeln('e');
    {$ENDIF}
end;

procedure Run;
var
  B: TBox;
begin
  B:= TBox.Create;
  try
    A(B);
  finally
    B.Free;
  end;
end;

end.
