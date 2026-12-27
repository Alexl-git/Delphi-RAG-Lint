// managed-type-raw-memory: 1
unit Main;

{ TItem holds a string in Types and a number in the stranger }

interface

uses
  Types;

procedure Clear(var AItem: TItem);

implementation

procedure Clear(var AItem: TItem);
begin
  FillChar(AItem, SizeOf(AItem), 0);
end;

end.
