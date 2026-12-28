unit UseHook;

interface

uses
  Lib.Hook;

function Hooked: Boolean;

implementation

function Hooked: Boolean;
begin
  Result:= LibHook <> nil;
end;

end.
