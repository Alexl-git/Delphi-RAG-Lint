// enum-read-inside-with: 0
unit Main;

{ TItem has no member Ready in Types, but one in the stranger }

interface

uses
  Types;

procedure Start(var AItem: TItem);

implementation

procedure Start(var AItem: TItem);
begin
  with AItem do Phase:= Ready;
end;

end.
