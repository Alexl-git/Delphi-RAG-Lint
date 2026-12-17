unit InfDefs;

interface

type
  TFoo = class
  public
    procedure Bar;
  end;

  TOther = class
  public
    procedure Bar;
  end;

  TDup = class
  public
    procedure Bar;
  end;

  TFooArr = TArray<TFoo>;
  TGetFoo = function(pN: Integer): TFoo;

  TFooEnum = class
  private
    function GetCurrent: TFoo;
  public
    function MoveNext: Boolean;
    property Current: TFoo read GetCurrent;
  end;

  TFooBag = class
  public
    function GetEnumerator: TFooEnum;
  end;

  TInner = class
  private
    function GetFoo(pI: Integer): TFoo;
  public
    FFoo : TFoo;
    Other: TOther;
    Items: TArray<TFoo>;
    Rows : TArray<TArray<TFoo>>;
    Grid : array[0..1, 0..1] of TFoo;
    Num  : Integer;
    Dup  : TDup;
    OnGet: TGetFoo;
    function All: TFooArr;
    function Get(pN: Integer): TFoo;
    function Same(pN: Integer): TFoo; overload;
    function Same(const pS: string): TFoo; overload;
    function Mix(pN: Integer): TFoo; overload;
    function Mix(const pS: string): TOther; overload;
    property Foos[pI: Integer]: TFoo read GetFoo;
  end;

  TOuter = class
  public
    Inner: TInner;
    Bag  : TFooBag;
    function SubAt(pN: Integer): TInner;
  end;

  { supplies its own O inside a `with` }
  TShadowInner = class
  public
    FFoo: TOther;
  end;

  TShadowOuter = class
  public
    Inner: TShadowInner;
  end;

  TShadow = class
  public
    O: TShadowOuter;
  end;

implementation

procedure TFoo.Bar;
begin
end;

procedure TOther.Bar;
begin
end;

procedure TDup.Bar;
begin
end;

function TFooEnum.GetCurrent: TFoo;
begin
  Result := nil;
end;

function TFooEnum.MoveNext: Boolean;
begin
  Result := False;
end;

function TFooBag.GetEnumerator: TFooEnum;
begin
  Result := nil;
end;

function TInner.GetFoo(pI: Integer): TFoo;
begin
  Result := nil;
end;

function TInner.All: TFooArr;
begin
  Result := nil;
end;

function TInner.Get(pN: Integer): TFoo;
begin
  Result := nil;
end;

function TInner.Same(pN: Integer): TFoo;
begin
  Result := nil;
end;

function TInner.Same(const pS: string): TFoo;
begin
  Result := nil;
end;

function TInner.Mix(pN: Integer): TFoo;
begin
  Result := nil;
end;

function TInner.Mix(const pS: string): TOther;
begin
  Result := nil;
end;

function TOuter.SubAt(pN: Integer): TInner;
begin
  Result := nil;
end;

end.
