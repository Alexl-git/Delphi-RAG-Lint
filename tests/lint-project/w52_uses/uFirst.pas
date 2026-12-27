unit uFirst;

interface

uses
{$IFDEF OLD_ONES}
  uDialogs;
{$ELSE}
  uForms;
{$ENDIF}

procedure Run;

implementation

uses
{$IFNDEF OLD_ONES}
  uDialogs
{$ELSE}
  uGraph
{$ENDIF}
  ;

procedure Run;
begin
  if MainScreen <> nil then ShowIt; // OK unit-missing-from-uses
  DrawAll; // OK unit-missing-from-uses
  CallMissing; // HIT unit-missing-from-uses
end;

end.