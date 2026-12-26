unit VMain;

{ A private member of a library ancestor is not seen: Hide is the routine of VFree.
  Three units declare Zed: the last one named is VFree, in VFirst it is VTwo. }

interface

uses
  VOne, VTwo, VFree, VBase;

type
  TMine = class(TBase)
  public
    procedure Go;
    function Last: Integer;
  end;

implementation

procedure TMine.Go;
begin
  Hide(3);
  if GLevel > 5 then Show(4);
end;

function TMine.Last: Integer;
begin
  Result:= Ord(Zed);
end;

end.
