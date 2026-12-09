unit uPurP;

interface

uses
  uPurT;

var
  Hook: THook;

procedure CallHook;

implementation

procedure CallHook;
var
  Kept: THook;
begin
  Kept := Hook;
  if Kept = Hook then Exit;
end;

end.