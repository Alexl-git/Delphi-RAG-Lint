unit uResult;

{ function-result-never-used. A line that ends with the mark must carry the rule, every other line must not. }

interface

type
  TCheck = function: Boolean;

  IStore = interface
    ['{6E0B8D6B-3B0E-4D52-9E1B-0E9B6F9C3A11}']
    function Flush: Boolean;
  end;

  TStore = class(TInterfacedObject, IStore)
  private
    FCount: Integer;
    function GetSize: Integer;
  published
    function Published1: Boolean;
  public
    function Save: Boolean; // HIT
    function Load: Boolean;
    function Flush: Boolean;
    function Named(const AName: string): TStore;
    function Virt: Boolean; virtual;
    function Part(AIndex: Integer): Boolean; overload; // HIT
    function Part(const AName: string): Boolean; overload;
    function Base(AIndex: Integer): Boolean; // HIT
    class function Reset: Boolean; // HIT
    property Size: Integer read GetSize;
  end;

  TOther = class(TStore)
  public
    function Load: Boolean; // HIT
    function Again(AIndex: Integer): Boolean;
  end;

function Branches: Boolean; // HIT
function FromOtherUnit: Integer; // HIT
function Once: Integer; // HIT
function OldStyle: Boolean; // HIT
function Convert<T>(const AValue: T): Boolean;
function InGeneric: Integer;
function ReadInto(out AValue: Integer): Boolean;
function InIf: Boolean;
function InCase: Integer;
function InLoop: Boolean;
function InBound: Integer;
function InArgument: Integer;
function InExit: Integer;
function InParens: Boolean;
function OneOfMany: Boolean;
function AsReceiver: TStore;
function InWith: TStore;
function AsValue: Boolean;
function AsAddress: Boolean;
function InOtherBuild: Boolean;
function ForWindows: Integer; stdcall;
function NoCalls: Boolean;
function InLambda: Boolean;
function InExpression: Boolean;
function InIndex: Integer;
function InSubscriptBase: TArray<Integer>;
function InInlineVar: Integer;
function InTernary: Integer;
function InNot: Boolean;
function InRaise: TObject;
function OnlyInTests: Boolean;
function WithPair(AList: TObject; const AName: string): TObject;
function StrPLCopy: Integer;
function AddLine: Integer;
function AddChecked: Boolean; // HIT

procedure Run(AFlag: Boolean; AKind: Integer);

implementation

uses
  System.SysUtils;

function TStore.GetSize: Integer;
begin
  Result := FCount;
end;

function TStore.Published1: Boolean;
begin
  Result := FCount > 1;
end;

function TStore.Save: Boolean;
begin
  Inc(FCount);
  Result := FCount > 0;
end;

function TStore.Load: Boolean;
begin
  Inc(FCount);
  Result := FCount > 0;
end;

function TStore.Flush: Boolean;
begin
  FCount := 0;
  Result := True;
end;

function TStore.Named(const AName: string): TStore;
begin
  FCount := Length(AName);
  Result := Self;
end;

function TStore.Virt: Boolean;
begin
  Inc(FCount);
  Result := True;
end;

function TStore.Part(AIndex: Integer): Boolean;
begin
  Inc(FCount, AIndex);
  Result := FCount > 0;
end;

function TStore.Part(const AName: string): Boolean;
begin
  Inc(FCount, Length(AName));
  Result := FCount > 0;
end;

function TStore.Base(AIndex: Integer): Boolean;
begin
  Inc(FCount, AIndex);
  Result := FCount > 0;
end;

class function TStore.Reset: Boolean;
begin
  Result := True;
end;

function TOther.Load: Boolean;
begin
  Result := Size > 0;
end;

function TOther.Again(AIndex: Integer): Boolean;
begin
  inherited Base(AIndex);
  Result := Size > 0;
end;

function Branches: Boolean;
begin
  Result := True;
end;

function FromOtherUnit: Integer;
begin
  Result := 1;
end;

function Once: Integer;
begin
  Result := 1;
end;

function OldStyle: Boolean;
begin
  OldStyle := True;
end;

function Convert<T>(const AValue: T): Boolean;
begin
  Result := SizeOf(T) > 1;
end;

function InGeneric: Integer;
begin
  Result := 1;
end;

function ReadInto(out AValue: Integer): Boolean;
begin
  AValue := 1;
  Result := True;
end;

function InIf: Boolean;
begin
  Result := True;
end;

function InCase: Integer;
begin
  Result := 1;
end;

function InLoop: Boolean;
begin
  Result := True;
end;

function InBound: Integer;
begin
  Result := 1;
end;

function InArgument: Integer;
begin
  Result := 1;
end;

function InExit: Integer;
begin
  Result := 1;
