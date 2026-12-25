unit KeepCoveredTooLate;

interface

uses
  Mov4, RunDeep3, RunAfter5;

type
  TKeepCoveredTooLateAlias = record A: TDeep3; B: TAfter5; end;

procedure ShowKeepCoveredTooLate;

implementation

procedure ShowKeepCoveredTooLate;
begin
  Writeln('KeepCoveredTooLate ', Val4);
end;

initialization
  Writeln('KeepCoveredTooLate itself');

end.
