unit KeepDeepStartsLater;

interface

uses
  Mov2, RunAfter3;

type
  TKeepDeepStartsLaterAlias = TAfter3;

procedure ShowKeepDeepStartsLater;

implementation

procedure ShowKeepDeepStartsLater;
begin
  Writeln('KeepDeepStartsLater ', Val2);
end;

initialization
  Writeln('KeepDeepStartsLater itself');

end.
