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
  if Box is TBase then
    Writeln('a');
  if Box is TBase then Writeln('b'); Writeln('two on a line');
  if Box is TBase then // a note
    Writeln('c');
  if Box is TBase then
    Writeln('d')
  else
    Writeln('not d');
  if Box is TBase then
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
