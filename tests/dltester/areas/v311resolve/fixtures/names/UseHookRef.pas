unit UseHookRef;

interface

uses
  Lib.Hook, Lib.HookRef;

function Named: string;

implementation

function Named: string;
begin
  Result:= LibHook.ClassName;
end;

end.
