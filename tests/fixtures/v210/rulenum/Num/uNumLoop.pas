unit uNumLoop;

interface

implementation

uses
  System.SysUtils;

const
  cStep = 0.1;
  cQuarter = 0.25;

procedure Work(X: Double);
begin
  Writeln(X);
end;

procedure Bad;
var
  X: Double;
  S: Single;
begin
  X := 0;
  while X < 1.0 do              { while-bad }
  begin
    Work(X);
    X := X + 0.1;
  end;
  S := 0;
  repeat                        { repeat-bad }
    S := S + cStep;
  until S >= 1;
  X := 1;
  while (X > 0) and (S > 0) do  { down-bad }
    X := X - 1 / 3;
  X := 0;
  while 1 > X do                { swapped-bad }
    X := 0.1 + X;
end;

procedure Good(Step, Limit: Double);
var
  X, Sum: Double;
  D: TDateTime;
  I: Integer;
begin
  X := 0;
  while X < 1.0 do              { an exact step }
    X := X + 0.5;
  X := 0;
  while X < 1.0 do              { an exact named step }
    X := X + cQuarter;
  D := Date;
  while D < Date + 7 do         { whole days }
    D := D + 1;
  X := 0;
  while X < Limit do            { a step of unknown value }
    X := X + Step;
  X := 0;
  while X < 1.0 + cStep / 2 do  { a limit with a margin }
    X := X + cStep;
  X := 0;
  while X < 0.95 do             { the limit lies between two steps }
    X := X + 0.1;
  X := Limit;
  while X > Pi do               { brings an angle into range }
    X := X - 2 * Pi;
  while Limit > Pi do           { the same on a parameter }
    Limit := Limit - 2 * Pi;
  I := 0;
  Sum := 0;
  while I < 10 do               { an integer counter }
  begin
    Sum := Sum + 0.1;
    Inc(I);
  end;
  X := 8;
  while X > 1.0 do              { not a counter: X is also halved }
  begin
    X := X / 2;
    X := X - 0.1;
  end;
  Work(Sum);
end;

end.