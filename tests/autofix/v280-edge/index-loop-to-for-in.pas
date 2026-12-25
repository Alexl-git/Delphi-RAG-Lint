unit Fixture;

{ Procedures named Fix.. must be rewritten by a plain --fix, FixLib.. only with the platform library, Keep.. never. }

interface

procedure Run;

implementation

uses
  System.SysUtils, System.Classes, System.Generics.Collections;

type
  TBox = class
    Name: string;
    Hits: Integer;
  end;
  TPoint2 = record
    X, Y: Integer;
  end;
  TPair2 = array[0..1] of Integer;
  INoisy = interface
    procedure Hello;
  end;
  TNoisy = class(TInterfacedObject, INoisy)
    destructor Destroy; override;
    procedure Hello;
  end;
  TOwn<T> = class
  private
    FData: TArray<T>;
    function GetItem(AIndex: Integer): T;
    function GetCount: Integer;
  public
    property Count: Integer read GetCount;
    property Items[AIndex: Integer]: T read GetItem; default;
  end;
  THolder = class
  private
    FNames: TArray<string>;
    FItems: TList<Integer>;
    procedure Grow(const S: string);
  public
    procedure FixFieldListNothingCalled;
    procedure KeepFieldListACallCanChange;
    procedure KeepFieldArrayACallCanReplace;
  end;

var
  GInts: TArray<Integer>;
  GList: TList<Integer>;
  GSum : Integer;

destructor TNoisy.Destroy;
begin
  Writeln('noisy gone');
  inherited;
end;

procedure TNoisy.Hello;
begin
  Writeln('hello');
end;

function TOwn<T>.GetItem(AIndex: Integer): T;
begin
  Writeln('get ', AIndex);
  Result:= FData[AIndex];
end;

function TOwn<T>.GetCount: Integer;
begin
  Writeln('count');
  Result:= Length(FData);
end;

function Bump9: Integer;
begin
  GInts[0]:= 77;
  GInts[1]:= 77;
  Result:= 1;
end;

procedure Show(const S: string);
begin
  Writeln(S);
end;

procedure THolder.Grow(const S: string);
begin
  FNames:= [S, S + '!', S + '?'];
end;

procedure THolder.FixFieldListNothingCalled;
var
  I, N: Integer;
begin
  N:= 0;
  for I:= 0 to FItems.Count - 1 do
    if FItems[I] > N then
      N:= FItems[I];
  Writeln(N);
end;

procedure THolder.KeepFieldListACallCanChange;
var
  I: Integer;

  procedure Extend;
  begin
    FItems.Insert(0, 70);
  end;

begin
  for I:= 0 to FItems.Count - 1 do
  begin
    if I < 9 then Extend;
    Show(IntToStr(FItems[I]));
  end;
end;

procedure THolder.KeepFieldArrayACallCanReplace;
var
  I: Integer;
begin
  for I:= 0 to High(FNames) do
  begin
    Grow('z');
    Show(FNames[I]);
  end;
end;

procedure FixLocalArrayWithCall;
var
  I: Integer;
  A: TArray<string>;
begin
  A:= ['one', 'two', 'three'];
  for I:= 0 to High(A) do
    if A[I] <> 'two' then
      Writeln('not two');
end;

procedure FixValueParam(A: TArray<Integer>);
var
  I: Integer;
begin
  for I:= 0 to Length(A) - 1 do
    if A[I] > 1 then
      Show('big');
end;

procedure FixLocalList;
var
  I: Integer;
  L: TList<Integer>;
begin
  L:= TList<Integer>.Create;
  try
    L.Add(4);
    L.Add(5);
    for I:= 0 to L.Count - 1 do
      Show(IntToStr(L[I]));
  finally
    L.Free;
  end;
end;

{ the array another variable shares: a call writes it before the read }
procedure ChangeShared(const S: string);
begin
  GInts[1]:= 99;
end;

procedure KeepSharedArrayWrittenBeforeTheRead;
var
  I: Integer;
  A: TArray<Integer>;
