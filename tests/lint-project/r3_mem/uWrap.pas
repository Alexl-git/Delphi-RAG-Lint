unit uWrap;

interface

type
  TBox = class
    Data: Pointer;
  end;
  TWrapper = class
  private
    procedure Wrap(AData: Pointer; ACount: Integer); overload;
    function Wrap(AData: Pointer): TBox; overload;
    procedure Measure(AData: Pointer; ACount: Integer); overload;
    function Measure(AData: Pointer): Integer; overload;
  public
    function MakeBox: TBox;
    function MakeNumber: Integer;
  end;

procedure Lose;
procedure LoseToo;

implementation

procedure TWrapper.Wrap(AData: Pointer; ACount: Integer);
begin
  Writeln(ACount);
end;

function TWrapper.Wrap(AData: Pointer): TBox;
begin
  Result:= TBox.Create;
  Result.Data:= AData;
end;

procedure TWrapper.Measure(AData: Pointer; ACount: Integer);
begin
  Writeln(ACount);
end;

function TWrapper.Measure(AData: Pointer): Integer;
begin
  Result:= PInteger(AData)^;
end;

function TWrapper.MakeBox: TBox;
var
  P: Pointer;
begin
  GetMem(P, 16); // OK raw-memory-leak
  Result:= Wrap(P);
end;

function TWrapper.MakeNumber: Integer;
var
  P: Pointer;
begin
  GetMem(P, 16); // HIT raw-memory-leak
  Result:= Measure(P);
end;

procedure Lose;
var
  P: Pointer;
begin
  GetMem(P, 16); // HIT raw-memory-leak
  PInteger(P)^:= 1;
end;

procedure LoseToo;
var
  P: Pointer;
begin
  GetMem(P, 16); // HIT raw-memory-leak
  PInteger(P)^:= 2;
end;

end.