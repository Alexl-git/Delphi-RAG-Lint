unit LibA;

interface

type
  TTone = (toLow, toHigh);

  TJar = record
    Size: Integer;
  end;

  TStone = class
  public
    procedure Polish;
    procedure Buff; virtual;
  end;

function Pick(pValue: Integer): Integer;
function Spin(pValue: Integer): Integer;
function Weigh(pValue: Integer): Integer;
procedure Rest;

implementation

procedure TStone.Polish;
begin
end;

procedure TStone.Buff;
begin
end;

function Pick(pValue: Integer): Integer;
begin
  Result:= pValue;
end;

function Spin(pValue: Integer): Integer;
begin
  Result:= pValue;
end;

function Weigh(pValue: Integer): Integer;
begin
  Result:= pValue;
end;

procedure Rest;
begin
end;

end.
