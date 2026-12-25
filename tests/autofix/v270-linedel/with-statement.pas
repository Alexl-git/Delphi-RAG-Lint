unit Fixture;

interface

procedure Run;

implementation

type
  TLid = class
    Color: Integer;
  end;

  TBox = class
    Wide: Integer;
    High: Integer;
    Lid: TLid;
  end;

procedure A(Box: TBox);
begin
  with Box do
    Wide:= 1;
  with Box do Wide:= Wide + 1; Writeln('two on a line ', Box.Wide);
  with Box do // a note
  begin
    // the height
    High:= 2; // another
  end;
  if Box.Wide > 1 then
    with Box do
      High:= High + 1
  else
    Writeln('else');
  with Box do
  begin
    Wide:= High;
    {$IFDEF ALT}
    Wide:= Wide + 10;
    {$ENDIF}
  end;
  with Box do
    {$IFDEF ALT}
    Wide:= Wide + 100;
    {$ELSE}
    Wide:= Wide + 200;
    {$ENDIF}
  Writeln(Box.Wide, ' ', Box.High);
end;

procedure Run;
var
  B: TBox;
begin
  B:= TBox.Create;
  B.Lid:= TLid.Create;
  try
    A(B);
  finally
    B.Lid.Free;
    B.Free;
  end;
end;

end.
