unit uReaderLoop;

interface

type
  TCells = class
  public
    Eof: Boolean;
    procedure Skip;
    procedure Show;
  end;

procedure Walk(pCells: TCells);
procedure Hang(pCells: TCells);

implementation

procedure TCells.Skip;
begin
  Eof := True;
end;

procedure TCells.Show;
begin
  Writeln(ClassName);
end;

procedure Walk(pCells: TCells);
begin
  while not pCells.Eof do
    pCells.Skip;
end;

procedure Hang(pCells: TCells);
begin
  while not pCells.Eof do // HIT
    pCells.Show;
end;

end.
