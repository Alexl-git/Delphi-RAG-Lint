unit uN10;
{ EXT169-RES-A close evidence P1026-N10: a member of a call result whose return type is written unit-qualified
  binds (fixed 1.34 5258865ce). }
interface
type
  TJob = class
  public
    Streaming: Boolean;
  end;
function MakeJob: uN10.TJob;
procedure Probe;
implementation
function MakeJob: uN10.TJob;
begin
  Result := nil;
end;
procedure Probe;
begin
  MakeJob.Streaming := True; { n10-qualified }
end;
end.