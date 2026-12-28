unit UseEnum;
interface
type
  TRow = class
    procedure S;
  end;
  TBase<T> = class abstract
  public type
    TWalk = class
      function GetCurrent: T;
      function MoveNext: Boolean;
      property Current: T read GetCurrent;
    end;
    function GetEnumerator: TWalk;
  end;
  TBag<T> = class(TBase<T>)
  end;
  TStep<K, V> = class
    function GetCurrent: V;
    function MoveNext: Boolean;
    property Current: V read GetCurrent;
  end;
  TMap<V> = class
    function GetEnumerator: TStep<Integer, V>;
  end;
  TRowBag = class(TBag<TRow>)
  end;
  TAlias = TBag<TRow>;
  TWrap<T> = class
    function GetEnumerator: TStep<Integer, TBag<T>>;
  end;
  THold<T: class> = class
    FItems: TBag<T>;
    procedure All;
  end;
function Ask: TBag<TRow>; function AskOf(pN: Integer): TBag<TRow>;
procedure P(pBag: TBag<TRow>; pMap: TMap<TRow>; pRows: TRowBag; pAlias: TAlias; pWrap: TWrap<TRow>);
implementation
procedure TRow.S;
begin
end;
function Ask: TBag<TRow>;
begin
  Result := nil;
end;
procedure THold<T>.All;
begin
  for var H in FItems do
    H.S;
end;
procedure P(pBag: TBag<TRow>; pMap: TMap<TRow>; pRows: TRowBag; pAlias: TAlias; pWrap: TWrap<TRow>);
begin
  for var A in pBag do
    A.S;
  for var B in pMap do
    B.S;
  for var C in pRows do
    C.S;
  for var D in pAlias do
    D.S;
  for var E in Ask do
    E.S;
  var Rows := Ask;
  for var F in Rows do
    F.S;
  for var G in pWrap do
    G.S;
  var More := AskOf(1);
  for var I in More do
    I.S;
  More.GetEnumerator;
end;
function AskOf(pN: Integer): TBag<TRow>;
begin
  Result := nil;
end;
end.
