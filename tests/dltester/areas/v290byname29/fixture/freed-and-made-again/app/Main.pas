// double-free: 0
unit Main;

{ no unit of the uses clause declares Renew, so it may set its argument; Renew of the stranger does not }

interface

uses
  Types;

procedure Run(ACount: Integer);

implementation

procedure Run(ACount: Integer);
var
  Job: TJob;
begin
  Job:= TJob.Create;
  Job.Free;
  Renew(ACount, Job);
  Job.Free;
end;

end.
