unit SeedLib;

{ v170 LIBSPEED fixture: the unit PROJ_X copies into a project index. Its refs reach its own members, a
  type of another library unit by name and through a routine result, and names a project may declare too. }

interface

uses
  SeedOther;

type
  TSeedBase = class
  strict private
    FOther: TSeedOther;
    FTotal: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Add(A: Integer); virtual;
    function Sum(A, B: Integer): Integer;
    procedure Run;
{$IFDEF PROJ_X}
    procedure Extra;
{$ENDIF}
    property Total: Integer read FTotal write FTotal;
  end;

  TSeedChild = class(TSeedBase)
  public
    procedure Add(A: Integer); override;
  end;

var
  SeedCount: Integer;

procedure Swap2(var A, B: Integer);
function Twice(A: Integer): Integer;

implementation

procedure Swap2(var A, B: Integer);
var
  T: Integer;
begin
  T:= A;
  A:= B;
  B:= T;
end;

function Twice(A: Integer): Integer;
begin
  Result:= A * 2;
end;

constructor TSeedBase.Create;
begin
  inherited Create;
  FOther:= TSeedOther.Create;
  FOther.FCount:= 3;
end;

destructor TSeedBase.Destroy;
begin
  FOther.Free;
  inherited Destroy;
end;

procedure TSeedBase.Add(A: Integer);
begin
  FTotal:= FTotal + Twice(A);
  Inc(SeedCount);
end;

function TSeedBase.Sum(A, B: Integer): Integer;
var
  X, Y: Integer;
begin
  X:= Twice(A);
  Y:= FOther.Twist(ScaleOf(B));
  Swap2(X, Y);
  Result:= X + Y + MakeOther.Twist(X);
end;

procedure TSeedBase.Run;
begin
  Add(1);
  Add(Sum(2, 3));
  Total:= Total + Sum(Total, Twice(Total));
  if Total > 10 then Run;
end;

{$IFDEF PROJ_X}
procedure TSeedBase.Extra;
var
  C: TSeedChild;
begin
  C:= TSeedChild.Create;
  try
    C.Add(Sum(1, 2));
    C.Run;
    Total:= C.Total;
  finally
    C.Free;
  end;
end;
{$ENDIF}

procedure TSeedChild.Add(A: Integer);
begin
  inherited Add(A);
  Total:= Total + Twice(Sum(A, A));
end;

end.