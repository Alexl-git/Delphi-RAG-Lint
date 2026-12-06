unit PvUnit;

interface

type
  TGetVal = function(A: Integer): Integer;
  TPing = procedure(Sender: TObject) of object;
  TRec = record
    GetVal: TGetVal;
  end;
  TRecArr = array of TRec;
  THolder = class
  private
    FOnPing: TPing;
  public
    procedure Fire;
    procedure Ping(Sender: TObject);
  end;

var
  GVal: TGetVal;

function Twice(A: Integer): Integer;
function UseField(const pT: TRecArr): Integer;
function UseLocal: Integer;
function UseParam(pF: TGetVal): Integer;
function UseGlobal: Integer;
function UseDirect: Integer;

implementation

function Twice(A: Integer): Integer;
begin
  Result := A * 2;
end;

function UseField(const pT: TRecArr): Integer;
begin
  Result := pT[0].GetVal(1);
end;

function UseLocal: Integer;
var
  vF: TGetVal;
begin
  vF := Twice;
  Result := vF(1);
end;

function UseParam(pF: TGetVal): Integer;
begin
  Result := pF(2);
end;

function UseGlobal: Integer;
begin
  Result := GVal(3);
end;

function UseDirect: Integer;
begin
  Result := Twice(4);
end;

procedure THolder.Fire;
begin
  if Assigned(FOnPing) then
    FOnPing(Self);
end;

procedure THolder.Ping(Sender: TObject);
begin
end;

end.
