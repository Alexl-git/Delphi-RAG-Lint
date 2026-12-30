unit RoBeta;

interface

procedure BetaWork;

implementation

uses
  RoDelta, RoAlpha, RoLog;

procedure BetaWork;
begin
  if ParamCount > 99 then AlphaWork;
  DeltaWork;
end;

initialization
  Log('init RoBeta');
finalization
  Log('final RoBeta');
end.
