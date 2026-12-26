unit uShapes;

interface

type
  TShapes = class
  public
    function Named: Integer;
    function Bare: Integer;
    function BareWithParams(A: Integer; const B: string): string;
    function Overloaded(A: Integer): Integer; overload;
    class function Shared: Boolean;
    procedure NoResult;
    class operator Implicit(A: Integer): TShapes;
  end;

function Lone(A: Integer): Integer;
procedure EmptyText(const AText: string; var AOut: string);
procedure Cases;
procedure Nested;
procedure NestedKeeps;
procedure NestedTwice;

implementation

function TShapes.Named: Integer;
begin
  Result := 1;
end;

function TShapes.Bare; // HIT-RESULT
begin
  Result := 1;
end;

function TShapes.BareWithParams; // HIT-RESULT
begin
  Result := B;
end;

function TShapes.Overloaded(A: Integer): Integer;
begin
  Result := A;
end;

class function TShapes.Shared; // HIT-RESULT
begin
  Result := True;
end;

procedure TShapes.NoResult;
begin
end;

class operator TShapes.Implicit(A: Integer): TShapes;
begin
  Result := nil;
end;

function Lone; // HIT-RESULT
begin
  Result := A;
end;

procedure EmptyText(const AText: string; var AOut: string);
var
  S, T: string;
  U: AnsiString;
  C: Char;
  P: ShortString;
  N: Integer;
begin
  S := ''; // HIT-EMPTY
  N := 0;
  // a remark does not end the start
  U := ''; // HIT-EMPTY
  AOut := '';
  P := '';
  S := '';
  T := AText;
  T := '';
  C := 'x';
  AOut := S + T + string(U) + C + string(P);
  if N > 0 then S := '';
end;

function Cases2(const AText: string): string;
var
  S: string;
  A: string absolute S;

  procedure Inner;
  begin
    S := '';
  end;

begin
  Result := '';
  A := '';
  Inner;
  S := '';
  Result := S + AText;
end;

procedure Cases;
var
  S: string;
begin
  if Cases2('') = '' then S := '';
  S := '';
end;

procedure Nested;
var
  Temp: Integer; // HIT-NESTED
  I: Integer;    // HIT-NESTED
  Shared: Integer;
  Counter: Integer;
  Maybe: Integer;
  Own: Integer;
  Again: Integer;

  procedure Work(A: Integer);
  begin
    Temp := A * 2;
    for I := 1 to 3 do Shared := Shared + Temp;
    Counter := Counter + 1;
    if A > 1 then Maybe := A;
    Shared := Shared + Maybe;
  end;

  procedure Recurse(A: Integer);
  begin
    Own := A;
    if A > 0 then Recurse(A - 1);
    Shared := Shared + Own;
  end;

  procedure Declares;
  var
    Again: Integer;
  begin
    Again := 1;
    Shared := Shared + Again;
  end;

begin
  Shared := 0;
  Work(1);
  Recurse(2);
  Declares;
end;

procedure NestedKeeps;
var
  Abort: Boolean;

  function Step: Boolean;
  begin
    if Abort then Exit(False);
    Abort := True;
    Result := True;
  end;

begin
  while Step do;
end;

procedure NestedTwice;
var
  Temp: Integer;

  procedure One;
  begin
    Temp := 1;
    if Temp > 0 then;
  end;

  procedure Two;
  begin
    Temp := 2;
    if Temp > 0 then;
  end;

begin
  One;
  Two;
end;

end.
