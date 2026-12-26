// class-passed-as-interface: 1
unit Main;

{ IJob is an interface of Types; the stranger has a record of that name. }

interface

uses
  Types;

procedure Run(const pJob: IJob);
procedure RunOnce;

implementation

procedure Run(const pJob: IJob);
begin
  pJob.Execute;
end;

procedure RunOnce;
begin
  Run(TJob.Create);
end;

end.
