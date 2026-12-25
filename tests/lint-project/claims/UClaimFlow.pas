unit UClaimFlow;

interface

type
  TFlowItem = class
  private
    FCount: Integer;
  public
    procedure Run;
    property Count: Integer read FCount write FCount;
  end;

  TFlowHolder = class
  private
    FItem: TFlowItem;
    FLastSeen: Integer;
    FNever: Integer;
  public
    procedure DropAndUse;
    procedure Remember(pValue: Integer);
    destructor Destroy; override;
  end;

  PFlowCount = ^Integer;

function SelfCall(pValue: Integer): Integer;
procedure SelfCallProc;
function ListRecursive(pValue: Integer): Integer;
procedure IndexErrors;
procedure NilUse(pItem: TFlowItem);
procedure SuspiciousBounds(pCount: Integer; const pText: string);
function WriteOnly(pValue: Integer): Integer;
procedure NeverSet(var pValue: Integer; const pStep: Integer);
procedure NeverSetRead(var pValue: Integer; var pOther: string);
procedure IsSet(var pValue: Integer);
procedure WriteLogLine(var pLog: TextFile; const pLine: string);
function SometimesSet(pValue: Integer): Integer;
function SetInCase(pValue: Integer): Boolean;
function NeverSetAtAll(pValue: Integer): Integer;
function AlwaysSet(pValue: Integer): Integer;
function AfterLoop(pCount: Integer): Integer;
procedure SelfAssign(pValue: Integer);
procedure Overlay(pValue: Integer);

implementation

uses
  System.SysUtils, System.Classes;

var
  GSink: Integer = 0;

procedure Keep(pValue: Integer);
begin
  GSink := GSink + pValue;
end;

{ TFlowItem }

procedure TFlowItem.Run;
begin
  Inc(FCount);
end;

{ TFlowHolder }

procedure TFlowHolder.DropAndUse;
begin
  FItem := nil;
  FItem.Run; // SILENT nil-then-used nil-returning-call-dereferenced
end;

procedure TFlowHolder.Remember(pValue: Integer);
begin
  FLastSeen := pValue; // SILENT set-never-read write-only-local
  Keep(FNever);
end;

destructor TFlowHolder.Destroy;
begin
  FItem.Free;
  inherited;
end;

function SelfCall(pValue: Integer): Integer;
begin
  Result := SelfCall(pValue + 1); // HIT calls-itself-always unconditional-recursion
end;

procedure SelfCallProc;
begin
  Keep(1);
  SelfCallProc; // HIT calls-itself-always unconditional-recursion
end;

function SelfCallBoth(pValue: Integer): Integer;
begin
  if pValue > 0 then
    Result := SelfCallBoth(pValue - 1) // SILENT calls-itself-always unconditional-recursion
  else
    Result := SelfCallBoth(pValue + 1);
end;

function ListRecursive(pValue: Integer): Integer;
begin
  if pValue <= 0 then
    Exit(0);
  Result := ListRecursive(pValue - 1); // OK calls-itself-always
end;

procedure IndexErrors;
var
  Small: array[0..9] of Integer;
  Dyn: TArray<Integer>;
  I: Integer;
begin
  I := 12; // HIT index-out-of-range index-possibly-out-of-range
  Small[0] := 1;
  Small[I] := 1;
  for I := 0 to 10 do
    Small[I] := I; // HIT index-out-of-range loop-index-exceeds-static-array
  SetLength(Dyn, 3);
  Dyn[3] := 1; // SILENT index-out-of-range constant-index-out-of-range
  for I := 0 to 9 do
    Small[I] := I; // OK index-out-of-range
  Keep(Small[1] + Dyn[2]); // OK index-out-of-range
end;

procedure NilUse(pItem: TFlowItem);
var
  Local: TFlowItem;
  P: PFlowCount;
begin
  Local := nil;
  Local.Run; // SILENT nil-then-used nil-returning-call-dereferenced
  P := nil;
  P^ := 1; // SILENT nil-then-used nil-returning-call-dereferenced
  if pItem = nil then
    pItem.Run; // SILENT nil-then-used nil-check-after-dereference
  Local := pItem;
  Local.Run; // OK nil-then-used
end;

procedure NilCheckLate(pItem: TFlowItem);
begin
  pItem.Run;
  if pItem <> nil then // HIT nil-then-used nil-check-after-dereference
    pItem.Run;
end;

procedure SuspiciousBounds(pCount: Integer; const pText: string);
var
  I: Integer;
  List: TStringList;
  Dyn: TArray<Integer>;
begin
  List := TStringList.Create;
  try
    SetLength(Dyn, pCount);
    for I := 0 to List.Count do // HIT suspicious-for-bound off-by-one-count
      Keep(I);
    for I := 0 to Length(Dyn) do // HIT suspicious-for-bound off-by-one-count
      Keep(I);
    for I := 0 to High(Dyn) + 1 do // HIT suspicious-for-bound loop-off-by-one
      Keep(I);
    for I := List.Count downto 0 do // HIT suspicious-for-bound loop-off-by-one
      Keep(I);
    for I := 10 to 1 do // HIT suspicious-for-bound for-reversed-bounds
      Keep(I);
    for I := List.Count - 1 to 0 do // HIT suspicious-for-bound for-reversed-bounds
      Keep(I);
    for I := 0 to Length(pText) do // HIT suspicious-for-bound off-by-one-count
      Keep(I);
    for I := 0 to List.Count - 1 do // OK suspicious-for-bound
      Keep(I);
    for I := Length(pText) downto 1 do // OK suspicious-for-bound
      Keep(I);
    for I := 1 to Length(pText) do // OK suspicious-for-bound
      Keep(I);
  finally
    List.Free;
  end;
