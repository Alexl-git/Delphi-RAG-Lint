unit uLoops;

interface

function AtTheLimit(const AValues: TArray<Integer>): Integer;
function AboveIt(const AValues: TArray<Integer>): Integer;

implementation

function AtTheLimit(const AValues: TArray<Integer>): Integer;
var
  V: Integer;
begin
  Result:= 0;
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
end;

function AboveIt(const AValues: TArray<Integer>): Integer; // HIT cyclomatic-complexity
var
  V: Integer;
begin
  Result:= 0;
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
  for V in AValues do Inc(Result, V);
end;

end.
