unit VFirst;

interface

uses
  VFree, VOne, VTwo, VBase;

function First: Integer;

implementation

function First: Integer;
begin
  Result:= Ord(Zed);
end;

end.
