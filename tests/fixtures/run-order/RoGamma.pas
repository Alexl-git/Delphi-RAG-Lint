unit RoGamma;

interface

uses
{$IFDEF WIN64}
  RoOnly64,
{$ELSE}
  RoOnly32,
{$ENDIF}
  RoLog;

procedure GammaWork;

implementation

uses
  RoBeta, RoEpsilon;

procedure GammaWork;
begin
  if ParamCount > 99 then BetaWork;
  EpsilonWork;
end;

initialization
  Log('init RoGamma');
finalization
  Log('final RoGamma');
end.
