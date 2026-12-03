unit uP;

interface

uses
  uK;

procedure DoP;

implementation

procedure DoP;
var
  X: TK;
begin
  X:= TK.Create;
  try
    X.KName;
  finally
    X.Free;
  end;
end;

end.