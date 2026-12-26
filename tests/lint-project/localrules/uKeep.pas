unit uKeep;

interface

const
  MaxItems = 4; { the type below needs it }

  OnlyHere = 7; // HIT

  { one of the list is used outside: the list stays together }
  KindNone = 0;
  KindSome = 1;
  KindAll = 2;

  NeededByInline = 3;

  InInactiveCode = 8;

type
  TItems = array[0..MaxItems - 1] of Integer;

  TBox<T> = class
  public
    function Size: Integer;
  end;

function UsedOutside: Integer;
function HelperOnly(A: Integer): Integer; // HIT
function SameNameElsewhere: Integer; // HIT
function ForTheGeneric: Integer;
function Doubled(A: Integer): Integer; overload;
function Doubled(const A: string): string; overload;
function Quick: Integer; inline;
procedure Register;

implementation

function HelperOnly(A: Integer): Integer;
begin
  Result:= A * OnlyHere;
end;

function SameNameElsewhere: Integer;
begin
  Result:= KindNone + KindSome + KindAll;
end;

function ForTheGeneric: Integer;
begin
  Result:= InInactiveCode;
end;

function TBox<T>.Size: Integer;
begin
  Result:= ForTheGeneric;
end;

function Doubled(A: Integer): Integer;
begin
  Result:= A * 2;
end;

function Doubled(const A: string): string;
begin
  Result:= A + A;
end;

function Quick: Integer;
begin
  Result:= NeededByInline;
end;

function UsedOutside: Integer;
begin
  Result:= HelperOnly(1) + SameNameElsewhere + Doubled(2) + Length(Doubled('x'));
end;

procedure Register;
begin
  Writeln('r');
end;

initialization
  Register;

end.
