unit Cov.Shapes;

interface

type
  Twice = class
  public
    function Twice(pN: Integer): Integer;
  end;

  TPair<T> = class
  public
    class function Pick(const pA: T; pSwap: Boolean): T;
  end;

  TPair<T, U> = class
  public
    class function Pick(const pA: T; const pB: U): T;
  end;

  TSole<T> = class
  public
    class function Pick(const pA: T; pSwap: Boolean): T;
  end;

  TMoney = record
    Value: Integer;
    class operator Add(const pA, pB: TMoney): TMoney;
    class function From(pN: Integer): TMoney; static;
  end;

  TOuter = class
  public type
    TInner = class
    public
      function Deep(pN: Integer): Integer;
    end;
  public
    class constructor Create;
    constructor Create;
    class destructor Destroy;
    function Over(pN: Integer): Integer; overload;
    function Over(const pText: string): Integer; overload;
    function First(pN: Integer): Integer;
    function Second(pN: Integer): Integer;
    function Convert<T>(const pItem: T): Integer;
  end;

function Plain(pN: Integer): Integer;
function Both(pN: Integer): Integer; overload;
function Both(const pText: string): Integer; overload;
function PlainAnon(pN: Integer): Integer;

implementation

uses
  System.SysUtils;

function Twice.Twice(pN: Integer): Integer;
begin
  Result := pN * 2;
end;

class function TPair<T>.Pick(const pA: T; pSwap: Boolean): T;
begin
  if pSwap then
    Result := Default(T)
  else
    Result := pA;
end;

class function TPair<T, U>.Pick(const pA: T; const pB: U): T;
begin
  Result := pA;
end;

class function TSole<T>.Pick(const pA: T; pSwap: Boolean): T;
begin
  Result := pA;
  if pSwap then
  begin
    Result := Default(T);
    Result := pA;
  end;
end;

class operator TMoney.Add(const pA, pB: TMoney): TMoney;
begin
  Result.Value := pA.Value + pB.Value;
end;

class function TMoney.From(pN: Integer): TMoney;
begin
  Result.Value := pN;
end;

function TOuter.TInner.Deep(pN: Integer): Integer;
begin
  Result := pN + 3;
end;

class constructor TOuter.Create;
begin
  Randomize;
end;

constructor TOuter.Create;
begin
  inherited Create;
end;

class destructor TOuter.Destroy;
begin
  Randomize;
end;

function TOuter.Over(pN: Integer): Integer;
begin
  Result := pN;
end;

function TOuter.Over(const pText: string): Integer;
begin
  Result := Length(pText);
  if Result > 99 then
    Result := 99;
end;

function TOuter.First(pN: Integer): Integer;

  function Step(pX: Integer): Integer;
  begin
    Result := pX + 1;
  end;

begin
  Result := Step(pN);
end;

function TOuter.Second(pN: Integer): Integer;

  function Step(pX: Integer): Integer;
  begin
    Result := pX + 2;
  end;

begin
  Result := Step(pN);
end;

function TOuter.Convert<T>(const pItem: T): Integer;
begin
  Result := SizeOf(T);
end;

function Plain(pN: Integer): Integer;

  function OnlyHere(pX: Integer): Integer;
  begin
    Result := pX + 5;
  end;

begin
  Result := OnlyHere(pN) + 1;
end;

function Both(pN: Integer): Integer;
begin
  Result := pN;
end;

function Both(const pText: string): Integer;
begin
  Result := Length(pText);
end;

function PlainAnon(pN: Integer): Integer;
var
  Run: TFunc<Integer, Integer>;
begin
  Run := function(pX: Integer): Integer
    begin
      Result := pX + 1;
    end;
  Result := Run(pN);
end;

initialization
  Randomize;

finalization
  Randomize;

end.