begin
  A:= [1, 2, 3];
  GInts:= A;
  for I:= 0 to High(A) do
  begin
    ChangeShared('');
    if A[I] > 10 then
      Writeln('changed');
  end;
end;

procedure FixSharedArrayWrittenAfterTheRead;
var
  I: Integer;
  A: TArray<Integer>;
begin
  A:= [1, 2, 3];
  GInts:= A;
  for I:= 0 to High(A) do
  begin
    if A[I] > 10 then
      Writeln('changed');
    ChangeShared('');
  end;
end;

procedure KeepInnerLoopReadsAgain;
var
  I, N: Integer;
  A   : TArray<Integer>;
begin
  A:= [1, 2, 3];
  GInts:= A;
  for I:= 0 to High(A) do
  begin
    N:= 0;
    while N < 2 do
    begin
      if A[I] > 10 then
        Writeln('late');
      ChangeShared('');
      N:= N + 1;
    end;
  end;
end;

procedure KeepGlobalListACallGrows;
var
  I: Integer;

  procedure More(V: Integer);
  begin
    if GList.Count < 6 then GList.Add(V);
  end;

begin
  for I:= 0 to GList.Count - 1 do
    if GList[I] > 0 then
      More(7);
  Writeln(GList.Count);
end;

procedure KeepListHandedOut;
var
  I: Integer;
  L: TList<Integer>;
begin
  L:= TList<Integer>.Create;
  try
    L.Add(1);
    L.Add(2);
    GList:= L;
    for I:= 0 to L.Count - 1 do
    begin
      GList.Insert(0, 50 + I);
      Writeln(L[I]);
    end;
  finally
    GList:= nil;
    L.Free;
  end;
end;

procedure KeepInterfacesLiveLonger;
var
  I: Integer;
  A: TArray<INoisy>;
begin
  A:= [TNoisy.Create, TNoisy.Create];
  for I:= 0 to High(A) do
    if Assigned(A[I]) then
      Writeln('one');
  A:= nil;
  Writeln('after');
end;

procedure KeepOwnListClass;
var
  I: Integer;
  L: TOwn<Integer>;
begin
  L:= TOwn<Integer>.Create;
  try
    L.FData:= [1, 2];
    for I:= 0 to L.Count - 1 do
      GSum:= GSum + L[I];
  finally
    L.Free;
  end;
end;

procedure KeepArrayThatStartsAtOne;
var
  I: Integer;
  A: array[1..3] of Integer;
begin
  A[1]:= 5; A[2]:= 6; A[3]:= 7;
  for I:= 0 to High(A) do
    if I > 0 then
      GSum:= GSum + A[I];
end;

procedure KeepRecordFieldChangedThroughVarParam;
var
  I: Integer;
  A: TArray<TPoint2>;

  procedure Bump(var P: TPoint2);
  begin
    Inc(P.X);
  end;

begin
  SetLength(A, 2);
  for I:= 0 to High(A) do
    Bump(A[I]);
  Writeln(A[1].X);
end;

procedure KeepArrayResizedInTheLoop;
var
  I: Integer;
  A: TArray<Integer>;
begin
  A:= [1, 2, 3, 4];
  for I:= 0 to High(A) do
  begin
    if A[I] = 2 then
      A:= [9, 9, 9, 9];
  end;
  Writeln(A[0]);
end;

procedure KeepArrayThroughAPointer;
var
  I: Integer;
  A: array[0..2] of Integer;
  P: PInteger;
begin
  A[0]:= 1; A[1]:= 2; A[2]:= 3;
  P:= @A[2];
  for I:= 0 to High(A) do
  begin
    P^:= 40 + I;
    if A[I] > 30 then
      Writeln('through the pointer');
  end;
end;

procedure KeepByteCounter;
var
  I: Byte;
  A: TArray<Integer>;
begin
  SetLength(A, 3);
  A[2]:= 1;
  for I:= 0 to High(A) do
    if A[I] > 0 then
      Writeln('byte');
end;

