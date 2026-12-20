unit uNumRandom;

interface

implementation

uses
  System.SysUtils, System.Math;

const
  cOne = 1;
  cDie = 6;

procedure Ranges(N: Integer);
var
  I: Integer;
begin
  I := Random(1);               { one-bad }
  I := I + Random(0);           { zero-bad }
  I := I + System.Random(cOne); { named-bad }
  I := I + RandomRange(5, 6);   { range-bad }
  I := I + RandomRange(5, 7);
  I := I + Random(2) + Random(cDie) + Random(N);
  Writeln(I, Random);
  N := 1;
  Writeln(Random(N));           { proven-bad }
end;

procedure Seeds(N: Integer);
var
  I: Integer;
  P: TProc;
begin
  Randomize;
  for I := 1 to N do
  begin
    Randomize;                  { for-seed }
    Writeln(Random(cDie));
  end;
  while N > 0 do
  begin
    if N > 3 then System.Randomize; { while-seed }
    Dec(N);
  end;
  repeat
    Randomize();                { repeat-seed }
    Inc(N);
  until N > 3;
  for I := 1 to N do
  begin
    P := procedure
      begin
        Randomize;              { runs when the method is called }
      end;
    P();
  end;
end;

end.