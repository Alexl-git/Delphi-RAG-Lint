// managed-result-read-first: 1
unit Main;

{ TText is a string in Types and a number in the stranger. }

interface

uses
  Types;

function StatusText(pActive, pLocked: Boolean): TText;

implementation

function StatusText(pActive, pLocked: Boolean): TText;
begin
  if pActive then
    Result:= Result + 'active ';
  if pLocked then
    Result:= Result + 'locked ';
end;

end.
