// use-after-free: 1
unit Main;

{ TThing is a class of Types; the TThing of the stranger is a record, whose Free would be any method. }

interface

uses
  Types;

procedure RunOnce;

implementation

procedure RunOnce;
var
  Thing: TThing;
begin
  Thing:= TThing.Create;
  Thing.Free;
  Thing.Run;
end;

end.
