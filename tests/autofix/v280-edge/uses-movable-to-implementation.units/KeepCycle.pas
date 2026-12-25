unit KeepCycle;

interface

uses
  Mov8, RunAfter8;

type
  TKeepCycleAlias = TAfter8;

procedure ShowKeepCycle;

implementation

procedure ShowKeepCycle;
begin
  Writeln('KeepCycle ', Val8);
end;

initialization
  Writeln('KeepCycle itself');

end.
