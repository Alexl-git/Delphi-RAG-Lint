unit uGen;

interface

uses System.Generics.Collections, Spring.Collections, uDefs, uAmb1, uAmb2, uDup, uCellFn, uOwnList;

type
  { This unit's own TCell: a different type from the element of MkCellArr. }
  TCell = class
  public
    procedure Bar;
  end;

  { A type named like the generic parameter below: the wrong answer has a target. }
  T = class
  public
    procedure Bar;
  end;

  TFooList = TList<TFoo>;

  TGenBox<T> = class
  public
    FL: TList<T>;
    function MkT(I: Integer): TArray<T>;
    procedure WalkT(O: TObject);
  end;

  TGenKid = class(TGenBox<TFoo>)
  public
    procedure WalkKid;
  end;

  TGenOwner = class
  public
    FList: TList<TFoo>;
    FArr: TArray<TFoo>;
    property PArr: TArray<TFoo> read FArr;
    function MkArr(I: Integer): TArray<TFoo>;
    function MkList(I: Integer): TList<TFoo>;
    function MkAlias(I: Integer): TMsgs;
    function MkStrs(I: Integer): TArray<string>;
    function MkOver: TArray<TFoo>; overload;
    function MkOver(I: Integer): TArray<TInner>; overload;
    procedure Own;
  end;

  { MkGArr here means something else than the unit routine of the name. }
  TShadow = class
  public
    function MkGArr(I: Integer): TArray<TInner>;
  end;

  TLibHeir = class(TLibBase)
  public
    procedure UseLib;
  end;

function MkGArr(I: Integer): TArray<TFoo>;
function MkDup(I: Integer): TArray<TFoo>;

implementation

procedure TCell.Bar; begin end;
procedure T.Bar; begin end;
function TGenBox<T>.MkT(I: Integer): TArray<T>; begin Result := nil; end;
function TGenOwner.MkArr(I: Integer): TArray<TFoo>; begin Result := nil; end;
function TGenOwner.MkList(I: Integer): TList<TFoo>; begin Result := nil; end;
function TGenOwner.MkAlias(I: Integer): TMsgs; begin Result := nil; end;
function TGenOwner.MkStrs(I: Integer): TArray<string>; begin Result := nil; end;
function TGenOwner.MkOver: TArray<TFoo>; begin Result := nil; end;
function TGenOwner.MkOver(I: Integer): TArray<TInner>; begin Result := nil; end;
function TShadow.MkGArr(I: Integer): TArray<TInner>; begin Result := nil; end;
function MkGArr(I: Integer): TArray<TFoo>; begin Result := nil; end;
function MkDup(I: Integer): TArray<TFoo>; begin Result := nil; end;

procedure TGenBox<T>.WalkT(O: TObject);
begin
  for var X in FL do
    X.Bar; // NL6
  begin
    var X := O as T;
    X.Bar; // NA4
  end;
  for var X in MkT(1) do
    X.Bar; // NR2B
end;

procedure TGenKid.WalkKid;
begin
  for var X in FL do
    X.Bar; // NL7
  for var X in MkT(1) do
    X.Bar; // NR3
end;

procedure TGenOwner.Own;
begin
  begin
    var U := MkArr(1);
    for var X in U do
      X.Bar; // R2
  end;
  for var X in MkArr(1) do
    X.Bar; // R2B
  for var X in FList do
    X.Bar; // L9
end;

procedure TLibHeir.UseLib;
begin
  for var X in MkGArr(1) do
    X.Bar; // NR8
end;

procedure Lists(const L: TList<TFoo>; const OL: TObjectList<TFoo>; const IL: IList<TFoo>;
  const RL: IReadOnlyList<TFoo>; const LL: TList<TList<TFoo>>; const AL: TFooList;
  const D: TDictionary<string, TFoo>; const Q: TQueue<TFoo>; I: Integer);
begin
  for var X in L do
    X.Bar; // L1
  for var X in OL do
    X.Bar; // L2
  for var X in IL do
    X.Bar; // L3
  for var Row in LL do
    for var X in Row do
      X.Bar; // L4
  for var X in AL do
    X.Bar; // L5
  begin
    var X := L[I];
    X.Bar; // L6
  end;
  begin
    var X := OL[I];
    X.Bar; // L7
  end;
  begin
    var X := IL[I];
    X.Bar; // L8
  end;
  for var X in RL do
    X.Bar; // NL1
  for var X in D do
    X.Bar; // NL2
  for var X in Q do
    X.Bar; // NL3
  begin
    var X := D['a'];
    X.Bar; // NL4
  end;
end;

procedure Casts(O, A, B: TObject; const L: TArray<TObject>);
begin
  begin
    var X := O as TFoo;
    X.Bar; // A1
  end;
  begin
    var X := MkGArr(1, 2) as TFoo;
    X.Bar; // A2
  end;
  begin
    var X := (O) as uDefs.TFoo;
    X.Bar; // A3
  end;
  begin
    var X := L[0] as TFoo;
    X.Bar; // A4
  end;
  begin
    var X := A + B as TFoo;
    X.Bar; // NA1
  end;
  begin
    var X := O as TInner as TFoo;
    X.Bar; // NA2
  end;
  begin
    var X := (O as TFoo).Inner;
    X.Bar; // NA3
  end;
  begin
    var X := O as TAmb;
    X.Bar; // NA5
  end;
  begin
    var X := O is TFoo;
    X.Bar; // NA6
  end;
  begin
    var X := not O as TFoo;
    X.Bar; // NA7
  end;
end;

procedure Results(Own: TGenOwner; const Box: TGenBox<TFoo>; const Kid: TGenKid; const Fn: TObject; W: TShadow);
begin
  begin
    var U := MkGArr(1);
    for var X in U do
      X.Bar; // R1
  end;
  begin
    var U := Own.MkArr(1);
    for var X in U do
      X.Bar; // R3
  end;
  for var X in MkGArr(1) do
    X.Bar; // R4
  for var X in Own.MkArr(1) do
    X.Bar; // R5
  begin
    var U := Own.MkList(1);
    for var X in U do
      X.Bar; // R6
    var V := U[0];
    V.Bar; // R6B
  end;
  begin
    var U := Own.MkAlias(1);
    for var X in U do
      X.Bar; // R7
  end;
  for var X in Own.FArr do
    X.Bar; // R8
  for var X in Own.PArr do
    X.Bar; // R9
  begin
    var U := Own.FArr;
    for var X in U do
      X.Bar; // R10
  end;
  for var X in Own.FList do
    X.Bar; // R11
  for var X in Own.MkStrs(1) do
    X.Foo; // R12
  for var X in Own.MkOver(1) do
    X.Bar; // NR1
  for var X in Box.MkT(1) do
    X.Bar; // NR2
  for var X in Kid.MkT(1) do
    X.Bar; // NR3B
  for var X in Kid.FL do
    X.Bar; // NR3C
  for var X in MkDup(1) do
    X.Bar; // NR4
  begin
    var U := MkCellArr(1);
    for var X in U do
      X.Bar; // NR5
  end;
  for var X in MkCellArr(1) do
    X.Bar; // NR5B
  for var X in Fn(1) do
    X.Bar; // NR6
  with W do
    for var X in MkGArr(1) do
      X.Bar; // NR7
end;

end.
