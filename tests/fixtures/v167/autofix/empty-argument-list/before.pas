unit RcfUnit;

interface

uses
  System.Classes;

type
  TWorker = class
  public
    constructor Create;
  end;

procedure RunAll;

implementation

constructor TWorker.Create;
begin
  inherited Create();
end;

procedure RunAll;
var
  W: TWorker;
  L: TStringList;
begin
  W := TWorker.Create();
  L := TStringList.Create();
  try
    L.Add('x');
  finally
    L.Free;
    W.Free;
  end;
end;

end.