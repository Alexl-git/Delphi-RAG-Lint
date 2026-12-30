unit RoEpsilon;

interface

uses
  RoLog;

procedure EpsilonWork;

implementation

uses
{$IFDEF RO_EXTRA}
  RoExtra,
{$ENDIF}
  RoDelta;

procedure EpsilonWork;
begin
  if ParamCount > 99 then DeltaWork;
end;

initialization
  Log('init RoEpsilon');
end.
