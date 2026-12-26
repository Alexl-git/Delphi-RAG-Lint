// exception-empty-message: 1
unit Main;

{ EOrder is the plain exception of Types; that of the stranger has a constructor. }

interface

uses
  Types;

procedure CheckAmount(pAmount: Integer);

implementation

procedure CheckAmount(pAmount: Integer);
begin
  if pAmount <= 0 then
    raise EOrder.Create('');
end;

end.
