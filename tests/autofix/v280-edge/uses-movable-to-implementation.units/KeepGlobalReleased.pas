unit KeepGlobalReleased;

interface

uses
  Mov7, RunAfter7;

type
  TKeepGlobalReleasedAlias = TAfter7;

procedure ShowKeepGlobalReleased;

implementation

procedure ShowKeepGlobalReleased;
begin
  Writeln('KeepGlobalReleased ', Val7);
end;

initialization
  Writeln('KeepGlobalReleased itself');

end.
