unit uConcatInTest;

{ a test unit: the list of failed rows is silent, the text that grows with every row is reported }

interface

uses
  DUnitX.TestFramework;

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
      Bad:= Bad + ', ' + L;
    All:= All + L; // HIT
  end;
  Result:= Bad + All;
end;

end.
