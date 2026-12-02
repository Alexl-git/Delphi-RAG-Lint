unit CrUser;

interface

uses
  CrBase;

type
  TLocalClass = class of TItemB;

  TBox = class
  private
    FCls: TItemClass;
  public
    procedure Run;
  end;

const
  ItemClasses: array[0..1] of TItemClass = (TItemA, TItemB);

implementation

procedure TBox.Run;
var
  C: TItemClass;
  L: TLocalClass;
  O: TOtherClass;
  A: TItemA;
  I: Integer;
begin
  C := FCls;
  L := TItemB;
  A := TItemA.Create;
  A.Touch;
  A := C.Create;
  A.Touch;
  for I := 0 to 1 do
  begin
    A := ItemClasses[I].Create;
    A.Touch;
  end;
end;

end.