unit RlUnit;

interface

uses
  System.SysUtils, RlAnc;

type
  TBox<T> = class(TRlAnc)
  protected
    FItem: T;
    function Get: T;
  public
    procedure Put(const pItem: T);
    procedure Keep;
  end;

  TBoxC<T: class, constructor> = class(TRlAnc)
  protected
    FObj: T;
    function Held: Boolean;
  public
    procedure Renew;
  end;

  TOuter = class
  public
    type
      TInner = class(TRlAnc)
      protected
        FDeep: Integer;
        function Deep: Integer;
      public
        procedure Stay;
      end;
  public
    function MakeInner: Integer;
  end;

  TAncHelper = class helper for TRlAnc
  public
    function Twice: Integer;
    function Thrice: Integer;
  end;

  TMover = class(TRlAnc)
  protected
    FCount: Integer;
    function Calc: Integer; virtual;
  public
    procedure Keep;
    property Count: Integer read FCount;
  end;

  TLocalUser = class(TRlAnc)
  public
    function Limit: Integer;
    procedure Spare;
  end;

  TPeek = class(TRlAnc)
  protected
    FSeen: Integer;
  public
    procedure Look;
  end;

function RunRl: Integer;

implementation

uses
  RlHelp;

const
  CLimit = 5;

function TBox<T>.Get: T;
begin
  Result:= FItem;
end;

procedure TBox<T>.Put(const pItem: T);
begin
  FItem:= pItem;
end;

procedure TBox<T>.Keep;
begin
  Put(Get);
end;

function TBoxC<T>.Held: Boolean;
begin
  Result:= FObj <> nil;
end;

procedure TBoxC<T>.Renew;
begin
  if not Held then FObj:= T.Create;
end;

function TOuter.TInner.Deep: Integer;
begin
  Result:= FDeep + 1;
end;

procedure TOuter.TInner.Stay;
begin
  FDeep:= Deep;
end;

function TOuter.MakeInner: Integer;
begin
  var I:= TInner.Create;
  try
    I.Stay;
    Result:= I.Deep;
  finally
    I.Free;
  end;
end;

function TAncHelper.Twice: Integer;
begin
  Result:= Hello * 2;
end;

function TAncHelper.Thrice: Integer;
begin
  Result:= Twice + Hello;
end;

function TMover.Calc: Integer;
begin
  Result:= HelpInc(FCount) + Length(IntToStr(FCount));
end;

procedure TMover.Keep;
begin
  FCount:= Calc;
end;

function TLocalUser.Limit: Integer;
begin
  Result:= CLimit;
end;

procedure TLocalUser.Spare;
begin
end;

procedure TPeek.Look;
begin
  FSeen:= 1;
end;

function RunRl: Integer;
begin
  var B:= TBox<Integer>.Create;
  var C:= TBoxC<TRlAnc>.Create;
  var O:= TOuter.Create;
  var M:= TMover.Create;
  var P:= TPeek.Create;
  try
    B.Put(2);
    B.Keep;
    C.Renew;
    M.Keep;
    P.Look;
    Result:= B.Hello + O.MakeInner + M.Thrice + M.Count + P.FSeen;
  finally
    P.Free;
    M.Free;
    O.Free;
    C.Free;
    B.Free;
  end;
end;

end.