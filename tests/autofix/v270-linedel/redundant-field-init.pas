unit Fixture;

interface

procedure Run;

implementation

type
  TBox = class
  private
    FA: Integer;
    FB: Integer;
    FC: Integer;
    FD: Integer;
  public
    constructor Create(X, Y: Integer);
    function Total: Integer;
  end;

constructor TBox.Create(X, Y: Integer);
begin
  inherited Create;
  FA:= 0;
  FB:= 0; Writeln('two on a line');
  FC:= 0; // a note
  if (X > 1)
    and (Y > 1) then
    FD:= 0;
  Writeln('after a split if');
  if X > 1 then { why }
    FA:= 0;
  Writeln('after a commented if');
  if X > 1 then FB:= 0;
end;

function TBox.Total: Integer;
begin
  Result:= FA + FB + FC + FD;
end;

procedure Run;
var
  B: TBox;
begin
  B:= TBox.Create(1, 1);
  try
    Writeln(B.Total);
  finally
    B.Free;
  end;
end;

end.
