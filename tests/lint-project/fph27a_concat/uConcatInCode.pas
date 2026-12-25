unit uConcatInCode;

{ the same routine in production code: both lines are reported }

interface

function Report(const pLines: TArray<string>): string;

implementation

function Report(const pLines: TArray<string>): string;
var
  L, Bad, All: string;
begin
  Bad:= '';
  All:= '';
  for L in pLines do
  begin
    if L = '' then
      Bad:= Bad + ', ' + L; // HIT
    All:= All + L; // HIT
  end;
  Result:= Bad + All;
end;

end.