end;

function WriteOnly(pValue: Integer): Integer;
var
  Dead: Integer; // HIT set-never-read write-only-local
  DeadText: string; // HIT set-never-read write-only-local
  Used: Integer; // OK set-never-read
begin
  Dead := pValue * 2;
  DeadText := IntToStr(pValue);
  Used := pValue + 1;
  Result := Used;
end;

procedure NeverSet(var pValue: Integer; const pStep: Integer); // HITX var-never-set var-param-never-written
begin
  Keep(pStep);
  if pValue > 1 then
    Keep(pValue);
end;

procedure WriteLogLine(var pLog: TextFile; const pLine: string); // OK var-never-set
begin
  Writeln(pLog, pLine);
end;

procedure NeverSetRead(var pValue: Integer; var pOther: string); // HITX var-never-set var-param-never-written
begin
  Keep(pValue + Length(pOther));
end;

procedure NeverSetNested(var pItem: TFlowItem); // HITX var-never-set var-param-never-written
begin
  pItem.Run;
end;

procedure IsSet(var pValue: Integer); // OK var-never-set
begin
  pValue := pValue + 1;
end;

procedure IsSetByCall(var pValue: Integer); // OK var-never-set
begin
  IsSet(pValue);
end;

function SometimesSet(pValue: Integer): Integer; // HIT result-not-always-set function-result-not-set
begin
  if pValue > 0 then
    Result := 1;
end;

function SetInCase(pValue: Integer): Boolean; // HIT result-not-always-set function-result-not-set
begin
  case pValue of
    1: Result := True;
    2: Result := False;
  end;
end;

function NeverSetAtAll(pValue: Integer): Integer; // HIT result-not-always-set function-result-not-set
begin
  Keep(pValue);
end;

function AlwaysSet(pValue: Integer): Integer; // OK result-not-always-set
begin
  if pValue > 0 then
    Result := 1
  else
    Result := 2;
end;

function AfterLoop(pCount: Integer): Integer;
var
  I: Integer;
begin
  for I := 0 to pCount do
    Keep(I);
  Result := I; // HIT loop-variable-after-loop loop-var-after-loop
  for I := pCount downto 1 do
    Keep(I);
  Keep(I); // HITX loop-variable-after-loop loop-var-after-loop
  for I := 0 to pCount do
    if I > 3 then
      Break;
  if I > 3 then // HIT loop-variable-after-loop loop-var-after-loop
    Keep(1);
  for I := 0 to pCount do
    Keep(I); // OK loop-variable-after-loop
  I := 7;
  Keep(I); // OK loop-variable-after-loop
end;

procedure MaybeAfterLoop(pCount: Integer; pRun: Boolean);
var
  I: Integer;
begin
  I := 0;
  if pRun then
    for I := 0 to pCount do
      Keep(I);
  Keep(I); // HITX loop-variable-maybe-after-loop loop-var-after-loop
  for I := 0 to pCount do
    Keep(I);
  if pRun then
    I := 1;
  Keep(I); // HITX loop-variable-maybe-after-loop loop-var-after-loop
  for I := 0 to pCount do
    Keep(I);
  if pRun then
    Keep(I); // HITX loop-variable-maybe-after-loop loop-var-after-loop
  if pRun then
    I := 1
  else
    I := 2;
  Keep(I); // OK loop-variable-maybe-after-loop
end;

procedure SelfAssign(pValue: Integer);
var
  Item: TFlowItem;
  Arr: array[0..3] of Integer;
begin
  GSink := GSink; // HIT assigned-to-itself self-assignment
  Item := TFlowItem.Create;
  try
    Item.Count := Item.Count; // OK assigned-to-itself
    Arr[1] := pValue;
    Arr[1] := arr[1]; // HIT assigned-to-itself self-assignment
    Arr[2] := Arr[1]; // OK assigned-to-itself
    Item.FCount := Item.FCount; // HIT assigned-to-itself self-assignment
    Keep(Arr[2]);
  finally
    Item.Free;
  end;
end;

procedure Overlay(pValue: Integer);
var
  Bytes: array[0..3] of Byte absolute pValue; // HIT absolute-variable absolute-overlay
  Whole: Int64;
  Halves: array[0..1] of Cardinal absolute Whole; // HIT absolute-variable absolute-overlay
  Plain: Integer; // OK absolute-variable
begin
  Whole := 5;
  Plain := Bytes[0];
  Keep(Plain + Integer(Halves[0]));
end;

var
  GBase: Integer = 1;
  GAlias: Integer absolute GBase; // HIT absolute-variable absolute-overlay

initialization
  Keep(GAlias);
  SelfCallBoth(1);
  NilCheckLate(nil);
  MaybeAfterLoop(1, True);

end.