{ a descendant may override what an item is }
procedure KeepStringListOfACaller(L: TStringList);
var
  I  : Integer;
  Own: TStringList;
begin
  Own:= TStringList.Create;
  try
    for I:= 0 to L.Count - 1 do
      Own.Add('<' + L[I] + '>');
    Writeln(Own.Count, Own[0]);
  finally
    Own.Free;
  end;
end;

procedure FixListOfACallerWhileAnOwnListGrows(L: TList<Integer>);
var
  I  : Integer;
  Own: TStringList;
begin
  Own:= TStringList.Create;
  try
    for I:= 0 to L.Count - 1 do
      Own.Add('<' + IntToStr(L[I]) + '>');
    Writeln(Own.Count, Own[0]);
  finally
    Own.Free;
  end;
end;

procedure KeepListFromACallerWhileAnotherGrows(L, M: TStringList);
var
  I: Integer;
begin
  for I:= 0 to L.Count - 1 do
  begin
    M.Insert(0, 'first');
    Writeln(L[I]);
  end;
end;

procedure KeepWriteToAnInnerStaticArray;
var
  I: Integer;
  A: TArray<TPair2>;
begin
  SetLength(A, 2);
  for I:= 0 to High(A) do
    A[I][1]:= 5;
  Writeln(A[1][1]);
end;

procedure KeepOtherBuildWritesTheArray;
var
  I: Integer;
  A: TArray<Integer>;
begin
  A:= [1, 2];
  for I:= 0 to High(A) do
  begin
    {$IFDEF OTHERBUILD}
    A[1]:= 9;
    {$ENDIF}
    if A[I] > 5 then
      Writeln('other build');
  end;
end;

procedure KeepWriteToACharacter;
var
  I: Integer;
  A: TArray<string>;
begin
  A:= ['ab', 'cd'];
  for I:= 0 to High(A) do
    A[I][1]:= 'x';
  Writeln(A[0], A[1]);
end;

procedure KeepSecondReadAfterTheRecordChanged;
var
  I: Integer;
  A: TArray<Integer>;
begin
  A:= [1, 2];
  GInts:= A;
  for I:= 0 to High(A) do
    if (A[I] < 9) and (Bump9 > 0) and (A[I] > 9) then
      Writeln('second read');
end;

procedure Run;
var
  H: THolder;
  T: TStringList;
begin
  H:= THolder.Create;
  try
    H.Grow('ab');
    H.FItems:= TList<Integer>.Create;
    H.FItems.Add(3);
    H.FItems.Add(8);
    H.FixFieldListNothingCalled;
    H.KeepFieldListACallCanChange;
    H.KeepFieldArrayACallCanReplace;
    H.FItems.Free;
  finally
    H.Free;
  end;
  FixLocalArrayWithCall;
  FixValueParam([1, 2, 3]);
  FixLocalList;
  KeepSharedArrayWrittenBeforeTheRead;
  FixSharedArrayWrittenAfterTheRead;
  KeepInnerLoopReadsAgain;
  GList:= TList<Integer>.Create;
  try
    GList.Add(1);
    GList.Add(2);
    FixListOfACallerWhileAnOwnListGrows(GList);
    KeepGlobalListACallGrows;
  finally
    FreeAndNil(GList);
  end;
  KeepListHandedOut;
  KeepInterfacesLiveLonger;
  KeepOwnListClass;
  KeepArrayThatStartsAtOne;
  KeepRecordFieldChangedThroughVarParam;
  KeepArrayResizedInTheLoop;
  KeepArrayThroughAPointer;
  KeepByteCounter;
  KeepWriteToAnInnerStaticArray;
  KeepOtherBuildWritesTheArray;
  KeepWriteToACharacter;
  T:= TStringList.Create;
  try
    T.Add('p');
    T.Add('q');
    KeepStringListOfACaller(T);
    KeepListFromACallerWhileAnotherGrows(T, T);
  finally
    T.Free;
  end;
  KeepSecondReadAfterTheRecordChanged;
  Writeln(GSum);
end;

end.