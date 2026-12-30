unit CsArgs;

interface

type
  TOption = (opOne, opTwo);
  TOptions = set of TOption;

  TCount = class
  private
    FNo: Integer;
    function GetItem(I: Integer): Integer;
  public
    Total: Integer;
    function NextNo: Integer;
    property Tick: Integer read NextNo;
    property Items[I: Integer]: Integer read GetItem; default;
  end;

const
  LIMIT = 7;

procedure DropGetter(A, B: Integer);
procedure DropBare(A, B: Integer);
procedure DropUnknown(A: Integer; B: TDateTime);
procedure DropIndex(A, B: Integer);
procedure DropField(A, B: Integer);
procedure DropLocal(A, B: Integer);
procedure DropConst(A, B: Integer);
procedure DropSet(A: Integer; B: TOptions);
procedure DropText(A: Integer; B: string);
procedure SwapGetter(A, B: Integer);
procedure SwapBare(A, B: Integer);
procedure SwapPlain(A, B: Integer);
procedure KeepGetter(A, B: Integer);
procedure CallAll(C: TCount; P: Integer);

implementation

function TCount.NextNo: Integer;
begin
  Inc(FNo);
  Result:= FNo;
end;

function TCount.GetItem(I: Integer): Integer;
begin
  Inc(FNo);
  Result:= FNo + I;
end;

procedure DropGetter(A, B: Integer);
begin
end;

procedure DropBare(A, B: Integer);
begin
end;

procedure DropUnknown(A: Integer; B: TDateTime);
begin
end;

procedure DropIndex(A, B: Integer);
begin
end;

procedure DropField(A, B: Integer);
begin
end;

procedure DropLocal(A, B: Integer);
begin
end;

procedure DropConst(A, B: Integer);
begin
end;

procedure DropSet(A: Integer; B: TOptions);
begin
end;

procedure DropText(A: Integer; B: string);
begin
end;

procedure SwapGetter(A, B: Integer);
begin
end;

procedure SwapBare(A, B: Integer);
begin
end;

procedure SwapPlain(A, B: Integer);
begin
end;

procedure KeepGetter(A, B: Integer);
begin
end;

procedure CallAll(C: TCount; P: Integer);
var
  N: Integer;
begin
  N:= 3;
  DropGetter(1, C.Tick);  // DropGetter
  DropBare(1, C.NextNo);  // DropBare
  DropUnknown(1, Now);  // DropUnknown
  DropIndex(1, C[2]);  // DropIndex
  DropField(1, C.Total);  // DropField
  DropLocal(1, N + P * 2);  // DropLocal
  DropConst(1, LIMIT + $FF);  // DropConst
  DropSet(1, [opOne, opTwo]);  // DropSet
  DropText(1, 'a Tick, b' + #13);  // DropText
  SwapGetter(C.Tick, C.Total);  // SwapGetter
  SwapBare(C.NextNo, N);  // SwapBare
  SwapPlain(C.Total, N);  // SwapPlain
  KeepGetter(C.Tick, 1);  // KeepGetter
end;

end.
