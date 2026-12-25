unit uRecurse;

{ unconditional-recursion over branches: a line with the mark HIT is reported, every other line is not. }

interface

type
  TRecurser = class
  private
    FCount: Integer;
  public
    function HasInner: Boolean;
    procedure BothBranches(pFlag: Boolean);
    procedure OneBranch(pFlag: Boolean);
    procedure InTry;
    procedure WithSelf(pFlag: Boolean);
  end;

function BothSides(pValue: Integer): Integer;
function ThreeWays(pValue: Integer): Integer;
function OneSideEnds(pValue: Integer): Integer;
function InnerSideEnds(pValue: Integer): Integer;
function AfterHarmlessIf(pValue: Integer): Integer;
function AfterLeavingIf(pValue: Integer): Integer;
function AfterRaisingElse(pValue: Integer): Integer;
function AfterLoop(pValue: Integer): Integer;
function AfterLoopThatExits(pValue: Integer): Integer;
function ExitWithSelf(pValue: Integer): Integer;
function ExitWithValue(pValue: Integer): Integer;
function InCondition(pValue: Integer): Boolean;
function AfterCase(pValue: Integer): Integer;
function AfterCaseThatExits(pValue: Integer): Integer;
function Wrapped(const pText: string): Integer; overload;
function Wrapped(const pText: string; pBase: Integer): Integer; overload; external 'demo.dll' delayed;
function NamedLikeParam(const NamedLikeParam: string): string;
function NamedLikeLocal(pValue: Integer): Integer;
function GetEnvironmentVariable(const pName: string): string;
procedure TakesItsAddress;

implementation

uses
  Winapi.Windows,
  System.SysUtils;

function BothSides(pValue: Integer): Integer;
begin
  if pValue > 0 then
    Result := BothSides(pValue - 1) // HIT
  else
    Result := BothSides(pValue + 1);
end;

function ThreeWays(pValue: Integer): Integer;
begin
  if pValue > 0 then
  begin
    Writeln(pValue);
    Result := ThreeWays(pValue - 1); // HIT
  end
  else if pValue < 0 then
    Result := ThreeWays(pValue + 1)
  else
    Result := ThreeWays(1);
end;

function OneSideEnds(pValue: Integer): Integer;
begin
  if pValue > 0 then
    Result := OneSideEnds(pValue - 1)
  else
    Result := 0;
end;

function InnerSideEnds(pValue: Integer): Integer;
begin
  if pValue > 0 then
    Result := InnerSideEnds(pValue - 1)
  else if pValue < 0 then
    Result := InnerSideEnds(pValue + 1)
  else
    Result := 0;
end;

function AfterHarmlessIf(pValue: Integer): Integer;
begin
  if pValue > 10 then
    pValue := 10;
  Result := AfterHarmlessIf(pValue - 1); // HIT
end;

function AfterLeavingIf(pValue: Integer): Integer;
begin
  if pValue = 0 then
    Exit(0);
  Result := AfterLeavingIf(pValue - 1);
end;

function AfterRaisingElse(pValue: Integer): Integer;
begin
  if pValue > 0 then
    Writeln(pValue)
  else
    raise Exception.Create('end');
  Result := AfterRaisingElse(pValue - 1);
end;

function AfterLoop(pValue: Integer): Integer;
var
  I: Integer;
begin
  for I := 0 to 3 do
    Writeln(I);
  Result := AfterLoop(pValue - 1); // HIT
end;

function AfterLoopThatExits(pValue: Integer): Integer;
var
  I: Integer;
begin
  for I := 0 to 3 do
    if I = pValue then
      Exit(I);
  Result := AfterLoopThatExits(pValue - 1);
end;

function ExitWithSelf(pValue: Integer): Integer;
begin
  Exit(ExitWithSelf(pValue - 1)); // HIT
end;

function ExitWithValue(pValue: Integer): Integer;
begin
  if pValue < 5 then
    Exit(pValue);
  Exit(ExitWithValue(pValue - 1));
end;

function InCondition(pValue: Integer): Boolean;
begin
  if InCondition(pValue - 1) then // HIT
    Result := True
  else
    Result := False;
end;

function AfterCase(pValue: Integer): Integer;
begin
  case pValue of
    1: Writeln('one');
    2: Writeln('two');
  end;
  Result := AfterCase(pValue - 1); // HIT
end;

function AfterCaseThatExits(pValue: Integer): Integer;
begin
  case pValue of
    1: Exit(1);
    2: Writeln('two');
  end;
  Result := AfterCaseThatExits(pValue - 1);
end;

function Wrapped(const pText: string): Integer;
begin
  Result := Wrapped(pText, 10);
end;

function NamedLikeParam(const NamedLikeParam: string): string;
begin
  Result := Trim(NamedLikeParam);
end;

function NamedLikeLocal(pValue: Integer): Integer;
var
  NamedLikeLocal: Integer;
begin
  NamedLikeLocal := pValue + 1;
  try
    Result := Abs(NamedLikeLocal);
  finally
    Writeln(pValue);
  end;
end;

function GetEnvironmentVariable(const pName: string): string;
var
  Buffer: array[0..99] of Char;
begin
  SetString(Result, Buffer, Winapi.Windows.GetEnvironmentVariable(PChar(pName), Buffer, 100));
end;

function TRecurser.HasInner: Boolean;

  function HasInner: Boolean;
  begin
    Result := ParamCount > 3;
  end;

begin
  Result := not HasInner;
end;

procedure TakesItsAddress;
var
  P: Pointer;
begin
  P := @TakesItsAddress;
  if P = @TakesItsAddress then
    Writeln(1);
end;

procedure TRecurser.BothBranches(pFlag: Boolean);
begin
  Inc(FCount);
  if pFlag then
    BothBranches(False) // HIT
  else
    BothBranches(True);
end;

procedure TRecurser.OneBranch(pFlag: Boolean);
begin
  if pFlag then
    OneBranch(False);
  Inc(FCount);
end;

procedure TRecurser.InTry;
begin
  try
    Inc(FCount);
    InTry; // HIT
  finally
    Dec(FCount);
  end;
end;

procedure TRecurser.WithSelf(pFlag: Boolean);
begin
  if pFlag then
    Self.WithSelf(False) // HIT
  else
    Self.WithSelf(True);
end;

end.
