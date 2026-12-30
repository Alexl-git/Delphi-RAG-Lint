unit RoDelta;

interface

uses
  RoLog;

procedure DeltaWork;

implementation

uses
  RoGamma;

var
  GDelta: ILogged;

procedure DeltaWork;
begin
  if ParamCount > 99 then GammaWork;
end;

begin
  Log('init RoDelta');
  GDelta:= TLogged.Create('RoDelta');
end.
