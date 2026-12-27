// overwrite-before-read: 0
unit Main;

{ THook is a reference to a procedure in Types and a class in the stranger }

interface

uses
  Types;

procedure Run(const AHook: THook);

implementation

procedure Run(const AHook: THook);
var
  Hook: THook;
begin
  Hook:= AHook;
  Hook();
  Hook:= nil;
  Writeln('done');
end;

end.
