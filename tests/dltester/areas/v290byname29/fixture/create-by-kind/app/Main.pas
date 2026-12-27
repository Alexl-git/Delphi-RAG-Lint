// constructor-call-on-instance: 0
unit Main;

{ TJobKind is a class reference in Types and a class in the stranger }

interface

uses
  Types;

procedure Show(AKind: TJobKind);

implementation

procedure Show(AKind: TJobKind);
var
  Job: TJob;
begin
  Job:= AKind.Create;
  Job.Free;
end;

end.
