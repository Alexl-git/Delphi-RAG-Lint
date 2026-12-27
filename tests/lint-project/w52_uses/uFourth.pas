unit uFourth;

interface

procedure Run;

implementation

uses
  uGraph{$IFDEF OLD_ONES},{$ELSE};{$ENDIF}
{$IFDEF OLD_ONES}
  uDialogs;
{$ENDIF}

{$IFDEF OLD_ONES}
type
  TOld = Integer;
{$ENDIF}

procedure Run;
begin
  ShowIt; // OK unit-missing-from-uses
  CallMissing; // HIT unit-missing-from-uses
  OpenGate; // OK unit-missing-from-uses
end;

end.
