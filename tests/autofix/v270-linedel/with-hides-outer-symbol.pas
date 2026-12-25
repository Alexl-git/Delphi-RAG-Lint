unit Fixture;

interface

procedure Run;

implementation

type
  TBox = class
    Width: Integer;
    Height: Integer;
  end;

procedure A(Box: TBox);
var
  Width: Integer;
begin
  Width:= 1;
  with Box do
  begin
    Width:= 5; // a note
    Height:= 2;
  end;
  with Box do Width:= Width + 1; Writeln('two on a line ', Width);
  with Box do
  begin
    {$IFDEF ALT}
    Height:= Width;
    {$ELSE}
    Width:= Height;
    {$ENDIF}
  end;
  Writeln(Width, Box.Width, Box.Height);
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
