unit uBare;

interface

type
  TCounter = class(TObject)
  private
    FCount: Integer;
    FX: Integer;
    FFlag: Boolean;
    FTotal: Integer;
    procedure TakeVar(var V: Integer);
  public
    procedure Run;
    procedure Shadow(FX: Integer);
    property Count: Integer read FCount write FCount;
  end;

procedure Free1;

implementation

procedure TCounter.TakeVar(var V: Integer);
begin
end;

procedure TCounter.Run;
var
  p: ^Integer;
  b: Boolean;
begin
  Inc(FCount);
  FX := 1;
  if FFlag then
    b := True;
  TakeVar(FTotal);
  p := @FX;
  FTotal += 2;
  Self.FCount := 3;
  if Self.FFlag then
    b := False;
  Count := 4;
end;

procedure TCounter.Shadow(FX: Integer);
begin
  FX := 5;
end;

procedure Free1;
var
  FCount: Integer;
begin
  FCount := 7;
end;

type
  THolder = class(TObject)
    FArr: array[0..1] of Integer;
    procedure Put;
  end;

procedure THolder.Put;
begin
  FArr[0] := 1;
end;

end.