end;

function InParens: Boolean;
begin
  Result := True;
end;

function OneOfMany: Boolean;
begin
  Result := True;
end;

function AsReceiver: TStore;
begin
  Result := TStore.Create;
end;

function InWith: TStore;
begin
  Result := TStore.Create;
end;

function AsValue: Boolean;
begin
  Result := True;
end;

function AsAddress: Boolean;
begin
  Result := True;
end;

function InOtherBuild: Boolean;
begin
  Result := True;
end;

function ForWindows: Integer; stdcall;
begin
  Result := 1;
end;

function NoCalls: Boolean;
begin
  Result := True;
end;

function InLambda: Boolean;
begin
  Result := True;
end;

function InExpression: Boolean;
begin
  Result := True;
end;

function InIndex: Integer;
begin
  Result := 0;
end;

function InSubscriptBase: TArray<Integer>;
begin
  Result := [1];
end;

function InInlineVar: Integer;
begin
  Result := 0;
end;

function InTernary: Integer;
begin
  Result := 0;
end;

function InNot: Boolean;
begin
  Result := False;
end;

function AddLine: Integer;
begin
  Result := 1;
end;

function AddChecked: Boolean;
begin
  Result := True;
end;

function StrPLCopy: Integer;
begin
  Result := 1;
end;

function WithPair(AList: TObject; const AName: string): TObject;
begin
  Writeln(AName);
  Result := AList;
end;

function OnlyInTests: Boolean;
begin
  Result := True;
end;

function InRaise: TObject;
begin
  Result := Exception.Create('x');
end;

function LastExit: Integer; // HIT
begin
  Exit(InExit);
end;

procedure Branch(AFlag: Boolean; AKind: Integer);
begin
  if AFlag then
    Branches
  else
    Branches();
  if AKind > 3 then Branches;
  while AKind > 5 do Branches;
  for var I: Integer := 0 to AKind do Branches;
  repeat Branches until AFlag;
  case AKind of
    1: Branches;
    2, 3: Branches();
  else
    Branches;
  end;
  try
    Branches;
  except
    on E: Exception do Branches;
  end;
  try
    Branches
  finally
    Branches
  end;
end;

procedure Values(AFlag: Boolean);
var
  Check: TCheck;
  Where: Pointer;
  Numbers: TArray<Integer>;
begin
  Check := AsValue;
  if Check() then AsValue;
  Where := @AsAddress;
  AsAddress;
  Numbers := [1];
  if AFlag and InExpression then Exit;
  InExpression;
  Numbers[InIndex] := 1;
  InIndex;
  Numbers[0] := InSubscriptBase[0];
  InSubscriptBase;
  var Count := InInlineVar;
  InInlineVar;
  Count := if AFlag then InTernary else Count;
  InTernary;
  AFlag := not InNot;
  InNot;
  if AFlag then raise InRaise;
  InRaise;
  if Where = nil then Exit;
end;

procedure Run(AFlag: Boolean; AKind: Integer);
var
  Store: TStore;
  Other: TOther;
  Number: Integer;

  function Local: Boolean; // HIT
  begin
    Inc(Number);
    Result := Number > 0;
  end;

begin
  Number := 0;
  Local;
  Branch(AFlag, AKind);
  Values(AFlag);
  Once;
  OldStyle;
  Convert<Integer>(InGeneric);
  AddLine;
  WithPair(nil, 'a');
  StrPLCopy;
  AddChecked;
  InGeneric;
  ReadInto(Number);
  if InIf then Exit;
  InIf;
  case InCase of
    1: InCase;
  end;
  while InLoop do InLoop;
  for var I: Integer := 1 to InBound do InBound;
  Writeln(InArgument);
  InArgument;
  LastExit;
  if (InParens) then InParens;
  OneOfMany;
  OneOfMany;
  AFlag := OneOfMany;
  AsReceiver.Free;
  AsReceiver;
  with InWith do Free;
  InWith;
  InOtherBuild;
{$IFDEF OTHER_BUILD}
  if InOtherBuild then Exit;
{$ENDIF}
  ForWindows;
  var Later: TProc := procedure begin if InLambda then Exit; end;
  Later();
  InLambda;
  Store := TStore.Create;
  Other := TOther.Create;
  try
    Store.Save;
    Other.Save;
    Store.Named('a').Named('b');
    Store.Named('c');
    Store.Virt;
    Store.Published1;
    Store.Part(1);
    if Store.Part('a') then Store.Part('b');
    if Store.Load then Exit;
    Other.Load;
    Other.Again(1);
    if Other.Again(2) then Exit;
    Store.Flush;
    TStore.Reset;
  finally
    Other.Free;
    Store.Free;
  end;
end;

end.