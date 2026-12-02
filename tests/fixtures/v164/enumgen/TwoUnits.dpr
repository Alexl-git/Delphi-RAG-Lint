program TwoUnits;

{ v164 INT-FIX-A: two generated enum units in ONE uses list. Each declares its own range exception
  (E<Unit>EnumRange); before the fix both declared EEnumRange and the first unit's class was hidden. Compiled by
  run_v164_enumgen.ps1 from the folder the harness wrote GenEnumsA.pas / GenEnumsB.pas into. Exit 0 = ok. }

{$APPTYPE CONSOLE}

uses
  System.SysUtils
  , GenEnumsA
  , GenEnumsB
  ;

var
  LA, LB: string;
begin
  LA:= '';
  LB:= '';
  try
    TStatus.FromInteger(1000);
  except
    on E: Exception do LA:= E.ClassName;
  end;
  try
    TLevel.FromInteger(1000);
  except
    on E: Exception do LB:= E.ClassName;
  end;
  Writeln(LA, ' / ', LB);
  if (LA = 'EGenEnumsAEnumRange') and (LB = 'EGenEnumsBEnumRange') and (TClass(EGenEnumsAEnumRange) <> TClass(EGenEnumsBEnumRange)) then
    Writeln('TWOUNITS OK')
  else
    ExitCode:= 1;
end.