unit KeepClassConstructor;

interface

uses
  Mov5, RunAfter6;

type
  TKeepClassConstructorAlias = TAfter6;

procedure ShowKeepClassConstructor;

implementation

procedure ShowKeepClassConstructor;
begin
  Writeln('KeepClassConstructor ', Val5);
end;

initialization
  Writeln('KeepClassConstructor itself');

end.
