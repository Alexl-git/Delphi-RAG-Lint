unit uUse;

interface

uses uDefs, uAmb1, uAmb2, uMid;

type
  { This unit's own TCell: a different type from the element of uMid.TCells. }
  TCell = class
  public
    procedure Bar;
  end;

  { Types named like the generic parameters below: the wrong answer has a target. }
  T = class
  public
    procedure Bar;
  end;

  K = class
  public
    procedure Bar;
  end;

  TBox<T> = class
  public
    FItems: TArray<T>;
    procedure Walk;
    procedure WalkOne<K>(const A: TArray<K>);
  end;

  TBoxKid = class(TBox<TFoo>)
  public
    procedure WalkKid;
  end;

  TOwn = class
  public
    FItems: TArray<TFoo>;
    FAmbs: TArray<TAmb>;
    property PItems: TArray<TFoo> read FItems;
    function GMeth: TArray<TInner>;
    procedure Use;
  end;

  TKidOwn = class(TOwn)
  public
    procedure UseKid;
  end;

  TLibKid = class(TLibBase)
  public
    procedure UseLib;
  end;

  TWithOwner = class
  public
    Items: TArray<TInner>;
  end;

implementation

procedure TCell.Bar; begin end;
procedure T.Bar; begin end;
procedure K.Bar; begin end;

procedure TBox<T>.Walk;
begin
  for var X in FItems do
    X.Bar; // NF1
end;

procedure TBox<T>.WalkOne<K>(const A: TArray<K>);
begin
  for var X in A do
    X.Bar; // NF2
end;

procedure TBoxKid.WalkKid;
begin
  for var X in FItems do
    X.Bar; // NF3
end;

function TOwn.GMeth: TArray<TInner>;
begin
  Result := nil;
end;

procedure TOwn.Use;
begin
  for var X in FItems do
    X.Bar; // F6
  for var X in PItems do
    X.Bar; // F14
  for var X in FAmbs do
    X.Bar; // NF10
  for var X in GMeth do
    X.Bar; // NF14
end;

procedure TKidOwn.UseKid;
begin
  for var X in FItems do
    X.Bar; // F7
end;

procedure TLibKid.UseLib;
begin
  for var X in GLibVar do
    X.Bar; // NF12
end;

procedure Locals(const P1: array of TFoo; const P2: TArray<TFoo>; const P3: array of const);
var
  D: TFoo;
  A: TArray<TFoo>;
  M: TMsgs;
  M2: TMsgs2;
  DF: TDynFoo;
  S4: array[0..3] of TFoo;
  ST: TStaticFoo;
  Grid: TArray<TArray<TFoo>>;
  Strs: TArray<string>;
  Lib: TArray<TNotHere>;
  AoA: array of array of TFoo;
  Multi: array[0..1, 0..1] of TFoo;
  Box: TBox<TFoo>;
  Str: string;
  Cells: TCells;
begin
  D.Bar; // C1
  for var X in A do
    X.Bar; // F1
  for var X in P1 do
    X.Bar; // F2
  for var X in P2 do begin
    X.Bar; // F3
  end;
  for var X in M do
    X.Bar; // F4
  for var X in M2 do
    X.Bar; // F4B
  for var X in DF do
    X.Bar; // F4C
  for var X in S4 do
    X.Bar; // F5
  for var X in ST do
    X.Bar; // F5B
  for var Row in Grid do
    for var C in Row do
      C.Bar; // F9
  for var X in A do
    X.Inner.Ping; // F12
  for var X in Strs do
    X.Foo; // F10
  for var X in Lib do
    X.Add; // F11
  for var X in A do
    X.Bar; // F15
  for var X in M do
    X.Inner.Ping; // F15B
  for var X in AoA do
    X.Bar; // NF5
  for var X in Multi do
    X.Bar; // NF6
  for var X in P3 do
    X.Bar; // NF7
  for var X in Box do
    X.Bar; // NF4
  for var X in Str do
    X.Bar; // NF19
  for var X in Cells do
    X.Bar; // NF11
  for var I := 0 to 3 do
    I.Bar; // NF16
  for var X in [D, D] do
    X.Bar; // NF16B
  for var X in A[0] do
    X.Bar; // NF16C
  var U := Locals2(1);
  for var X in U do
    X.Bar; // NF17
end;

procedure Globals;
begin
  for var X in GItems do
    X.Bar; // F8
  for var X in GLibVar do
    X.Bar; // F8B
  for var X in GDup do
    X.Bar; // NF15
end;

procedure Outer;
var
  A: TArray<TFoo>;

  procedure Nest;
  begin
    for var X in A do
      X.Bar; // F13
  end;

begin
  Nest;
end;

procedure SelfRef;
begin
  for var X in X do
    X.Bar; // NF9
end;

procedure WithScope(O: TWithOwner);
var
  Items: TArray<TFoo>;
begin
  with O do
    for var X in Items do
      X.Bar; // NF8
end;

procedure LocalConst;
const
  GItems = 5;
begin
  for var X in GItems do
    X.Bar; // NF13
end;

type
  TRows = class
  public
    FField: TArray<TFoo>;
    property Rows[I: Integer]: TArray<TFoo> read GetRows;
    procedure Use;
  end;

procedure TRows.Use;
begin
  begin
    var X := FField[0];
    X.Bar; // I2
  end;
  begin
    var X := Rows[0];
    X.Bar; // NI1
  end;
end;

procedure Indexed(const P1: array of TFoo; I: Integer);
var
  A: TArray<TFoo>;
  M: TMsgs;
  S4: array[0..3] of TFoo;
  Grid: TArray<TArray<TFoo>>;
  Strs: TArray<string>;
  Lib: TArray<TNotHere>;
  AoA: array of array of TFoo;
  Multi: array[0..1, 0..1] of TFoo;
  Box: TBox<TFoo>;
  Str: string;
begin
  begin
    var X := A[0];
    X.Bar; // I1
  end;
  begin
    var X := A[I + F(I, 2)];
    X.Bar; // I1B
  end;
  begin
    var X := P1[I];
    X.Bar; // I3
  end;
  begin
    var X := M[I];
    X.Inner.Ping; // I4
  end;
  begin
    var X := S4[I];
    X.Bar; // I5
  end;
  begin
    var X := GItems[I];
    X.Bar; // I6
  end;
  begin
    var Row := Grid[I];
    for var C in Row do
      C.Bar; // I7
  end;
  begin
    var X := Strs[I];
    X.Foo; // I8
  end;
  begin
    var X := Lib[I];
    X.Add; // I9
  end;
  begin
    var X := Str[1];
    X.Bar; // NI2
  end;
  begin
    var X := Box[0];
    X.Bar; // NI3
  end;
  begin
    var X := A[0].Inner;
    X.Bar; // NI4
  end;
  begin
    var X := Multi[0, 1];
    X.Bar; // NI5
  end;
  begin
    var X := AoA[0];
    X.Bar; // NI6
  end;
  begin
    var X := A[0]^;
    X.Bar; // NI7
  end;
  begin
    var X := A[0] + 1;
    X.Bar; // NI8
  end;
  begin
    var X := AoA[0][1];
    X.Bar; // NI9
  end;
  begin
    var X := X[0];
    X.Bar; // NI10
  end;
end;

end.
