unit KeepCondition;

interface

uses
  Mov6, RunAfter1;

type
  TKeepConditionAlias = TAfter1;

procedure ShowKeepCondition;

implementation

procedure ShowKeepCondition;
begin
  Writeln('KeepCondition ', Val6);
end;

initialization
  Writeln('KeepCondition itself');

end.
