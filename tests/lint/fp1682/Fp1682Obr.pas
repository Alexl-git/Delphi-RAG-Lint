unit Fp1682Obr;

{ 1.68.2 FP item 2: the wording of overwrite-before-read. A store that no later code reads is a dead store,
  but only a store that a LATER store replaces is "overwritten": a last store nobody reads is "never read
  afterwards". Routines named *Overwritten* must say overwritten, *NeverRead* must not. }

interface

function OverwrittenPlain(N: Integer): Integer;
function NeverReadAfterwards(N: Integer): Integer;

implementation

function OverwrittenPlain(N: Integer): Integer;
var
  X: Integer;
begin
  X := N;
  X := N + 1;
  Result := X;
end;

function NeverReadAfterwards(N: Integer): Integer;
var
  X: Integer;
begin
  X := N;
  Result := X;
  X := N + 1;
end;

end.
