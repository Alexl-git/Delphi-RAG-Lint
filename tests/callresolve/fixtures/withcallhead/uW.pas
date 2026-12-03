unit uW;

interface

type
  TLeaf = class
  public
    FLeaf: Integer;
    procedure Make(A: Integer);
  end;

  THolder = class
  public
    function Names: TLeaf;
  end;

procedure Run(H: THolder; U: TNotIndexed);

implementation

procedure TLeaf.Make(A: Integer);
begin
end;

function THolder.Names: TLeaf;
begin
  Result := nil;
end;

procedure Run(H: THolder; U: TNotIndexed);
var
  X: Integer;
begin
  with H do
    X := Names().FLeaf; // W1
  with H do
    Names().Make(1); // W2
  X := H.Names().FLeaf; // C1
  with U do
    X := Names().FLeaf; // N1
  if X > 0 then
    Exit;
end;

end.
