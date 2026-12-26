unit uInline;

interface

type
  TCounter = class
  private
    FCount: Integer;
    function Twice: Integer; inline;
    function Half: Integer; inline;
    function Third: Integer; virtual;
  public
    function Sum: Integer;
  end;

function UseAll(A: Integer): Integer;
function Late(A: Integer): Integer; inline; // HERE
function Early(A: Integer): Integer; inline; // HERE
function Overloaded(A: Integer): Integer; overload; inline;
function Overloaded(const A: string): Integer; overload; inline;
function Plain(A: Integer): Integer; // HERE

implementation

function Early(A: Integer): Integer;
begin
  Result:= A + 1;
end;

function TCounter.Half: Integer;
begin
  Result:= FCount div 2;
end;

function UseAll(A: Integer): Integer;
var
  LCounter: TCounter;
begin
  LCounter:= TCounter.Create;
  try
    Result:= Early(A) + LCounter.Sum;
    Result:= Result + Late(A); // HIT
    Result:= Result + Late(A + 1); { the second call of the same routine is one finding }
    Result:= Result + Overloaded(A) + Overloaded('x');
    Result:= Result + Plain(A) + LCounter.Third;
  finally
    LCounter.Free;
  end;
end;

function HidesIt(Late: Integer): Integer;
begin
  Result:= Late;
end;

function TCounter.Sum: Integer;
begin
  Result:= Half + Third + HidesIt(1);
  Result:= Result + Twice; // HIT
end;

function TCounter.Twice: Integer;
begin
  Result:= FCount * 2;
end;

function TCounter.Third: Integer;
begin
  Result:= FCount div 3;
end;

function Late(A: Integer): Integer;
begin
  Result:= A - 1;
end;

function Overloaded(A: Integer): Integer;
begin
  Result:= A;
end;

function Overloaded(const A: string): Integer;
begin
  Result:= Length(A);
end;

function Plain(A: Integer): Integer;
begin
  Result:= A;
end;

end.
