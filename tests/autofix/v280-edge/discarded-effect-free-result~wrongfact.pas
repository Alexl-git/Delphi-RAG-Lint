unit Fixture;

{ The test tells the index that every routine here is free of effects, so the rule reports each call. The fix must not believe it. }

interface

procedure Run;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes;

type
  TShelf = class
  private
    FItems: TStringList;
    FCount: Integer;
    function GetNext: Integer;
    function PutFirst: Integer;
    function CountUp: Integer;
    property Next: Integer read GetNext;
  public
    constructor Create;
    destructor Destroy; override;
    procedure KeepItemOfAField;
    procedure KeepFieldStored;
  end;

var
  GCount: Integer;
  GShelf: TShelf;

constructor TShelf.Create;
begin
  inherited Create;
  FItems:= TStringList.Create;
end;

destructor TShelf.Destroy;
begin
  FItems.Free;
  inherited;
end;

function TShelf.GetNext: Integer;
begin
  Inc(FCount);
  Result:= FCount;
end;

function TShelf.PutFirst: Integer;
begin
  FItems.Insert(0, 'first');
  Result:= 1;
end;

function TShelf.CountUp: Integer;
begin
  FCount:= 7;
  Result:= 1;
end;

procedure TShelf.KeepItemOfAField;
begin
  PutFirst;
  Writeln('items ', FItems.Count);
end;

procedure TShelf.KeepFieldStored;
begin
  CountUp;
  Writeln('field ', FCount);
end;

function SetGlobal: Integer;
begin
  GCount:= 5;
  Result:= 1;
end;

function SetThroughAnother: Integer;
begin
  Result:= SetGlobal;
end;

function AddLine(AList: TStrings): Integer;
begin
  Result:= AList.Add('line');
end;

function WriteByte(AStream: TStream): Integer;
begin
  AStream.WriteData(Byte(1));
  Result:= 1;
end;

function SetArgument(var A: Integer): Integer;
begin
  A:= 9;
  Result:= 1;
end;

function SetItem(A: TArray<Integer>): Integer;
begin
  A[0]:= 9;
  Result:= 1;
end;

function SetPointer(A: PInteger): Integer;
begin
  A^:= 9;
  Result:= 1;
end;

{ a routine of Windows, whose source nobody has }
function SetVariable: Integer;
begin
  Result:= Ord(SetEnvironmentVariable('DL_WRONG_FACT', 'set'));
end;

function ReadProperty: Integer;
begin
  Result:= GShelf.Next;
end;

function Twice(A: Integer): Integer;
var
  B: Integer;
begin
  B:= A;
  A:= 3;
  Result:= B;
end;

procedure FixLocalStoresOnly;
begin
  Twice(4);
  Writeln('local');
end;

procedure KeepGlobal;
begin
  GCount:= 0;
  SetGlobal;
  Writeln('global ', GCount);
end;

procedure KeepGlobalThroughAnother;
begin
  GCount:= 0;
  SetThroughAnother;
  Writeln('through another ', GCount);
end;

procedure KeepList(AList: TStrings);
begin
  AddLine(AList);
  Writeln('list ', AList.Count);
end;

procedure KeepStream(AStream: TStream);
begin
  WriteByte(AStream);
  Writeln('stream ', AStream.Size);
end;

procedure KeepVarArgument;
var
  A: Integer;
begin
  A:= 1;
  SetArgument(A);
  Writeln('argument ', A);
end;

procedure KeepSharedArray;
var
  A: TArray<Integer>;
begin
  A:= [1];
  SetItem(A);
  Writeln('array ', A[0]);
end;

procedure KeepThroughAPointer;
var
  A: Integer;
begin
  A:= 1;
  SetPointer(@A);
  Writeln('pointer ', A);
end;

procedure KeepRoutineWithoutSource;
begin
  SetVariable;
  Writeln('variable ', GetEnvironmentVariable('DL_WRONG_FACT'));
end;

procedure KeepPropertyThatCounts;
begin
  ReadProperty;
  Writeln('property ', GShelf.FCount);
end;

procedure Run;
var
  L: TStringList  ;
  S: TMemoryStream;
begin
  GShelf:= TShelf.Create;
  L:= TStringList.Create;
  S:= TMemoryStream.Create;
  try
    FixLocalStoresOnly;
    GShelf.KeepItemOfAField;
    GShelf.KeepFieldStored;
    KeepGlobal;
    KeepGlobalThroughAnother;
    KeepList(L);
    KeepStream(S);
    KeepVarArgument;
    KeepSharedArray;
    KeepThroughAPointer;
    KeepRoutineWithoutSource;
    KeepPropertyThatCounts;
  finally
    S.Free;
    L.Free;
    GShelf.Free;
  end;
end;

end.