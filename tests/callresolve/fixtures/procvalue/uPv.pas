unit uPv;

interface

type
  TNoArg = procedure of object;
  TPlainProc = procedure;
  TIntFunc = function: Integer;

  TPvPort = class
  public
    FOnTouch: TNoArg;
    procedure Touch;
    procedure Wire;
  end;

  TPvUser = class
  private
    FProc: TPlainProc;
    FFunc: TIntFunc;
  public
    procedure Ping;
    procedure Hook(pPort: TPvPort);
  end;

procedure Helper;
function Answer: Integer;

implementation

procedure Helper;
begin
end;

function Answer: Integer;
begin
  Result := 42;
end;

procedure TPvPort.Touch;
begin
end;

procedure TPvPort.Wire;
begin
  FOnTouch := Touch; { PV1 }
end;

procedure TPvUser.Ping;
begin
end;

procedure TPvUser.Hook(pPort: TPvPort);
var
  N: Integer;
begin
  with pPort do
    FOnTouch := Touch; { PV2 }
  pPort.FOnTouch := Ping; { PV3 }
  FProc := Helper; { PV4 }
  FFunc := Answer; { PV5 }
  N := Answer; { PC1 }
  if N > 0 then
    Ping; { PC2 }
end;

end.
