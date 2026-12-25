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

procedure A(Box: TBox; Cap: TLid);
begin
  with Box do
    with Cap do
      Color:= Wide + 1;
  with Box do
  begin
    Wide:= 3;
    with Cap do
    begin
      Color:= Color + Wide; // a note
    end;
  end;
  with Box do with Cap do Color:= Color + 1; Writeln('two on a line ', Box.Lid.Color);
  with Box do
    with Cap do
    begin
      Color:= Color + Wide;
      {$IFDEF ALT}
      Color:= Color + High + 10;
      {$ENDIF}
    end;
  Writeln(Box.Wide, ' ', Box.Lid.Color);
end;

procedure Run;
var
  B: TBox;
begin
  B:= TBox.Create;
  B.Lid:= TLid.Create;
  try
    A(B, B.Lid);
  finally
    B.Lid.Free;
    B.Free;
  end;
end;

end.
